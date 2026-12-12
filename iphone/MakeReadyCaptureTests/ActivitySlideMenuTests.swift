import XCTest
@testable import MakeReady

/// activity-slide-menu (owner 2026-11-09): Duplicate lands right after the original; Delete removes the draft's
/// activity with the slide's key; both act on the draft.
@MainActor
final class ActivitySlideMenuTests: XCTestCase {
    private func activity(_ id: String, key: String, position: Int) -> ContentActivity {
        ContentActivity(id: id, lessonVersionId: "draft", activityKey: key, position: position, kind: "text",
                        title: "T-\(id)", document: ActivityNewContainer.textDocument(title: id), estimatedSeconds: nil)
    }

    private func summary(_ id: String, kind: String) -> ActivitySummary {
        ActivitySummary(id: id, activityKey: "k\(id)", position: 0, kind: kind, title: "T",
                        document: kind == "cover" ? ActivityDocument.cover(theme: .middle) : ActivityNewContainer.textDocument(title: id))
    }

    private func coverSummary() -> ActivitySummary { summary("c", kind: "cover") }

    /// lesson-cover D3: the cover is never duplicated, and the order helper keeps it first.
    func testACoverOffersNoDuplicate() {
        XCTAssertEqual(ActivitySlideMenu.rows(for: coverSummary()).map(\.label), ["Edit activity", "Delete activity"])
    }

    func testCoverFirstMovesTheCoverToTheFront() {
        XCTAssertEqual(ActivityOrder.coverFirst(["a", "c", "b"], coverId: "c"), ["c", "a", "b"])
        XCTAssertEqual(ActivityOrder.coverFirst(["a", "b"], coverId: nil), ["a", "b"])
    }

    func testTheMenuOffersEditDuplicateDelete() {
        XCTAssertEqual(ActivitySlideMenu.rows(for: summary("t", kind: "text")).map(\.label), ["Edit activity", "Duplicate activity", "Delete activity"])
        XCTAssertEqual(ActivitySlideMenu.deleteConfirmTitle, "Delete activity?")
    }

    func testOrderPlacesTheCopyRightAfterTheOriginal() {
        XCTAssertEqual(ActivitySlideMenu.order(["a", "b", "c", "n"], placing: "n", after: "b"), ["a", "b", "n", "c"])
        XCTAssertEqual(ActivitySlideMenu.order(["a", "n"], placing: "n", after: "zz"), ["a", "n"])
    }

    func testDuplicateCopiesTheDraftActivityAndPlacesItAfterTheOriginal() async throws {
        let draft = [activity("a", key: "ka", position: 0), activity("b", key: "kb", position: 1), activity("c", key: "kc", position: 2)]
        var created: (version: String, kind: String, title: String)?
        var reordered: [String]?
        let ops = ActivitySlideMenu.Ops(
            draftActivities: { _ in draft },
            create: { version, kind, title, _ in created = (version, kind, title); return "n" },
            reorder: { _, ids in reordered = ids },
            delete: { _ in XCTFail("no delete") })
        try await ActivitySlideMenu.duplicate(activityKey: "kb", lessonId: "l1", ops: ops)
        XCTAssertEqual(created?.version, "draft")
        XCTAssertEqual(created?.title, "T-b")
        XCTAssertEqual(reordered, ["a", "b", "n", "c"])
    }

    func testDeleteRemovesTheDraftActivityWithTheSlidesKey() async throws {
        let draft = [activity("a", key: "ka", position: 0), activity("b", key: "kb", position: 1)]
        var deleted: [String] = []
        let ops = ActivitySlideMenu.Ops(
            draftActivities: { _ in draft },
            create: { _, _, _, _ in XCTFail("no create"); return "" },
            reorder: { _, _ in XCTFail("no reorder") },
            delete: { deleted.append($0) })
        try await ActivitySlideMenu.delete(activityKey: "kb", lessonId: "l1", ops: ops)
        XCTAssertEqual(deleted, ["b"])
    }

    func testAMissingActivityThrows() async {
        let ops = ActivitySlideMenu.Ops(draftActivities: { _ in [] }, create: { _, _, _, _ in "" },
                                       reorder: { _, _ in }, delete: { _ in })
        do {
            try await ActivitySlideMenu.delete(activityKey: "kz", lessonId: "l1", ops: ops)
            XCTFail("expected a throw")
        } catch {}
    }

    private func pollSummary(responseCount: Int) -> ActivitySummary {
        ActivitySummary(id: "p", activityKey: "pk", position: 0, kind: "poll", title: "Poll",
                        document: ActivityNewContainer.pollDocument(), responseCount: responseCount)
    }

    /// D10: an answered poll's delete confirm names how many members answered.
    func testAnsweredPollConfirmNamesTheCount() {
        XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: pollSummary(responseCount: 14)).message, "14 members answered this poll. Deleting it removes their answers.")
        XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: pollSummary(responseCount: 1)).message, "1 member answered this poll. Deleting it removes their answers.")
        XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: pollSummary(responseCount: 14)).action.label, "Delete")
        XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: pollSummary(responseCount: 14)).title, ActivitySlideMenu.deleteConfirmTitle)
        XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: pollSummary(responseCount: 0)).message, ActivitySlideMenu.deleteConfirmMessage)
        XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: pollSummary(responseCount: 0)).action.label, ActivitySlideMenu.deleteConfirmAction.label)
    }

    private func writeSummary(responseCount: Int) -> ActivitySummary {
        ActivitySummary(id: "w", activityKey: "wk", position: 0, kind: "write", title: "Write",
                        document: .write(WriteContent(title: "T"), background: "#FFFFFF"), responseCount: responseCount)
    }

    /// D7: an answered write's delete confirm names how many members wrote a response.
    func testAnsweredWriteConfirmNamesTheCount() {
        XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: writeSummary(responseCount: 14)).message, "14 members wrote a response. Deleting it removes their responses.")
        XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: writeSummary(responseCount: 1)).message, "1 member wrote a response. Deleting it removes their responses.")
        XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: writeSummary(responseCount: 14)).action.label, "Delete")
        XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: writeSummary(responseCount: 0)).message, ActivitySlideMenu.deleteConfirmMessage)
        XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: pollSummary(responseCount: 2)).message, "2 members answered this poll. Deleting it removes their answers.")
    }

    /// lesson-cover D10: a cover's delete asks to remove the cover sheet, with Remove / Keep.
    func testCoverDeleteConfirmAsksToRemoveTheCoverSheet() {
        let confirm = ActivitySlideMenu.deleteConfirm(for: coverSummary())
        XCTAssertEqual(confirm.title, "Remove the cover sheet?")
        XCTAssertEqual(confirm.message, "Its subtitle and background will be lost.")
        XCTAssertEqual(confirm.action.label, "Remove")
        XCTAssertEqual(confirm.cancelLabel, "Keep")
        XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: pollSummary(responseCount: 0)).cancelLabel, "Cancel")
    }
}
