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

    func testSingleChoiceAndDescription() {
        let s = PollActivityMapper.state(PollContent(question: "Q", description: "D", options: [.init(id: "a", label: "A")]))
        XCTAssertEqual(s.choice, "one")
        XCTAssertEqual(s.description, "D")
    }
}
