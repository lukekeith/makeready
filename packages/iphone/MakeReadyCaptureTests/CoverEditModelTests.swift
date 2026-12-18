import SwiftUI
import XCTest
@testable import MakeReady

/// lesson-cover D6-D9: what each cover tool writes to the working copy.
@MainActor
final class CoverEditModelTests: XCTestCase {
    private func model(_ document: ActivityDocument) -> CoverEditModel {
        CoverEditModel(document: document, lessonTitle: "G", catalogue: .builtIn)
    }

    private func coverWithImage(_ mediaId: String) -> ActivityDocument {
        var raw = ActivityDocument.cover().raw
        raw[path: ["background"]] = .object(["image": .object(["mediaId": .string(mediaId)])])
        return ActivityDocument(raw: raw)
    }

    // MARK: cover-designs D1, D22 — legacy ids read the same here as in the decoder

    func testThemeMapsLegacyIdsLikeTheDecoder() {
        func themed(_ id: String) -> CoverEditModel {
            var raw = ActivityDocument.cover().raw
            raw[path: ["content", "theme"]] = .string(id)
            return model(ActivityDocument(raw: raw))
        }
        XCTAssertEqual(themed("top").theme, .numeral)
        XCTAssertEqual(themed("bottom").theme, .band)
        XCTAssertEqual(themed("lighthouse").theme.rawValue, "lighthouse")
    }

    // MARK: cover-designs D4-D6, D12

    func testApplyPhotoDesignWithoutImageUsesStarter() {
        let m = model(.cover())
        m.setFont("mono", slot: .title)
        m.applyDesign(.band, starterMediaId: "stock-river")
        XCTAssertEqual(m.document.raw[path: ["content", "theme"]], .string("band"))
        XCTAssertNil(m.document.raw[path: ["content", "title", "font"]])
        XCTAssertEqual(m.document.raw[path: ["background", "image", "mediaId"]], .string("stock-river"))
    }

    /// agent walk round 1: the server requires `background.image.focal`, so a starter photo goes in centred.
    func testStarterPhotoIsWrittenWithACentredFocal() {
        let centred: JSONValue = .object(["x": .number(0.5), "y": .number(0.5)])
        let applied = model(.cover())
        applied.applyDesign(.band, starterMediaId: "stock-river")
        XCTAssertEqual(applied.document.raw[path: ["background", "image", "focal"]], centred)
        let late = model(.cover())
        late.applyDesign(.band, starterMediaId: nil)
        late.setStarterImage("stock-river")
        XCTAssertEqual(late.document.raw[path: ["background", "image", "mediaId"]], .string("stock-river"))
        XCTAssertEqual(late.document.raw[path: ["background", "image", "focal"]], centred)
    }

    func testApplyColourisedKeepsImageAndSetsWash() {
        let m = model(coverWithImage("m1"))
        m.applyDesign(.tint, starterMediaId: "stock-ridge")
        XCTAssertEqual(m.document.raw[path: ["background", "image", "mediaId"]], .string("m1"))
        XCTAssertEqual(m.document.raw[path: ["background", "wash", "opacity"]], .number(0.80))
    }

    /// Owner walk 2026-12-13: a solid design keeps the leader's picture (it draws none), so it carries into the next design.
    func testApplySolidKeepsImageClearsGradientWash() {
        let m = model(coverWithImage("m1"))
        m.applyDesign(.frame, starterMediaId: nil)
        XCTAssertEqual(m.document.raw[path: ["background", "image", "mediaId"]], .string("m1"))
        XCTAssertNil(m.document.raw[path: ["background", "wash"]])
        XCTAssertNil(m.document.raw[path: ["background", "gradient"]])
        XCTAssertEqual(m.document.raw[path: ["background", "color"]], .string(CoverDesign.of(.frame).solidColor!))
    }

    /// Owner walk 2026-12-13: photo → solid → photo keeps the picture the leader chose, never a starter.
    func testThePictureCarriesThroughASolidDesign() {
        let m = model(coverWithImage("m1"))
        m.applyDesign(.frame, starterMediaId: nil)
        m.applyDesign(.tint, starterMediaId: "stock-ridge")
        XCTAssertEqual(m.document.raw[path: ["background", "image", "mediaId"]], .string("m1"))
    }

