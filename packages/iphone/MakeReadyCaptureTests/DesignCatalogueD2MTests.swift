import XCTest
@testable import MakeReady

/// member-preview D11: the d2m-built readers take their behaviour from catalogue data, and an unknown cover id draws as `middle`.
final class DesignCatalogueD2MTests: XCTestCase {
    func testTextThemeDecodesWithBehaviourAsData() throws {
        let t = try JSONDecoder().decode(TextTheme.self, from: #"{"id":"x","textCase":"upper","lineHeight":1.4,"decorations":[]}"#.data(using: .utf8)!)
        XCTAssertEqual(t.textCase(.short), .upper); XCTAssertEqual(t.lineHeight(.short), 1.4)
    }

    func testCoverPageUnknownDesignDrawsMiddle() {
        let unknown = CoverDesign.resolve(id: "nope", in: .builtIn)
        let middle = CoverDesign.resolve(id: "middle", in: .builtIn)
        XCTAssertEqual(unknown.family, middle.family)
        XCTAssertEqual(unknown.starterStockId, middle.starterStockId)
        XCTAssertEqual(unknown.solidColor, middle.solidColor)
        XCTAssertEqual(unknown.slot(.title).size, middle.slot(.title).size)
        XCTAssertEqual(unknown.slot(.title).anchor, middle.slot(.title).anchor)
        XCTAssertEqual(unknown.slot(.eyebrow).font, middle.slot(.eyebrow).font)
    }

    /// D11: a known family whose only unknown value is a line-art key draws without the drawing, not as `middle`.
    func testServedCoverWithUnknownArtKeyDrawsWithoutTheDrawing() throws {
        var entry = try XCTUnwrap(DesignCatalogue.builtIn.coverDesigns.first { $0.lineArt != nil && $0.id != "middle" })
        let builtIn = CoverDesign.resolve(id: entry.id, in: .builtIn)
        entry.id = "served"
        entry.lineArt?.artKey = "no-such-art"
        var served = DesignCatalogue.builtIn
        served.coverDesigns.append(entry)
        let design = CoverDesign.resolve(id: "served", in: served)
        XCTAssertNil(design.lineArt)
        XCTAssertEqual(design.family, builtIn.family)
        XCTAssertEqual(design.starterStockId, builtIn.starterStockId)
        XCTAssertEqual(design.slot(.title).size, builtIn.slot(.title).size)
        XCTAssertNotNil(builtIn.lineArt)
    }
}
