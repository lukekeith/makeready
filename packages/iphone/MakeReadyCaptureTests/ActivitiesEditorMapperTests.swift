import XCTest
@testable import MakeReady

/// text-activity Task 25 (D17, D18, D33): the editor's document ↔ screen mapping.
@MainActor
final class ActivitiesEditorMapperTests: XCTestCase {

    func testFlagsOffAndFontsMapped() {
        let s = ActivitiesEditorMapper.state(document: .fixtureTwoObjects, media: [:], slides: [], activeID: "a", catalogue: .builtIn)
        XCTAssertEqual([s.showsHighlightTool, s.showsEffectsTool, s.showsEyedropper], [false, false, false])
        // The screen takes the document's font KEYS and draws them as Poppins / Inter / Source Serif 4 /
        // Courier Prime itself (ActivitiesEditorScreen.font(_:)); a family name there would draw as sans.
        XCTAssertEqual(s.objectFonts, ["serif", "display"])
    }

    /// text-themes D18: Theme shows first in the page bar on a canvas text page only.
    func testThemeToolOnTextCanvasOnly() {
        XCTAssertEqual(ActivitiesEditorMapper.pageBarTools(kind: "text", isFlow: false).first, .theme)
        XCTAssertFalse(ActivitiesEditorMapper.pageBarTools(kind: "text", isFlow: true).contains(.theme))
        XCTAssertFalse(ActivitiesEditorMapper.pageBarTools(kind: "bible", isFlow: false).contains(.theme))
    }

    /// text-themes D18: the page state carries the gate — on for a canvas text page, off for a Bible page.
    func testPageStateShowsThemeToolOnTextCanvas() {
        XCTAssertTrue(ActivitiesEditorMapper.state(document: .fixtureTwoObjects, media: [:], slides: [], activeID: "a", catalogue: .builtIn).showsThemeTool)
        XCTAssertFalse(ActivitiesEditorMapper.state(document: .fixtureTwoObjects, media: [:], slides: [], activeID: "a",
                                                    kind: "bible", catalogue: .builtIn).showsThemeTool)
    }

    /// poll-activity D18: a poll slide hosts the container's poll page, not a canvas.
    func testPollSlideMapsToPollCanvas() {
        let doc = ActivityDocument.poll(.empty, background: "#0E4A4D")
        let state = ActivitiesEditorMapper.state(document: doc, media: [:], slides: [], activeID: "a", kind: "poll", catalogue: .builtIn)
        XCTAssertEqual(state.canvasContent, "poll")
        XCTAssertEqual(ActivitiesEditorMapper.state(document: .fixtureTwoObjects, media: [:], slides: [], activeID: "a", catalogue: .builtIn).canvasContent, "activity")
        XCTAssertTrue(ActivitiesEditorMapper.isPoll(doc))
        XCTAssertFalse(ActivitiesEditorMapper.isPoll(.fixtureTwoObjects))
    }

    /// write-activity D3, D15: a write slide hosts the container's write page — its own canvas kind, never `readOnly`, never `poll`.
    func testWriteSlideMapsToWriteCanvas() {
        let doc = ActivityDocument.write(WriteContent(title: "T"), background: "#FFFFFF")
        let state = ActivitiesEditorMapper.state(document: doc, media: [:], slides: [], activeID: "a", kind: "write", catalogue: .builtIn)
        XCTAssertEqual(state.canvasContent, "write")
        XCTAssertTrue(ActivitiesEditorMapper.isWrite(doc))
        XCTAssertFalse(ActivitiesEditorMapper.isPoll(doc))
        XCTAssertFalse(ActivitiesEditorMapper.isWrite(.fixtureTwoObjects))
    }

    /// write-activity D3: an empty-title, a titled and a legacy `textObject` write all open as the write page, never `readOnly`.
    func testNoWriteFallsToReadOnly() throws {
        let legacy = try JSONDecoder().decode(ActivityDocument.self, from: Data(Self.legacyWriteJSON.utf8))
        let docs: [ActivityDocument] = [
            .write(WriteContent(title: ""), background: "#FFFFFF"),
            .write(WriteContent(title: "T"), background: "#FFFFFF"),
            legacy
        ]
        for doc in docs {
            XCTAssertTrue(ActivitiesEditorMapper.isWrite(doc))
            XCTAssertEqual(ActivitiesEditorMapper.state(document: doc, media: [:], slides: [], activeID: "a", kind: "write", catalogue: .builtIn).canvasContent, "write")
        }
    }

    static let legacyWriteJSON = ##"{"schemaVersion":1,"kind":"write","background":{"color":"#FFFFFF"},"chrome":{"topAction":"none"},"fallback":{"title":"Write","body":""},"content":{"type":"write","prompt":{"id":"p","text":"Title\nHelp","transform":{"x":0,"y":0,"width":300,"rotation":0},"font":{"family":"Inter","size":28,"weight":700,"color":"#000000"}},"placeholder":"Type here"}}"##

    /// D18: an unknown font key renders as `sans`.
    func testAnUnknownFontKeyRendersAsSans() {
        let s = ActivitiesEditorMapper.state(document: .fixtureUnknownFont, media: [:], slides: [], activeID: "a", catalogue: .builtIn)
        XCTAssertEqual(s.objectFonts, ["sans"])
    }

    func testAnEditPatchesOnlyItsFields() throws {
        let out = ActivitiesEditorMapper.apply(.fixture(index: 0, color: "#FF0000"), to: .fixtureTwoObjectsWithFutureFields, in: .builtIn)
        let json = try out.jsonObject()
        XCTAssertEqual(json.objects[0]["color"] as? String, "#FF0000")
        XCTAssertEqual(json.objects[0]["glow"] as? String, "soft")
        XCTAssertEqual(json.objects[1] as NSDictionary, try ActivityDocument.fixtureTwoObjectsWithFutureFields.jsonObject().objects[1] as NSDictionary)
    }

