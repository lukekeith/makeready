import XCTest
@testable import MakeReady

/// calendar-home Task 6: `CalendarHomeContainer.visit` — the per-visit refresh and what the screen
/// shows after it (D9). The container's body only reads these through `CalendarHomeMapper`.
@MainActor
final class CalendarHomeContainerTests: XCTestCase {
    private var state: AppState!
    private var api: StubAPIClient!
    private var actions: CalendarActions!

    private let path = "/api/calendar/events?organizationId=org-1&start=2024-02-01&end=2028-02-29&tz=America/Chicago"
    private let json = #"{"success":true,"events":[{"id":"e1","groupId":"g1","groupName":"Tuesday Men","type":"MEETING","title":"Huddle","localDate":"2026-02-16","startTime":"18:30","endTime":"20:00","isAllDay":false,"timezone":"America/Chicago","locationName":"Hall","externalUrl":null,"isRecurring":true,"enrollmentId":null}]}"#

    private let chicagoTZ = TimeZone(identifier: "America/Chicago")!

    private var chicago: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = chicagoTZ
        return calendar
    }

    /// 2026-02-15 12:00 in Chicago.
    private var now: Date {
        chicago.date(from: DateComponents(year: 2026, month: 2, day: 15, hour: 12, minute: 0))!
    }

    override func setUp() {
        super.setUp()
        StatePersistence.shared.clear()
        state = AppState()
        state.organizationId = "org-1"
        api = StubAPIClient()
        actions = CalendarActions(api: api, state: state)
    }

    override func tearDown() {
        StatePersistence.shared.clear()
        super.tearDown()
    }

    func testFirstVisitShowsLoadingThenTheEvents() async {
        XCTAssertTrue(CalendarHomeMapper.state(window: state.calendarWindow, loadFailed: false, now: now, timeZone: chicagoTZ).loading)
        api.stub("GET", path, json: json)
        let failed = await CalendarHomeContainer.visit(actions: actions, now: now, calendar: chicago)
        XCTAssertFalse(failed)
        let s = CalendarHomeMapper.state(window: state.calendarWindow, loadFailed: failed, now: now, timeZone: chicagoTZ)
        XCTAssertFalse(s.loading); XCTAssertEqual(s.eventTitles, ["Huddle"])
    }
    func testAFailedFirstVisitEndsLoadingWithNoEvents() async {
        api.errorToThrow = APIError.serverError("down")
        let failed = await CalendarHomeContainer.visit(actions: actions, now: now, calendar: chicago)
        XCTAssertTrue(failed)
        let s = CalendarHomeMapper.state(window: state.calendarWindow, loadFailed: failed, now: now, timeZone: chicagoTZ)
        XCTAssertFalse(s.loading); XCTAssertTrue(s.eventDates.isEmpty)
    }
    func testAFailedLaterVisitKeepsTheShownEvents() async {
        api.stub("GET", path, json: json)
        _ = await CalendarHomeContainer.visit(actions: actions, now: now, calendar: chicago)
        api.errorToThrow = APIError.serverError("down")
        let failed = await CalendarHomeContainer.visit(actions: actions, now: now, calendar: chicago)
        XCTAssertEqual(CalendarHomeMapper.state(window: state.calendarWindow, loadFailed: failed, now: now, timeZone: chicagoTZ).eventTitles, ["Huddle"])
        XCTAssertNil(state.activeSurfacedError)
    }
}
