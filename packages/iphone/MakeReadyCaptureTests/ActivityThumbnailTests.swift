import XCTest
@testable import MakeReady

/// text-activity D26: a canvas-kind rail slide is the document drawn with C-092 in viewer mode.
@MainActor
final class ActivityThumbnailTests: XCTestCase {
    private func summary(_ id: String, kind: String = "text", text: String = "Hello", imageId: String? = nil) -> ActivitySummary {
        let image = imageId.map { ##","image":{"mediaId":"\##($0)"}"## } ?? ""
        let json = ##"{"id":"\##(id)","activityKey":"k","position":0,"kind":"\##(kind)","title":"T","document":{"schemaVersion":1,"kind":"\##(kind)","background":{"color":"#0E4A4D"\##(image)},"content":{"type":"canvas","verticalAnchor":"center","objects":[{"id":"o1","text":"\##(text)","font":"serif","weight":700,"size":26,"color":"#FFFFFF","alignment":"center","transform":{"x":220,"y":478,"width":392,"scale":1,"rotation":0}}]},"actions":[]}}"##
        return try! JSONDecoder.apiDecoder.decode(ActivitySummary.self, from: Data(json.utf8))
    }

    /// A D10-shaped scripture page: numbered from 16, one highlight, and the `reference` the object quotes.
    private static let bibleDoc: ActivityDocument = {
        let json = ##"{"schemaVersion":1,"kind":"bible","background":{"color":"#0E4A4D"},"content":{"type":"canvas","verticalAnchor":"top","objects":[{"id":"s1","role":"scripture","text":"For God so loved the world\nthat he gave his only begotten Son","font":"serif","weight":400,"size":18,"color":"#FFFFFF","alignment":"left","listStyle":"bibleVerse","startNumber":16,"reference":{"start":{"book":43,"chapter":3,"verse":16},"end":{"book":43,"chapter":3,"verse":17},"translation":"ENGKJV"},"highlights":[{"id":"h1","start":4,"end":7}],"transform":{"x":220,"y":200,"width":376,"scale":1,"rotation":0}}]},"actions":[]}"##
        return try! JSONDecoder.apiDecoder.decode(ActivityDocument.self, from: Data(json.utf8))
    }()

    /// F13: the rail slide draws the scripture as the player does — verse numbers from `startNumber`, highlights kept,
    /// and no reference line of C-092's own (D10: the citation object is the only one).
    func testABibleThumbnailKeepsVerseNumbersAndHighlights() {
        let o = ActivityThumbnail.objects(for: Self.bibleDoc, in: .builtIn)[0]
        XCTAssertEqual(o.listStyle, .bibleVerse); XCTAssertEqual(o.startNumber, 16); XCTAssertEqual(o.highlights.count, 1)
        XCTAssertNil(o.reference)
    }

    /// D5, D30: the rail slide draws the page's blocks where the stack puts them, in their own style.
    func testABibleThumbnailDrawsTheStack() {
        let objects = ActivityThumbnail.objects(for: BibleEditorTests.bibleDoc, in: .builtIn)
        XCTAssertEqual(objects.count, 2)
        XCTAssertEqual(objects.map(\.pageLaidOut), [true, true])
        XCTAssertEqual(objects.map(\.transform.width), [376, 376])
        XCTAssertEqual(objects[1].verseNumbers, .gutter)
        XCTAssertEqual(objects[1].lineHeight, 1.4)
        let frames = BibleScripture.stack(of: BibleEditorTests.bibleDoc)!.frames
        XCTAssertEqual(objects.map { Double($0.transform.position.y) }, frames.map { $0.y + $0.height / 2 })
    }

    /// bible-themes F7: a themed Bible page's slide carries the theme's style; unthemed, unknown or non-flow carries none.
    func testAThemedBibleThumbnailCarriesTheStyle() {
        let themed = BibleTheming.apply(BibleThemeCatalog.theme(id: "psalter")!, to: BibleEditorTests.bibleDoc, in: .builtIn)
        let style = try! XCTUnwrap(ActivityThumbnail.flowThemeStyle(of: themed, in: .builtIn))
        XCTAssertEqual(style.quoteMarks, ActivitiesEditorMapper.flowTheme(for: themed, in: .builtIn)?.quoteMarks)
        XCTAssertEqual(style.verseStyle, ActivitiesEditorMapper.flowTheme(for: themed, in: .builtIn)?.verseStyle)
        XCTAssertNil(ActivityThumbnail.flowThemeStyle(of: BibleEditorTests.bibleDoc, in: .builtIn))
        let unknown = themed.updating { $0[path: ["theme", "id"]] = .string("future-theme") }
        XCTAssertNil(ActivityThumbnail.flowThemeStyle(of: unknown, in: .builtIn))
        XCTAssertNil(ActivityThumbnail.flowThemeStyle(of: Self.bibleDoc, in: .builtIn))
    }

    /// D30: a tall page's thumbnail is still the top 440x956, drawn at the slide's size.
    func testATallPagesThumbnailCropsToTheTopPage() throws {
        let image = try XCTUnwrap(ActivityThumbnail.render(BibleEditorTests.john3AllDoc, backgroundImage: nil))
        XCTAssertEqual(image.size.width, 112, accuracy: 0.5)
        XCTAssertEqual(image.size.height, 112 * 956 / 440, accuracy: 0.5)
    }

    func testCanvasKindsGetAKeyAndOtherKindsDoNot() {
        XCTAssertTrue(ActivityThumbnail.key(in: .builtIn, for: summary("a")).hasPrefix("activity-thumbnail://"))
        XCTAssertFalse(ActivityThumbnail.key(in: .builtIn, for: summary("a", kind: "bible")).isEmpty)
        let video = try! JSONDecoder.apiDecoder.decode(ActivitySummary.self, from: Data(
            ##"{"id":"v","activityKey":"k","position":0,"kind":"video","title":"V","document":{"schemaVersion":1,"kind":"video","content":{"videoId":"x"}}}"##.utf8))
        XCTAssertEqual(ActivityThumbnail.key(in: .builtIn, for: video), "")
    }

    func testTheKeyChangesWithTheDocument() {
        XCTAssertEqual(ActivityThumbnail.key(in: .builtIn, for: summary("a")), ActivityThumbnail.key(in: .builtIn, for: summary("a")))
        XCTAssertNotEqual(ActivityThumbnail.key(in: .builtIn, for: summary("a")), ActivityThumbnail.key(in: .builtIn, for: summary("a", text: "Changed")))
    }

    func testTheMapperPutsTheRenderedKeyInTheRailForCanvasKinds() {
        let activity = summary("a")
        XCTAssertEqual(StudyProgramHomeMapper.slideImage(activity, media: [:], in: .builtIn), ActivityThumbnail.key(in: .builtIn, for: activity))
    }

    func testSeedRendersTheSlideIntoTheCacheOnce() async throws {
        let activity = summary("seeded-\(UUID().uuidString)")
        let url = try XCTUnwrap(URL(string: ActivityThumbnail.key(in: .builtIn, for: activity)))
        XCTAssertNil(Ui2ImageCache.shared.image(for: url))
        let first = await ActivityThumbnail.seed([activity], media: [:])
        XCTAssertTrue(first)
        let image = try XCTUnwrap(Ui2ImageCache.shared.image(for: url))
        // C-079 ActivityScreenshot: 112 wide at the page's own 440:956 aspect, so nothing is cropped.
        XCTAssertEqual(image.size.width, 112, accuracy: 0.5)
        XCTAssertEqual(image.size.height, 112 * 956 / 440, accuracy: 0.5)
        let second = await ActivityThumbnail.seed([activity], media: [:])
        XCTAssertFalse(second)
    }

    /// D9, D20: the overlay's 220 pt render has its own key and size, so it never replaces a rail image.
    func testTheOverlaysRenderHasItsOwnKeyAndSize() async throws {
        let activity = summary("wide-\(UUID().uuidString)")
        let rail = ActivityThumbnail.key(in: .builtIn, for: activity), page = ActivityThumbnail.key(in: .builtIn, for: activity, width: ActivityThumbnail.pageWidth)
        XCTAssertEqual(rail, ActivityThumbnail.key(in: .builtIn, for: activity, width: 112))
        XCTAssertFalse(rail.contains("w="))
        XCTAssertNotEqual(rail, page)
        _ = await ActivityThumbnail.seed([activity], media: [:], width: ActivityThumbnail.pageWidth)
        XCTAssertNil(Ui2ImageCache.shared.image(for: try XCTUnwrap(URL(string: rail))))
        let image = try XCTUnwrap(Ui2ImageCache.shared.image(for: try XCTUnwrap(URL(string: page))))
        XCTAssertEqual(image.size.width, 220, accuracy: 0.5)
        XCTAssertEqual(image.size.height, 220 * 956 / 440, accuracy: 0.5)
    }

    private struct Offline: Error {}

    private static var pixel: UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        }
    }

    func testAFailedOrCancelledBackgroundFetchCachesNothing() async throws {
        let activity = summary("fail-\(UUID().uuidString)", imageId: "m1")
        let url = try XCTUnwrap(URL(string: ActivityThumbnail.key(in: .builtIn, for: activity)))
        let media = ["m1": MediaMapEntry(url: "https://cdn/m1.jpg", width: nil, height: nil, kind: "image", playbackUrl: nil,
                                         posterUrl: nil, durationSeconds: nil, uploaderName: nil)]
        let failed = await ActivityThumbnail.seed([activity], media: media, fetch: { _, _ in throw Offline() })
        XCTAssertFalse(failed)
        XCTAssertNil(Ui2ImageCache.shared.image(for: url))
        let cancelled = await ActivityThumbnail.seed([activity], media: media, fetch: { _, _ in throw CancellationError() })
        XCTAssertFalse(cancelled)
        XCTAssertNil(Ui2ImageCache.shared.image(for: url))
        // A later seed with a working fetch renders it.
        let pixel = Self.pixel
        let ok = await ActivityThumbnail.seed([activity], media: media, fetch: { _, _ in pixel })
        XCTAssertTrue(ok)
        XCTAssertNotNil(Ui2ImageCache.shared.image(for: url))
    }

    /// text-activity-v2 D1/D14: the thumbnail draws a visible gradient, never a hidden one.
    func testTheThumbnailDrawsAVisibleGradient() {
        var rng = SeededRandom(seed: 12)
        let doc = ActivityNewContainer.textDocument(title: "T", palette: nil, rng: &rng)
        XCTAssertTrue(ActivityThumbnail.drawsGradient(for: doc.background))
        XCTAssertFalse(ActivityThumbnail.drawsGradient(for: ActivitiesEditorMapper.choosingColour("#123456", in: doc).background))
        XCTAssertEqual(ActivityThumbnail.canvasGradient(doc.background.gradient)?.blobs.map(\.x),
                       doc.background.gradient?.blobs.map(\.x))
    }

    /// The slide is the whole page at the page's aspect (C-079 §2), never a crop of it.
    func testTheSlideHasThePagesAspect() {
        XCTAssertEqual(ActivityThumbnail.size.width, 112, accuracy: 0.01)
        XCTAssertEqual(ActivityThumbnail.size.height / ActivityThumbnail.size.width, 956.0 / 440.0, accuracy: 0.0001)
    }

    /// Slides cached by an earlier render (the old cropped 33×44) get a new key, so they draw again.
    func testTheKeyCarriesTheRenderVersion() {
        XCTAssertTrue(ActivityThumbnail.key(in: .builtIn, for: summary("a")).contains("r=\(ActivityThumbnail.renderVersion)"))
        XCTAssertGreaterThanOrEqual(ActivityThumbnail.renderVersion, 2)
    }

    private func pollSummary(_ content: PollContent) -> ActivitySummary {
        ActivitySummary(id: "p", activityKey: "pk", position: 0, kind: "poll", title: "Poll",
                        document: .poll(content, background: "#0E4A4D"))
    }

    /// D19g + owner 2026-12-03: every poll's slide is its poll page — C-162 when empty, C-163 when filled — and the key
    /// changes with the content, so an edited poll renders again.
    func testEveryPollSlideIsItsPollPage() {
        let filled = PollContent(question: "Q", options: [PollContent.PollOption(id: "a", label: "A")])
        let edited = PollContent(question: "Q2", options: [PollContent.PollOption(id: "a", label: "A")])
        XCTAssertEqual(ActivityThumbnail.kind(for: pollSummary(.empty)), .poll)
        XCTAssertEqual(ActivityThumbnail.kind(for: pollSummary(filled)), .poll)
        XCTAssertFalse(ActivityThumbnail.key(in: .builtIn, for: pollSummary(.empty)).isEmpty)
        XCTAssertFalse(ActivityThumbnail.key(in: .builtIn, for: pollSummary(filled)).isEmpty)
        XCTAssertNotEqual(ActivityThumbnail.key(in: .builtIn, for: pollSummary(filled)), ActivityThumbnail.key(in: .builtIn, for: pollSummary(edited)))
    }

    /// Owner 2026-12-03: a filled poll renders (C-163 at the slide's size), as an empty one does.
    @MainActor
    func testFilledPollRendersAtTheSlideSize() {
        let filled = PollContent(question: "Which passage?", options: [PollContent.PollOption(id: "a", label: "John 3"),
                                                                        PollContent.PollOption(id: "b", label: "Psalm 23")])
        let image = ActivityThumbnail.renderPoll(filled)
        XCTAssertNotNil(image)
        // The renderer works in whole pixels at 3x, so the height rounds to within a pixel of the slide's.
        XCTAssertEqual(image?.size.width ?? 0, ActivityThumbnail.size.width, accuracy: 1.0 / 3)
        XCTAssertEqual(image?.size.height ?? 0, ActivityThumbnail.size.height, accuracy: 1.0 / 3)
    }

    /// Owner 2026-12-03: a poll's slide is one solid ground — its bottom row (below the 775pt page) is painted,
    /// the same colour as its top, never left transparent for the card behind to show through.
    @MainActor
    func testPollSlideIsOneSolidGround() throws {
        let image = try XCTUnwrap(ActivityThumbnail.renderPoll(.empty)?.cgImage)
        let top = try pixel(image, x: 2, y: 2)
        let bottom = try pixel(image, x: 2, y: image.height - 3)
        XCTAssertEqual(bottom.a, 255)
        XCTAssertEqual([bottom.r, bottom.g, bottom.b], [top.r, top.g, top.b])
    }

    private func writeSummary(title: String) -> ActivitySummary {
        ActivitySummary(id: "w", activityKey: "wk", position: 0, kind: "write", title: "Write",
                        document: .write(WriteContent(title: title), background: "#FFFFFF"))
    }

    /// bible-themes F7: slides cached before Bible themes drew re-render once.
    func testThumbnailRenderVersionBumped() { XCTAssertEqual(ActivityThumbnail.renderVersion, 12) }

    /// write-activity D19: a write's slide is its write page; `renderVersion` is 12 (theme-artwork D18; 10 since themed pages drew, text-themes D20).
    func testWriteSlideKindAndKey() {
        XCTAssertEqual(ActivityThumbnail.kind(for: writeSummary(title: "T")), .write)
        XCTAssertFalse(ActivityThumbnail.key(in: .builtIn, for: writeSummary(title: "T")).isEmpty)
        XCTAssertEqual(ActivityThumbnail.renderVersion, 12)
    }

    /// D3/D19: the filled page and the zero state both render.
    @MainActor func testWriteSlideRenders() {
        XCTAssertNotNil(ActivityThumbnail.renderWrite(WriteContent(title: "T", description: "D", responseRequired: true)))
        XCTAssertNotNil(ActivityThumbnail.renderWrite(.empty))
    }

    /// lesson-theme-picker D44: a poll, write or YouTube slide is painted with its document's own ground, from `renderX` and
    /// from the seed pass alike, and a ground change gives the slide a new key.
    @MainActor
    func testPollWriteAndYoutubeSlidesDrawTheirStoredGround() async throws {
        let ground = "#2D5A50"
        func assertGround(_ image: UIImage?, _ label: String) throws {
            let cg = try XCTUnwrap(image?.cgImage, label)
            let bottom = try pixel(cg, x: 2, y: cg.height - 3)
            XCTAssertEqual(Int(bottom.r), 0x2D, accuracy: 3, label)
            XCTAssertEqual(Int(bottom.g), 0x5A, accuracy: 3, label)
            XCTAssertEqual(Int(bottom.b), 0x50, accuracy: 3, label)
        }
        try assertGround(ActivityThumbnail.renderPoll(.empty, ground: ground), "renderPoll")
        try assertGround(ActivityThumbnail.renderWrite(.empty, ground: ground), "renderWrite")
        try assertGround(ActivityThumbnail.renderYouTube(YoutubeActivityMapper.state(videoId: "", summary: nil, activityTitle: "", ground: ground)), "renderYouTube")

        let poll = ActivitySummary(id: "p-\(UUID().uuidString)", activityKey: "pk", position: 0, kind: "poll", title: "Poll",
                                   document: .poll(.empty, background: ground))
        let write = ActivitySummary(id: "w-\(UUID().uuidString)", activityKey: "wk", position: 0, kind: "write", title: "Write",
                                    document: .write(.empty, background: ground))
        let youtube = ActivitySummary(id: "y-\(UUID().uuidString)", activityKey: "yk", position: 0, kind: "youtube", title: "YouTube",
                                      document: .youtube(videoId: "", startSeconds: nil, previous: nil, background: ground, videoTitle: ""))
        let cover = Self.pixel
        for (activity, label) in [(poll, "seed poll"), (write, "seed write"), (youtube, "seed youtube")] {
            let seeded = await ActivityThumbnail.seed([activity], media: [:], fetch: { _, _ in cover })
            XCTAssertTrue(seeded, label)
            let url = try XCTUnwrap(URL(string: ActivityThumbnail.key(in: .builtIn, for: activity)))
            try assertGround(Ui2ImageCache.shared.image(for: url), label)
        }

        let other = ActivitySummary(id: poll.id, activityKey: "pk", position: 0, kind: "poll", title: "Poll",
                                    document: .poll(.empty, background: "#EBE7C6"))
        XCTAssertNotEqual(ActivityThumbnail.key(in: .builtIn, for: poll), ActivityThumbnail.key(in: .builtIn, for: other))
    }

    private func pixel(_ image: CGImage, x: Int, y: Int) throws -> (r: UInt8, g: UInt8, b: UInt8, a: UInt8) {
        var data = [UInt8](repeating: 0, count: 4)
        let context = try XCTUnwrap(CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                              space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: -x, y: -(image.height - 1 - y), width: image.width, height: image.height))
        return (data[0], data[1], data[2], data[3])
    }

