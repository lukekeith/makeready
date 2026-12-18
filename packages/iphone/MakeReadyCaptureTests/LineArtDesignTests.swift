import XCTest
@testable import MakeReady

/// line-art-editing D13, D14; theme-artwork D4, D7: each of the nine cover designs with artwork — the six
/// line-art designs, Horizon, Halo and Evergreen — names its library drawing and bundles a copy of it in its
/// default box, in the design's line colour.
final class LineArtDesignTests: XCTestCase {
    func testEveryDesignWithArtworkNamesItsLibraryDrawing() {
        let expected: [CoverTheme: String] = [.summit: "mountain", .stillwaters: "waves", .pathway: "trail", .doorway: "doorway",
                                              .vine: "vine", .northstar: "star", .horizon: "horizon", .halo: "rings",
                                              .evergreen: "plaincross",
                                              // lesson-theme-picker D21: the ten added line-art covers.
                                              .lighthouse: "lighthouse", .cairn: "cairn", .shepherd: "crook",
                                              .livingwater: "spring", .covenant: "rainbow", .dove: "dove",
                                              .lamp: "oillamp", .harvest: "wheat", .cup: "chalice", .anchor: "anchor"]
        for theme in CoverTheme.catalogue {
            let art = CoverDesign.of(theme).lineArt
            XCTAssertEqual(art?.artKey, expected[theme], theme.rawValue)
            guard let item = art?.item else { continue }
            XCTAssertFalse(item.strokes.isEmpty); XCTAssertLessThanOrEqual(item.strokes.count, 64)
            XCTAssertEqual(item.rotation, 0); XCTAssertTrue((40...880).contains(Double(item.width)), theme.rawValue)
            XCTAssertEqual(item.color, CoverDesign.of(theme).lineColor)
        }
        XCTAssertEqual(CoverDesign.of(.summit).lineArt?.item.w, 212)
        XCTAssertEqual(CoverDesign.of(.summit).lineArt?.item.h, 116.3)
        XCTAssertEqual([CoverTheme.horizon, .halo, .evergreen].map { CoverDesign.of($0).lineColor }, ["#FFCF8B", "#D9B26F", "#E8D9A8"])
        ThemeArtworkFixture.assertBox(CoverDesign.of(.horizon).lineArt?.item, x: 220.00, y: 397.47, width: 413.00)
        ThemeArtworkFixture.assertBox(CoverDesign.of(.halo).lineArt?.item, x: 389.62, y: 285.50, width: 391.63)
        ThemeArtworkFixture.assertBox(CoverDesign.of(.evergreen).lineArt?.item, x: 220.00, y: 291.09, width: 68.83)
    }

    /// D3: a default drawing's placement copies the library's kind: waves, trail and vine are edge drawings.
    func testDefaultPlacementsCarryTheLibraryKind() {
        let expected: [CoverTheme: String] = [.summit: "object", .doorway: "object", .northstar: "object",
                                              .stillwaters: "edge", .pathway: "edge", .vine: "edge"]
        for (theme, kind) in expected { XCTAssertEqual(LineArtMapper.placement(defaultOf: theme, in: .builtIn)?.kind, kind, "\(theme)") }
    }
}
