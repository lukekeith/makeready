import XCTest
@testable import MakeReady

/// poll-activity D7: a poll's content mapped to the poll page's state (C-162 / C-163).
@MainActor
final class PollActivityMapperTests: XCTestCase {

    func testPollActivityStateFromContent() {
        let s = PollActivityMapper.state(PollContent(question: "Q", description: "", options: [.init(id: "a", label: "A"), .init(id: "b", label: "B")], multiple: true, responseRequired: true, showResults: true))
        XCTAssertEqual(s.question, "Q"); XCTAssertEqual(s.answers, ["A", "B"]); XCTAssertEqual(s.choice, "several")
        XCTAssertEqual(PollActivityMapper.state(.empty).answers, [])
    }

    /// lesson-theme-picker D44: the stored ground and `style` reach the poll page's state; none draws today's page.
    func testTheStateCarriesTheGroundAndStyle() {
        let style = ActivityPageStyle(ink: "#F3EAD6", accent: "#C9A96A", font: "classic")
        let themed = PollActivityMapper.state(.empty, ground: "#2D5A50", style: style)
        XCTAssertEqual(themed.ground, "#2D5A50")
        XCTAssertEqual(themed.style, style)
        let plain = PollActivityMapper.state(.empty)
        XCTAssertNil(plain.ground)
        XCTAssertNil(plain.style)
    }

    func testSingleChoiceAndDescription() {
        let s = PollActivityMapper.state(PollContent(question: "Q", description: "D", options: [.init(id: "a", label: "A")]))
        XCTAssertEqual(s.choice, "one")
        XCTAssertEqual(s.description, "D")
    }
}
