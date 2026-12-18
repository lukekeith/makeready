import CoreText
import XCTest
@testable import MakeReady

/// theme-artwork D4–D7, F8, F13, F18: the five text themes with a ring, cross or quote mark name a default
/// drawing, the painters stop painting those three shapes while the themes keep them (they set the text zone),
/// and every bundled drawing is the library file's.
final class ThemeArtworkDefaultsTests: XCTestCase {
    func testTheFiveTextThemesNameTheirDefaultAndKeepTheirDecoration() throws {
        let expected = ["coral": "ring", "deepteal": "ring", "forest": "plaincross", "blush": "quote", "wine": "quote"]
        for theme in TextTheme.catalogue {
            XCTAssertEqual(theme.lineArt?.artKey, expected[theme.id], theme.id)
            guard let item = theme.lineArt?.item else { continue }
            XCTAssertEqual(item.color.uppercased(), theme.accent.uppercased(), theme.id)
            XCTAssertEqual(item.rotation, 0)
            XCTAssertTrue((40...880).contains(Double(item.width)), theme.id)
        }
        let ring = try XCTUnwrap(TextTheme.named("deepteal")?.lineArt?.item)
        ThemeArtworkFixture.assertBox(ring, x: 428.80, y: 235.11, width: 353.66)
        XCTAssertEqual(ring.strokes.map(\.opacity), [0.6])
        let cross = try XCTUnwrap(TextTheme.named("forest")?.lineArt?.item)
        ThemeArtworkFixture.assertBox(cross, x: 220.00, y: 139.95, width: 47.47)
        XCTAssertTrue(cross.strokes.allSatisfy { $0.opacity == nil })
        let quote = try XCTUnwrap(TextTheme.named("blush")?.lineArt?.item)
        XCTAssertTrue(quote.strokes.allSatisfy { $0.fill == true && $0.opacity == 0.22 })

        // F8: the decoration stays in the list — it sets the text zone — and only its painting stops.
        let forest = try XCTUnwrap(TextTheme.named("forest"))
        XCTAssertTrue(forest.decorations.contains { if case .cross = $0 { return true }; return false })
        XCTAssertEqual(forest.zone.minY, TextTheme.wu(160), accuracy: 0.001)
        XCTAssertTrue(TextTheme.named("deepteal")!.decorations.contains { if case .ring = $0 { return true }; return false })
        XCTAssertFalse(TextThemeDecorations.paints(.ring))
        XCTAssertFalse(TextThemeDecorations.paints(.cross))
        XCTAssertFalse(TextThemeDecorations.paints(.quote))
        XCTAssertTrue(TextThemeDecorations.paints(.rule))
        for name in ["ring", "cross", "quote"] { XCTAssertFalse(FlowThemeLayers.paints(name), name) }
        XCTAssertTrue(FlowThemeLayers.paints("rule"))
    }

    /// D7, F13: the quote box lays the drawing over the ink of U+201C in the classic Bold face at wu(200), whose
    /// text's top-left is at (wu(18), `textTop`) — within 1 wu.
    func testTheQuoteBoxCoversTheGlyphsInk() throws {
        let font = CanvasTextObject.Font.classic.uiFont(weight: .bold, size: TextTheme.wu(200)) as CTFont
        var character: UniChar = 0x201C
        var glyph = CGGlyph()
        XCTAssertTrue(CTFontGetGlyphsForCharacters(font, &character, &glyph, 1))
        let ink = CTFontGetBoundingRectsForGlyphs(font, .horizontal, &glyph, nil, 1)      // baseline origin, y up
        let drawing = try XCTUnwrap(LineArtLibrary.drawings["quote"])
        let box = LineArtLibrary.quoteBox(textTop: 100)
        let scale = Double(box.width) / drawing.w                                         // wu per library unit
        XCTAssertEqual(Double(max(ink.width, ink.height)), 200 * scale, accuracy: 1)      // the ink's longer side is the path's 200
        XCTAssertEqual(Double(box.centre.x) - drawing.w * scale / 2 + 6 * scale, Double(TextTheme.wu(18) + ink.minX), accuracy: 1)
        let inkTop = 100 + Double(CTFontGetAscent(font)) - Double(ink.maxY)               // the ink's top, y down
        XCTAssertEqual(Double(box.centre.y) - drawing.h * scale / 2 + 6 * scale, inkTop, accuracy: 1)
        XCTAssertEqual(Double(LineArtLibrary.quoteBox(textTop: 130).centre.y - box.centre.y), 30, accuracy: 0.01)
        XCTAssertEqual(LineArtLibrary.quoteBox(textTop: 130).width, box.width)
    }

    /// D6, F18: the twenty-two bundled drawings are the library file's — paths, sizes, names, opacity and fill.
    func testTheBundledDrawingsAreTheLibraryFiles() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../server/data/line-art.json")
        let file = try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: url))
        guard case .array(let art)? = file[path: ["art"]] else { return XCTFail("no art") }
        XCTAssertEqual(Set(LineArtLibrary.drawings.keys),
                       ["mountain", "waves", "trail", "doorway", "vine", "star", "ring", "rings", "horizon", "quote", "plaincross",
                        "chalice", "wheat", "spring", "lighthouse", "crook", "hills", "anchor", "oillamp", "cairn", "dove", "rainbow"])
        for (key, drawing) in LineArtLibrary.drawings {
            let entry = try XCTUnwrap(art.first { $0[path: ["id"]] == .string(key) }, key)
            guard case .array(let strokes)? = entry[path: ["strokes"]] else { return XCTFail(key) }
            XCTAssertEqual(drawing.strokes.map { JSONValue.string($0.d) }, strokes.map { $0[path: ["d"]] ?? .null }, key)
            XCTAssertEqual(drawing.strokes.map { $0.opacity.map(JSONValue.number) }, strokes.map { $0[path: ["opacity"]] }, key)
            XCTAssertEqual(drawing.strokes.map { $0.fill.map(JSONValue.bool) }, strokes.map { $0[path: ["fill"]] }, key)
            XCTAssertEqual(entry[path: ["w"]], .number(drawing.w), key)
            XCTAssertEqual(entry[path: ["h"]], .number(drawing.h), key)
            XCTAssertEqual(entry[path: ["name"]], .string(drawing.name), key)
        }
    }
}
