import XCTest
@testable import MakeReady

/// theme-artwork D11, D12, D20: what a theme switch, Select on the page's own theme and reading a page do to
/// `content.lineArt` — pure functions over the document.
final class LineArtThemeSwitchTests: XCTestCase {
    private let ring = ThemeArtworkFixture.ring
    private let cross = ThemeArtworkFixture.cross
    private let absent: [JSONPathComponent] = ["content", "lineArt"]

    private func own(_ key: String, _ id: String) -> LineArtPlacement { ThemeArtworkFixture.own(key, id) }
    private func marked(_ placement: LineArtPlacement, _ id: String, by theme: String) -> LineArtPlacement {
        ThemeArtworkFixture.marked(placement, id, by: theme)
    }
    private func page(_ entries: [LineArtPlacement]?) -> ActivityDocument { ThemeArtworkFixture.page(entries) }

    /// D12: the untouched shape goes, the leader's drawings stay, the new theme's default joins them marked.
    func testASwitchTakesTheUntouchedShapeAndKeepsTheLeadersWork() {
        XCTAssertNil(LineArtDocument.switchingTheme(page([marked(ring, "a1", by: "deepteal")]), toThemeId: "forest", default: cross).raw[path: absent])
        XCTAssertNil(LineArtDocument.switchingTheme(page(nil), toThemeId: "forest", default: cross).raw[path: absent])
        XCTAssertNil(LineArtDocument.switchingTheme(page([]), toThemeId: "forest", default: cross).raw[path: absent])
        let mixed = LineArtDocument.switchingTheme(page([marked(ring, "a1", by: "deepteal"), own("dove", "a2")]),
                                                   toThemeId: "forest", default: cross).lineArt!
        XCTAssertEqual(mixed.map(\.artKey), ["dove", "plaincross"])
        XCTAssertEqual(mixed.map(\.fromTheme), [nil, "forest"])
        XCTAssertEqual(mixed[0], own("dove", "a2"))
        XCTAssertFalse(["design", "a2"].contains(mixed[1].id))
        XCTAssertEqual(LineArtDocument.switchingTheme(page([own("ring", "a1")]), toThemeId: "paper", default: nil).lineArt, [own("ring", "a1")])
        XCTAssertEqual(LineArtDocument.switchingTheme(page([own("ring", "a1")]), toThemeId: "forest", default: cross).lineArt?.map(\.artKey),
                       ["ring", "plaincross"])
        let full = (0..<12).map { own("dove", "a\($0)") }
        XCTAssertEqual(LineArtDocument.switchingTheme(page(full), toThemeId: "forest", default: cross).lineArt, full)
    }

    /// D20: Select with the page's own theme still marked brings a missing shape back and changes nothing else.
    func testSelectOnTheSameThemeBringsAMissingShapeBackAndNothingElse() {
        let untouched = page([marked(ring, "a1", by: "deepteal"), own("dove", "a2")])
        XCTAssertEqual(LineArtDocument.restoringTheme(untouched, themeId: "deepteal", default: ring), untouched)
        XCTAssertEqual(LineArtDocument.restoringTheme(page(nil), themeId: "deepteal", default: ring), page(nil))
        XCTAssertNil(LineArtDocument.restoringTheme(page([]), themeId: "deepteal", default: ring).raw[path: absent])
        let back = LineArtDocument.restoringTheme(page([own("dove", "a2")]), themeId: "deepteal", default: ring).lineArt!
        XCTAssertEqual(back.map(\.artKey), ["dove", "ring"])
        XCTAssertEqual(back[1].fromTheme, "deepteal")
        XCTAssertNotEqual(back[1].id, "design")
        let moved = page([own("ring", "a1"), own("dove", "a2")])
        XCTAssertEqual(LineArtDocument.restoringTheme(moved, themeId: "deepteal", default: ring), moved)
        XCTAssertEqual(LineArtDocument.restoringTheme(page([own("dove", "a2")]), themeId: "paper", default: nil), page([own("dove", "a2")]))
    }