    func testApplyKeepsFormatSetsSwitchesAndClearsWashOfAWashlessDesign() {
        let m = model(coverWithImage("m1"))
        m.setEyebrowFormat(.year); m.setEyebrowVisible(false); m.setSubtitleVisible(false)
        m.applyDesign(.tint, starterMediaId: nil)
        m.applyDesign(.band, starterMediaId: nil)
        XCTAssertNil(m.document.raw[path: ["background", "wash"]])
        XCTAssertEqual(m.document.raw[path: ["content", "eyebrow", "format"]], .string("year"))
        XCTAssertEqual(m.document.raw[path: ["content", "eyebrow", "visible"]], .bool(true))
        XCTAssertEqual(m.document.raw[path: ["content", "subtitle", "visible"]], .bool(true))
    }

    func testResetKeepsBackgroundAndFormat() {
        let m = model(coverWithImage("m1"))
        m.setEyebrowFormat(.weekday); m.setEyebrowVisible(false); m.setColor("#FF0000", slot: .subtitle)
        m.resetToDesign()
        XCTAssertEqual(m.document.raw[path: ["content", "eyebrow", "visible"]], .bool(true))
        XCTAssertEqual(m.document.raw[path: ["content", "eyebrow", "format"]], .string("weekday"))
        XCTAssertNil(m.document.raw[path: ["content", "subtitle", "color"]])
        XCTAssertEqual(m.document.raw[path: ["background", "image", "mediaId"]], .string("m1"))
    }

    func testTitleSizeClampsTo20Through72() {
        let m = model(.cover())
        m.setSize(90, slot: .title); XCTAssertEqual(m.document.raw[path: ["content", "title", "size"]], .number(72))
        m.setSize(10, slot: .title); XCTAssertEqual(m.document.raw[path: ["content", "title", "size"]], .number(20))
    }

    func testDefaultSizeReadsTheCurrentDesignsRecipe() {
        let m = model(.cover())
        m.applyDesign(.band, starterMediaId: nil)
        XCTAssertEqual(m.defaultSize(of: .title), Int(CoverDesign.of(.band).slot(.title).size.rounded()))
    }

    func testTheTitleIsALessonRenameNotADocumentEdit() {
        let m = CoverEditModel(document: .cover(), lessonTitle: "Old", catalogue: .builtIn)
        let before = m.document
        m.setTitle("New")
        XCTAssertEqual(m.titleChange, "New"); XCTAssertEqual(m.document, before)
    }

    // MARK: cover-editor-polish

    func testSetSizeClampsAndWritesByPath() {
        let m = CoverEditModel(document: .cover(), lessonTitle: "G", catalogue: .builtIn)
        m.setSize(5, slot: .subtitle); XCTAssertEqual(m.document.raw[path: ["content", "subtitle", "size"]], .number(12))
        m.setSize(20, slot: .eyebrow); XCTAssertNil(m.document.raw[path: ["content", "eyebrow", "size"]])
    }

    func testCoverContentDecodesSize() {
        let m = CoverEditModel(document: .cover(), lessonTitle: "G", catalogue: .builtIn)
        m.setSize(48, slot: .title)
        guard case .cover(let c) = m.document.renderable else { return XCTFail("not a cover") }
        XCTAssertEqual(c.titleStyle.size, 48); XCTAssertNil(c.subtitleStyle.size); XCTAssertNil(c.eyebrowStyle.size)
        let page = ActivityViewerMapper.coverState(c, lessonTitle: "G", day: 1, mode: .player, catalogue: .builtIn)
        XCTAssertEqual(page.titleStyle.size, 48); XCTAssertNil(page.subtitleStyle.size)
    }

    // MARK: Agent walk round 1

