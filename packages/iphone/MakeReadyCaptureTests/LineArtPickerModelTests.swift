import XCTest
@testable import MakeReady

/// line-art-editing D3, D11, D21, D27: the line-art picker's state — load, filter, mark.
@MainActor
final class LineArtPickerModelTests: XCTestCase {
    private let library = [
        LineArtDrawing(key: "dove", name: "Dove", kind: "object", w: 169.7, h: 212, tags: ["peace", "prayer"], strokes: []),
        LineArtDrawing(key: "waves", name: "Waves", kind: "edge", w: 212, h: 51.7, tags: ["peace"], strokes: []),
    ]

    func testThePickerLoadsFiltersAndMarks() async {
        let app = AppState(), picker = LineArtPickerModel(mode: .add)
        await picker.open(app: app, load: { false })
        XCTAssertEqual(picker.phase, .failed); XCTAssertFalse(picker.selectEnabled)
        await picker.retry(app: app, load: { app.lineArt = self.library; return true })
        XCTAssertEqual(picker.phase, .ready); XCTAssertEqual(picker.tags, ["peace", "prayer"]); XCTAssertFalse(picker.selectEnabled)
        picker.setSearch("dov"); XCTAssertEqual(picker.results.map(\.key), ["dove"])
        picker.mark("dove"); XCTAssertTrue(picker.selectEnabled)
        picker.setSearch("zzz"); XCTAssertEqual(picker.phase, .noMatch); XCTAssertEqual(picker.markedKey, "dove")
        picker.setSearch(""); picker.toggleTag("prayer"); XCTAssertEqual(picker.results.map(\.key), ["dove"])
        picker.toggleTag("prayer"); XCTAssertNil(picker.activeTag); XCTAssertEqual(picker.markedDrawing?.key, "dove")
        let gone = LineArtPickerModel(mode: .swap(id: "a1", artKey: "deleted-from-library"))   // D3: the page keeps its copy
        await gone.open(app: app, load: { true })
        XCTAssertNil(gone.markedDrawing); XCTAssertFalse(gone.selectEnabled)
    }
}
