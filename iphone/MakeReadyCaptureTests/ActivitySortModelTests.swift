import XCTest
@testable import MakeReady

/// activity-sort D6, D9-D12, D16, D19, D20: the working order and what a load, a save and a back mean.
@MainActor
final class ActivitySortModelTests: XCTestCase {
    private func activity(_ id: String, key: String, position: Int) -> ContentActivity {
        ContentActivity(id: id, lessonVersionId: "draft", activityKey: key, position: position, kind: "text",
                        title: "T-\(id)", document: ActivityNewContainer.textDocument(title: id), estimatedSeconds: nil)
    }

    private func cover(_ id: String, position: Int) -> ContentActivity {
        ContentActivity(id: id, lessonVersionId: "draft", activityKey: "k\(id)", position: position, kind: "cover",
                        title: ActivityDocument.coverTitle, document: ActivityDocument.cover(theme: .middle), estimatedSeconds: nil)
    }

    private func summary(_ id: String, key: String, position: Int) -> ActivitySummary {
        ActivitySummary(id: id, activityKey: key, position: position, kind: "text", title: "T-\(id)",
                        document: ActivityNewContainer.textDocument(title: id))
    }

    private func makeModel(
        draft: [ContentActivity]? = nil,
        load: ((String) async throws -> [ContentActivity])? = nil,
        reorder: @escaping @MainActor (String, [String]) async throws -> Void = { _, _ in }
    ) -> ActivitySortModel {
        let draftRows = draft ?? [activity("a", key: "ka", position: 0), activity("b", key: "kb", position: 1), activity("c", key: "kc", position: 2)]
        let ops = ActivitySortModel.Ops(
            draftActivities: { id in try await load?(id) ?? draftRows },
            reorder: reorder)
        return ActivitySortModel(lessonId: "l1",
                                 rows: [summary("pa", key: "ka", position: 0), summary("pb", key: "kb", position: 1), summary("pc", key: "kc", position: 2)],
                                 ops: ops)
    }

    func testTheGridIsStillUntilTheDraftLands() async {
        let m = makeModel()
        XCTAssertEqual(m.rows.map(\.activityKey), ["ka", "kb", "kc"])
        XCTAssertEqual([m.dragEnabled, m.saveEnabled, m.move(from: 0, to: 1)], [false, false, false])
        let outcome = await m.load()
        XCTAssertEqual(outcome, .loaded)
        XCTAssertEqual(m.rows.map(\.id), ["a", "b", "c"])
        XCTAssertEqual([m.dragEnabled, m.saveEnabled], [true, false])
    }

    func testAMoveEnablesSaveAndMovingBackDisablesIt() async {
        let m = makeModel(); _ = await m.load()
        XCTAssertTrue(m.move(from: 2, to: 0))
        XCTAssertEqual(m.rows.map(\.activityKey), ["kc", "ka", "kb"])
        XCTAssertTrue(m.saveEnabled)
        XCTAssertTrue(m.move(from: 0, to: 2))
        XCTAssertEqual(m.rows.map(\.activityKey), ["ka", "kb", "kc"])
        XCTAssertFalse(m.saveEnabled)
        XCTAssertEqual([m.move(from: 1, to: 1), m.move(from: 0, to: 3), m.move(from: -1, to: 0)], [false, false, false])
    }

    func testSaveSendsTheWholeDraftInTheNewOrder() async {
        var sent: [(String, [String])] = []
        let m = makeModel(reorder: { sent.append(($0, $1)) }); _ = await m.load()
        let untouched = await m.save()
        XCTAssertEqual(untouched, .ignored)
        m.move(from: 0, to: 2)
        let outcome = await m.save()
        XCTAssertEqual(outcome, .saved)
        XCTAssertEqual(sent.map(\.0), ["draft"])
        XCTAssertEqual(sent.first?.1, ["b", "c", "a"])
    }

    func testNothingMovesOrLeavesWhileSaving() async {
        var m: ActivitySortModel!
        m = makeModel(reorder: { _, _ in
            XCTAssertEqual([m.isSaving, m.dragEnabled, m.saveEnabled, m.move(from: 0, to: 1)], [true, false, false, false])
            XCTAssertEqual(m.backAction, .ignore)
            XCTAssertTrue(m.blocksBack)
        })
        _ = await m.load(); m.move(from: 0, to: 1)
        _ = await m.save()
        XCTAssertFalse(m.isSaving)
    }

    func testSaveFailuresKeepTheOrder() async {
        let conflict = APIHTTPError(status: 409, message: nil, details: ["code": "CONFLICT"])
        let cases: [(Error, ActivitySortModel.SaveOutcome)] = [
            (APIHTTPError(status: 400, message: nil), .changedElsewhere), (APIHTTPError(status: 404, message: nil), .changedElsewhere),
            (ActivityActionsError.notDraft, .changedElsewhere), (conflict, .failed), (APIHTTPError(status: 500, message: nil), .failed),
            (APIError.networkError(URLError(.timedOut)), .failed), (APIError.unauthorized, .signOut),
            (APIError.networkError(URLError(.cancelled)), .cancelled),
        ]
        for (error, expected) in cases {
            let m = makeModel(reorder: { _, _ in throw error }); _ = await m.load()
            m.move(from: 2, to: 0)
            let outcome = await m.save()
            XCTAssertEqual(outcome, expected, "\(error)")
            XCTAssertEqual(m.rows.map(\.activityKey), ["kc", "ka", "kb"])
            XCTAssertTrue(m.saveEnabled)
        }
    }

    func testLoadFailures() async {
        let cases: [(Error, ActivitySortModel.LoadOutcome)] = [
            (APIHTTPError(status: 404, message: nil), .gone), (APIHTTPError(status: 500, message: nil), .failed),
            (APIError.unauthorized, .signOut), (CancellationError(), .cancelled),
        ]
        for (error, expected) in cases {
            let m = makeModel(load: { _ in throw error })
            let outcome = await m.load()
            XCTAssertEqual(outcome, expected, "\(error)")
            XCTAssertFalse(m.dragEnabled)
            XCTAssertEqual(m.rows.map(\.activityKey), ["ka", "kb", "kc"])
        }
    }

    func testBackAsksOnlyWithChanges() async {
        let m = makeModel(); _ = await m.load()
        XCTAssertEqual(m.backAction, .pop)
        XCTAssertFalse(m.blocksBack)
        m.move(from: 0, to: 1)
        XCTAssertEqual(m.backAction, .confirmDiscard)
        XCTAssertTrue(m.blocksBack)
    }

    func testARetryAfterLeavingSendsNothing() async {
        let m = makeModel(reorder: { _, _ in XCTFail("sent after leaving") }); _ = await m.load()
        m.move(from: 0, to: 1)
        m.close()
        let outcome = await m.save()
        XCTAssertEqual(outcome, .ignored)
    }

    /// lesson-cover D3: Sort lists only non-cover activities and Save sends the cover first.
    func testSortHidesTheCoverAndSendsItFirst() async {
        let draft = [cover("c", position: 0), activity("a", key: "ka", position: 1), activity("b", key: "kb", position: 2)]
        var sent: [String]?
        let m = makeModel(draft: draft, reorder: { _, ids in sent = ids })
        _ = await m.load()
        XCTAssertEqual(m.rows.map(\.id), ["a", "b"])
        _ = m.move(from: 1, to: 0)
        _ = await m.save()
        XCTAssertEqual(sent, ["c", "b", "a"])
    }

    func testMoveNoteCountsFromOne() {
        XCTAssertEqual(ActivitySortModel.moveNote(from: 7, to: 1), "sort: moved 8 → 2")
    }
}