    /// D33: a transform edit writes x, y, scale and rotation and keeps the layout width.
    func testATransformEditKeepsTheWidth() throws {
        let edit = ActivitiesEditorScreen.ObjectEdit(index: 1, transform: .init(x: 100, y: 200, scale: 1.5, rotation: -8))
        let json = try ActivitiesEditorMapper.apply(edit, to: .fixtureTwoObjectsWithFutureFields, in: .builtIn).jsonObject()
        let transform = try XCTUnwrap(json.objects[1]["transform"] as? [String: Any])
        XCTAssertEqual(transform["x"] as? Double, 100)
        XCTAssertEqual(transform["y"] as? Double, 200)
        XCTAssertEqual(transform["scale"] as? Double, 1.5)
        XCTAssertEqual(transform["rotation"] as? Double, -8)
        XCTAssertEqual(transform["width"] as? Double, 300)
    }


    /// The page background reads the media map; the actions read their payload prefill.
    func testBackgroundAndActionsMapped() {
        let doc = ActivityDocument.fixtureTwoObjects.updating {
            $0[path: ["background"]] = .object([
                "color": .string("#0E4A4D"),
                "image": .object(["mediaId": .string("m1"), "focal": .object(["x": .number(0.2), "y": .number(0.7)])]),
                "wash": .object(["color": .string("#3B1E8F"), "opacity": .number(0.6)])
            ])
            $0[path: ["actions"]] = .array([.object([
                "id": .string("a1"), "kind": .string("addToPrayerList"), "label": .string("Pray"), "placement": .string("pinned"),
                "payload": .object(["title": .string("T"), "body": .string("B")])
            ])])
        }
        let media = ["m1": MediaMapEntry(url: "https://img/m1.jpg", width: nil, height: nil, kind: "image", playbackUrl: nil,
                                         posterUrl: nil, durationSeconds: nil, uploaderName: nil)]
        let s = ActivitiesEditorMapper.state(document: doc, media: media, slides: [], activeID: "a", catalogue: .builtIn)
        XCTAssertEqual(s.pageColorHex, "#0E4A4D")
        XCTAssertEqual(s.pageImageURL, "https://img/m1.jpg")
        XCTAssertEqual([s.pageImageFocalX, s.pageImageFocalY], [0.2, 0.7])
        XCTAssertEqual(s.pageWashHex, "#3B1E8F")
        XCTAssertEqual(s.pageWashOpacity, 0.6)
        XCTAssertEqual(s.actionIDs, ["a1"])
        XCTAssertEqual(s.actionPlacements, ["pinned"])
        XCTAssertEqual(s.actionValues, ["T"])
        XCTAssertEqual(s.actionBodies, ["B"])
    }

    /// The actions sheet's list replaces the known actions; an action kind this build can't draw is kept.
    func testActionsEditKeepsUnknownKindsAndFields() throws {
        let doc = ActivityDocument.fixtureTwoObjects.updating {
            $0[path: ["actions"]] = .array([
                .object(["id": .string("a1"), "kind": .string("openUrl"), "label": .string("Open"), "placement": .string("inline"),
                         "payload": .object(["url": .string("https://old")]), "futureField": .string("kept")]),
                .object(["id": .string("a2"), "kind": .string("teleport"), "label": .string("Beam"), "placement": .string("pinned")])
            ])
        }
        let edited = [ActivitiesEditorScreen.PageAction(id: "a1", kind: .openUrl, label: "Visit", placement: .inline,
                                                        value: "https://new", body: "")]
        let json = try ActivitiesEditorMapper.applyActions(edited, to: doc).jsonObject()
        let actions = try XCTUnwrap(json.root["actions"] as? [[String: Any]])
        XCTAssertEqual(actions.map { $0["id"] as? String }, ["a1", "a2"])
        XCTAssertEqual(actions[0]["label"] as? String, "Visit")
        XCTAssertEqual((actions[0]["payload"] as? [String: Any])?["url"] as? String, "https://new")
        XCTAssertEqual(actions[0]["futureField"] as? String, "kept")
        XCTAssertEqual(actions[1]["kind"] as? String, "teleport")
    }

    /// The server requires `payload` on every action: a new action of each kind, Next lesson included, carries one.
    func testEveryNewActionCarriesAPayloadObject() throws {
        let edited = ActivitiesEditorScreen.PageAction.Kind.allCases.enumerated().map { index, kind in
            ActivitiesEditorScreen.PageAction(id: "new\(index)", kind: kind, label: "Go", placement: .inline, value: "", body: "")
        }
        let json = try ActivitiesEditorMapper.applyActions(edited, to: ActivityNewContainer.textDocument(title: "Text")).jsonObject()
        let actions = try XCTUnwrap(json.root["actions"] as? [[String: Any]])
        XCTAssertEqual(actions.count, edited.count)
        for action in actions {
            XCTAssertNotNil(action["payload"] as? [String: Any], "\(action["kind"] ?? "?") has no payload object")
        }
    }

    // MARK: - text-activity-v2 round 6: chip screenshots

    /// youtube-activity D10: the editor hosts a youtube document as the YouTube page.
    func testIsYouTubeRecognisesAYoutubeDocument() {
        let clip = ActivityDocument(raw: .object([
            "schemaVersion": .number(1), "kind": .string("youtube"),
            "background": .object(["color": .string("#000000")]),
            "content": .object(["type": .string("youtube"), "youtubeVideoId": .string("abc")])]))
        XCTAssertTrue(ActivitiesEditorMapper.isYouTube(clip))
        XCTAssertFalse(ActivitiesEditorMapper.isYouTube(ActivityNewContainer.textDocument(title: "Text")))
    }

