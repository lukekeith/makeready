import XCTest
@testable import MakeReady

/// write-activity D3: a write's content mapped to the write page's state (C-162 zero / C-166 filled).
@MainActor
final class WriteActivityMapperTests: XCTestCase {

    func testWriteActivityStateTrimsTitle() {
        XCTAssertEqual(WriteActivityMapper.state(WriteContent(title: "  T ", description: " D ", responseRequired: true)).title, "T")
        XCTAssertEqual(WriteActivityMapper.state(WriteContent(title: "  T ", description: " D ", responseRequired: true)).description, "D")
        XCTAssertEqual(WriteActivityMapper.state(WriteContent(title: "   ", description: "", responseRequired: true)).title, "")
    }

    /// lesson-theme-picker D44: the stored ground and `style` reach the write page's state; none draws today's page.
    func testTheStateCarriesTheGroundAndStyle() {
        let style = ActivityPageStyle(ink: "#F3EAD6", accent: "#C9A96A", font: "classic")
        let themed = WriteActivityMapper.state(.empty, ground: "#1A2E25", style: style)
        XCTAssertEqual(themed.ground, "#1A2E25")
        XCTAssertEqual(themed.style, style)
        let plain = WriteActivityMapper.state(.empty)
        XCTAssertNil(plain.ground)
        XCTAssertNil(plain.style)
    }
}
