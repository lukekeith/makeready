import XCTest
@testable import MakeReady

/// media-page D10, D13, D17, D18, R4: the container's decisions, pure.
@MainActor
final class MediaHomeContainerTests: XCTestCase {
    private func tile(_ id: String, medium: String? = "https://img/\("x")-md.jpeg") -> MediaHomeMapper.Tile {
        MediaHomeMapper.Tile(id: id, mediumURL: medium.map { URL(string: $0.replacingOccurrences(of: "x", with: id))! },
                             thumbURL: URL(string: "https://img/\(id)-thumb.jpeg"), fullURL: "https://img/\(id).jpeg",
                             date: Date(timeIntervalSince1970: 0), title: id)
    }
    private func output(_ tiles: [MediaHomeMapper.Tile], empty: Bool = false, noResults: Bool = false) -> MediaHomeMapper.Output {
        .init(tiles: tiles, tagSections: [], leaderOptions: [], dateRange: nil, isEmptyLibrary: empty, isNoResults: noResults)
    }

    /// master-search D9, §iphone Pushed pages: a pushed Media page has a header and the viewer, never an upload.
    func testPushedModeOffersNoUploadAndShowsViewer() {
        XCTAssertFalse(MediaHomeContainer.allowsUpload(.pushed))
        XCTAssertTrue(MediaHomeContainer.opensViewer(.pushed))
        XCTAssertTrue(MediaHomeContainer.drawsHeader(.pushed))
        XCTAssertFalse(MediaHomeContainer.drawsHeader(.browse))
    }

    func testLoadsOncePerSessionPerOrg() {
        XCTAssertTrue(MediaHomeContainer.shouldLoad(loadedOrgId: nil, orgId: "o1"))
        XCTAssertFalse(MediaHomeContainer.shouldLoad(loadedOrgId: "o1", orgId: "o1"))
        XCTAssertTrue(MediaHomeContainer.shouldLoad(loadedOrgId: "o1", orgId: "o2"))
        XCTAssertFalse(MediaHomeContainer.shouldLoad(loadedOrgId: nil, orgId: nil))
    }

    func testATappedItemIDMapsToItsTileByID() {
        let tiles = [tile("a"), tile("b"), tile("c")]
        XCTAssertEqual(MediaHomeContainer.index(ofTileID: "b", in: tiles), 1)
        XCTAssertNil(MediaHomeContainer.index(ofTileID: "photo-1", in: tiles))
    }

    func testPhase() {
        XCTAssertEqual(MediaHomeContainer.phase(output: output([], empty: true), isLoading: true, failed: false), .loading)
        XCTAssertEqual(MediaHomeContainer.phase(output: output([], empty: true), isLoading: false, failed: false), .empty)
        XCTAssertEqual(MediaHomeContainer.phase(output: output([], noResults: true), isLoading: false, failed: false), .noResults)
        XCTAssertEqual(MediaHomeContainer.phase(output: output([tile("a")]), isLoading: true, failed: false), .loaded)   // R4: a partial set shows
        XCTAssertEqual(MediaHomeContainer.phase(output: output([tile("a")]), isLoading: false, failed: true), .failed)
    }

    func testFiveColumnsUsesMediumThenThumbOnFailureDenserUsesThumb() {
        let t = tile("a")
        XCTAssertEqual(MediaHomeContainer.tileURL(t, medium: true, failed: { _ in false })?.absoluteString, "https://img/a-md.jpeg")
        XCTAssertEqual(MediaHomeContainer.tileURL(t, medium: true, failed: { $0.absoluteString.hasSuffix("-md.jpeg") })?.absoluteString,
                       "https://img/a-thumb.jpeg")
        XCTAssertEqual(MediaHomeContainer.tileURL(t, medium: false, failed: { _ in false })?.absoluteString, "https://img/a-thumb.jpeg")
        XCTAssertEqual(MediaHomeContainer.tileURL(tile("b", medium: nil), medium: true, failed: { _ in false })?.absoluteString,
                       "https://img/b-thumb.jpeg")
    }

    /// Search's 3-column tiles are bigger than the 5-column ones, so they load `-md` too.
    func testThreeAndFiveColumnsUseMediumDenserLevelsDoNot() {
        XCTAssertTrue(MediaHomeContainer.usesMedium(.three))
        XCTAssertTrue(MediaHomeContainer.usesMedium(.five))
        XCTAssertFalse(MediaHomeContainer.usesMedium(.eight))
        XCTAssertFalse(MediaHomeContainer.usesMedium(.thirty))
    }

