import XCTest
@testable import MakeReady

/// lesson-polish D8, D14: the Edit lesson page's state, its Save rule and what a save means.
@MainActor
final class LessonTitleEditModelTests: XCTestCase {
    func testThePageShowsTheStoredTitle() {
        let s = LessonTitleEditModel(stored: "Day 2", rename: { _ in }).state
        XCTAssertEqual([s.title, s.label, s.text, s.description, s.errorMessage], ["Edit lesson", "Title", "Day 2", "", ""])
        XCTAssertEqual(s.maxLength, 200)
        XCTAssertFalse(s.showsAISuggestions)
        XCTAssertEqual(LessonTitleEditModel(stored: nil, rename: { _ in }).state.text, "")
    }

    func testSaveNeedsANewNonBlankTitle() {
        let m = LessonTitleEditModel(stored: "Grace", rename: { _ in })
        XCTAssertEqual(["", "  ", "Grace", " Grace ", "Mercy"].map(m.canSave), [false, false, false, false, true])
    }

    func testASaveSendsTheTrimmedTitle() async {
        var sent: [String] = []
        let m = LessonTitleEditModel(stored: "Day 1", rename: { sent.append($0) })
        let blank = await m.save("  "), saved = await m.save(" Grace ")
        XCTAssertEqual([blank, saved], [.ignored, .saved])
        XCTAssertEqual(sent, ["Grace"])
        XCTAssertFalse(m.isSaving)
    }

    func testASecondSaveWhileSavingIsIgnored() async {
        var model: LessonTitleEditModel!
        var second: LessonTitleEditModel.Outcome?
        var savingShown = false
        model = LessonTitleEditModel(stored: "Day 1", rename: { _ in
            savingShown = model.state.saving
            second = await model.save("Mercy")
        })
        let first = await model.save("Grace")
        XCTAssertEqual([first, second], [.saved, .ignored])
        XCTAssertTrue(savingShown)
    }

    func testAFailureShowsTheLineAndTheNextSaveClearsIt() async {
        var error: Error? = APIHTTPError(status: 500, message: nil)
        let m = LessonTitleEditModel(stored: "Day 1", rename: { _ in if let error { throw error } })
        let failed = await m.save("Grace")
        XCTAssertEqual(failed, .failed)
        XCTAssertEqual(m.state.errorMessage, "Couldn't save the title")
        error = nil
        let saved = await m.save("Grace")
        XCTAssertEqual(saved, .saved)
        XCTAssertEqual(m.errorText, "")
    }

    func testOtherErrorsShowNoLine() async {
        let cases: [(Error, LessonTitleEditModel.Outcome)] = [
            (APIHTTPError(status: 404, message: nil), .gone), (APIError.unauthorized, .signOut), (CancellationError(), .cancelled)
        ]
        for (error, expected) in cases {
            let m = LessonTitleEditModel(stored: "Day 1", rename: { _ in throw error })
            let outcome = await m.save("Grace")
            XCTAssertEqual(outcome, expected)
            XCTAssertEqual(m.errorText, "")
        }
        XCTAssertEqual(LessonTitleEditModel.goneMessage, "This lesson is no longer available")
    }
}
