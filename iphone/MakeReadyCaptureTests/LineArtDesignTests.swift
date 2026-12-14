import XCTest
@testable import MakeReady

/// line-art-editing D13, D14: each of the six line-art cover designs names its library drawing
/// and bundles a copy of it in its default box, in the design's line colour.
final class LineArtDesignTests: XCTestCase {
    func testTheSixLineArtDesignsNameTheirLibraryDrawing() {
        let expected: [CoverTheme: String] = [.summit: "mountain", .stillwaters: "waves", .pathway: "trail",
                                              .doorway: "doorway", .vine: "vine", .northstar: "star"]
        for theme in CoverTheme.catalogue {
            let art = CoverDesign.of(theme).lineArt
            XCTAssertEqual(art?.artKey, expected[theme])
            guard let item = art?.item else { continue }
            XCTAssertFalse(item.strokes.isEmpty); XCTAssertLessThanOrEqual(item.strokes.count, 64)
            XCTAssertEqual(item.rotation, 0); XCTAssertTrue((40...880).contains(Double(item.width)))
            XCTAssertEqual(item.color, CoverDesign.of(theme).lineColor)
        }
        XCTAssertEqual(CoverDesign.of(.summit).lineArt?.item.w, 212)
        XCTAssertEqual(CoverDesign.of(.summit).lineArt?.item.h, 116.3)
    }

    /// D3: a default drawing's placement copies the library's kind: waves, trail and vine are edge drawings.
    func testDefaultPlacementsCarryTheLibraryKind() {
        let expected: [CoverTheme: String] = [.summit: "object", .doorway: "object", .northstar: "object",
                                              .stillwaters: "edge", .pathway: "edge", .vine: "edge"]
        for (theme, kind) in expected { XCTAssertEqual(LineArtMapper.placement(defaultOf: theme)?.kind, kind, "\(theme)") }
    }
}
