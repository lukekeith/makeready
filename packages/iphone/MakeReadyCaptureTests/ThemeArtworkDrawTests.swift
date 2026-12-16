import XCTest
@testable import MakeReady

/// theme-artwork D4, D5, D7, D8, D10, D12, D13, D18: what each page draws — its theme's default while `content.lineArt`
/// is absent, none for `[]`, its entries as stored, never an entry another theme marked — for covers, text pages and
/// Bible pages, through one resolver; a Bible page's first colours; the thumbnail version.
final class ThemeArtworkDrawTests: XCTestCase {
    private func bible(themeId: String) -> ActivityDocument {
        let page = ThemeArtworkFixture.bible(verses: 3)
        guard let theme = BibleThemeCatalog.theme(id: themeId) else { return page }
        return BibleTheming.apply(theme, to: page, in: .builtIn)
    }

    private func cover(_ theme: String) -> ActivityDocument {
        var raw = ActivityDocument.cover().raw
        raw[path: ["content", "theme"]] = .string(theme)
        return ActivityDocument(raw: raw)
    }

    private func own(_ key: String, _ id: String, x: Double, y: Double, width: Double) -> LineArtPlacement {
        ThemeArtworkFixture.own(key, id, x: x, y: y, width: width)
    }

    func testEveryThemeWithArtworkDrawsItsDefaultWhenAbsentAndNoneWhenEmpty() {
        for (id, key) in ["coral": "ring", "deepteal": "ring", "forest": "plaincross", "blush": "quote", "wine": "quote"] {
            let page = ActivityDocumentFixture.text(objectText: "Hi", themeId: id)
            XCTAssertEqual(LineArtMapper.placements(for: page, in: .builtIn).map(\.artKey), [key], id)
            XCTAssertEqual(LineArtMapper.placements(for: page, in: .builtIn).first?.id, "design", id)
            var none = page
            none.lineArt = []
            XCTAssertTrue(LineArtMapper.items(for: none, in: .builtIn).isEmpty, id)
        }
        XCTAssertTrue(LineArtMapper.items(for: ActivityDocumentFixture.text(objectText: "Hi", themeId: "paper"), in: .builtIn).isEmpty)
        XCTAssertTrue(LineArtMapper.items(for: ActivityDocumentFixture.text(objectText: "Hi"), in: .builtIn).isEmpty)
        for (id, key) in ["tintteal": "ring", "tintforest": "plaincross", "lamp": "quote"] {
            XCTAssertEqual(LineArtMapper.placements(for: bible(themeId: id), in: .builtIn).map(\.artKey), [key], id)
        }
        XCTAssertTrue(LineArtMapper.items(for: bible(themeId: "tintwine"), in: .builtIn).isEmpty)
        for (theme, key) in [("horizon", "horizon"), ("halo", "rings"), ("evergreen", "plaincross"), ("summit", "mountain")] {
            XCTAssertEqual(LineArtMapper.placements(for: cover(theme), in: .builtIn).map(\.artKey), [key], theme)
        }
    }

    func testTheBibleDefaultsSitWhereTheShapesArePaintedToday() throws {
        let teal = try XCTUnwrap(BibleThemeCatalog.theme(id: "tintteal"))
        let ring = try XCTUnwrap(teal.lineArt?.item)
        ThemeArtworkFixture.assertBox(ring, x: 428.80, y: 235.11, width: 353.66)
        XCTAssertEqual(ring.strokes.map(\.opacity), [0.6])
        XCTAssertEqual(ring.color.uppercased(), teal.accent.uppercased())
        let cross = try XCTUnwrap(BibleThemeCatalog.theme(id: "tintforest")?.lineArt?.item)
        ThemeArtworkFixture.assertBox(cross, x: 220.00, y: 139.95, width: 47.47)
        let quote = try XCTUnwrap(BibleThemeCatalog.theme(id: "lamp")?.lineArt?.item)
        XCTAssertTrue(quote.strokes.allSatisfy { $0.fill == true && $0.opacity == 0.22 })
        let textQuote = try XCTUnwrap(TextTheme.named("blush")?.lineArt?.item)
        XCTAssertEqual(quote.center.x, textQuote.center.x, accuracy: 0.05)
        XCTAssertEqual(quote.width, textQuote.width, accuracy: 0.05)
        // D7: each keeps the height today's painter gave it — a text page's quote at wu(70) plus the CSS line-box inset, a
        // Bible page's at wu(70). The classic face's ascent + descent exceeds its size, so the inset is negative (-37.3 wu).
        let size = TextTheme.wu(200)
        let metrics = CanvasTextObject.Font.classic.uiFont(weight: .bold, size: size)
        let inset = (size - (metrics.ascender - metrics.descender)) / 2
        XCTAssertEqual(textQuote.center.y - quote.center.y, inset, accuracy: 0.05)
        XCTAssertEqual(BibleThemeCatalog.all.filter { $0.lineArt != nil }.map(\.id).sorted(), ["lamp", "tintforest", "tintteal"])
    }

