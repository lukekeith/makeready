import XCTest
@testable import MakeReady

/// member-preview D11, D37: the editor's pickers and renderers read the catalogue `AppState` holds — a theme the server
/// added shows up, a value this build can't draw stays out of every picker, a page already carrying one draws its stored
/// styles without that element, and an unknown cover id draws as `middle`.
@MainActor
final class CatalogueReadersTests: XCTestCase {

    // MARK: Catalogues

    private func textEntry(_ id: String, decorations: [DesignCatalogue.Decoration]? = nil) throws -> DesignCatalogue.TextThemeEntry {
        var entry = try XCTUnwrap(DesignCatalogue.builtIn.textThemes.first)
        entry.id = id
        entry.name = id.uppercased()
        if let decorations { entry.decorations = decorations }
        return entry
    }

    private func catalogue(textThemes: [DesignCatalogue.TextThemeEntry]) -> DesignCatalogue {
        var c = DesignCatalogue.builtIn
        c.version = "served"
        c.textThemes = textThemes
        return c
    }

    private func state(with c: DesignCatalogue) -> AppState {
        let s = AppState()
        s.designCatalogue = c
        return s
    }

    // MARK: Pickers (D11)

    func testPickerHidesUndrawableTheme() throws {
        let c = catalogue(textThemes: [try textEntry("a"), try textEntry("b", decorations: [.init(kind: "sparkle")])])
        XCTAssertFalse(c.textThemes[1].drawable)
        XCTAssertEqual(ActivitiesEditorContainer.textThemePickerIDs(state: state(with: c)), ["a"])
    }

    func testServedThemeAddedOnServerAppearsInPicker() throws {
        var c = DesignCatalogue.builtIn
        c.textThemes.append(try textEntry("t-new"))
        let ids = ActivitiesEditorContainer.textThemePickerIDs(state: state(with: c))
        XCTAssertEqual(ids.last, "t-new")
        XCTAssertEqual(ids.count, DesignCatalogue.builtIn.textThemes.count + 1)
        XCTAssertEqual(ActivitiesEditorContainer.textThemeSheetItems(c).first?.id, ActivitiesEditorContainer.blankSlateItemID,
                       "Blank slate still leads")
    }

    func testBuiltInCataloguePicksTodaysThemesWithoutAServer() {
        let s = AppState()
        XCTAssertEqual(ActivitiesEditorContainer.textThemePickerIDs(state: s), TextTheme.catalogue.map(\.id))
        XCTAssertEqual(ActivitiesEditorContainer.coverDesignPickerIDs(state: s), CoverTheme.catalogue.map(\.rawValue))
        XCTAssertEqual(ActivitiesEditorContainer.bibleThemePickerIDs(state: s), BibleThemeCatalog.all.map(\.id).filter { $0 != "blank" })
        XCTAssertEqual(ActivitiesEditorContainer.bibleThemeSheetItems(s.designCatalogue).first?.id, "blank")
        XCTAssertEqual(ActivitiesEditorContainer.bibleThemeSheetItems(s.designCatalogue).filter { $0.id == "blank" }.count, 1)
    }

    func testBiblePickerHidesUndrawableAndShowsServedTheme() throws {
        var c = DesignCatalogue.builtIn
        c.bibleThemes.removeAll { $0.id == "blank" }
        var bad = try XCTUnwrap(c.bibleThemes.first)
        bad.id = "confetti"
        bad.verse = "confetti"
        var fresh = try XCTUnwrap(c.bibleThemes.first)
        fresh.id = "b-new"
        c.bibleThemes += [bad, fresh]
        let ids = ActivitiesEditorContainer.bibleThemePickerIDs(state: state(with: c))
        XCTAssertFalse(ids.contains("confetti"))
        XCTAssertEqual(ids.last, "b-new")
        XCTAssertEqual(ActivitiesEditorContainer.bibleThemeSheetItems(c).first?.id, "blank", "Blank slate is never served, always first")
    }

    func testCoverPickerHidesUndrawableDesign() throws {
        var c = DesignCatalogue.builtIn
        var hologram = try XCTUnwrap(c.coverDesigns.first)
        hologram.id = "hologram"
        hologram.family = "hologram"
        var fresh = try XCTUnwrap(c.coverDesigns.first)
        fresh.id = "d-new"
        c.coverDesigns += [hologram, fresh]
        let ids = ActivitiesEditorContainer.coverDesignPickerIDs(state: state(with: c))
        XCTAssertFalse(ids.contains("hologram"))
        XCTAssertEqual(ids.last, "d-new")
    }

    // MARK: Renderers (D11, D37)

    func testUnknownCoverIdRendersMiddle() {
        let s = AppState()
        let missing = ActivitiesEditorContainer.coverDesign(for: "missing", state: s)
        let middle = ActivitiesEditorContainer.coverDesign(for: "middle", state: s)
        XCTAssertEqual(missing.family, middle.family)
        XCTAssertEqual(missing.slot(.title).size, middle.slot(.title).size)
        XCTAssertEqual(missing.slot(.title).anchor, middle.slot(.title).anchor)
        XCTAssertEqual(missing.slot(.title).color, middle.slot(.title).color)
    }

