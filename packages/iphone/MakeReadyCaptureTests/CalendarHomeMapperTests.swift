import XCTest
@testable import MakeReady

/// calendar-home Task 5: `CalendarHomeMapper` — the calendar window into the screen's State (D5, D9, D13, D14).
final class CalendarHomeMapperTests: XCTestCase {
    private let chicagoTZ = TimeZone(identifier: "America/Chicago")!

    private let e1 = CalendarEvent(
        id: "e1", groupId: "g1", groupName: "Tuesday Men", type: "MEETING", title: "Huddle",
        localDate: "2026-02-16", startTime: "18:30", endTime: "20:00", isAllDay: false,
        timezone: "America/Chicago", locationName: "Hall", externalUrl: nil, isRecurring: true, enrollmentId: nil)
    private let e2 = CalendarEvent(
        id: "e2", groupId: "g2", groupName: "Women", type: "DEADLINE", title: "Due",
        localDate: "2026-02-20", startTime: nil, endTime: nil, isAllDay: true,
        timezone: nil, locationName: nil, externalUrl: nil, isRecurring: false, enrollmentId: nil)
    private let e3 = CalendarEvent(
        id: "e3", groupId: "g3", groupName: "Young Adults", type: "LESSON", title: "Day 14: Walking Through John",
        localDate: "2026-02-22", startTime: "08:00", endTime: "08:30", isAllDay: false,
        timezone: "America/Chicago", locationName: nil, externalUrl: nil, isRecurring: false, enrollmentId: "en3",
        programName: "Walking Through John", programCoverImageUrl: "https://img.test/john.jpg", dayNumber: 14)

    /// 2026-02-15 09:05 in Chicago (15:05 UTC).
    private var now: Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = chicagoTZ
        return calendar.date(from: DateComponents(year: 2026, month: 2, day: 15, hour: 9, minute: 5))!
    }

    private var window: CalendarWindow {
        CalendarWindow(start: "2024-02-01", end: "2028-02-29", events: [e1, e2, e3], loadedAt: now)
    }

    func testAScreenIdNamesTheNthEvent() {
        XCTAssertEqual(CalendarHomeMapper.event(forScreenId: "event-1", in: window)?.id, "e1")
        XCTAssertEqual(CalendarHomeMapper.event(forScreenId: "event-3", in: window)?.id, "e3")
        for id in ["event-0", "event-4", "event-", "event-x", "e1", ""] { XCTAssertNil(CalendarHomeMapper.event(forScreenId: id, in: window), id) }
        XCTAssertNil(CalendarHomeMapper.event(forScreenId: "event-1", in: nil))
    }

    func testMapsEveryEventFieldInOrder() {
        let s = CalendarHomeMapper.state(window: window, loadFailed: false, now: now, timeZone: chicagoTZ)
        XCTAssertEqual(s.eventDates, ["2026-02-16", "2026-02-20", "2026-02-22"])
        XCTAssertEqual(s.eventTitles, ["Huddle", "Due", "Day 14: Walking Through John"])
        XCTAssertEqual(s.eventTypes, ["meeting", "deadline", "lesson"])
        XCTAssertEqual(s.eventStarts, ["18:30", "", "08:00"]); XCTAssertEqual(s.eventEnds, ["20:00", "", "08:30"])
        XCTAssertEqual(s.eventLocations, ["Hall", "", ""]); XCTAssertEqual(s.eventURLs, ["", "", ""])
        XCTAssertEqual(s.eventGroups, ["Tuesday Men", "Women", "Young Adults"]); XCTAssertEqual(s.eventRecurring, [true, false, false])
    }

    func testMapsTheLessonFieldsInEventOrder() {
        let s = CalendarHomeMapper.state(window: window, loadFailed: false, now: now, timeZone: chicagoTZ)
        XCTAssertEqual(s.eventProgramNames, ["", "", "Walking Through John"])
        XCTAssertEqual(s.eventCoverURLs, ["", "", "https://img.test/john.jpg"])
        XCTAssertEqual(s.eventDayNumbers, [0, 0, 14])
    }

    func testNullLessonFieldsMapToEmptyAndZero() {
        let s = CalendarHomeMapper.state(window: window, loadFailed: false, now: now, timeZone: chicagoTZ)
        XCTAssertEqual(s.eventProgramNames.count, s.eventDates.count)
        XCTAssertEqual(s.eventProgramNames[0], ""); XCTAssertEqual(s.eventCoverURLs[1], ""); XCTAssertEqual(s.eventDayNumbers[1], 0)
    }

    func testFixedFieldsAndPOSIXFormats() {
        let s = CalendarHomeMapper.state(window: window, loadFailed: false, now: now, timeZone: chicagoTZ)
        XCTAssertEqual(s.now, "2026-02-15T09:05"); XCTAssertEqual(s.topMonth, "2026-02"); XCTAssertEqual(s.selectedDate, "2026-02-15")
        XCTAssertEqual(s.mode, "month"); XCTAssertEqual(s.origin, "month"); XCTAssertEqual(s.query, "")
        XCTAssertFalse(s.focused); XCTAssertFalse(s.searchFetching); XCTAssertFalse(s.searchFailed); XCTAssertFalse(s.loading)
    }

    func testNowIsTheDeviceZonesDay() {
        let s = CalendarHomeMapper.state(window: window, loadFailed: false, now: now, timeZone: TimeZone(identifier: "Australia/Sydney")!)
        XCTAssertEqual(s.selectedDate, "2026-02-16"); XCTAssertEqual(s.now, "2026-02-16T02:05")
    }

    func testLoadingOnlyBeforeTheFirstWindowAndNotAfterAFailure() {
        XCTAssertTrue(CalendarHomeMapper.state(window: nil, loadFailed: false, now: now, timeZone: chicagoTZ).loading)
        let failed = CalendarHomeMapper.state(window: nil, loadFailed: true, now: now, timeZone: chicagoTZ)
        XCTAssertFalse(failed.loading); XCTAssertTrue(failed.eventDates.isEmpty)
    }

    // MARK: lesson card text (d2m)

    func testLessonLinesUseProgramAndDay() {
        let l = CalendarHomeScreen.lessonLines(programName: "Walking Through John", title: "Day 14: Walking Through John", dayNumber: 14, group: "Tuesday Men's Group")
        XCTAssertEqual(l.0, "Walking Through John"); XCTAssertEqual(l.1, "Day 14 · Tuesday Men's Group")
    }

    func testLessonLinesFallBackToTitleWithoutAProgram() {
        let bare = CalendarHomeScreen.lessonLines(programName: "", title: "Hand-made lesson", dayNumber: 0, group: "Young Adults")
        XCTAssertEqual(bare.0, "Hand-made lesson"); XCTAssertEqual(bare.1, "Young Adults")
        XCTAssertEqual(CalendarHomeScreen.lessonLines(programName: "", title: "T", dayNumber: 3, group: "G").1, "Day 3 · G")
    }

    func testNewStateArraysDefaultEmpty() {
        let s = CalendarHomeMapper.state(window: nil, loadFailed: true, now: now, timeZone: chicagoTZ)
        XCTAssertEqual(s.eventProgramNames, []); XCTAssertEqual(s.eventCoverURLs, []); XCTAssertEqual(s.eventDayNumbers, [])
    }
}
