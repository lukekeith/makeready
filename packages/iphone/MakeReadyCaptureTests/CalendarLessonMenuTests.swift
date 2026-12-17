import XCTest
@testable import MakeReady

/// calendar-lesson-edit Task 8: the calendar's lesson menu — its rows, what opens it, and what Preview and
/// Edit push once the menu has hidden (D2, D3, D5, D7, D15, D16, D21, D22, D23).
@MainActor
final class CalendarLessonMenuTests: XCTestCase {

    /// Holds `openVersion` until `release()`, and says when it was entered.
    /// On the main actor: a nested type does not inherit it, and off it `entered()` can miss the wakeup and wait forever.
    @MainActor
    final class Gate {
        private var entered: CheckedContinuation<Void, Never>?
        private var released: CheckedContinuation<Void, Never>?
        private var isEntered = false
        private var isReleased = false

        func wait() async {
            isEntered = true
            entered?.resume(); entered = nil
            if isReleased { return }
            await withCheckedContinuation { released = $0 }
        }
        func entered() async {
            if isEntered { return }
            await withCheckedContinuation { entered = $0 }
        }
        func release() {
            isReleased = true
            released?.resume(); released = nil
        }
    }

    final class Harness {
        var model: CalendarLessonMenu.Model!
        var calls: [String] = []
        var pushed: [UI2Destination] = []
        var failures = 0
    }

    override func tearDown() {
        AppState.shared.calendarWindow = nil
        super.tearDown()
    }

    private func lesson(schedule: String? = "s1", version: String? = "v1", type: String = "LESSON") -> CalendarEvent {
        CalendarEvent(id: "c1", groupId: "g1", groupName: "Tuesday Men", type: type, title: "Day 1", localDate: "2026-02-16",
                      startTime: "08:00", endTime: "09:00", isAllDay: false, timezone: nil, locationName: nil, externalUrl: nil,
                      isRecurring: false, enrollmentId: "e1", scheduledLessonId: schedule, lessonVersionId: version)
    }

    private func activity(_ id: String, position: Int, version: String) -> ContentActivity {
        ContentActivity(id: id, lessonVersionId: version, activityKey: "k-\(id)", position: position, kind: "text", title: "Text",
                        document: ActivityDocument(raw: .object([:])), estimatedSeconds: nil)
    }

    /// Rows come back out of order: `b` at 1, then `a` at 0.
    private func rows(_ version: String) -> [ContentActivity] {
        [activity("b", position: 1, version: version), activity("a", position: 0, version: version)]
    }

    private func make(activities: [ContentActivity]? = nil, gate: Gate? = nil, error: Error? = nil,
                      copyLink: @escaping @MainActor (String, @escaping @MainActor () async -> Void) async throws -> URL = { _, _ in
                          URL(string: "http://h:5190/preview/scheduled-lessons/s1")! },
                      write: @escaping (URL) -> Void = { _ in },
                      reportCopy: @escaping @MainActor (Error, @escaping () -> Void) -> Void = { _, _ in }) -> Harness {
        let h = Harness()
        let ops = CalendarLessonMenu.Ops(
            openVersion: { [unowned h] id in
                h.calls.append("open \(id)")
                await gate?.wait()
                if let error { throw error }
                return ("own", activities ?? self.rows("own"))
            },
            copyLink: copyLink)
        h.model = CalendarLessonMenu.Model(ops: ops, report: { [unowned h] _ in h.failures += 1 }, write: write, reportCopy: reportCopy)
        h.model.push = { [unowned h] in h.pushed.append($0) }
        return h
    }

    /// Opens the event, chooses the label and waits for the row to run.
    private func run(_ h: Harness, _ label: String, event: CalendarEvent? = nil) async {
        h.model.open(event ?? lesson())
        h.model.choose(label)
        await h.model.hidden()
    }

    // MARK: rows (D2, D7, D22)