    // MARK: youtube (D19)

    private func summary(kind: String, videoId: String, youtube: YouTubeSummary?) -> ActivitySummary {
        let json = ##"{"id":"y1","activityKey":"k","position":0,"kind":"\##(kind)","title":"YouTube","document":{"schemaVersion":1,"kind":"\##(kind)","content":{"youtubeVideoId":"\##(videoId)"}}}"##
        var activity = try! JSONDecoder.apiDecoder.decode(ActivitySummary.self, from: Data(json.utf8))
        activity.youtube = youtube
        return activity
    }

    func testYoutubeKeyChangesWithTheSummary() {
        let bare = summary(kind: "youtube", videoId: "G-2e9mMf7E8", youtube: nil)
        let healed = summary(kind: "youtube", videoId: "G-2e9mMf7E8", youtube: .genesis(cover: "https://cdn/c.jpg"))
        XCTAssertEqual(ActivityThumbnail.kind(for: bare), .youtube)
        XCTAssertFalse(ActivityThumbnail.key(in: .builtIn, for: bare).isEmpty)
        XCTAssertNotEqual(ActivityThumbnail.key(in: .builtIn, for: bare), ActivityThumbnail.key(in: .builtIn, for: healed))
        XCTAssertTrue(ActivityThumbnail.key(in: .builtIn, for: bare).contains("r=8"))
    }