    func testChipImagesFollowTheProgramHomeRailRule() {
        let text = ContentActivity(id: "t1", lessonVersionId: "v1", activityKey: "k1", position: 1, kind: "text",
                                   title: "Text", document: ActivityNewContainer.textDocument(title: "Text"), estimatedSeconds: nil)
        let clip = ContentActivity(id: "y1", lessonVersionId: "v1", activityKey: "k2", position: 0, kind: "youtube",
                                   title: "Clip", document: ActivityDocument(raw: .object([
                                       "schemaVersion": .number(1), "kind": .string("youtube"),
                                       "background": .object(["color": .string("#000000")]),
                                       "content": .object(["type": .string("youtube"), "youtubeVideoId": .string("abc")])])),
                                   estimatedSeconds: nil)
        let images = ActivitiesEditorMapper.slideImages([text, clip], media: [:], in: .builtIn)
        XCTAssertEqual(images.count, 2)
        XCTAssertTrue(images[0].hasPrefix("activity-thumbnail://"))   // lesson order: position 0 first; a youtube chip is its page (D19)
        XCTAssertTrue(images[1].hasPrefix("activity-thumbnail://"))
    }

    // MARK: - activity-preview-edit: a flow page's blocks

    /// D5, D7, D9: each block carries what its kind draws, at its frame; a block kind this build can't show is left out.
    func testAFlowPageMapsItsBlocks() throws {
        let doc = ActivityDocument(raw: .object([
            "schemaVersion": .number(1), "kind": .string("bible"), "background": .object(["color": .string("#000000")]),
            "content": .object([
                "type": .string("flow"), "verticalAlignment": .string("bottom"), "padding": .number(40), "passages": .array([]),
                "blocks": .array([
                    .object(["id": .string("t"), "kind": .string("text"), "text": .string("Grace"), "font": .string("newface"),
                             "weight": .number(700), "size": .number(20), "color": .string("#FFCC00"), "alignment": .string("center"),
                             "marks": .array([.object(["start": .number(0), "end": .number(2), "kind": .string("bold")])]),
                             "highlights": .array([.object(["id": .string("h"), "start": .number(1), "end": .number(3)])])]),
                    .object(["id": .string("q"), "kind": .string("quote")]),
                    .object(["id": .string("g"), "kind": .string("spacer"), "height": .number(96)]),
                    .object(["id": .string("s"), "kind": .string("scripture"), "text": .string("In the beginning"), "font": .string("serif"),
                             "size": .number(22), "lineHeight": .number(1.4), "startNumber": .number(3), "verseNumbers": .string("hidden")])
                ])
            ])
        ]))
        let s = ActivitiesEditorMapper.state(document: doc, media: [:], slides: [], activeID: "a", kind: "bible", catalogue: .builtIn)
        let frames = try XCTUnwrap(BibleScripture.stack(of: doc)).frames.map { CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height) }
        XCTAssertEqual(s.blocks, [
            .init(id: "t", kind: "text", text: "Grace", font: "sans", weight: 700, size: 20, lineHeight: nil, color: "#FFCC00",
                  alignment: "center", marks: [.init(start: 0, end: 2, kind: .bold)], highlights: [.init(start: 1, end: 3)], frame: frames[0]),
            .init(id: "g", kind: "spacer", font: "sans", weight: 400, size: 16, frame: frames[1]),
            .init(id: "s", kind: "scripture", text: "In the beginning", font: "serif", weight: 400, size: 22, lineHeight: 1.4,
                  startNumber: 3, verseNumbers: "hidden", frame: frames[2])
        ])
        XCTAssertEqual(s.blocks[1].frame.height, 96)
        XCTAssertEqual(s.pagePadding, 40)
        XCTAssertEqual(s.pageVerticalAlignment, "bottom")
    }

    // MARK: - bible-verse-picker D35: the tool bar tone follows the page background

    private func gradient(_ base: String, _ blobs: [String]) -> ActivityBackground {
        ActivityBackground(color: base, image: nil, wash: nil, motion: nil,
                           gradient: .init(base: base, blobs: blobs.map { .init(x: 0.5, y: 0.5, r: 0.5, color: $0) }))
    }

    func testALightSolidBackgroundGetsDarkIcons() {
        func solid(_ hex: String) -> ActivityBackground { ActivityBackground(color: hex, image: nil, wash: nil, motion: nil) }
        XCTAssertEqual(ActivitiesEditorMapper.toolbarTone(for: solid("#FFFFFF"), in: .builtIn), .dark)
        XCTAssertEqual(ActivitiesEditorMapper.toolbarTone(for: solid("#FFF4B0"), in: .builtIn), .dark)
        XCTAssertEqual(ActivitiesEditorMapper.toolbarTone(for: solid("#0D101A"), in: .builtIn), .light)
    }

    func testAGradientUsesTheMeanOfItsStops() {
        XCTAssertEqual(ActivitiesEditorMapper.toolbarTone(for: gradient("#FFFFFF", ["#EEEEEE"]), in: .builtIn), .dark)
        XCTAssertEqual(ActivitiesEditorMapper.toolbarTone(for: gradient("#000000", ["#333333"]), in: .builtIn), .light)
    }

    func testAHiddenGradientReadsAsItsSolidColour() {
        var background = gradient("#000000", ["#111111"])
        background.color = "#FFFFFF"
        background.gradient?.hidden = true
        XCTAssertEqual(ActivitiesEditorMapper.toolbarTone(for: background, in: .builtIn), .dark)
    }

    func testAnImageOrNoBackgroundKeepsLightIcons() {
        let image = ActivityBackground(color: "#FFFFFF", image: .init(mediaId: "m1", focal: nil), wash: nil, motion: nil)
        XCTAssertEqual(ActivitiesEditorMapper.toolbarTone(for: image, in: .builtIn), .light)
        XCTAssertEqual(ActivitiesEditorMapper.toolbarTone(for: nil, in: .builtIn), .light)
    }

    func testAWindowThemeIsTonedFromItsPageColourNotItsPhoto() {
        let window = ActivityBackground(color: "#EFE7DA", image: .init(mediaId: "m1", focal: nil), wash: nil, motion: nil)
        XCTAssertEqual(ActivitiesEditorMapper.toolbarTone(for: window, themeId: "window", in: .builtIn), .dark)
        XCTAssertEqual(ActivitiesEditorMapper.toolbarTone(for: window, themeId: "summit", in: .builtIn), .light)
    }

    func testAnOpaqueWashTonesThePhotoPage() {
        func washed(_ hex: String, _ opacity: Double) -> ActivityBackground {
            ActivityBackground(color: "#000000", image: .init(mediaId: "m1", focal: nil), wash: .init(color: hex, opacity: opacity), motion: nil)
        }
        XCTAssertEqual(ActivitiesEditorMapper.toolbarTone(for: washed("#FFFFFF", 0.8), in: .builtIn), .dark)
        XCTAssertEqual(ActivitiesEditorMapper.toolbarTone(for: washed("#FFFFFF", 0.3), in: .builtIn), .light)
        XCTAssertEqual(ActivitiesEditorMapper.toolbarTone(for: washed("#0A4654", 0.8), in: .builtIn), .light)
    }

    func testTheStateCarriesTheToneForTextAndBibleOnly() {
        let white = ActivityDocument.fixtureTwoObjects.updating { $0[path: ["background"]] = .object(["color": .string("#FFFFFF")]) }
        XCTAssertEqual(ActivitiesEditorMapper.state(document: white, media: [:], slides: [], activeID: "a", catalogue: .builtIn).toolbarTone, .dark)
        XCTAssertEqual(ActivitiesEditorMapper.state(document: white, media: [:], slides: [], activeID: "a", kind: "bible", catalogue: .builtIn).toolbarTone, .dark)
        XCTAssertEqual(ActivitiesEditorMapper.state(document: white, media: [:], slides: [], activeID: "a", kind: "video", catalogue: .builtIn).toolbarTone, .light)
    }

    /// lesson-theme-picker D44: the editor state of a poll, write or YouTube page takes its tone from the page's ground, and
    /// a dark ground keeps light controls; a kind that draws its own ground (video) keeps `.light`.
    func testThePollWriteAndYoutubeStateTakesItsToneFromTheGround() {
        func tone(_ document: ActivityDocument, kind: String) -> ToolbarTone {
            ActivitiesEditorMapper.state(document: document, media: [:], slides: [], activeID: "a", kind: kind, catalogue: .builtIn).toolbarTone
        }
        let pale = "#EBE7C6", dark = "#1A2E25"
        XCTAssertEqual(tone(.poll(.empty, background: pale), kind: "poll"), .dark)
        XCTAssertEqual(tone(.write(.empty, background: pale), kind: "write"), .dark)
        XCTAssertEqual(tone(.youtube(videoId: "abc", startSeconds: nil, previous: nil, background: pale, videoTitle: "T"), kind: "youtube"), .dark)
        XCTAssertEqual(tone(.poll(.empty, background: dark), kind: "poll"), .light)
        XCTAssertEqual(tone(.poll(.empty, background: pale), kind: "video"), .light)
    }

    // MARK: - text-activity-v2: the Background rail's state (D13, D14, D22)

    func testStateDerivesTheBackgroundRail() throws {
        var rng = SeededRandom(seed: 10)
        let doc = ActivityNewContainer.textDocument(title: "T", palette: nil, rng: &rng)
        let base = ActivitiesEditorMapper.state(document: doc, media: [:], slides: [], activeID: "a1", catalogue: .builtIn)
        let rail = ActivitiesEditorMapper.withBackgroundRail(base, document: doc)
        XCTAssertEqual(rail.backgroundOption, "gradient")
        XCTAssertEqual(rail.gradient?.blobs.count, 4)
        XCTAssertEqual(rail.palettes.count, 12)
        XCTAssertEqual(rail.palettes[0].first, ActivityBackgroundPalettes.darkest(ActivityBackgroundPalettes.all[0]))
        let coloured = ActivitiesEditorMapper.choosingColour("#123456", in: doc)
        let colourRail = ActivitiesEditorMapper.withBackgroundRail(base, document: coloured)
        XCTAssertEqual(colourRail.backgroundOption, "colour")
        XCTAssertEqual(colourRail.gradient?.hidden, true)
    }

    func testFocalAndWashNeedAnImage() {
        var rng = SeededRandom(seed: 13)
        let doc = ActivityNewContainer.textDocument(title: "T", palette: nil, rng: &rng)
        XCTAssertEqual(ActivitiesEditorMapper.settingFocal(x: 0.2, y: 0.3, in: doc), doc)
        let withImage = ActivitiesEditorMapper.settingBackgroundImage(mediaId: "m1", in: doc)
        let focused = ActivitiesEditorMapper.settingFocal(x: 1.4, y: 0.3, in: withImage)
        XCTAssertEqual(focused.background.image?.focal?.x, 1)
        let washed = ActivitiesEditorMapper.settingWash(color: "#000000", opacity: 0.5, in: withImage)
        XCTAssertEqual(washed.background.wash?.opacity, 0.5)
        XCTAssertNil(ActivitiesEditorMapper.settingWash(color: "", opacity: 0.5, in: washed).background.wash)
    }

    // MARK: - text-activity-v2: gradient operations (D13, D14, D17, D18)

    private func starter(_ rng: inout SeededRandom) -> ActivityDocument {
        ActivityNewContainer.textDocument(title: "T", palette: nil, rng: &rng)
    }

    func testShuffleKeepsThePalettesColours() {
        var rng = SeededRandom(seed: 3)
        let doc = starter(&rng)
        let before = Set(ActivitiesEditorMapper.paletteColours(of: doc.background.gradient!))
        let shuffled = ActivitiesEditorMapper.shuffling(in: doc, rng: &rng)
        XCTAssertTrue(Set(ActivitiesEditorMapper.paletteColours(of: shuffled.background.gradient!)).isSubset(of: before))
        XCTAssertNotEqual(shuffled.background.gradient!.blobs, doc.background.gradient!.blobs)
        XCTAssertEqual(shuffled.background.color, shuffled.background.gradient!.base)
    }

    func testAPaletteChipSwapsTheColours() {
        var rng = SeededRandom(seed: 4)
        let palette = ActivityBackgroundPalettes.all[5]
        let doc = ActivitiesEditorMapper.choosingPalette(palette, in: starter(&rng), rng: &rng)
        XCTAssertEqual(doc.background.gradient!.base, ActivityBackgroundPalettes.darkest(palette))
        XCTAssertEqual(doc.background.color, doc.background.gradient!.base)
        XCTAssertTrue(doc.background.gradient!.blobs.allSatisfy { palette.contains($0.color) })
    }

    func testColourThenGradientRestoresTheBase() {
        var rng = SeededRandom(seed: 5)
        let doc = starter(&rng)
        XCTAssertEqual(ActivitiesEditorMapper.backgroundOption(of: doc), .gradient)
        let coloured = ActivitiesEditorMapper.choosingColour("#AA0000", in: doc)
        XCTAssertEqual(coloured.background.color, "#AA0000")
        XCTAssertEqual(coloured.background.gradient?.hidden, true)
        XCTAssertEqual(ActivitiesEditorMapper.backgroundOption(of: coloured), .colour)
        let back = ActivitiesEditorMapper.showingGradient(in: coloured, rng: &rng)
        XCTAssertEqual(back.background.color, doc.background.gradient!.base)
        XCTAssertEqual(back.background.gradient, doc.background.gradient)
        XCTAssertNil(back.raw[path: ["background", "gradient", "hidden"]])
        XCTAssertEqual(ActivitiesEditorMapper.backgroundOption(of: back), .gradient)
    }

    func testGradientOrColourRemovesTheImageAndWash() {
        var rng = SeededRandom(seed: 6)
        let withImage = ActivitiesEditorMapper.settingBackgroundImage(mediaId: "m1", in: starter(&rng))
            .updating { $0[path: ["background", "wash"]] = .object(["color": .string("#000000"), "opacity": .number(0.4)]) }
        XCTAssertEqual(ActivitiesEditorMapper.backgroundOption(of: withImage), .image)
        let gradient = ActivitiesEditorMapper.showingGradient(in: withImage, rng: &rng)
        XCTAssertNil(gradient.background.image)
        XCTAssertNil(gradient.background.wash)
        let coloured = ActivitiesEditorMapper.choosingColour("#112233", in: withImage)
        XCTAssertNil(coloured.background.image)
        XCTAssertNil(coloured.background.wash)
    }

    func testImageKeepsTheGradient() {
        var rng = SeededRandom(seed: 8)
        let doc = starter(&rng)
        XCTAssertEqual(ActivitiesEditorMapper.settingBackgroundImage(mediaId: "m1", in: doc).background.gradient, doc.background.gradient)
    }

    func testGradientOnALegacyDocumentGeneratesOne() {
        var rng = SeededRandom(seed: 9)
        let legacy = ActivityDocument(raw: .object(["schemaVersion": .number(1), "kind": .string("text"),
                                                    "background": .object(["color": .string("#FFFFFF")])]))
        XCTAssertEqual(ActivitiesEditorMapper.backgroundOption(of: legacy), .colour)
        let doc = ActivitiesEditorMapper.showingGradient(in: legacy, rng: &rng)
        XCTAssertEqual(doc.background.gradient?.blobs.count, 4)
        XCTAssertEqual(doc.background.color, doc.background.gradient?.base)
    }

    func testGradientOperationsKeepMotionAndUnknownKeys() {
        var rng = SeededRandom(seed: 10)
        let doc = starter(&rng).updating {
            $0[path: ["background", "motion"]] = .object(["mode": .string("scroll"), "rate": .number(1)])
            $0[path: ["background", "gradient", "note"]] = .string("keep")
        }
        let shuffled = ActivitiesEditorMapper.shuffling(in: doc, rng: &rng)
        XCTAssertEqual(shuffled.raw[path: ["background", "motion", "mode"]], .string("scroll"))
        XCTAssertEqual(shuffled.raw[path: ["background", "gradient", "note"]], .string("keep"))
    }

    /// bible-activity-defaults D6: `classic` is a known key; an unknown one still renders as `sans`.
    func testTheClassicKeyIsKept() {
        XCTAssertEqual(ActivitiesEditorMapper.fontKey("classic"), "classic")
        XCTAssertEqual(ActivitiesEditorMapper.fontKey("playfair"), "sans")
    }

    // MARK: - video-activity-basics D1: the video page's still

    private func entry(_ url: String, _ kind: String, _ poster: String? = nil) -> MediaMapEntry {
        MediaMapEntry(url: url, width: nil, height: nil, kind: kind, playbackUrl: nil, posterUrl: poster,
                      durationSeconds: nil, uploaderName: nil)
    }

    func testVideoStillOrder() {
        func still(_ media: [String: MediaMapEntry]) -> String {
            ActivitiesEditorMapper.videoStillURL(VideoContent(videoId: "v", posterMediaId: "p", presenter: nil), media: media)
        }
        let stream = entry("s.m3u8", "video"), image = entry("p", "image")
        XCTAssertEqual(still(["v": entry("s.m3u8", "video", "still"), "p": image]), "still")
        XCTAssertEqual(still(["v": stream, "p": entry("p", "image", "pp")]), "pp")
        XCTAssertEqual(still(["v": entry("s.m3u8", "video", ""), "p": image]), "p")
        XCTAssertEqual(still(["v": stream, "p": stream]), "")
    }

    func testSlideSummariesKeepYoutube() throws {
        let json = #"{"id":"y1","lessonVersionId":"v1","activityKey":"k","position":0,"kind":"youtube","title":"YouTube","document":{"schemaVersion":1,"kind":"youtube"},"estimatedSeconds":null,"youtube":{"videoId":"a","title":"Genesis","channelTitle":"","durationSeconds":null,"coverUrl":null,"embeddable":true,"privacyStatus":"public"}}"#
        let clip = try JSONDecoder.apiDecoder.decode(ContentActivity.self, from: Data(json.utf8))
        XCTAssertEqual(ActivitiesEditorMapper.slideSummaries([clip]).first?.youtube?.title, "Genesis")
    }

    // MARK: - text-themes D7, D11, D19: edits on a themed page

    /// D11: each style an edit carries names its own override key; text and placement name none.
    func testOverrideKeysNameEachStyleTheEditCarries() {
        XCTAssertEqual(ActivitiesEditorMapper.overrideKeys(for: .init(index: 0, font: "serif", weight: 700, size: 30)),
                       ["font", "weight", "size"])
        XCTAssertEqual(ActivitiesEditorMapper.overrideKeys(for: .init(index: 0, color: "#FF0000", alignment: "left")),
                       ["color", "alignment"])
        XCTAssertEqual(ActivitiesEditorMapper.overrideKeys(
            for: .init(index: 0, text: "x", width: 200, transform: .init(x: 1, y: 1, scale: 1, rotation: 0))), [])
    }

    /// D7, D11: on a themed page an edit adds its keys to the object's list, keeping the ones already there.
    func testAThemedEditAddsItsKeysToTheObjectsOverrides() {
        let themed = ActivityDocument.fixtureTwoObjects.updating { $0[path: ["theme", "id"]] = .string("harvest-moon") }
        var doc = ActivitiesEditorMapper.apply(.init(index: 1, size: 30), to: themed, in: .builtIn)
        doc = ActivitiesEditorMapper.apply(.init(index: 1, color: "#FF0000"), to: doc, in: .builtIn)
        XCTAssertEqual(doc.textObjects[1].themeOverrides, ["size", "color"])
        XCTAssertEqual(doc.textObjects[0].themeOverrides, [])
    }

    /// D11: an unthemed page records no overrides.
    func testAnUnthemedEditRecordsNoOverrides() {
        let doc = ActivitiesEditorMapper.apply(.init(index: 0, size: 30), to: .fixtureTwoObjects, in: .builtIn)
        XCTAssertEqual(doc.textObjects[0].themeOverrides, [])
        XCTAssertNil(doc.raw[path: ["content", "objects", 0, "themeOverrides"]])
    }

    /// D19: a themed page ignores a move, scale, rotation or width edit; an unthemed one takes it.
    func testAThemedPageIgnoresPlacementEdits() {
        let themed = ActivityDocument.fixtureTwoObjects.updating { $0[path: ["theme", "id"]] = .string("harvest-moon") }
        let move = ActivitiesEditorScreen.ObjectEdit(index: 0, width: 200, transform: .init(x: 10, y: 10, scale: 2, rotation: 30))
        XCTAssertEqual(ActivitiesEditorMapper.apply(move, to: themed, in: .builtIn), themed)
        XCTAssertEqual(ActivitiesEditorMapper.apply(move, to: .fixtureTwoObjects, in: .builtIn).textObjects[0].transform.x, 10)
    }

    /// D12 ruling (final review): a style edit that changes the measured height re-places the stack inside the zone, so
    /// a size override on the first object pushes the second below it with the theme's gap.
    func testASizeOverrideOnAThemedPageReplacesTheStack() throws {
        let paper = try XCTUnwrap(TextTheme.named("paper"))
        let applied = TextThemeDocument.apply(paper, to: .fixtureTwoObjects, stock: [], in: .builtIn)
        let edited = ActivitiesEditorMapper.apply(.init(index: 0, size: 60), to: applied, in: .builtIn)
        let tier = try XCTUnwrap(TextThemeEngine.drawTier(edited, in: .builtIn))
        let objects = edited.textObjects
        func height(_ o: TextObject) -> CGFloat {
            TextThemeEngine.measureWithUIKit(o.text, o.font, o.weight, CGFloat(o.size), paper.lineHeight(tier), CGFloat(o.transform.width))
        }
        XCTAssertEqual(objects[0].size, 60)
        XCTAssertEqual(objects[0].themeOverrides, ["size"])
        let firstBottom = CGFloat(objects[0].transform.y) + height(objects[0]) / 2
        let secondTop = CGFloat(objects[1].transform.y) - height(objects[1]) / 2
        XCTAssertEqual(secondTop - firstBottom, 12 * TextTheme.wu(1), accuracy: 0.01)
    }

    /// D12: a colour override changes no height, so placement stays as stored.
    func testAColourOverrideOnAThemedPageKeepsPlacement() throws {
        let paper = try XCTUnwrap(TextTheme.named("paper"))
        let applied = TextThemeDocument.apply(paper, to: .fixtureTwoObjects, stock: [], in: .builtIn)
        let moved = applied.updating { $0[path: ["content", "objects", 1, "transform", "y"]] = .number(777) }
        let edited = ActivitiesEditorMapper.apply(.init(index: 0, color: "#FF0000"), to: moved, in: .builtIn)
        XCTAssertEqual(edited.textObjects[1].transform.y, 777)
    }

    /// D10: a style edit on a page of an unknown theme id re-places nothing.
    func testASizeOverrideOnAnUnknownThemeKeepsPlacement() {
        let unknown = ActivityDocument.fixtureTwoObjects.updating { $0[path: ["theme", "id"]] = .string("harvest-moon") }
        let edited = ActivitiesEditorMapper.apply(.init(index: 0, size: 60), to: unknown, in: .builtIn)
        XCTAssertEqual(edited.textObjects.map(\.transform), unknown.textObjects.map(\.transform))
    }

    /// D19: the state locks placement on a text page with any theme id, known or not, and never on a Bible page.
    func testPlacementLockedFollowsTheThemeId() {
        func locked(_ doc: ActivityDocument, kind: String = "text") -> Bool {
            ActivitiesEditorMapper.state(document: doc, media: [:], slides: [], activeID: "", kind: kind, catalogue: .builtIn).placementLocked
        }
        let unknown = ActivityDocument.fixtureTwoObjects.updating { $0[path: ["theme", "id"]] = .string("harvest-moon") }
        XCTAssertTrue(locked(unknown))
        XCTAssertFalse(locked(.fixtureTwoObjects))
        XCTAssertFalse(locked(unknown, kind: "bible"))
    }

    /// text-themes D20, D10: the editor page state carries theme id, tier and the stored anchor; an unknown id has no tier.
    func testEditorPageStateCarriesTheme() {
        let doc = ActivityDocumentFixture.text(objectText: String(repeating: "a", count: 400), themeId: "paper", verticalAnchor: "top")
        let s = ActivitiesEditorMapper.pageState(doc)
        XCTAssertEqual(s.themeId, "paper"); XCTAssertEqual(s.themeTier, .long); XCTAssertEqual(s.verticalAnchor, .top)
        XCTAssertNil(TextThemeEngine.drawTier(ActivityDocumentFixture.text(objectText: "x", themeId: "harvest-moon"), in: .builtIn))
    }

    /// text-edit-in-place D5, D6: a themed page's state carries the theme's demo line as its placeholder; unthemed has none.
    func testEditorPageStateCarriesThePlaceholder() {
        let themed = ActivitiesEditorMapper.pageState(ActivityDocumentFixture.text(objectText: "", themeId: "paper"))
        XCTAssertEqual(themed.placeholder, "Are you walking with God, or just walking near Him?")
        XCTAssertNil(ActivitiesEditorMapper.pageState(ActivityDocumentFixture.text(objectText: "")).placeholder)
    }

    /// D20: the drawn tier is the stored anchor's (`top` → long) or else the count's — the page is never re-resolved.
    func testTheDrawnTierFollowsTheStoredAnchorThenTheCount() {
        XCTAssertEqual(TextThemeEngine.drawTier(ActivityDocumentFixture.text(objectText: "Short", themeId: "paper", verticalAnchor: "top"), in: .builtIn), .long)
        XCTAssertEqual(TextThemeEngine.drawTier(ActivityDocumentFixture.text(objectText: "Short", themeId: "paper"), in: .builtIn), .short)
        XCTAssertEqual(TextThemeEngine.drawTier(ActivityDocumentFixture.text(objectText: String(repeating: "a", count: 200), themeId: "paper"), in: .builtIn), .medium)
        XCTAssertNil(TextThemeEngine.drawTier(ActivityDocumentFixture.text(objectText: "Short"), in: .builtIn))
    }

    /// D17, D12: ten short lines that overflowed the short tier were stored at the medium size; the page draws the tier
    /// apply chose, read from the stored size, not the count's.
    func testASteppedDownPageDrawsTheTierApplyChose() {
        let lines = (1...10).map { "Line \($0)" }.joined(separator: "\n")
        let paper = TextTheme.named("paper")!
        // The short size overflows the zone; the medium size fits.
        let overflowsShort: TextThemeEngine.Measure = { _, _, _, size, _, _ in size >= paper.size(.short) ? 2000 : 100 }
        let applied = TextThemeDocument.apply(paper, to: ActivityDocumentFixture.text(objectText: lines), stock: [], measure: overflowsShort, in: .builtIn)
        XCTAssertEqual(TextThemeEngine.tier(forCount: TextThemeEngine.characterCount([lines])), .short)
        XCTAssertEqual(applied.textObjects[0].size, Double(paper.size(.medium)))
        XCTAssertEqual(TextThemeEngine.drawTier(applied, in: .builtIn), .medium)
    }

    /// D11: a size the leader set by hand says nothing about the tier — the page draws the count's.
    func testAnOverriddenSizeFallsBackToTheCount() {
        let doc = ActivityDocumentFixture.text(objectText: "Short", themeId: "paper").updating { raw in
            raw[path: ["content", "objects", .index(0), "size"]] = .number(21)
            raw[path: ["content", "objects", .index(0), "themeOverrides"]] = .array([.string("size")])
        }
        XCTAssertEqual(TextThemeEngine.drawTier(doc, in: .builtIn), .short)
    }

    /// D10, D20: an unknown id is carried with no tier (no decorations); an unthemed page carries neither.
    func testAnUnknownIdIsCarriedWithoutATier() {
        let unknown = ActivitiesEditorMapper.pageState(ActivityDocumentFixture.text(objectText: "x", themeId: "harvest-moon"))
        XCTAssertEqual(unknown.themeId, "harvest-moon"); XCTAssertNil(unknown.themeTier)
        let plain = ActivitiesEditorMapper.pageState(ActivityDocumentFixture.text(objectText: "x"))
        XCTAssertNil(plain.themeId); XCTAssertNil(plain.themeTier); XCTAssertEqual(plain.verticalAnchor, .center)
    }

    /// D20: a Bible page with a theme id draws nothing from it.
    func testABiblePageCarriesNoTheme() {
        let s = ActivitiesEditorMapper.state(document: ActivityDocumentFixture.text(objectText: "x", themeId: "paper"),
                                             media: [:], slides: [], activeID: "", kind: "bible", catalogue: .builtIn)
        XCTAssertNil(s.themeId); XCTAssertNil(s.themeTier)
    }
}

