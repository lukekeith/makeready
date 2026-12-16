import XCTest
@testable import MakeReady

/// line-art-editing D10, D12: the colour page that opens first, from the design's or theme's own colours.
final class LineArtPaletteTests: XCTestCase {
    func testTheFirstSwatchPageIsTheDesignsOwnColours() throws {
        let summit = LineArtPalette.coverPage(.summit, in: .builtIn)
        XCTAssertEqual(summit.first, CoverDesign.of(.summit).lineColor?.uppercased())
        // Summit's date-line colour is its line colour, so de-duplication keeps it first; title then subtitle follow.
        let order = ["#FFFFFF", "#D7E0EA"].compactMap { summit.firstIndex(of: $0) }
        XCTAssertEqual(order.count, 2); XCTAssertEqual(order, order.sorted())
        XCTAssertEqual(summit.filter { $0 == "#E8D9A8" }.count, 1)
        XCTAssertTrue(summit.contains("#1C2A4A")); XCTAssertTrue(summit.contains("#000000"))
        let theme = try XCTUnwrap(TextTheme.named("sage"))
        let page = try XCTUnwrap(LineArtPalette.textPage(themeId: "sage", in: .builtIn))
        XCTAssertEqual(page.first, theme.ink.uppercased()); XCTAssertTrue(page.contains(theme.accent.uppercased()))
        XCTAssertNil(LineArtPalette.textPage(themeId: nil, in: .builtIn)); XCTAssertNil(LineArtPalette.textPage(themeId: "not-a-theme", in: .builtIn))
        XCTAssertEqual(LineArtPalette.defaultColor(for: ActivityDocumentFixture.text(objectText: "Hi"), in: .builtIn), "#FFFFFF")
        XCTAssertEqual(LineArtPalette.defaultColor(for: ActivityDocumentFixture.text(objectText: "Hi", themeId: "sage"), in: .builtIn), theme.ink.uppercased())
    }

    private func page(_ id: String) throws -> [String] { try XCTUnwrap(LineArtPalette.textPage(themeId: id, in: .builtIn)) }

    func testATextThemePageHoldsInkAccentDecorationAndBackgroundColoursInOrder() throws {
        // panel decoration + solid background; white ink is already there, so only black pads
        XCTAssertEqual(try page("slate"), ["#FFFFFF", "#9FB4FF", "#363C46", "#2B3038", "#000000"])
        // split decoration over a photo (no background colour); both fillers pad
        XCTAssertEqual(try page("meadow"), ["#F3EAD6", "#C9A96A", "#13261A", "#FFFFFF", "#000000"])
        // gradient: ink = accent de-duplicates, a blob equal to the base de-duplicates
        XCTAssertEqual(try page("dawn"), ["#3A1420", "#FDA4AF", "#FFD6A5", "#C084FC", "#FFFFFF", "#000000"])
        // tint background contributes its wash colour; a colourless decoration adds nothing
        XCTAssertEqual(try page("violethour"), ["#FFFFFF", "#D9D2FF", "#34228C", "#000000"])
    }

    func testAPageIsCutToNineAndOnlyPaddedWhileUnderNine() {
        let twelve = (1...12).map { String(format: "#%02Xaaaa", $0 * 10) }
        XCTAssertEqual(LineArtPalette.page(twelve), twelve.prefix(9).map { $0.uppercased() })
        let eight = Array(twelve.prefix(8))
        XCTAssertEqual(LineArtPalette.page(eight), eight.map { $0.uppercased() } + ["#FFFFFF"])
        XCTAssertEqual(LineArtPalette.page(["#ffffff", "#FFFFFF"]), ["#FFFFFF", "#000000"])
    }
}
