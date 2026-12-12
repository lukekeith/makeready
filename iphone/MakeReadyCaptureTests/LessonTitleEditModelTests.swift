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
        XCTAssertEqual(m.state.errorMessage, "Couldn't save the lesson")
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

    // MARK: - lesson-cover D1, D9, D10, D11, D13

    func testSaveIsOnWhenOnlyTheToggleChanges() {
        let m = LessonTitleEditModel(stored: "Grace", rename: { _ in }, cover: nil, coverOps: .noop)
        XCTAssertFalse(m.canSave("Grace"))
        _ = m.setCover(true)
        XCTAssertTrue(m.canSave("Grace")); XCTAssertEqual(m.coverTheme, .middle)
    }

    func testTurningOffAnEditedCoverAsksFirst() {
        let edited = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: .init(activityId: "c", theme: .top, isDefault: false), coverOps: .noop)
        XCTAssertTrue(edited.setCover(false))
        let fresh = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: .init(activityId: "c", theme: .top, isDefault: true), coverOps: .noop)
        XCTAssertFalse(fresh.setCover(false))
        XCTAssertEqual(LessonTitleEditModel.removeCoverTitle, "Remove the cover sheet?")
    }

    func testSaveRunsTitleThenCoverAndRetriesOnlyWhatFailed() async {
        var calls: [String] = []
        var failCreate = true
        let ops = LessonTitleEditModel.CoverOps(
            create: { theme in calls.append("create \(theme.rawValue)"); if failCreate { throw URLError(.timedOut) } },
            setTheme: { _, _ in calls.append("theme") }, delete: { _ in calls.append("delete") })
        let m = LessonTitleEditModel(stored: "Old", rename: { calls.append("rename \($0)") }, cover: nil, coverOps: ops)
        _ = m.setCover(true); m.setTheme(.bottom)
        let first = await m.save("New")
        XCTAssertEqual(first, .failed)
        XCTAssertEqual(calls, ["rename New", "create bottom"])
        XCTAssertEqual(m.errorText, "Couldn't save the lesson")
        failCreate = false
        let second = await m.save("New")
        XCTAssertEqual(second, .saved)
        XCTAssertEqual(calls, ["rename New", "create bottom", "create bottom"])
    }

    func testATurnedOffCoverIsDeletedAndAThemeChangeIsUpdated() async {
        var calls: [String] = []
        let ops = LessonTitleEditModel.CoverOps(create: { _ in calls.append("create") },
            setTheme: { id, t in calls.append("theme \(id) \(t.rawValue)") }, delete: { calls.append("delete \($0)") })
        let a = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: .init(activityId: "c", theme: .top, isDefault: true), coverOps: ops)
        a.setTheme(.center); _ = await a.save("G")
        let b = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: .init(activityId: "c", theme: .top, isDefault: true), coverOps: ops)
        _ = b.setCover(false); _ = await b.save("G")
        XCTAssertEqual(calls, ["theme c center", "delete c"])
    }

    func testKeepLeavesAnEditedCoverOnAndRemoveTurnsItOff() {
        let m = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: .init(activityId: "c", theme: .top, isDefault: false), coverOps: .noop)
        XCTAssertTrue(m.setCover(false))
        XCTAssertTrue(m.coverOn)
        m.confirmRemoveCover()
        XCTAssertFalse(m.coverOn)
        XCTAssertTrue(m.canSave("G"))
    }
}
