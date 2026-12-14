import XCTest
@testable import MakeReady

/// line-art-editing D10, D12: the colour page that opens first, from the design's or theme's own colours.
final class LineArtPaletteTests: XCTestCase {
    func testTheFirstSwatchPageIsTheDesignsOwnColours() throws {
        let summit = LineArtPalette.coverPage(.summit)
        XCTAssertEqual(summit.first, CoverDesign.of(.summit).lineColor?.uppercased())
        // Summit's date-line colour is its line colour, so de-duplication keeps it first; title then subtitle follow.
        let order = ["#FFFFFF", "#D7E0EA"].compactMap { summit.firstIndex(of: $0) }
        XCTAssertEqual(order.count, 2); XCTAssertEqual(order, order.sorted())
        XCTAssertEqual(summit.filter { $0 == "#E8D9A8" }.count, 1)
        XCTAssertTrue(summit.contains("#1C2A4A")); XCTAssertTrue(summit.contains("#000000"))
        let theme = try XCTUnwrap(TextTheme.named("sage"))
        let page = try XCTUnwrap(LineArtPalette.textPage(themeId: "sage"))
        XCTAssertEqual(page.first, theme.ink.uppercased()); XCTAssertTrue(page.contains(theme.accent.uppercased()))
        XCTAssertNil(LineArtPalette.textPage(themeId: nil)); XCTAssertNil(LineArtPalette.textPage(themeId: "not-a-theme"))
        XCTAssertEqual(LineArtPalette.defaultColor(for: ActivityDocumentFixture.text(objectText: "Hi")), "#FFFFFF")
        XCTAssertEqual(LineArtPalette.defaultColor(for: ActivityDocumentFixture.text(objectText: "Hi", themeId: "sage")), theme.ink.uppercased())
    }
}
