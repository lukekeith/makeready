import XCTest
@testable import MakeReady

final class TextThemeEngineTests: XCTestCase {
    func testTierThresholds() {
        XCTAssertEqual(TextThemeEngine.tier(forCount: 0), .short)
        XCTAssertEqual(TextThemeEngine.tier(forCount: 120), .short)
        XCTAssertEqual(TextThemeEngine.tier(forCount: 121), .medium)
        XCTAssertEqual(TextThemeEngine.tier(forCount: 350), .medium)
        XCTAssertEqual(TextThemeEngine.tier(forCount: 351), .long)
    }

    func testCharacterCount() {
        XCTAssertEqual(TextThemeEngine.characterCount(["  ab \n", "c\r\nd"]), 5)
    }

    func testResolvedPerTier() {
        let k: CGFloat = 440 / 393
        let flat: (String, String, Int, CGFloat, CGFloat, CGFloat) -> CGFloat = { _, _, _, _, _, _ in 40 }
        let paper = TextThemeEngine.resolve(theme: TextTheme.named("paper")!, texts: ["Short"], overrides: [[]], current: [nil], measure: flat)
        XCTAssertEqual(paper.tier, .short); XCTAssertEqual(paper.verticalAnchor, "center")
        XCTAssertEqual(paper.objects[0].size, 32 * k, accuracy: 0.01); XCTAssertEqual(paper.objects[0].alignment, "center")
        XCTAssertEqual(paper.objects[0].weight, 700); XCTAssertEqual(paper.objects[0].transform.x, 220, accuracy: 0.01)
        let long = String(repeating: "a", count: 400)
        let midnight = TextThemeEngine.resolve(theme: TextTheme.named("midnight")!, texts: [long], overrides: [[]], current: [nil], measure: flat)
        XCTAssertEqual(midnight.tier, .long); XCTAssertEqual(midnight.verticalAnchor, "top")
        XCTAssertEqual(midnight.objects[0].transform.y, TextTheme.named("midnight")!.zone.minY + 20, accuracy: 0.01)
        let glass = TextThemeEngine.resolve(theme: TextTheme.named("glass")!, texts: ["Short"], overrides: [[]], current: [nil], measure: flat)
        XCTAssertEqual(glass.objects[0].transform.width, TextTheme.named("glass")!.zone.width - 44 * k, accuracy: 0.01)
        let two = TextThemeEngine.resolve(theme: TextTheme.named("paper")!, texts: ["One", "Two"], overrides: [[], []], current: [nil, nil], measure: flat)
        XCTAssertEqual(two.objects[1].transform.y - two.objects[0].transform.y, 40 + 12 * k, accuracy: 0.01)
    }

    func testOverflowStepsDown() {
        let paper = TextTheme.named("paper")!
        let tall: (String, String, Int, CGFloat, CGFloat, CGFloat) -> CGFloat = { _, _, _, size, _, _ in size > 30 ? 2000 : 40 }
        let r = TextThemeEngine.resolve(theme: paper, texts: ["Line one\nLine two"], overrides: [[]], current: [nil], measure: tall)
        XCTAssertEqual(r.tier, .medium)
    }

    func testSizeOverridePins() {
        let cur = TextThemeEngine.Resolved.Style(font: "serif", weight: 700, size: 50, color: "#2A2620", alignment: "center")
        let r = TextThemeEngine.resolve(theme: TextTheme.named("paper")!, texts: [String(repeating: "a", count: 400)],
                                        overrides: [["size"]], current: [cur], measure: { _, _, _, _, _, _ in 40 })
        XCTAssertEqual(r.objects[0].size, 50); XCTAssertEqual(r.objects[0].alignment, "left")
    }

    func testSnapWeight() {
        XCTAssertEqual([400, 500, 600, 700, 800].map(TextThemeEngine.snapWeight), [400, 500, 700, 700, 700])
    }
}