    func testRequestsOnlyTheReportedRangeAtTilePixelSize() {
        let tiles = (0..<10).map { tile("t\($0)") }
        let requests = MediaHomeContainer.imageRequests(tiles: tiles, range: 3..<6, medium: false, tileSide: 44, scale: 3,
                                                        failed: { _ in false })
        XCTAssertEqual(requests.map(\.url.absoluteString), ["https://img/t3-thumb.jpeg", "https://img/t4-thumb.jpeg", "https://img/t5-thumb.jpeg"])
        XCTAssertEqual(requests.first?.maxPixelSize, 132)
        XCTAssertTrue(MediaHomeContainer.imageRequests(tiles: tiles, range: 8..<20, medium: false, tileSide: 44, scale: 3,
                                                       failed: { _ in false }).count == 2)
    }
    /// D10: at 5 columns a tile whose `-md` fails is followed, in the same request, by its thumb.
    func testAFailedMediumIsFollowedByTheThumb() async {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).image { _ in }
        let images = MediaTileImages(byteLimit: 64 * 1024 * 1024, maxConcurrent: 2, fetch: { url, _ in
            if url.absoluteString.hasSuffix("-md.jpeg") { throw URLError(.fileDoesNotExist) }
            return image
        })
        let tiles = [tile("a")]
        await MediaHomeContainer.loadImages(into: images) {
            MediaHomeContainer.imageRequests(tiles: tiles, range: 0..<1, medium: true, tileSide: 88, scale: 3,
                                             failed: images.hasFailed)
        }
        XCTAssertTrue(images.hasFailed(URL(string: "https://img/a-md.jpeg")!))
        XCTAssertNotNil(images.image(for: URL(string: "https://img/a-thumb.jpeg")!))
    }

    // MARK: media-library D7/D8

    private let sources = [MediaSource(id: "mr", name: "MakeReady", isMakeReady: true, canUpload: false),
                           MediaSource(id: "o1", name: "Alpha", isMakeReady: false, canUpload: true),
                           MediaSource(id: "o2", name: "Beta", isMakeReady: false, canUpload: true),
                           MediaSource(id: "o3", name: "Gamma", isMakeReady: false, canUpload: false)]

    func testSourceLabelFollowsTheChipRule() {
        XCTAssertNil(MediaHomeContainer.sourceLabel([], sources: sources))
        XCTAssertEqual(MediaHomeContainer.sourceLabel(["o2"], sources: sources), "Beta")
        XCTAssertEqual(MediaHomeContainer.sourceLabel(["o2", "mr"], sources: sources), "MakeReady +1")
    }

    func testUploadTargets() {
        typealias C = MediaHomeContainer
        // Several orgs accept uploads → the menu, MakeReady and read-only orgs left out.
        let many = C.uploadTargets(sources: sources, selection: .init(), primaryOrgId: "o1")
        XCTAssertEqual(many.options.map(\.id), ["o1", "o2"])
        XCTAssertNil(many.direct)
        XCTAssertNil(many.preselected)
        // Narrowed to one uploadable org → preselected.
        XCTAssertEqual(C.uploadTargets(sources: sources, selection: .init(sourceIds: ["o2"]), primaryOrgId: nil).preselected, "o2")
        // One org → straight in.
        let one = C.uploadTargets(sources: Array(sources.prefix(2)), selection: .init(), primaryOrgId: nil)
        XCTAssertEqual(one.direct, "o1")
        // Sources not loaded → the primary org.
        XCTAssertEqual(C.uploadTargets(sources: [], selection: .init(), primaryOrgId: "o9").direct, "o9")
        // Nowhere to upload → no options, no direct target.
        let none = C.uploadTargets(sources: [sources[0], sources[3]], selection: .init(), primaryOrgId: "o1")
        XCTAssertTrue(none.options.isEmpty)
        XCTAssertNil(none.direct)
    }

    /// media-viewer-paging: a paged-to item flies back into its own tile — the opened tile moved by
    /// whole columns and rows of the frozen grid — or off the bottom when that tile isn't on screen.
    func testTileFrameMovesTheOpenedFrameByColumnsAndRowsAndIsNilOffScreen() {
        // 440 wide at five: side (440 − 4 × 2) ÷ 5 = 86.4, pitch 88.4. Index 21 is row 4, column 1.
        let opened = CGRect(x: 88.4, y: 400, width: 86.4, height: 86.4)
        let band = MediaHomeContainer.gridBand(screen: CGRect(x: 0, y: 0, width: 440, height: 956))
        func frame(_ i: Int) -> CGRect? {
            MediaHomeContainer.tileFrame(index: i, openedIndex: 21, openedFrame: opened, level: .five, gridWidth: 440, visible: band)
        }
        XCTAssertEqual(frame(21), opened)
        XCTAssertEqual(frame(22)?.minX ?? 0, 176.8, accuracy: 0.001)              // next column
        XCTAssertEqual(frame(22)?.minY ?? 0, 400, accuracy: 0.001)
        XCTAssertEqual(frame(26)?.minX ?? 0, 88.4, accuracy: 0.001)               // next row
        XCTAssertEqual(frame(26)?.minY ?? 0, 488.4, accuracy: 0.001)
        XCTAssertEqual(frame(15)?.minX ?? 0, 0, accuracy: 0.001)                  // row 3, column 0
        XCTAssertNil(frame(1), "four rows up (y 46.4) is under the 108pt top bar")
        XCTAssertNil(frame(51), "six rows down runs past the screen bottom")
    }

    /// media-viewer-paging: the grid's band is the screen below the top bar.
    func testGridBandStartsBelowTheTopBar() {
        let band = MediaHomeContainer.gridBand(screen: CGRect(x: 0, y: 100, width: 440, height: 800))
        XCTAssertEqual(band, CGRect(x: 0, y: 208, width: 440, height: 692))
    }

    /// tag-categories D6/T5: the Tags menu hands the mapper's sections to the tag-flow form unchanged —
    /// titles, option ids and labels, in order.
    func testTagMenuSectionsAreTheMappersSections() {
        let sections = [
            MediaHomeMapper.TagSection(title: "BOOKS OF THE BIBLE", options: [.init(id: "cat:bible-books:1", label: "Genesis")]),
            MediaHomeMapper.TagSection(title: "CONTENT", options: [.init(id: "dogs", label: "Dogs")]),
        ]
        let menu = MediaHomeContainer.tagMenuSections(sections)
        XCTAssertEqual(menu.map(\.title), ["BOOKS OF THE BIBLE", "CONTENT"])
        XCTAssertEqual(menu.flatMap(\.options).map(\.id), ["cat:bible-books:1", "dogs"])
        XCTAssertEqual(menu.flatMap(\.options).map(\.label), ["Genesis", "Dogs"])
    }

    /// filter-clear-keeps-open: Time is a draft-mode single choice — at rest (All time) nothing is picked, so
    /// Clear is disabled; Save with nothing picked is All time, with a pick that window.
    func testTimeMenuDraftSeedsAndSaves() {
        XCTAssertEqual(MediaHomeContainer.timeMenuSelection(.all), [])
        XCTAssertEqual(MediaHomeContainer.timeMenuSelection(.last30), [MediaHomeMapper.TimeWindow.last30.rawValue])
        XCTAssertEqual(MediaHomeContainer.timeWindow(saved: []), .all)
        XCTAssertEqual(MediaHomeContainer.timeWindow(saved: [MediaHomeMapper.TimeWindow.last7.rawValue]), .last7)
        XCTAssertEqual(MediaHomeContainer.timeWindow(saved: ["nonsense"]), .all)
    }

    /// text-activity D40 + picture-preview-before-picking: the background pick sits under its own header, never uploads,
    /// and a tap opens the viewer, whose header carries Select.
    func testTheActivityBackgroundPickModeBehavesAsAPicker() {
        let mode = MediaHomeContainer.Mode.pickActivityBackground(activityId: "a")
        XCTAssertFalse(MediaHomeContainer.allowsUpload(mode))
        XCTAssertTrue(MediaHomeContainer.opensViewer(mode))
        XCTAssertTrue(MediaHomeContainer.picksAnImage(mode))
        XCTAssertTrue(MediaHomeContainer.drawsHeader(mode))
        XCTAssertTrue(UI2Destination.chooseActivityBackground(activityId: "a").isFullScreen)
    }

    /// picture-preview-before-picking: the viewer's Select header shows only where a tap is choosing a picture.
    func testOnlyPickModesCarryTheSelectHeader() {
        XCTAssertFalse(MediaHomeContainer.picksAnImage(.browse))
        XCTAssertTrue(MediaHomeContainer.opensViewer(.browse))
    }

    /// picture-preview-before-picking: the pick header is up at rest and goes while the page is dragged or flying back.
    func testThePickHeaderGoesWhileDraggingOrClosing() {
        XCTAssertTrue(ImageViewerMath.showsPickHeader(closing: false, dragging: false))
        XCTAssertFalse(ImageViewerMath.showsPickHeader(closing: false, dragging: true))
        XCTAssertFalse(ImageViewerMath.showsPickHeader(closing: true, dragging: false))
    }

    /// D40: the pick lands with its caller keyed by activity, once, and is taken (cleared) when read.
    func testTheBackgroundPickIsHandedToItsCallerOnce() {
        let pick = ActivityBackgroundPick()
        XCTAssertNil(pick.take(for: "a"))
        pick.deliver(mediaId: "m1", for: "a")
        XCTAssertNil(pick.take(for: "b"))
        guard case .media("m1")? = pick.take(for: "a") else { return XCTFail("media pick lost") }
        XCTAssertNil(pick.take(for: "a"))
    }

    /// D10: a Photos pick is a loader, read by the editor after the chooser has popped; handed over once.
    func testAPhotoLoaderIsHandedToItsCallerOnce() async throws {
        let pick = ActivityBackgroundPick()
        pick.deliver(photo: { Data([1, 2, 3]) }, for: "a")
        guard case .photo(let load)? = pick.take(for: "a") else { return XCTFail("photo pick lost") }
        let data = try await load()
        XCTAssertEqual(data, Data([1, 2, 3]))
        XCTAssertNil(pick.take(for: "a"))
    }

    /// image-source-picker D7: only the activity-background chooser gets the source dropdown.
    func testOnlyTheActivityBackgroundPickShowsTheSourceMenu() {
        XCTAssertTrue(MediaHomeContainer.showsSourceMenu(.pickActivityBackground(activityId: "a")))
        XCTAssertFalse(MediaHomeContainer.showsSourceMenu(.browse))
        XCTAssertFalse(MediaHomeContainer.showsSourceMenu(.pushed))
        XCTAssertFalse(MediaHomeContainer.showsSourceMenu(.pick(.program("p"))))
    }

    /// image-source-picker D4: Photos until a change is stored; an unknown stored value is Photos.
    func testTheChooserSourceDefaultsToPhotosAndRemembersAChange() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "image-chooser-test"))
        defaults.removePersistentDomain(forName: "image-chooser-test")
        XCTAssertEqual(ImageChooserSource.stored(in: defaults), .photos)
        ImageChooserSource.library.store(in: defaults)
        XCTAssertEqual(defaults.string(forKey: "imageChooser.source"), "library")
        XCTAssertEqual(ImageChooserSource.stored(in: defaults), .library)
        defaults.set("nonsense", forKey: "imageChooser.source")
        XCTAssertEqual(ImageChooserSource.stored(in: defaults), .photos)
    }

    /// theme-backgrounds D18: the header's tabs, in order; Backgrounds is a stored value.
    func testTheChooserHasThreeTabsInOrder() {
        XCTAssertEqual(ImageChooserSource.allCases.map(\.title), ["Photos", "Media", "Backgrounds"])
        XCTAssertEqual(ImageChooserSource(rawValue: "backgrounds"), .backgrounds)
    }

    /// theme-backgrounds D3, D18: Backgrounds is remembered; an unknown stored value is still Photos.
    func testBackgroundsIsRememberedAndUnknownIsPhotos() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "image-chooser-bg"))
        defaults.removePersistentDomain(forName: "image-chooser-bg")
        ImageChooserSource.backgrounds.store(in: defaults)
        XCTAssertEqual(ImageChooserSource.stored(in: defaults), .backgrounds)
        defaults.set("stock", forKey: "imageChooser.source")
        XCTAssertEqual(ImageChooserSource.stored(in: defaults), .photos)
    }

    /// theme-backgrounds D23, D24: Backgrounds hides the Source, Leaders and Time chips; a cover pick is titled Backgrounds.
    func testBackgroundsChipsAndCoverTitle() {
        XCTAssertEqual(MediaHomeContainer.librarySource(for: .backgrounds), .backgrounds)
        XCTAssertEqual(MediaHomeContainer.librarySource(for: .library), .all)
        XCTAssertFalse(MediaHomeContainer.showsLibraryChips(.backgrounds))
        XCTAssertTrue(MediaHomeContainer.showsLibraryChips(.all))
        XCTAssertEqual(MediaHomeContainer.headerTitle(.pick(.group("g")), source: .backgrounds), "Backgrounds")
        XCTAssertEqual(MediaHomeContainer.headerTitle(.pick(.group("g")), source: .all), "Choose image")
    }

    // MARK: - theme-backgrounds Task 8: the tabs header and the Backgrounds source

    private func bg(_ id: String) -> MediaLibraryItem {
        let json = #"{"id":"\#(id)","title":"\#(id)","url":"https://img/\#(id).jpeg","type":"photo","uploadStatus":"ready","tags":[],"usageCount":0,"createdAt":"2026-10-01T12:00:00.000Z","updatedAt":"2026-10-01T12:00:00.000Z","collection":"backgrounds"}"#
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let string = try decoder.singleValueContainer().decode(String.self)
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            guard let date = formatter.date(from: string) else {
                throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: string))
            }
            return date
        }
        // swiftlint:disable:next force_try
        return try! decoder.decode(MediaLibraryItem.self, from: Data(json.utf8))
    }

    override func tearDown() {
        AppState.shared.backgrounds.replaceAll([])
        AppState.shared.backgroundIds = []
        super.tearDown()
    }

    /// theme-backgrounds D24: a cover pick browses the route's source, the chooser browses the selected tab, the rest the whole library; only the chooser has tabs.
    func testLibrarySourceByModeAndNoTabsInPick() {
        typealias C = MediaHomeContainer
        XCTAssertEqual(C.librarySource(mode: .pick(.group("g")), chooser: .library, coverSource: .backgrounds), .backgrounds)
        XCTAssertEqual(C.librarySource(mode: .pick(.group("g")), chooser: .backgrounds, coverSource: .all), .all)
        XCTAssertEqual(C.librarySource(mode: .pickActivityBackground(activityId: "a"), chooser: .backgrounds, coverSource: .all), .backgrounds)
        XCTAssertEqual(C.librarySource(mode: .pickActivityBackground(activityId: "a"), chooser: .photos, coverSource: .backgrounds), .all)
        XCTAssertEqual(C.librarySource(mode: .browse, chooser: .backgrounds, coverSource: .backgrounds), .all)
        XCTAssertFalse(C.showsSourceMenu(.pick(.group("g"))))
        XCTAssertTrue(C.showsSourceMenu(.pickActivityBackground(activityId: "a")))
    }

    /// theme-backgrounds D18: the header passes every source as a tab with the stored one selected; selecting stores it.
    func testHeaderTabsAndSelectionStores() throws {
        let header = MediaHomeContainer.headerTabs(selected: .backgrounds)
        XCTAssertEqual(header.tabs.map(\.label), ["Photos", "Media", "Backgrounds"])
        XCTAssertEqual(header.selectedID, "backgrounds")
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "chooser-tabs")); defaults.removePersistentDomain(forName: "chooser-tabs")
        XCTAssertEqual(MediaHomeContainer.select(tab: "library", defaults: defaults), .library)
        XCTAssertEqual(ImageChooserSource.stored(in: defaults), .library)
        XCTAssertNil(MediaHomeContainer.select(tab: "nope", defaults: defaults))
    }

    /// theme-backgrounds D23, D24: Backgrounds items come in server order from their own store.
    func testBackgroundItemsInServerOrder() {
        let app = AppState.shared
        app.backgrounds.replaceAll([bg("b"), bg("a")]); app.backgroundIds = ["a", "b"]
        XCTAssertEqual(MediaHomeContainer.backgroundItems(app: app).map(\.id), ["a", "b"])
    }

    /// theme-backgrounds D3, D24: a Background tap resolves like a library tap.
    func testABackgroundResolvesLikeALibraryItem() {
        let app = AppState.shared
        app.backgrounds.replaceAll([bg("bg9")]); app.backgroundIds = ["bg9"]
        XCTAssertEqual(app.mediaItem(id: "bg9")?.url, bg("bg9").url)
        XCTAssertEqual(UI2Destination.chooseCoverFromLibrary(owner: .group("g"), source: .backgrounds),
                       .chooseCoverFromLibrary(owner: .group("g"), source: .backgrounds))
        XCTAssertNotEqual(UI2Destination.chooseCoverFromLibrary(owner: .group("g")),
                          .chooseCoverFromLibrary(owner: .group("g"), source: .backgrounds))
    }
}
