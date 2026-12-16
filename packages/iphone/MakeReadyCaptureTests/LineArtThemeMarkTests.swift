import XCTest
@testable import MakeReady

/// theme-artwork D5, D11, F3: `fromTheme` — the mark on a theme's untouched default drawing — is read and written
/// explicitly, goes onto a default when it is written into the page, and comes off at the first edit.
final class LineArtThemeMarkTests: XCTestCase {
    private let ring = ThemeArtworkFixture.ring
    private let dove = ThemeArtworkFixture.dove

    func testTheMarkRoundTripsAndNilRemovesTheKey() {
        var entry = ring
        entry.fromTheme = "deepteal"
        XCTAssertEqual(entry.json[path: ["fromTheme"]], .string("deepteal"))
        XCTAssertEqual(LineArtPlacement(json: entry.json)?.fromTheme, "deepteal")
        var base = entry.json
        base[path: ["future"]] = .number(1)
        entry.fromTheme = nil
        let written = entry.written(over: base)
        XCTAssertNil(written[path: ["fromTheme"]])
        XCTAssertEqual(written[path: ["future"]], .number(1))
        XCTAssertNil(LineArtPlacement(json: written)?.fromTheme)
        var odd = base
        odd[path: ["fromTheme"]] = .number(7)
        XCTAssertNotNil(LineArtPlacement(json: odd))
        XCTAssertNil(LineArtPlacement(json: odd)?.fromTheme)
    }

    func testADefaultIsWrittenMarkedUnderANewIdAndAnEditClearsTheMark() throws {
        let page = ActivityDocumentFixture.text(objectText: "Hi", themeId: "deepteal")
        let written = LineArtDocument.materialized(page, default: ring, themeId: "deepteal")
        let entry = try XCTUnwrap(written.lineArt?.first)
        XCTAssertEqual(written.lineArt?.count, 1)
        XCTAssertEqual(entry.fromTheme, "deepteal")
        XCTAssertNotEqual(entry.id, "design")
        XCTAssertEqual([entry.artKey, entry.color], ["ring", "#FFCF8B"])
        XCTAssertEqual(entry.width, 353.66)
        // Only an absent `lineArt` takes the default: entries and `[]` (deleted) are left as they are.
        XCTAssertEqual(LineArtDocument.materialized(written, default: ring, themeId: "deepteal"), written)
        XCTAssertEqual(LineArtDocument.materialized(page, default: nil, themeId: "deepteal"), page)
        var empty = page
        empty.lineArt = []
        XCTAssertEqual(LineArtDocument.materialized(empty, default: ring, themeId: "deepteal"), empty)

        // Placing a drawing beside the default keeps the default's mark.
        let placed = try XCTUnwrap(LineArtDocument.placing(dove, in: written, center: .zero, color: "#FFFFFF"))
        XCTAssertEqual(placed.document.lineArt?.map(\.fromTheme), ["deepteal", nil])

        // Any edit of the default — also one that ends on the value it had — clears its mark, in the stored entry too.
        let edits = [
            LineArtDocument.transforming(id: entry.id, x: entry.x, y: nil, width: nil, rotation: nil, in: placed.document),
            LineArtDocument.recoloring(id: entry.id, hex: "#FFCF8B", in: placed.document),
            LineArtDocument.swapping(id: entry.id, with: dove, in: placed.document)
        ]
        for edited in edits {
            XCTAssertEqual(edited.lineArt?.map(\.fromTheme), [nil, nil])
            guard case .array(let stored)? = edited.raw[path: ["content", "lineArt"]] else { return XCTFail("no array") }
            XCTAssertNil(stored[0][path: ["fromTheme"]])
        }

        // An edit of another entry, or its removal, leaves the default's mark.
        let other = LineArtDocument.transforming(id: placed.id, x: 5, y: nil, width: nil, rotation: nil, in: placed.document)
        XCTAssertEqual(other.lineArt?.first?.fromTheme, "deepteal")
        XCTAssertEqual(LineArtDocument.removing(id: placed.id, from: placed.document).lineArt?.map(\.fromTheme), ["deepteal"])
    }

    /// F3: a Bible flow page keeps `content.lineArt` byte-for-byte through writes that do not concern it.
    func testABiblePageKeepsItsLineArtThroughEditsThatDoNotTouchIt() throws {
        var entry = ThemeArtworkFixture.own("dove", "a2").json
        entry[path: ["future"]] = .object(["glow": .number(1)])
        var raw = ThemeArtworkFixture.bible(verses: 3).raw
        raw[path: ["content", "lineArt"]] = .array([entry])
        let themed = BibleTheming.apply(try XCTUnwrap(BibleThemeCatalog.theme(id: "psalter")), to: ActivityDocument(raw: raw), in: .builtIn)
        XCTAssertEqual(themed.themeId, "psalter")
        let retiered = BibleTheming.retier(themed, from: themed, in: .builtIn)
        let decoded = try JSONDecoder().decode(ActivityDocument.self, from: JSONEncoder().encode(retiered))
        XCTAssertEqual(decoded.raw[path: ["content", "lineArt"]], .array([entry]))
    }
}
