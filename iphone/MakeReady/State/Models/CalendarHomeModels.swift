//
//  CalendarHomeModels.swift
//  MakeReady
//
//  calendar-home: the `GET /api/calendar/events` wire shape (SPEC §Contract) and the window held in
//  AppState. Dates and times stay strings exactly as the server sends them (local wall clock); the
//  mapper hands them to the screen unparsed. Distinct from the legacy `CalendarModels.swift`.
//

import Foundation

struct CalendarEvent: Codable, Identifiable, Equatable {
    let id: String
    let groupId: String
    let groupName: String
    /// `LESSON`, `MEETING`, `ONLINE`, `DEADLINE`, `SOCIAL` or `OTHER`.
    let type: String
    let title: String
    /// `YYYY-MM-DD`, the event's day in its own time zone.
    let localDate: String
    /// `HH:mm`; nil when all-day.
    let startTime: String?
    /// `HH:mm`; nil when all-day. Earlier than `startTime` means the event crosses midnight.
    let endTime: String?
    let isAllDay: Bool
    let timezone: String?
    let locationName: String?
    let externalUrl: String?
    let isRecurring: Bool
    let enrollmentId: String?
    /// Lesson events only: the enrolled program's name, cover and the lesson's day. Nil for every other
    /// event and for payloads from a server that predates them (calendar-lessons D5, additive).
    var programName: String? = nil
    var programCoverImageUrl: String? = nil
    var dayNumber: Int? = nil
    /// Lesson events only: the schedule the event stands for and the version it currently points at
    /// (calendar-lesson-edit SC1). Nil for other events and for a payload from an older server.
    var scheduledLessonId: String? = nil
    var lessonVersionId: String? = nil
}

/// The last loaded span of events. `start` and `end` are the inclusive `yyyy-MM-dd` bounds requested.
struct CalendarWindow: Equatable {
    let start: String
    let end: String
    let events: [CalendarEvent]
    let loadedAt: Date
}

struct CalendarEventsResponse: Codable {
    let success: Bool
    let events: [CalendarEvent]
    let error: String?
}