    // MARK: Cover (lesson-cover D20)

    func testTheCoverKeyChangesWithTitleAndDay() {
        let s = summary(kind: "cover", document: .cover())
        XCTAssertEqual(ActivityThumbnail.kind(for: s), .cover)
        let k = ActivityThumbnail.key(in: .builtIn, for: s, lessonTitle: "Grace", day: 2)
        XCTAssertNotEqual(k, ActivityThumbnail.key(in: .builtIn, for: s, lessonTitle: "Mercy", day: 2))
        XCTAssertNotEqual(k, ActivityThumbnail.key(in: .builtIn, for: s, lessonTitle: "Grace", day: 3))
        XCTAssertTrue(k.contains("r=12"))
    }

    /// D20d: the resolved date line is part of a cover's key.
    func testCoverThumbnailKeyCarriesDateLine() {
        let coverSummary = summary(kind: "cover", document: .cover())
        let a = ActivityThumbnail.key(in: .builtIn, for: coverSummary, lessonTitle: "T", day: 1, dateLine: "Jun 5")
        let b = ActivityThumbnail.key(in: .builtIn, for: coverSummary, lessonTitle: "T", day: 1, dateLine: "Jun 6")
        XCTAssertNotEqual(a, b)
        XCTAssertTrue(a.contains("r=12"))
    }