    func testCoverDesignIsReadFromTheServedCatalogue() throws {
        var c = DesignCatalogue.builtIn
        let index = try XCTUnwrap(c.coverDesigns.firstIndex { $0.id == "frame" })
        c.coverDesigns[index].solidColor = "#123456"
        let served = state(with: c)
        XCTAssertEqual(ActivitiesEditorContainer.coverDesign(for: "frame", state: served).solidColor, "#123456")
        XCTAssertNotEqual(ActivitiesEditorContainer.coverDesign(for: "frame", state: AppState()).solidColor, "#123456")
        XCTAssertTrue(LineArtPalette.coverPage(.frame, in: c).contains("#123456"), "the swatches read it too")
    }

    func testTextPageThemeIsLookedUpInTheCatalogue() throws {
        var c = DesignCatalogue.builtIn
        c.textThemes.append(try textEntry("t-new"))
        let page = ActivityDocumentFixture.text(objectText: "Hi", themeId: "t-new")
        XCTAssertNil(LineArtPalette.textPage(themeId: "t-new", in: .builtIn), "this build's built-in catalogue knows no t-new")
        XCTAssertNotNil(LineArtPalette.textPage(themeId: "t-new", in: c))
        XCTAssertNil(TextThemeEngine.drawTier(page, in: .builtIn))
        XCTAssertNotNil(TextThemeEngine.drawTier(page, in: c))
        XCTAssertNotNil(ActivityViewerMapper.themeMeasure(page, in: c))
        XCTAssertEqual(ActivitiesEditorContainer.textThemeSampleText(c), TextTheme.named("paper", in: c)?.placeholder)
    }

    func testPageCarryingAnUndrawableThemeDrawsWithoutThatElement() throws {
        var c = DesignCatalogue.builtIn
        let ruled = try XCTUnwrap(c.textThemes.first { $0.decorations.contains { $0.kind == "rule" } })
        var bad = ruled
        bad.id = "t-bad"
        bad.decorations = ruled.decorations + [.init(kind: "sparkle")]
        c.textThemes.append(bad)
        XCTAssertFalse(bad.drawable)
        let theme = try XCTUnwrap(TextTheme.named("t-bad", in: c), "a page carrying it still finds the theme")
        let known = try XCTUnwrap(TextTheme.named(ruled.id, in: c))
        XCTAssertEqual(theme.decorations.count, known.decorations.count, "the decoration this build can't draw is left out")
        let page = ActivityDocumentFixture.text(objectText: "Hi", themeId: "t-bad")
        let mapped = ActivitiesEditorMapper.state(document: page, media: [:], slides: [], activeID: "a", catalogue: c)
        XCTAssertEqual(mapped.themeId, "t-bad", "the page keeps its stored theme id")
        XCTAssertEqual(mapped.objectTexts, ["Hi"], "and its stored text")
    }

    func testBibleThemeIsLookedUpInTheCatalogueAndBlankIsAlwaysBuiltIn() throws {
        var c = DesignCatalogue.builtIn
        c.bibleThemes.removeAll { $0.id == "blank" }
        var fresh = try XCTUnwrap(c.bibleThemes.first)
        fresh.id = "b-new"
        c.bibleThemes.append(fresh)
        XCTAssertNotNil(BibleTheme.named("b-new", in: c))
        XCTAssertNil(BibleTheme.named("b-new", in: .builtIn))
        XCTAssertEqual(BibleTheme.named("blank", in: c)?.isBlank, true)
        XCTAssertNotNil(LineArtPalette.biblePage(themeId: "b-new", in: c))
    }

    // MARK: Thumbnails and the native viewer (D11)

    func testThumbnailKeyChangesWhenTheCatalogueVersionDoes() throws {
        let activity = ActivitySummary(id: "t1", activityKey: "k", position: 0, kind: "text", title: "T",
                                       document: ActivityDocumentFixture.text(objectText: "Hi", themeId: "paper"))
        var c = DesignCatalogue.builtIn
        c.version = "served-2"
        XCTAssertNotEqual(ActivityThumbnail.key(in: .builtIn, for: activity), ActivityThumbnail.key(in: c, for: activity),
                          "a refreshed catalogue draws the slide again")
        XCTAssertEqual(ActivityThumbnail.key(in: c, for: activity), ActivityThumbnail.key(in: c, for: activity))
        XCTAssertEqual(StudyProgramHomeMapper.slideImage(activity, media: [:], in: c), ActivityThumbnail.key(in: c, for: activity))
    }

    func testThumbnailDrawsAServedOnlyTheme() throws {
        var c = DesignCatalogue.builtIn
        c.textThemes.append(try textEntry("t-new"))
        let page = ActivityDocumentFixture.text(objectText: "Hi", themeId: "t-new")
        XCTAssertNil(TextThemeEngine.drawTier(page, in: .builtIn))
        XCTAssertNotNil(ActivityThumbnail.render(page, backgroundImage: nil, catalogue: c))
    }

    func testThePlayerScreenCarriesTheServedCatalogue() {
        var c = DesignCatalogue.builtIn
        c.version = "served-3"
        XCTAssertEqual(ActivitiesPlayerScreen(state: .canvasShort, catalogue: c).catalogue.version, "served-3")
        XCTAssertEqual(ActivitiesPlayerScreen(state: .canvasShort).catalogue, .builtIn, "MakeReadyUI's default stays built-in")
    }
}