    /// cover-editor-polish D3: the cover's colours are the text page's six swatch pages, each mapped back to its hex.
    func testCoverRowsUseTheTextPagePalette() {
        XCTAssertEqual(CoverPalette.pages.count, ActivitiesEditorScreen.palettePages.count)
        XCTAssertEqual(CoverPalette.pages.count, 6)
        XCTAssertEqual(CoverPalette.all.count, CoverPalette.pages.flatMap { $0 }.count)
        let first = CoverPalette.pages[0][0].color
        XCTAssertEqual(CoverPalette.color(hex: CoverPalette.hex(of: first)?.lowercased()), first)
        XCTAssertTrue(CoverPalette.all.contains { $0.hex == "#000000" })
        XCTAssertNil(CoverPalette.hex(of: Color(red: 0.1, green: 0.2, blue: 0.3)))
        XCTAssertNil(CoverPalette.color(hex: nil))
        XCTAssertEqual(CoverPalette.page(of: "#000000"), CoverPalette.pages.firstIndex { $0.contains { CoverPalette.hex(of: $0.color) == "#000000" } })
    }

    /// The Text tool's panel stands on the slide strip, which the screen lifts by the keyboard's overlap (agent walk
    /// round 2: stood on the keyboard's top alone, the lifted strip covered it).
    func testTheCoverPanelClearsTheLiftedSlideStrip() {
        let rest = ActivitiesEditorContainer.coverPanelBottomInset
        XCTAssertEqual(ActivitiesEditorContainer.coverPanelBottomPadding(keyboardOverlap: 0), rest)
        // 17 Pro Max: screen 956, keyboard top 655 — the strip rises 301, and so does the panel, a gap above it.
        XCTAssertEqual(ActivitiesEditorContainer.coverPanelBottomPadding(keyboardOverlap: 301), 301 + Token.Space.elementGap)
        // An overlap smaller than the tool strip's own room leaves the panel where it rests.
        XCTAssertEqual(ActivitiesEditorContainer.coverPanelBottomPadding(keyboardOverlap: 20), rest)
        XCTAssertEqual(ActivitiesEditorContainer.coverKeyboardOverlap(screenBottom: 956, keyboardTop: 655), 301)
        XCTAssertEqual(ActivitiesEditorContainer.coverKeyboardOverlap(screenBottom: 956, keyboardTop: 956), 0)
        XCTAssertEqual(ActivitiesEditorContainer.coverKeyboardOverlap(screenBottom: 956, keyboardTop: 1200), 0)
    }

    // MARK: line-art-editing D14, D15, D25

    private func designed(_ theme: CoverTheme) -> ActivityDocument {
        var raw = ActivityDocument.cover().raw; raw[path: ["content", "theme"]] = .string(theme.rawValue)
        return ActivityDocument(raw: raw)
    }

    func testFirstEditMaterialisesTheImplicitDrawing() throws {
        let m = model(designed(.summit))
        m.editLineArt { doc in LineArtDocument.recoloring(id: doc.lineArt![0].id, hex: "#FF0000", in: doc) }
        let entry = try XCTUnwrap(m.document.lineArt?.first)
        XCTAssertEqual([entry.artKey, entry.color], ["mountain", "#FF0000"]); XCTAssertNotEqual(entry.id, "design")
        XCTAssertEqual(LineArtDocument.prepared(designed(.middle), in: .builtIn), designed(.middle))
    }

    /// lesson-theme-picker D33: writing the default out also writes the design's `lineArtMore`, in order, marked alike.
    func testMaterialisingAShepherdCoverKeepsBothDrawingsInOrderAndIsIdempotent() throws {
        let once = LineArtDocument.prepared(designed(.shepherd), in: .builtIn)
        let entries = try XCTUnwrap(once.lineArt)
        XCTAssertEqual(entries.map(\.artKey), ["crook", "hills"])
        XCTAssertEqual(entries.map(\.fromTheme), ["shepherd", "shepherd"])
        XCTAssertEqual(Set(entries.map(\.id)).count, 2)
        XCTAssertFalse(entries.map(\.id).contains("design"))
        XCTAssertEqual(LineArtDocument.prepared(once, in: .builtIn), once)
        // Drawn once each: the stored entries are not the implicit default, so nothing is added to them.
        let items = LineArtMapper.items(for: once, in: .builtIn)
        XCTAssertEqual(items.map(\.name), entries.map(\.name))
        // Editing the crook keeps the hills.
        let edited = LineArtDocument.recoloring(id: entries[0].id, hex: "#FF0000", in: once)
        XCTAssertEqual(LineArtMapper.items(for: edited, in: .builtIn).count, 2)
        XCTAssertEqual(edited.lineArt?.map(\.fromTheme), [nil, "shepherd"])
    }

