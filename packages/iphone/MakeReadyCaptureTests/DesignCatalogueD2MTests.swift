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
}