    func testACoverRendersAtTheSlideSize() throws {
        let image = try XCTUnwrap(ActivityThumbnail.renderCover(coverContent, background: .init(color: .black), lessonTitle: "Grace", day: 2))
        XCTAssertEqual(image.size.width, 112, accuracy: 0.5)
        XCTAssertEqual(image.size.height, 112 * 956 / 440, accuracy: 0.5)
    }

    func testSeedRendersACoverUnderItsTitleAndDayKey() async {
        let cache = Ui2ImageCache.shared   // its init is private (d2m-owned MakeReadyUI); keys here are unique per test
        let s = ActivitySummary(id: "cover-seed-1", activityKey: "k", position: 0, kind: "cover", title: "Cover sheet",
                                document: .cover())
        let landed = await ActivityThumbnail.seed([s], media: [:], lessonTitle: "Seeded Grace", day: 7, cache: cache)
        XCTAssertTrue(landed)
        XCTAssertNotNil(cache.image(for: URL(string: ActivityThumbnail.key(in: .builtIn, for: s, lessonTitle: "Seeded Grace", day: 7))!))
        XCTAssertNil(cache.image(for: URL(string: ActivityThumbnail.key(in: .builtIn, for: s, lessonTitle: "Seeded Grace", day: 8))!))
    }

