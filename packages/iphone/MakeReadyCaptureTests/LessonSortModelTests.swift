import XCTest
@testable import MakeReady

/// lesson-sort D1, D4, D7-D10, D12, D13, D17, D19, D20: the working order and what a load, a save, a back
/// and the overlay's steps mean.
@MainActor
final class LessonSortModelTests: XCTestCase {
    /// A lesson with `activities` text activities, positions 1...n, stored in reverse.
    private func lesson(_ id: String, position: Int, activities: Int) -> Lesson {
        let document = ##"{"schemaVersion":1,"kind":"text","background":{"color":"#0E4A4D"},"content":{"type":"canvas","verticalAnchor":"center","objects":[]},"actions":[]}"##
        let stored = (1...max(activities, 1)).reversed().filter { $0 <= activities }.map { n in
            ##"{"id":"\##(id)-a\##(n)","activityKey":"\##(id)-k\##(n)","position":\##(n),"kind":"text","title":"T\##(n)","document":\##(document)}"##
        }
        let json = ##"{"id":"\##(id)","position":\##(position),"title":"Lesson \##(id)","activities":[\##(stored.joined(separator: ","))],"createdAt":"2026-12-01T00:00:00.000Z","updatedAt":"2026-12-01T00:00:00.000Z"}"##
        return try! JSONDecoder.apiDecoder.decode(Lesson.self, from: Data(json.utf8))
    }

    private func standard() -> [Lesson] {
        [lesson("l1", position: 1, activities: 2), lesson("l2", position: 2, activities: 0), lesson("l3", position: 3, activities: 3)]
    }

    private func makeModel(
        load: (@MainActor (String) async throws -> [Lesson])? = nil,
        reorder: @escaping @MainActor (String, [String]) async throws -> Void = { _, _ in }
    ) -> LessonSortModel {
        let all = standard()
        let ops = LessonSortModel.Ops(load: { id in try await load?(id) ?? all }, reorder: reorder)
        return LessonSortModel(programId: "p1", lessons: all, ops: ops)
    }

    private func ids(_ m: LessonSortModel) -> [String] { m.lessons.map(\.id) }

    func testTheGridIsStillUntilTheLoadLands() async {
        let m = makeModel(load: { _ in [self.lesson("l3", position: 1, activities: 3), self.lesson("l1", position: 2, activities: 2)] })
        XCTAssertEqual([m.dragEnabled, m.saveEnabled, m.move(from: 0, to: 1), m.openPreview(at: 0)], [false, false, false, true])
        let outcome = await m.load()
        XCTAssertEqual(outcome, .loaded)
        XCTAssertEqual(ids(m), ["l3", "l1"])
        XCTAssertEqual([m.dragEnabled, m.saveEnabled, m.hasChanges], [true, false, false])
        XCTAssertEqual(m.previewIndex, 1)   // still l1
    }

    func testALoadUnderAnOpenPreviewClampsItsPage() async {
        let m = makeModel(load: { _ in [self.lesson("l1", position: 1, activities: 2), self.lesson("l3", position: 2, activities: 1)] })
        m.openPreview(at: 2)
        m.showPage(2)
        XCTAssertEqual(m.previewPage, 2)
        _ = await m.load()
        XCTAssertEqual([m.previewIndex, m.previewPage], [1, 0])   // still l3, on its only page
    }

    func testALoadThatDropsThePreviewedLessonClosesThePreview() async {
        let m = makeModel(load: { _ in [self.lesson("l1", position: 1, activities: 2), self.lesson("l2", position: 2, activities: 0)] })
        m.openPreview(at: 2)
        let outcome = await m.load()
        XCTAssertEqual(outcome, .loaded)
        XCTAssertNil(m.previewIndex)
    }

    func testALoadAfterCloseIsIgnored() async {
        let m = makeModel()
        m.close()
        let outcome = await m.load()
        XCTAssertEqual(outcome, .ignored)
        XCTAssertFalse(m.dragEnabled)
    }

    func testAMoveEnablesSaveAndMovingBackDisablesIt() async {
        let m = makeModel(); _ = await m.load()
        XCTAssertTrue(m.move(from: 1, to: 0))
        XCTAssertEqual(ids(m), ["l2", "l1", "l3"])
        XCTAssertTrue(m.saveEnabled)
        XCTAssertTrue(m.move(from: 0, to: 1))
        XCTAssertFalse(m.saveEnabled)
        XCTAssertEqual([m.move(from: 1, to: 1), m.move(from: 0, to: 3)], [false, false])
    }

