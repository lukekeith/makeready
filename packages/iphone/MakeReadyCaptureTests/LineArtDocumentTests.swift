import XCTest
@testable import MakeReady

/// line-art-editing D3, D6, D9, D11, D12, D14, D23, D24: the pure document operations over a page's `content.lineArt`.
final class LineArtDocumentTests: XCTestCase {
    private let dove = LineArtDrawing(key: "dove", name: "Dove", kind: "object", w: 169.7, h: 212, tags: ["peace", "prayer"],
                                      strokes: [LineArtStroke(d: "M0,0 L1,1", tone: 2, opacity: 0.5, dash: nil, fill: nil)])
    private let waves = LineArtDrawing(key: "waves", name: "Waves", kind: "edge", w: 212, h: 51.7, tags: ["peace", "rest"],
                                       strokes: [LineArtStroke(d: "M0,9", tone: nil, opacity: nil, dash: nil, fill: nil)])

    func testPlacingCopiesTheDrawingStopsAtTwelveAndSwapKeepsTheBox() throws {
        let placed = try XCTUnwrap(LineArtDocument.placing(dove, in: ActivityDocumentFixture.text(objectText: "Hi"), center: CGPoint(x: 220, y: 478), color: "#F6CB61"))
        let entry = try XCTUnwrap(placed.document.lineArt?.first)
        XCTAssertEqual(entry.id, placed.id); XCTAssertTrue(entry.id.hasPrefix("a")); XCTAssertEqual(entry.id.count, 9)
        XCTAssertEqual([entry.artKey, entry.name, entry.kind, entry.color], ["dove", "Dove", "object", "#F6CB61"])
        XCTAssertEqual(entry.strokes, dove.strokes); XCTAssertNil(entry.tones)
        XCTAssertEqual([entry.x, entry.y, entry.width, entry.rotation], [220, 478, 200, 0])
        let edge = try XCTUnwrap(LineArtDocument.placing(waves, in: placed.document, center: .zero, color: "#FFFFFF"))
        XCTAssertEqual(edge.document.lineArt?.map(\.width), [200, 440])
        var doc = edge.document
        for _ in 0..<10 { doc = LineArtDocument.placing(dove, in: doc, center: .zero, color: "#FFFFFF")!.document }
        XCTAssertEqual(Set(doc.lineArt!.map(\.id)).count, 12); XCTAssertFalse(LineArtDocument.canAdd(to: doc))
        XCTAssertNil(LineArtDocument.placing(dove, in: doc, center: .zero, color: "#FFFFFF"))   // D24
        let swapped = LineArtDocument.swapping(id: placed.id, with: waves, in: doc).lineArt![0]     // D11: still works at 12
        XCTAssertEqual([swapped.id, swapped.artKey, swapped.kind, swapped.color], [placed.id, "waves", "edge", "#F6CB61"])
        XCTAssertEqual([swapped.x, swapped.y, swapped.width, swapped.w, swapped.h], [220, 478, 200, 212, 51.7])
    }

    func testTransformRecolourAndRemoveOnAThemedPage() {
        let placed = LineArtDocument.placing(dove, in: ActivityDocumentFixture.text(objectText: "Hi", themeId: "sage"), center: CGPoint(x: 220, y: 478), color: "#FFFFFF")!
        var doc = LineArtDocument.transforming(id: placed.id, x: 10, y: nil, width: 5000, rotation: nil, in: placed.document)
        XCTAssertEqual([doc.lineArt![0].x, doc.lineArt![0].y, doc.lineArt![0].width, doc.lineArt![0].rotation], [10, 478, 880, 0])
        doc = LineArtDocument.transforming(id: placed.id, x: nil, y: -30, width: 1, rotation: 90, in: doc)
        XCTAssertEqual([doc.lineArt![0].x, doc.lineArt![0].y, doc.lineArt![0].width, doc.lineArt![0].rotation], [10, -30, 40, 90])
        XCTAssertEqual(LineArtDocument.transforming(id: "nope", x: 1, y: 1, width: 100, rotation: 1, in: doc), doc)
        XCTAssertEqual(LineArtDocument.recoloring(id: placed.id, hex: "#f6cb61", in: doc).lineArt?.first?.color, "#F6CB61")
        XCTAssertEqual(LineArtDocument.recoloring(id: placed.id, hex: "red", in: doc), doc)
        XCTAssertEqual(LineArtDocument.removing(id: placed.id, from: doc).raw[path: ["content", "lineArt"]], .array([]))   // D14
    }

    func testSearchAndTagCombineAndChipsOrderByUse() {
        let star = LineArtDrawing(key: "star", name: "Star", kind: "object", w: 212, h: 212, tags: ["hope", "advent"], strokes: [])
        let library = [dove, waves, star]
        XCTAssertEqual(LineArtDocument.filter(library, search: " DOV ", tag: nil).map(\.key), ["dove"])
        XCTAssertEqual(LineArtDocument.filter(library, search: "", tag: "peace").map(\.key), ["dove", "waves"])
        XCTAssertEqual(LineArtDocument.filter(library, search: "wav", tag: "peace").map(\.key), ["waves"])
        XCTAssertEqual(LineArtDocument.tagChips(library), ["peace", "advent", "hope", "prayer", "rest"])
    }
}
