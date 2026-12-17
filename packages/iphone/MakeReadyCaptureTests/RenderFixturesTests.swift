import XCTest
@testable import MakeReady

/// member-preview D12: the native viewer measures text the way the iPhone editor canvas lays it (C-092) — the same
/// `render-fixtures.json` the web renderer passes, read from viewer-core and never bundled (D20).
final class RenderFixturesTests: XCTestCase {
    func testNativeViewerMatchesRenderFixtures() throws {
        let fixtures = try loadRenderFixtures()
        XCTAssertGreaterThan(fixtures.count, 30)
        for f in fixtures {
            for width in [375, 393, 440] {
                let m = ActivityViewerMapper.measure(document: f.document, width: CGFloat(width), catalogue: .builtIn)
                let want = try XCTUnwrap(f.expect["\(width)"], "\(f.name) @\(width)")
                XCTAssertEqual(m.lines, want.lines, "\(f.name) @\(width)")
                XCTAssertEqual(m.height, want.height, accuracy: 1, "\(f.name) @\(width)")
            }
        }
    }

    func testRenderFixturesAreNotBundled() {
        XCTAssertTrue(Bundle.allBundles.allSatisfy { $0.url(forResource: "render-fixtures", withExtension: "json") == nil })
    }

    private func loadRenderFixtures() throws -> [RenderFixture] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../viewer-core/render-fixtures.json").standardized
        return try JSONDecoder().decode([RenderFixture].self, from: Data(contentsOf: url))
    }
}

/// One row of `render-fixtures.json`: a document and the lines and content height it measures at each width.
private struct RenderFixture: Decodable {
    struct Expect: Decodable { let height: Double; let lines: Int }
    let name: String
    let document: ActivityDocument
    let expect: [String: Expect]
}
