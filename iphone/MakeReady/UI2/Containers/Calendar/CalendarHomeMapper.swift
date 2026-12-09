//
//  CalendarHomeMapper.swift
//  MakeReady
//
//  calendar-home: pure mapping from the loaded calendar window into `CalendarHomeScreen.State`.
//  Event ids are not passed (D14), so a tap comes back positional: `event(forScreenId:in:)` maps it to its event (calendar-lesson-edit D23); search is never active (D5); `now`, `topMonth` and `selectedDate`
//  are built from Gregorian components in the device zone (the `en_US_POSIX` formats, with no formatter) so the screen's own parse never falls back (D13).
//

import Foundation

enum CalendarHomeMapper {

    /// The event a screen id names: `event-N` is the Nth event, from 1, of the window's events (D23).
    /// Anything else, `event-0` and a position past the end included, is nil.
    static func event(forScreenId id: String, in window: CalendarWindow?) -> CalendarEvent? {
        let digits = id.dropFirst("event-".count)
        guard let window, id.hasPrefix("event-"), digits.allSatisfy(\.isASCII), digits.allSatisfy(\.isNumber),
              let position = Int(digits),
              window.events.indices.contains(position - 1) else { return nil }
        return window.events[position - 1]
    }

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