    /// The id the edit targets is the default's own, never the hills'.
    func testEditingTheImplicitDefaultOfAShepherdCoverTargetsTheCrook() throws {
        let ready = LineArtDocument.prepared(designed(.shepherd), editing: LineArtMapper.defaultID, in: .builtIn)
        XCTAssertEqual(ready.document.lineArt?.first { $0.id == ready.id }?.artKey, "crook")
    }

    /// A design without `lineArtMore` writes out only its default, as before.
    func testMaterialisingADesignWithoutASecondDrawingWritesOnlyTheDefault() {
        XCTAssertEqual(LineArtDocument.prepared(designed(.summit), in: .builtIn).lineArt?.map(\.artKey), ["mountain"])
    }

    /// theme-artwork D12, D16 (supersedes line-art-editing D15): a switch takes the untouched default and keeps an edited one.
    func testChangingDesignTakesTheUntouchedShapeAndKeepsAnEditedOne() {
        let m = model(designed(.summit))
        m.applyDesign(.horizon, starterMediaId: nil)
        XCTAssertNil(m.document.raw[path: ["content", "lineArt"]])
        XCTAssertEqual(LineArtMapper.placements(for: m.document, in: .builtIn).map(\.artKey), ["horizon"])
        m.editLineArt { LineArtDocument.recoloring(id: $0.lineArt![0].id, hex: "#FF0000", in: $0) }
        XCTAssertEqual(m.document.lineArt?.map(\.fromTheme), [nil])
        m.applyDesign(.evergreen, starterMediaId: nil)
        XCTAssertEqual(m.document.lineArt?.map(\.artKey), ["horizon", "plaincross"])
        XCTAssertEqual(m.document.lineArt?.map(\.fromTheme), [nil, "evergreen"])
        m.applyDesign(.band, starterMediaId: nil)
        XCTAssertEqual(m.document.lineArt?.map(\.artKey), ["horizon"])
        m.resetToDesign()
        XCTAssertNil(m.document.raw[path: ["content", "lineArt"]])   // D16, line-art-editing D25
    }

    func testALineArtDesignAddsItsDrawingOnlyToAPageWithNone() {
        let m = model(.cover())
        m.applyDesign(.vine, starterMediaId: nil)
        XCTAssertNil(m.document.raw[path: ["content", "lineArt"]]); XCTAssertEqual(LineArtMapper.items(for: m.document, in: .builtIn).count, 1)
        m.editLineArt { LineArtDocument.removing(id: $0.lineArt![0].id, from: $0) }
        XCTAssertEqual(m.document.lineArt, [])
        m.applyDesign(.northstar, starterMediaId: nil)
        XCTAssertNil(m.document.raw[path: ["content", "lineArt"]]); XCTAssertEqual(LineArtMapper.items(for: m.document, in: .builtIn).count, 1)
    }

    // MARK: lesson-theme-picker D42 — the lesson's card on the cover sheet

    func testPickingAnyDesignClearsTheLessonThemeAndTheLessonCardRestoresIt() throws {
        let cat = try DesignCatalogueTests.servedCatalogue(); let theme = try XCTUnwrap(cat.lessonTheme("evergreen"))
        let cover = LessonThemeCreation.cover(theme: theme, stock: [], in: cat)
        let model = CoverEditModel(document: cover, lessonTitle: "G", catalogue: cat)
        model.applyDesign(.middle, starterMediaId: nil)
        XCTAssertNil(model.document.lessonTheme)
        model.setSubtitle("A typed subtitle"); model.setTitle("Typed title")
        model.setEyebrowFormat(.weekday)
        model.applyLessonTheme(theme, stock: [])
        XCTAssertEqual(model.document.raw[path: ["content", "eyebrow", "format"]], .string("weekday"))
        XCTAssertEqual(model.text(of: .subtitle), "A typed subtitle"); XCTAssertEqual(model.text(of: .title), "Typed title")
        XCTAssertEqual(model.document.lessonTheme, theme.id); XCTAssertEqual(model.theme.rawValue, theme.cover.design)
        XCTAssertTrue(ActivitiesEditorContainer.lessonCardIsChecked(document: model.document, kind: "cover", theme: theme))
    }
}