    /// D12's reading rule: an entry marked by another theme (a build without this feature switched the theme) is not
    /// drawn, the current theme's default shows, and the next write stores that.
    func testAMarkNamingAnotherThemeIsNotDrawnAndIsGoneAfterTheNextWrite() {
        let stale = page([marked(ring, "a1", by: "deepteal"), own("dove", "a2")])        // 2.3.1 switched Deep teal → Forest
        let drawn = LineArtDocument.drawn(stale, themeId: "forest", default: cross)
        XCTAssertEqual(drawn.map(\.artKey), ["dove", "plaincross"])
        XCTAssertEqual(drawn[1].id, "design")
        XCTAssertEqual(LineArtDocument.drawn(page([marked(ring, "a1", by: "deepteal")]), themeId: "forest", default: cross).map(\.artKey),
                       ["plaincross"])
        XCTAssertTrue(LineArtDocument.drawn(page([marked(ring, "a1", by: "deepteal")]), themeId: nil, default: nil).isEmpty)
        let written = LineArtDocument.normalized(stale, themeId: "forest", default: cross).lineArt!
        XCTAssertEqual(written.map(\.fromTheme), [nil, "forest"])
        XCTAssertNotEqual(written[1].id, "design")
        let current = page([marked(ring, "a1", by: "deepteal"), own("dove", "a2")])
        XCTAssertEqual(LineArtDocument.normalized(current, themeId: "deepteal", default: ring), current)
        XCTAssertEqual(LineArtDocument.drawn(current, themeId: "deepteal", default: ring).map(\.id), ["a1", "a2"])
        XCTAssertEqual(LineArtDocument.drawn(page(nil), themeId: "deepteal", default: ring).map(\.id), ["design"])
        XCTAssertTrue(LineArtDocument.drawn(page([]), themeId: "deepteal", default: ring).isEmpty)
    }

    /// D11, D12 at the apply paths: a text theme, Blank slate and a Bible theme each run the switch rule; re-applying
    /// the page's own theme is not a switch.
    func testATextThemeAndABibleThemeSwitchFollowTheRule() throws {
        let dove = ThemeArtworkFixture.dove
        var page = TextThemeDocument.apply(try XCTUnwrap(TextTheme.named("deepteal")), to: ActivityDocumentFixture.text(objectText: "Hi"), stock: [], in: .builtIn)
        XCTAssertNil(page.raw[path: absent])
        page = try XCTUnwrap(LineArtDocument.placing(dove, in: LineArtDocument.prepared(page, in: .builtIn), center: .zero, color: "#FFFFFF")).document
        XCTAssertEqual(page.lineArt?.map(\.fromTheme), ["deepteal", nil])
        XCTAssertEqual(TextThemeDocument.apply(try XCTUnwrap(TextTheme.named("deepteal")), to: page, stock: [], in: .builtIn).lineArt, page.lineArt)
        page = TextThemeDocument.apply(try XCTUnwrap(TextTheme.named("forest")), to: page, stock: [], in: .builtIn)
        XCTAssertEqual(page.lineArt?.map(\.artKey), ["dove", "plaincross"])
        XCTAssertEqual(page.lineArt?.last?.fromTheme, "forest")
        page = TextThemeDocument.blankSlate(page, in: .builtIn)
        XCTAssertEqual(page.lineArt?.map(\.artKey), ["dove"])

        var bible = BibleTheming.apply(try XCTUnwrap(BibleThemeCatalog.theme(id: "tintteal")), to: ThemeArtworkFixture.bible(verses: 3), in: .builtIn)
        XCTAssertEqual(LineArtMapper.placements(for: bible, in: .builtIn).map(\.artKey), ["ring"])
        bible = BibleTheming.apply(try XCTUnwrap(BibleThemeCatalog.theme(id: "tintforest")), to: bible, in: .builtIn)
        XCTAssertNil(bible.raw[path: absent])
        XCTAssertEqual(LineArtMapper.placements(for: bible, in: .builtIn).map(\.artKey), ["plaincross"])
        let ready = LineArtDocument.prepared(bible, in: .builtIn)
        bible = LineArtDocument.transforming(id: ready.lineArt![0].id, x: 100, y: nil, width: nil, rotation: nil, in: ready)
        bible = BibleTheming.apply(try XCTUnwrap(BibleThemeCatalog.theme(id: "tintteal")), to: bible, in: .builtIn)
        XCTAssertEqual(bible.lineArt?.map(\.artKey), ["plaincross", "ring"])
        XCTAssertEqual(bible.lineArt?.first?.x, 100)
    }

    /// D11: the id `fromTheme` holds — a cover's design after the legacy mapping, any other page's `theme.id`.
    func testTheIdAPageStoresForItsTheme() {
        func cover(_ theme: String) -> ActivityDocument {
            var raw = ActivityDocument.cover().raw
            raw[path: ["content", "theme"]] = .string(theme)
            return ActivityDocument(raw: raw)
        }
        XCTAssertEqual(LineArtDocument.themeId(of: cover("horizon")), "horizon")
        XCTAssertEqual(LineArtDocument.themeId(of: cover("top")), "numeral")
        XCTAssertEqual(LineArtDocument.themeId(of: ActivityDocumentFixture.text(objectText: "Hi", themeId: "deepteal")), "deepteal")
        XCTAssertNil(LineArtDocument.themeId(of: ActivityDocumentFixture.text(objectText: "Hi")))
    }
}
