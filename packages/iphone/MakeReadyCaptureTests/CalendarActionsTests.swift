import XCTest
@testable import MakeReady

/// calendar-home Task 4: the calendar window load and `AppState.calendarWindow` (D4, D9, D15).
@MainActor
final class CalendarActionsTests: XCTestCase {
    private var state: AppState!
    private var api: StubAPIClient!
    private var actions: CalendarActions!
    private var signOuts = 0

    private let path = "/api/calendar/events?organizationId=org-1&start=2024-02-01&end=2028-02-29&tz=America/Chicago"
    private let json = #"{"success":true,"events":[{"id":"e1","groupId":"g1","groupName":"Tuesday Men","type":"MEETING","title":"Huddle","localDate":"2026-02-16","startTime":"18:30","endTime":"20:00","isAllDay":false,"timezone":"America/Chicago","locationName":"Hall","externalUrl":null,"isRecurring":true,"enrollmentId":null}]}"#

    private var chicago: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        return calendar
    }

    override func setUp() {
        super.setUp()
        StatePersistence.shared.clear()
        state = AppState()
        state.organizationId = "org-1"
        api = StubAPIClient()
        signOuts = 0
        actions = CalendarActions(api: api, state: state, onUnauthorized: { [weak self] in self?.signOuts += 1 })
    }

    override func tearDown() {
        StatePersistence.shared.clear()
        super.tearDown()
    }

    /// Parses `yyyy-MM-dd'T'HH:mm` in Chicago.
    private func date(_ text: String) -> Date {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = chicago
        formatter.timeZone = chicago.timeZone
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return formatter.date(from: text)!
    }

    func testDecodesTheLessonFields() throws {
        let lesson = #"{"success":true,"events":[{"id":"l1","groupId":"g1","groupName":"Tuesday Men","type":"LESSON","title":"Day 14: John","localDate":"2026-02-16","startTime":"08:00","endTime":"09:00","isAllDay":false,"timezone":null,"locationName":null,"externalUrl":null,"isRecurring":false,"enrollmentId":"en1","programName":"Walking Through John","programCoverImageUrl":"https://img.test/john.jpg","dayNumber":14}]}"#
        let e = try JSONDecoder().decode(CalendarEventsResponse.self, from: Data(lesson.utf8)).events[0]
        XCTAssertEqual(e.programName, "Walking Through John")
        XCTAssertEqual(e.programCoverImageUrl, "https://img.test/john.jpg")
        XCTAssertEqual(e.dayNumber, 14)
    }

    func testDecodesTheScheduleFieldsAndTheirAbsence() throws {
        let linked = json.replacingOccurrences(of: #""enrollmentId":null"#, with: #""enrollmentId":null,"scheduledLessonId":"s1","lessonVersionId":"v1""#)
        let e = try JSONDecoder().decode(CalendarEventsResponse.self, from: Data(linked.utf8)).events[0]
        XCTAssertEqual([e.scheduledLessonId, e.lessonVersionId], ["s1", "v1"])
        let old = try JSONDecoder().decode(CalendarEventsResponse.self, from: Data(json.utf8)).events[0]
        XCTAssertNil(old.scheduledLessonId); XCTAssertNil(old.lessonVersionId)
    }

    func testDecodesWithoutTheLessonFields() throws {
        let e = try JSONDecoder().decode(CalendarEventsResponse.self, from: Data(json.utf8)).events[0]
        XCTAssertNil(e.programName); XCTAssertNil(e.programCoverImageUrl); XCTAssertNil(e.dayNumber)
    }

    func testWindowRangeSpansTwentyFourMonthsEachSideAcrossALeapYear() {
        let r = CalendarActions.windowRange(now: date("2026-02-15T12:00"), calendar: chicago)
        XCTAssertEqual(r.start, "2024-02-01"); XCTAssertEqual(r.end, "2028-02-29")
    }
    func testWindowRangeAtYearEnd() {
        let r = CalendarActions.windowRange(now: date("2026-12-31T23:30"), calendar: chicago)
        XCTAssertEqual(r.start, "2024-12-01"); XCTAssertEqual(r.end, "2028-12-31")
    }
    func testLoadSendsOrgRangeAndTzAndStoresTheWindow() async {
        api.stub("GET", path, json: json)
        let ok = await actions.loadWindow(now: date("2026-02-15T12:00"), calendar: chicago)
        XCTAssertTrue(ok)
        XCTAssertEqual(api.calls.map(\.endpoint), [path])
        XCTAssertEqual(state.calendarWindow?.events.map(\.id), ["e1"])
        XCTAssertEqual(state.calendarWindow?.events.first?.startTime, "18:30")
        XCTAssertEqual(state.calendarWindow?.start, "2024-02-01")
    }
    func testNoOrganizationMakesNoRequest() async {
        state.organizationId = nil
        let ok = await actions.loadWindow(now: date("2026-02-15T12:00"), calendar: chicago)
        XCTAssertFalse(ok); XCTAssertTrue(api.calls.isEmpty); XCTAssertTrue(state.errors.isEmpty)
    }
    func testAFailedRefreshKeepsTheWindowAndRecordsOneSilentError() async {
        api.stub("GET", path, json: json)
        _ = await actions.loadWindow(now: date("2026-02-15T12:00"), calendar: chicago)
        api.errorToThrow = APIError.serverError("down")
        let ok = await actions.loadWindow(now: date("2026-02-15T12:00"), calendar: chicago)
        XCTAssertFalse(ok)
        XCTAssertEqual(state.calendarWindow?.events.map(\.id), ["e1"])
        XCTAssertEqual(state.errors.count, 1)
        XCTAssertEqual(state.errors.last?.surface, false)
        XCTAssertNil(state.activeSurfacedError)
    }
    func testACancellationRecordsNothing() async {
        api.errorToThrow = CancellationError()
        _ = await actions.loadWindow(now: date("2026-02-15T12:00"), calendar: chicago)
        XCTAssertTrue(state.errors.isEmpty); XCTAssertNil(state.calendarWindow)
    }
    func testA401SignsOutAndRecordsNothing() async {
        api.errorFor = { _, _ in APIError.unauthorized }
        _ = await actions.loadWindow(now: date("2026-02-15T12:00"), calendar: chicago)
        XCTAssertEqual(signOuts, 1); XCTAssertTrue(state.errors.isEmpty)
    }
    func testAResponseLandingAfterSignOutIsDropped() async {
        api.stub("GET", path, json: json)
        api.beforeReturn = { [state] _, _ in state!.clearAllData(); state!.organizationId = "org-1" }
        let ok = await actions.loadWindow(now: date("2026-02-15T12:00"), calendar: chicago)
        XCTAssertFalse(ok); XCTAssertNil(state.calendarWindow)
    }
    func testClearAllDataEmptiesTheWindow() async {
        api.stub("GET", path, json: json)
        _ = await actions.loadWindow(now: date("2026-02-15T12:00"), calendar: chicago)
        state.clearAllData()
        XCTAssertNil(state.calendarWindow)
    }
}
