import XCTest
@testable import MakeReady

/// line-art-editing D3, D7, D14, D20, D28, D29, F1: what a page draws from its own `content.lineArt`.
final class LineArtMapperTests: XCTestCase {
    private func cover(_ theme: String, lineArt: JSONValue? = nil) -> ActivityDocument {
        var raw = ActivityDocument.cover().raw
        raw[path: ["content", "theme"]] = .string(theme)
        if let lineArt { raw[path: ["content", "lineArt"]] = lineArt }
        return ActivityDocument(raw: raw)
    }
    private let dove = LineArtDrawing(key: "dove", name: "Dove", kind: "object", w: 169.7, h: 212, tags: [],
                                      strokes: [LineArtStroke(d: "M0,0", tone: 2, opacity: 0.5, dash: nil, fill: nil)])

    func testAbsentDrawsTheDesignDefaultAndEmptyDrawsNone() {
        let implicit = LineArtMapper.items(for: cover("summit"), in: .builtIn)
        XCTAssertEqual(implicit.count, 1)
        XCTAssertEqual(implicit.first?.strokes, CoverDesign.of(.summit).lineArt?.item.strokes)
        XCTAssertTrue(LineArtMapper.items(for: cover("summit", lineArt: .array([])), in: .builtIn).isEmpty)
    }

    func testEntriesDrawAsStoredAndOnlyOnCoversAndTextPages() {
        var doc = LineArtDocument.placing(dove, in: cover("summit"), center: CGPoint(x: 100, y: 200), color: "#112233")!.document
        doc = LineArtDocument.placing(dove, in: doc, center: CGPoint(x: 300, y: 400), color: "#FFFFFF")!.document
        let items = LineArtMapper.items(for: doc, in: .builtIn)
        XCTAssertEqual(items.map(\.center), [CGPoint(x: 100, y: 200), CGPoint(x: 300, y: 400)])
        XCTAssertEqual(items.map(\.color), ["#112233", "#FFFFFF"])
        XCTAssertEqual(items.first?.width, 200); XCTAssertEqual(items.first?.name, "Dove"); XCTAssertEqual(items.first?.strokes.first?.tone, 2)
        let text = LineArtDocument.placing(dove, in: ActivityDocumentFixture.text(objectText: "Hi"), center: .zero, color: "#FFFFFF")!.document
        XCTAssertEqual(LineArtMapper.items(for: text, in: .builtIn).count, 1); XCTAssertTrue(LineArtMapper.items(for: ActivityDocumentFixture.text(objectText: "Hi"), in: .builtIn).isEmpty)
        // theme-artwork D8: a Bible page the app reads as flow draws its entry (it supersedes line-art-editing D28 there).
        var bible = text.raw; bible[path: ["kind"]] = .string("bible")
        XCTAssertNotNil(ActivityDocument(raw: bible).flow)
        XCTAssertEqual(LineArtMapper.items(for: ActivityDocument(raw: bible), in: .builtIn).count, 1)
        var video = text.raw; video[path: ["kind"]] = .string("video")
        XCTAssertTrue(LineArtMapper.items(for: ActivityDocument(raw: video), in: .builtIn).isEmpty)   // D28: no other kind
    }

    func testTheCoverStateCarriesTheItemsAndThumbnailsRenderAgain() {
        guard case .cover(let content) = cover("vine").renderable, case .cover(let none) = cover("vine", lineArt: .array([])).renderable else { return XCTFail("not a cover") }
        XCTAssertEqual(ActivityViewerMapper.coverState(content, lessonTitle: "G", day: 1, mode: .player, catalogue: .builtIn).lineArt.count, 1)
        XCTAssertTrue(ActivityViewerMapper.coverState(none, lessonTitle: "G", day: 1, mode: .thumbnail, catalogue: .builtIn).lineArt.isEmpty)
        XCTAssertEqual(ActivityThumbnail.renderVersion, 12)
    }
}
