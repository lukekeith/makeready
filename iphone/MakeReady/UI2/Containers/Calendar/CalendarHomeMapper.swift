//
//  CalendarHomeMapper.swift
//  MakeReady
//
//  calendar-home: pure mapping from the loaded calendar window into `CalendarHomeScreen.State`.
//  Event ids are not passed (D14); search is never active (D5); `now`, `topMonth` and `selectedDate`
//  are built from Gregorian components in the device zone (the `en_US_POSIX` formats, with no formatter) so the screen's own parse never falls back (D13).
//

import Foundation

enum CalendarHomeMapper {

    static func state(
        window: CalendarWindow?,
        loadFailed: Bool,
        now: Date,
        timeZone: TimeZone
    ) -> CalendarHomeScreen.State {
        let events = window?.events ?? []
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        let month = String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0)
        let day = month + String(format: "-%02d", c.day ?? 0)
        return CalendarHomeScreen.State(
            mode: "month",
            origin: "month",
            now: day + String(format: "T%02d:%02d", c.hour ?? 0, c.minute ?? 0),
            topMonth: month,
            selectedDate: day,
            query: "",
            focused: false,
            loading: window == nil && !loadFailed,
            searchFetching: false,
            searchFailed: false,
            eventDates: events.map(\.localDate),
            eventTitles: events.map(\.title),
            eventTypes: events.map { $0.type.lowercased() },
            eventStarts: events.map { $0.isAllDay ? "" : $0.startTime ?? "" },
            eventEnds: events.map { $0.isAllDay ? "" : $0.endTime ?? "" },
            eventLocations: events.map { $0.locationName ?? "" },
            eventURLs: events.map { $0.externalUrl ?? "" },
            eventGroups: events.map(\.groupName),
            eventRecurring: events.map(\.isRecurring),
            eventProgramNames: events.map { $0.programName ?? "" },
            eventCoverURLs: events.map { $0.programCoverImageUrl ?? "" },
            eventDayNumbers: events.map { $0.dayNumber ?? 0 }
        )
    }
}
