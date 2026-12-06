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
}