// MARK: - text-themes fixtures

/// A one-object canvas `text` page, optionally themed — the text-themes Task 8 tests' document.
enum ActivityDocumentFixture {
    static func text(objectText: String, themeId: String? = nil, verticalAnchor: String = "center") -> ActivityDocument {
        var raw: [String: JSONValue] = [
            "schemaVersion": .number(1),
            "kind": .string("text"),
            "background": .object(["color": .string("#F4EFE3")]),
            "content": .object([
                "type": .string("canvas"),
                "verticalAnchor": .string(verticalAnchor),
                "objects": .array([.object([
                    "id": .string("o1"), "text": .string(objectText), "font": .string("serif"), "weight": .number(400),
                    "size": .number(26), "color": .string("#111111"), "alignment": .string("center"),
                    "transform": .object(["x": .number(220), "y": .number(478), "width": .number(392),
                                          "scale": .number(1), "rotation": .number(0)])
                ])])
            ]),
            "actions": .array([])
        ]
        if let themeId { raw["theme"] = .object(["id": .string(themeId)]) }
        return ActivityDocument(raw: .object(raw))
    }
}

extension ActivitiesEditorMapper {
    /// Test-only: a `text` page's Idle state with no media and no rail.
    static func pageState(_ doc: ActivityDocument) -> ActivitiesEditorScreen.State {
        state(document: doc, media: [:], slides: [], activeID: "", catalogue: .builtIn)
    }
}