    func testTheMenuHasItsFiveRowsInOrder() {
        XCTAssertEqual(CalendarLessonMenu.rows.map(\.label), ["Preview lesson", "Copy desktop link", "Edit lesson", "Reschedule lesson", "Cancel lesson"])
        XCTAssertEqual(CalendarLessonMenu.rows.map(\.glyph), ["eye", "copy", "pencil", "calendar-days", "x-circle"])
        XCTAssertTrue(CalendarLessonMenu.rows.allSatisfy { $0.enabled && $0.tone == .standard && GlyphName(rawValue: $0.glyph) != nil })
    }

    // MARK: Copy desktop link (desktop-preview D10, D11, F14)

    func testCopyWritesTheScheduledLessonLinkAndToasts() async {
        var asked: [String] = []; var written: [URL] = []; var toasts: [String] = []
        let url = URL(string: "http://h:5190/preview/scheduled-lessons/S1")!
        let t = make(copyLink: { id, _ in asked.append(id); return url }, write: { written.append($0) })
        t.model.showToast = { toasts.append($0) }
        await run(t, "Copy desktop link", event: lesson(schedule: "S1"))
        XCTAssertEqual(asked, ["S1"]); XCTAssertEqual(written, [url]); XCTAssertEqual(toasts, ["Link copied"])
        XCTAssertEqual(CalendarLessonMenu.rows.map(\.label), ["Preview lesson", "Copy desktop link", "Edit lesson", "Reschedule lesson", "Cancel lesson"])
        XCTAssertEqual(CalendarLessonMenu.rows[1].glyph, "copy")
    }

    func testACopyFailureReportsWithARetryOnTheSameLesson() async {
        var asked: [String] = []; var retry: (() -> Void)?
        let t = make(copyLink: { id, _ in asked.append(id); throw URLError(.notConnectedToInternet) }, reportCopy: { _, r in retry = r })
        await run(t, "Copy desktop link", event: lesson(schedule: "S1"))
        XCTAssertNotNil(retry)
        retry?()
        for _ in 0..<20 where asked.count < 2 { await Task.yield() }
        XCTAssertEqual(asked, ["S1", "S1"])
    }

    // MARK: what opens it (D2)

    func testOnlyAScheduledLessonOpensTheMenu() {
        for event in [nil, lesson(schedule: nil), lesson(type: "MEETING")] {
            let t = make(); t.model.open(event); XCTAssertFalse(t.model.isOpen)
        }
        let t = make(); t.model.open(lesson()); XCTAssertTrue(t.model.isOpen)
    }

    // MARK: Preview and Edit (D3, D16)

    func testPreviewPushesTheWebViewerOnTheScheduledLesson() async {   // D3
        let t = make(); await run(t, "Preview lesson")
        XCTAssertEqual(t.calls, [])
        XCTAssertEqual(t.pushed, [.lessonPreview(source: .scheduledLesson(id: "s1"))])
    }

    func testPreviewNeedsAScheduledLesson() async {
        let t = make(); await run(t, "Preview lesson", event: lesson(schedule: nil))
        XCTAssertTrue(t.pushed.isEmpty)
    }

    func testEditPushesTheEditorPinnedToTheReturnedVersion() async {
        let t = make(); await run(t, "Edit lesson")
        XCTAssertEqual(t.calls, ["open s1"])
        XCTAssertEqual(t.pushed, [.activitiesEditor(activityId: "a", pinnedVersionId: "own",
                                            scheduledDate: CalendarLessonMenu.Model.scheduledDate(of: lesson()))])
    }

    // MARK: rows and lessons that do nothing, and Done (D5, D3, D15, D22)

    func testRescheduleCancelDoneAndEmptyLessonsDoNothing() async {
        for label in ["Reschedule lesson", "Cancel lesson"] {
            let t = make(); await run(t, label)
            XCTAssertFalse(t.model.isOpen); XCTAssertEqual(t.calls, []); XCTAssertTrue(t.pushed.isEmpty)
        }
        for label in ["Edit lesson"] {
            let t = make(activities: []); await run(t, label)
            XCTAssertTrue(t.pushed.isEmpty); XCTAssertEqual(t.failures, 0)
        }
        let t = make(); t.model.open(lesson()); t.model.dismiss(); await t.model.hidden()
        XCTAssertEqual(t.calls, []); t.model.open(lesson()); XCTAssertTrue(t.model.isOpen)
    }

