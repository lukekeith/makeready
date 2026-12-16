import XCTest
@testable import MakeReady

/// line-art-editing D3, D14, D22, F2: a page's `content.lineArt` — read, written and kept by code that does not know it.
final class LineArtModelTests: XCTestCase {
    private func placement(_ id: String = "a1") -> LineArtPlacement {
        LineArtPlacement(id: id, artKey: "dove", name: "Dove", kind: "object", w: 169.7, h: 212,
                         strokes: [LineArtStroke(d: "M0,0 L1,1", tone: nil, opacity: nil, dash: nil, fill: nil),
                                   LineArtStroke(d: "M2,2", tone: 3, opacity: 0.4, dash: [4, 6], fill: true)],
                         color: "#F6CB61", tones: nil, x: 220, y: 300, width: 200, rotation: -12.5)
    }

    /// A one-object text page, the shape the editor writes.
    private func textDocument(objectText: String) -> ActivityDocument {
        let object: JSONValue = .object([
            "id": .string("o1"), "text": .string(objectText), "font": .string("sans"), "weight": .number(400),
            "size": .number(16), "lineHeight": .number(1.2), "color": .string("#FFFFFF"), "alignment": .string("left"),
            "transform": .object(["x": .number(220), "y": .number(300), "width": .number(300), "scale": .number(1), "rotation": .number(0)]),
            "marks": .array([]), "highlights": .array([])
        ])
        return ActivityDocument(raw: .object([
            "schemaVersion": .number(1), "kind": .string("text"), "background": .object(["color": .string("#000000")]),
            "actions": .array([]),
            "content": .object(["type": .string("canvas"), "verticalAnchor": .string("center"), "objects": .array([object])])
        ]))
    }

    func testAbsentEmptyAndEntriesAreDistinguishable() {
        var doc = ActivityDocument.cover()
        XCTAssertNil(doc.lineArt)
        doc.lineArt = []
        XCTAssertEqual(doc.raw[path: ["content", "lineArt"]], .array([])); XCTAssertEqual(doc.lineArt, [])
        doc.lineArt = [placement()]
        XCTAssertEqual(doc.lineArt, [placement()])
        XCTAssertEqual(doc.raw[path: ["content", "lineArt", .index(0), "transform", "width"]], .number(200))
        XCTAssertNil(doc.raw[path: ["content", "lineArt", .index(0), "tones"]])
        doc.lineArt = nil
        XCTAssertNil(doc.raw[path: ["content", "lineArt"]])
    }

    func testWritingKeepsUnknownKeysAndSkipsBrokenEntries() {
        var raw = ActivityDocument.cover().raw
        var first = placement().json
        first[path: ["glow"]] = .string("soft"); first[path: ["transform", "skew"]] = .number(1)
        raw[path: ["content", "lineArt"]] = .array([first, .object(["id": .string("broken")]), placement("a2").json])
        var doc = ActivityDocument(raw: raw)
        XCTAssertEqual(doc.lineArt?.map(\.id), ["a1", "a2"])
        var moved = placement(); moved.x = 100
        doc.lineArt = [moved, placement("a2")]
        XCTAssertEqual(doc.raw[path: ["content", "lineArt", .index(0), "glow"]], .string("soft"))
        XCTAssertEqual(doc.raw[path: ["content", "lineArt", .index(0), "transform", "skew"]], .number(1))
        XCTAssertEqual(doc.raw[path: ["content", "lineArt", .index(0), "transform", "x"]], .number(100))
    }

    @MainActor func testCodeThatDoesNotKnowTheFieldKeepsItByteForByte() throws {
        var entry = placement().json; entry[path: ["future"]] = .object(["a": .number(1)])
        var coverRaw = ActivityDocument.cover().raw; coverRaw[path: ["content", "lineArt"]] = .array([entry])
        let model = CoverEditModel(document: ActivityDocument(raw: coverRaw), lessonTitle: "G", catalogue: .builtIn)
        model.applyDesign(.band, starterMediaId: "m1"); model.setSubtitle("Grace")
        XCTAssertEqual(model.document.raw[path: ["content", "lineArt"]], .array([entry]))

        var textRaw = textDocument(objectText: "Hi").raw; textRaw[path: ["content", "lineArt"]] = .array([entry])
        var text = ActivitiesEditorMapper.apply(.init(index: 0, text: "Hello"), to: ActivityDocument(raw: textRaw), in: .builtIn)
        text = TextThemeDocument.apply(try XCTUnwrap(TextTheme.catalogue.first), to: text, stock: [], in: .builtIn)
        text = TextThemeDocument.blankSlate(text, in: .builtIn)
        let decoded = try JSONDecoder().decode(ActivityDocument.self, from: JSONEncoder().encode(text))
        XCTAssertEqual(decoded.raw[path: ["content", "lineArt"]], .array([entry]))
    }
}
