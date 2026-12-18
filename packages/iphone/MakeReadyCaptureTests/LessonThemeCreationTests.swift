import XCTest
@testable import MakeReady

/// lesson-theme-picker Task 14 (D6, D16, D19, D31, D36, D38, D39): a page made in a themed lesson takes the theme's piece
/// for its kind, and the themed cover is built by the proof's rules.
@MainActor
final class LessonThemeCreationTests: XCTestCase {
    private let river = StockPhoto(id: "river", mediaId: "m-river", url: "u", thumbnailUrl: nil, width: 1320, height: 2868)

    private func newBibleDocument() -> ActivityDocument {
        BibleScripture.document(for: BibleScriptureTests.pick16to17, background: nil)
    }

    func testEachKindTakesTheThemesPiece() throws {
        let cat = try DesignCatalogueTests.servedCatalogue(); let theme = try XCTUnwrap(cat.lessonTheme("evergreen"))
        let make = { (doc: ActivityDocument, kind: String) in LessonThemeCreation.themed(doc, kind: kind, theme: theme, stock: [self.river], in: cat) }
        let poll = make(ActivityNewContainer.pollDocument(), "poll"), write = make(ActivityNewContainer.writeDocument(), "write")
        XCTAssertEqual([poll.background.color, write.background.color], ["#2D5A50", "#1A2E25"])
        XCTAssertEqual(poll.pageStyle, ActivityPageStyle(ink: "#F3EAD6", accent: "#C9A96A", font: "classic")); XCTAssertEqual(write.pageStyle, poll.pageStyle)
        let youtube = make(ActivityNewContainer.youtubeDocument(), "youtube")
        XCTAssertEqual(youtube.background.color, "#1F3B2F"); XCTAssertNil(youtube.pageStyle)
        let text = make(ActivityNewContainer.textDocument(title: "T"), "text")
        XCTAssertEqual(text.themeId, "lt-evergreen"); XCTAssertEqual(text.raw[path: ["background", "image", "mediaId"]], .string("m-river"))
        let bible = make(newBibleDocument(), "bible")
        XCTAssertEqual([bible.themeId, bible.background.color], ["lt-evergreen", "#1F432C"])
        for doc in [poll, write, youtube, text, bible] { XCTAssertEqual(doc.lessonTheme, "evergreen") }
        let video = ActivityDocument(raw: .object(["schemaVersion": .number(1), "kind": .string("video")]))
        XCTAssertEqual(make(video, "video"), video)
        XCTAssertEqual(LessonThemeCreation.themed(poll, kind: "poll", theme: nil, stock: [], in: cat), poll)
        let noPhoto = LessonThemeCreation.themed(ActivityNewContainer.textDocument(title: "T"), kind: "text", theme: theme, stock: [], in: cat)
        XCTAssertEqual(noPhoto.raw[path: ["background"]], .object(["color": .string("#1F3B2F")])); XCTAssertEqual(noPhoto.themeId, "lt-evergreen")
    }

    func testTheThemedCover() throws {
        let cat = try DesignCatalogueTests.servedCatalogue()
        let cover = { (id: String, stock: [StockPhoto]) in LessonThemeCreation.cover(theme: cat.lessonTheme(id)!, stock: stock, in: cat) }
        let solid = { (hex: String) in JSONValue.object(["color": .string(hex)]) }
        XCTAssertEqual(cover("garden", []).raw[path: ["background"]], solid("#1A3A2C"))             // vine: solid, toned
        XCTAssertEqual(cover("evergreen", []).raw[path: ["background"]], solid("#1F3B2F"))          // photo not found
        let evergreen = cover("evergreen", [river])
        XCTAssertEqual(evergreen.raw[path: ["background", "wash"]], .object(["color": .string("#16402C"), "opacity": .number(0.8)]))
        XCTAssertEqual(evergreen.raw[path: ["background", "image", "mediaId"]], .string("m-river"))
        XCTAssertEqual(evergreen.raw[path: ["background", "color"]], .string("#1C1C1E"))
        XCTAssertEqual(evergreen.lessonTheme, "evergreen")
        XCTAssertEqual(evergreen.raw[path: ["content", "theme"]], .string(cat.lessonTheme("evergreen")!.cover.design))
    }

    /// Carry-forward from Task 9: a design's second drawing reaches the cover's default drawing.
    func testAShepherdCoversDefaultDrawingIncludesItsSecondDrawing() throws {
        let cat = try DesignCatalogueTests.servedCatalogue()
        let doc = ActivityDocument.cover().updating { $0[path: ["content", "theme"]] = .string("shepherd") }
        XCTAssertEqual(LineArtMapper.items(for: doc, in: cat).count, 2)
    }
}