    // MARK: timing, the held event, double taps and failure (D22, D23)

    func testTheRowRunsOnlyOnceTheMenuHasHiddenAndForTheHeldLesson() async {
        let t = make(); t.model.open(lesson()); t.model.open(lesson(schedule: "s2", version: "v2"))
        t.model.choose("Preview lesson")
        XCTAssertFalse(t.model.isOpen); XCTAssertEqual(t.calls, [])
        t.model.open(lesson(schedule: "s2", version: "v2")); XCTAssertFalse(t.model.isOpen)
        await t.model.hidden()
        XCTAssertEqual(t.pushed, [.lessonPreview(source: .scheduledLesson(id: "s1"))])
    }

    func testATapWhileALessonIsOpeningIsIgnored() async {
        let gate = Gate(), t = make(gate: gate)                 // openVersion waits on the gate
        t.model.open(lesson()); t.model.choose("Edit lesson")
        let running = Task { await t.model.hidden() }
        await gate.entered()
        t.model.open(lesson()); XCTAssertFalse(t.model.isOpen)
        gate.release(); await running.value
        XCTAssertEqual(t.pushed.count, 1)
    }

    func testAFailureReportsOnceAndACancellationNever() async {
        let failed = make(error: URLError(.timedOut)); await run(failed, "Edit lesson"); await run(failed, "Preview lesson")
        XCTAssertEqual(failed.failures, 1)      // Preview loads nothing, so only Edit can fail
        XCTAssertEqual(failed.pushed, [.lessonPreview(source: .scheduledLesson(id: "s1"))])
        let cancelled = make(error: CancellationError()); await run(cancelled, "Edit lesson")
        XCTAssertEqual(cancelled.failures, 0)
    }

    // MARK: Preview after Edit (D21, D23)

    private let ownVersionJSON: String = {
        let document = ##"{"schemaVersion":1,"kind":"text","background":{"color":"#000000"},"content":{"type":"canvas","objects":[]},"actions":[]}"##
        return #"{"version":{"id":"own","lessonId":"l1","enrollmentId":"e1","number":1,"status":"PUBLISHED","title":"Day one","estimatedSeconds":null,"publishedAt":null},"activities":[{"id":"a9","lessonVersionId":"own","activityKey":"k-a9","position":0,"kind":"text","title":"Text","document":\#(document),"estimatedSeconds":null}],"media":{},"locked":false}"#
    }()

    private func makeOverStub(versionId: String) -> Harness {
        let stub = StubAPIClient()
        stub.stub("GET", "/api/scheduled-lessons/s1/version", json: ownVersionJSON)
        AppState.shared.calendarWindow = CalendarWindow(start: "2024-02-01", end: "2028-02-29", events: [lesson()],
                                                        loadedAt: Date(timeIntervalSince1970: 100))
        let h = Harness()
        let ops = CalendarLessonMenu.Ops(
            openVersion: { [unowned h] id in
                h.calls.append("open \(id)")
                let opened = try await EnrollmentActions(api: stub).openScheduledLessonVersion(scheduleId: id)
                return (opened.id, AppState.shared.activities(forVersion: opened.id))
            },
            copyLink: { _, _ in URL(string: "http://h/x")! })
        h.model = CalendarLessonMenu.Model(ops: ops, report: { [unowned h] _ in h.failures += 1 })
        h.model.push = { [unowned h] in h.pushed.append($0) }
        return h
    }

    func testPreviewAfterEditStillOpensTheScheduledLesson() async {
        let t = makeOverStub(versionId: "own")
        for label in ["Edit lesson", "Preview lesson"] {
            await run(t, label, event: CalendarHomeMapper.event(forScreenId: "event-1", in: AppState.shared.calendarWindow))
        }
        XCTAssertEqual(t.calls, ["open s1"])    // Preview loads nothing; the server resolves the group's version
        XCTAssertEqual(t.pushed.last, .lessonPreview(source: .scheduledLesson(id: "s1")))
    }
}