    func testTheSlideImageOfACoverCarriesTitleAndDay() {
        let s = ActivitySummary(id: "cover-slide", activityKey: "k", position: 0, kind: "cover", title: "Cover sheet",
                                document: .cover())
        XCTAssertEqual(StudyProgramHomeMapper.slideImage(s, media: [:], lessonTitle: "Grace", day: 2, in: .builtIn),
                       ActivityThumbnail.key(in: .builtIn, for: s, lessonTitle: "Grace", day: 2))
    }

    private var coverContent: CoverContent { CoverContent(theme: .middle, eyebrowText: nil, subtitleText: "") }

    // MARK: Flow pages (D5)

    private func summary(kind: String, document: ActivityDocument) -> ActivitySummary {
        ActivitySummary(id: "f1", activityKey: "k", position: 0, kind: kind, title: "T", document: document)
    }

    func testAFlowPageHasACanvasThumbnail() {
        let summary = summary(kind: "bible", document: ActivityViewerMapperTests.flowDoc)
        XCTAssertEqual(ActivityThumbnail.kind(for: summary), .canvas)
        XCTAssertTrue(ActivityThumbnail.key(in: .builtIn, for: summary).contains("r=8"))
        XCTAssertEqual(ActivityThumbnail.objects(for: ActivityViewerMapperTests.flowDoc, in: .builtIn).map(\.text),
                       ["John 3:16", ActivityViewerMapperTests.v16, "A thought"])
    }