// MARK: - Fixtures

extension ActivityDocument {
    private static func decoding(_ json: String) -> ActivityDocument {
        // The document decoder never throws (D11): whatever the JSON holds becomes `raw`.
        (try? JSONDecoder().decode(ActivityDocument.self, from: Data(json.utf8))) ?? ActivityDocument(raw: .null)
    }

    /// Two canvas objects: serif, then display.
    static let fixtureTwoObjects = decoding(#"""
    {"schemaVersion":1,"kind":"text","background":{"color":"#000000"},
     "content":{"type":"canvas","verticalAnchor":"center","objects":[
       {"id":"o1","text":"One","font":"serif","weight":400,"size":26,"color":"#FFFFFF","alignment":"left",
        "transform":{"x":220,"y":300,"width":392,"scale":1,"rotation":0}},
       {"id":"o2","text":"Two","font":"display","weight":700,"size":38,"color":"#509CEF","alignment":"center",
        "transform":{"x":220,"y":500,"width":392,"scale":1,"rotation":0}}]},
     "actions":[]}
    """#)

    static let fixtureUnknownFont = decoding(#"""
    {"schemaVersion":1,"kind":"text","background":{"color":"#000000"},
     "content":{"type":"canvas","objects":[
       {"id":"o1","text":"One","font":"comic","transform":{"x":220,"y":300,"width":392,"scale":1,"rotation":0}}]},
     "actions":[]}
    """#)

    /// The same two objects carrying fields this build doesn't know.
    static let fixtureTwoObjectsWithFutureFields = decoding(#"""
    {"schemaVersion":1,"kind":"text","futureEnvelope":{"a":1},"background":{"color":"#000000","motion":{"mode":"parallax","rate":0.5}},
     "content":{"type":"canvas","verticalAnchor":"top","objects":[
       {"id":"o1","role":"heading","text":"One","font":"serif","weight":400,"size":26,"color":"#FFFFFF","alignment":"left",
        "glow":"soft","tracking":0.1,"transform":{"x":220,"y":300,"width":392,"scale":1,"rotation":0}},
       {"id":"o2","role":"body","text":"Two","font":"display","weight":700,"size":38,"color":"#509CEF","alignment":"center",
        "effect":"neon","animation":{"kind":"pop","trigger":"onActive","loop":false},
        "transform":{"x":220,"y":500,"width":300,"scale":1,"rotation":0}}]},
     "actions":[],"chrome":{"topAction":"share"}}
    """#)

    /// Test-only: the document as Foundation JSON, with its canvas objects pulled out.
    struct JSONObject {
        let root: [String: Any]
        var objects: [[String: Any]] {
            ((root["content"] as? [String: Any])?["objects"] as? [[String: Any]]) ?? []
        }
    }

    func jsonObject() throws -> JSONObject {
        let data = try JSONEncoder().encode(self)
        return JSONObject(root: try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any]))
    }
}

extension ActivitiesEditorScreen.ObjectEdit {
    static func fixture(index: Int, color: String) -> Self { .init(index: index, color: color) }
}