    func testSaveSendsEveryLessonInTheNewOrder() async {
        var sent: [(String, [String])] = []
        var m: LessonSortModel!
        m = makeModel(reorder: { program, ids in
            sent.append((program, ids))
            XCTAssertEqual([m.isSaving, m.dragEnabled, m.move(from: 0, to: 1), m.openPreview(at: 0)], [true, false, false, false])
            XCTAssertEqual([m.backAction, m.swipeAction], [.ignore, .ignore])
        })
        _ = await m.load()
        let untouched = await m.save()
        XCTAssertEqual(untouched, .ignored)
        m.move(from: 2, to: 0)
        let outcome = await m.save()
        XCTAssertEqual(outcome, .saved)
        XCTAssertEqual(sent.map(\.0), ["p1"])
        XCTAssertEqual(sent.first?.1, ["l3", "l1", "l2"])
    }

    func testFailuresAreSortedAndKeepTheOrder() async {
        let cases: [(Error, LessonSortModel.SaveOutcome, LessonSortModel.LoadOutcome)] = [
            (APIHTTPError(status: 400, message: nil), .changedElsewhere, .failed), (APIHTTPError(status: 404, message: nil), .changedElsewhere, .gone),
            (APIHTTPError(status: 500, message: nil), .failed, .failed), (APIError.unauthorized, .signOut, .signOut),
            (APIError.networkError(URLError(.cancelled)), .cancelled, .cancelled),
        ]
        for (error, saved, loaded) in cases {
            let m = makeModel(reorder: { _, _ in throw error }); _ = await m.load(); m.move(from: 2, to: 0)
            let saveOutcome = await m.save()
            XCTAssertEqual(saveOutcome, saved, "\(error)")
            XCTAssertEqual(ids(m), ["l3", "l1", "l2"])
            XCTAssertTrue(m.saveEnabled)
            let n = makeModel(load: { _ in throw error }); n.openPreview(at: 0)
            let loadOutcome = await n.load()
            XCTAssertEqual(loadOutcome, loaded, "\(error)")
            XCTAssertFalse(n.dragEnabled)
            XCTAssertEqual(n.previewIndex == nil, loaded == .gone)
        }
    }

    func testBackAsksWithChangesAndTheSwipeRestsUnderThePreview() async {
        let m = makeModel(reorder: { _, _ in XCTFail("sent after leaving") }); _ = await m.load()
        XCTAssertEqual([m.backAction, m.swipeAction], [.pop, .pop])
        m.openPreview(at: 0)
        XCTAssertEqual(m.swipeAction, .ignore)
        m.closePreview(); m.move(from: 0, to: 1)
        XCTAssertEqual([m.backAction, m.swipeAction], [.confirmDiscard, .confirmDiscard])
        m.openPreview(at: 0)
        XCTAssertEqual(m.swipeAction, .ignore)
        m.close()
        let outcome = await m.save()
        XCTAssertEqual(outcome, .ignored)
    }

    func testThePreviewStepsTheWorkingOrderAndStopsAtTheEnds() async {
        let m = makeModel(); _ = await m.load()
        m.move(from: 2, to: 0)                                  // l3, l1, l2
        XCTAssertEqual(m.previewWindow.map(\.id), [])
        m.openPreview(at: 0)
        XCTAssertFalse(m.stepLesson(by: -1))
        m.showPage(2); XCTAssertEqual(m.previewPage, 2)
        m.showPage(9); XCTAssertEqual(m.previewPage, 2)
        XCTAssertTrue(m.stepLesson(by: 1))
        XCTAssertEqual([m.previewIndex, m.previewPage], [1, 0])
        XCTAssertEqual(m.previewWindow.map(\.id), ["l1", "l2", "l3"])   // showing, next, previous
        XCTAssertTrue(m.stepLesson(by: 1))
        m.showPage(1); XCTAssertEqual(m.previewPage, 0)         // l2 is empty
        XCTAssertFalse(m.stepLesson(by: 1))
        XCTAssertEqual(ids(m), ["l3", "l1", "l2"])
        m.closePreview(); XCTAssertNil(m.previewIndex)
    }

    func testPagesFollowPositionAndNotesCountFromOne() {
        XCTAssertEqual(LessonSortModel.pages(of: lesson("l1", position: 1, activities: 3)).map(\.position), [1, 2, 3])
        XCTAssertEqual(LessonSortModel.moveNote(from: 6, to: 1), "lesson sort: moved 7 → 2")
        XCTAssertEqual(LessonSortModel.stepNote(from: 2, to: 3), "lesson sort: preview 3 → 4")
    }
}