    func testAFlowThumbnailRenders() {
        XCTAssertNotNil(ActivityThumbnail.render(ActivityViewerMapperTests.flowDoc, backgroundImage: nil))
    }

    func testSeedFetchesTheCoverThenRenders() async {
        var fetched: [URL] = []
        let cache = Ui2ImageCache.shared   // its init is private (d2m-owned MakeReadyUI); keys here are unique per test
        let s = summary(kind: "youtube", videoId: "GQI72THyO5I", youtube: .genesis(cover: "https://cdn/c.jpg"))
        let landed = await ActivityThumbnail.seed([s], media: [:], fetch: { url, _ in fetched.append(url); return UIImage(systemName: "play")! }, cache: cache)
        XCTAssertTrue(landed)
        XCTAssertEqual(fetched.map(\.absoluteString), ["https://cdn/c.jpg"])
    }

    func testSeedSkipsOnAFailedCover() async {
        let cache = Ui2ImageCache.shared   // its init is private (d2m-owned MakeReadyUI); keys here are unique per test
        let s = summary(kind: "youtube", videoId: "G-2e9mMf7E8", youtube: nil)
        let landed = await ActivityThumbnail.seed([s], media: [:], fetch: { _, _ in throw URLError(.badServerResponse) }, cache: cache)
        XCTAssertFalse(landed)
        XCTAssertNil(cache.image(for: URL(string: ActivityThumbnail.key(in: .builtIn, for: s))!))
    }