    func testABiblePageDrawsItsDrawingsAndLeavesOutOneBelowItsEnd() throws {
        var page = bible(themeId: "psalter")
        let height = try XCTUnwrap(BibleScripture.stack(of: page)).height
        page.lineArt = [own("dove", "a1", x: 220, y: 300, width: 200), own("dove", "a2", x: 220, y: max(height, 956) + 400, width: 200)]
        XCTAssertEqual(LineArtMapper.items(for: page, in: .builtIn).map(\.id), ["a1"])
        XCTAssertEqual(page.lineArt?.count, 2)                          // kept in the document, still counted
        XCTAssertEqual(BibleScripture.stack(of: page)?.height, height)  // a drawing never makes the page taller
        var stale = bible(themeId: "tintforest")
        stale.lineArt = [ThemeArtworkFixture.marked(own("ring", "a1", x: 428.8, y: 235.11, width: 353.66), "a1", by: "tintteal"),
                         own("dove", "a2", x: 220, y: 300, width: 200)]
        XCTAssertEqual(LineArtMapper.placements(for: stale, in: .builtIn).map(\.artKey), ["dove", "plaincross"])
    }

    func testABiblePagesFirstColoursAndTheThumbnailVersion() throws {
        let teal = try XCTUnwrap(BibleThemeCatalog.theme(id: "tintteal"))
        let page = try XCTUnwrap(LineArtPalette.biblePage(themeId: "tintteal", in: .builtIn))
        XCTAssertEqual(Array(page.prefix(2)), [teal.ink.uppercased(), teal.accent.uppercased()])
        XCTAssertTrue(page.contains("#0A4654"))                         // the tint's wash, 10,70,84
        XCTAssertLessThanOrEqual(page.count, 9)
        XCTAssertEqual(Set(page).count, page.count)
        XCTAssertTrue(page.allSatisfy { $0.count == 7 && $0.hasPrefix("#") })
        let glass = try XCTUnwrap(BibleThemeCatalog.all.first { $0.panel?.count == 9 })   // a panel with alpha, #RRGGBBAA
        XCTAssertTrue(try XCTUnwrap(LineArtPalette.biblePage(themeId: glass.id, in: .builtIn)).allSatisfy { $0.count == 7 })
        XCTAssertNil(LineArtPalette.biblePage(themeId: nil, in: .builtIn))
        XCTAssertNil(LineArtPalette.biblePage(themeId: "nope", in: .builtIn))
        XCTAssertEqual(LineArtPalette.defaultColor(for: bible(themeId: "tintteal"), in: .builtIn), page.first)
        XCTAssertEqual(ActivityThumbnail.renderVersion, 12)
    }

    /// D14: a card draws its theme's default and none of the page's own drawings.
    func testACardDrawsItsThemesDefaultAndNotThePagesDrawings() {
        var text = ActivityDocumentFixture.text(objectText: "Hi", themeId: "paper")
        text.lineArt = [own("dove", "a1", x: 220, y: 300, width: 200)]
        XCTAssertEqual(LineArtMapper.placements(for: TextThemeCard.cardPage(text), in: .builtIn).map(\.artKey), [])
        XCTAssertNil(TextThemeCard.cardPage(text).raw[path: ["content", "lineArt"]])
        var bible = bible(themeId: "psalter")
        bible.lineArt = [own("dove", "a1", x: 220, y: 300, width: 200)]
        XCTAssertNil(FlowThemeCard.cardPage(bible).raw[path: ["content", "lineArt"]])
    }
}