    // MARK: text-themes D20: a themed page's slide
    /// D20: the thumbnail key changes with the theme and the render version moved.
    func testThumbnailKey() {
        let a = ActivityThumbnail.cacheKey(ActivityDocumentFixture.text(objectText: "x", themeId: "paper"))
        let b = ActivityThumbnail.cacheKey(ActivityDocumentFixture.text(objectText: "x", themeId: "midnight"))
        XCTAssertNotEqual(a, b); XCTAssertGreaterThanOrEqual(ActivityThumbnail.renderVersion, 10)
    }

    /// D20: the key names the theme id, so a slide never stands in for another theme's.
    func testTheKeyNamesTheTheme() {
        XCTAssertTrue(ActivityThumbnail.cacheKey(ActivityDocumentFixture.text(objectText: "x", themeId: "paper")).contains("theme=paper"))
        XCTAssertFalse(ActivityThumbnail.cacheKey(ActivityDocumentFixture.text(objectText: "x")).contains("theme="))
    }

    /// D13, D20: a themed slide draws its text in the tier's style; an unknown id or an unthemed page draws none.
    func testThemedObjectsCarryTheTiersStyle() {
        let themed = ActivityThumbnail.objects(for: ActivityDocumentFixture.text(objectText: "Short", themeId: "paper"), in: .builtIn)
        XCTAssertEqual(themed[0].theme?.lineHeight, 1.18)
        XCTAssertNil(ActivityThumbnail.objects(for: ActivityDocumentFixture.text(objectText: "Short", themeId: "harvest-moon"), in: .builtIn)[0].theme)
        XCTAssertNil(ActivityThumbnail.objects(for: ActivityDocumentFixture.text(objectText: "Short"), in: .builtIn)[0].theme)
    }

    /// A themed page renders at the slide's size.
    func testAThemedPageRenders() throws {
        let image = try XCTUnwrap(ActivityThumbnail.render(ActivityDocumentFixture.text(objectText: "Short", themeId: "paper"),
                                                           backgroundImage: nil))
        XCTAssertEqual(image.size.width, 112, accuracy: 0.5)
    }
}

extension ActivityThumbnail {
    /// Test-only: the rail key of a `text` activity holding `doc`.
    static func cacheKey(_ doc: ActivityDocument) -> String {
        key(in: .builtIn, for: ActivitySummary(id: "t1", activityKey: "k", position: 0, kind: "text", title: "T", document: doc))
    }
}
