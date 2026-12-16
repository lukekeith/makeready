//
//  CalendarActions.swift
//  MakeReady
//
//  calendar-home: loads the calendar window into AppState (D4, D9, D15). A refresh that fails keeps
//  the window already shown and records a console-only error: the calendar never blanks or banners.
//

import Foundation

struct CalendarActions {

    private let api: APIClientProtocol
    private let stateOverride: AppState?
    private let onUnauthorized: @MainActor () async -> Void

    /// Injected state when testing, else the shared singleton.
    @MainActor private var state: AppState { stateOverride ?? AppState.shared }

    /// - Parameters:
    ///   - api: client for network calls; stub in tests
    ///   - state: AppState to read/mutate; nil means AppState.shared
    ///   - onUnauthorized: runs when a call is rejected with a 401 (the container signs out)
    init(api: APIClientProtocol = APIClient.shared, state: AppState? = nil,
         onUnauthorized: @escaping @MainActor () async -> Void = {}) {
        self.api = api
        self.stateOverride = state
        self.onUnauthorized = onUnauthorized
    }

    /// D4: the first day of the month 24 months before `now`'s month through the last day of the
    /// month 24 months after, as `yyyy-MM-dd` in `calendar`'s time zone.
    static func windowRange(now: Date, calendar: Calendar) -> (start: String, end: String) {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone

        let monthStart = gregorian.dateInterval(of: .month, for: now)?.start ?? now
        let first = gregorian.date(byAdding: .month, value: -24, to: monthStart) ?? monthStart
        let lastMonthStart = gregorian.date(byAdding: .month, value: 24, to: monthStart) ?? monthStart
        let nextMonthStart = gregorian.date(byAdding: .month, value: 1, to: lastMonthStart) ?? lastMonthStart
        let last = gregorian.date(byAdding: .day, value: -1, to: nextMonthStart) ?? lastMonthStart
        return (isoDay(first, in: gregorian), isoDay(last, in: gregorian))
    }

    /// `yyyy-MM-dd` from Gregorian components, so no locale or device calendar can change the digits.
    private static func isoDay(_ date: Date, in gregorian: Calendar) -> String {
        let parts = gregorian.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Replaces `AppState.calendarWindow` with a fresh load. Returns true when the window was
    /// replaced; false with no organization yet, on any failure, or when the response is stale (D9).
    @MainActor
    func loadWindow(now: Date, calendar: Calendar) async -> Bool {
        guard let organizationId = state.organizationId else { return false }
        let range = Self.windowRange(now: now, calendar: calendar)
        let pairs: [(name: String, value: String)] = [
            ("organizationId", organizationId), ("start", range.start), ("end", range.end),
            ("tz", calendar.timeZone.identifier)
        ]
        let path = "/api/calendar/events?"
            + pairs.map { "\($0.name)=\(DashboardActions.queryValue($0.value))" }.joined(separator: "&")
        let generation = state.initialLoad.generation
        do {
            let response: CalendarEventsResponse = try await api.get(path, responseType: CalendarEventsResponse.self)
            guard !Task.isCancelled, state.initialLoad.isCurrent(generation) else { return false }
            state.calendarWindow = CalendarWindow(start: range.start, end: range.end,
                                                  events: response.events, loadedAt: now)
            return true
        } catch {
            guard !Task.isCancelled, state.initialLoad.isCurrent(generation) else { return false }
            await handleLoadFailure(error)
            return false
        }
    }

    /// A cancellation does nothing, a 401 signs out, anything else is logged with no banner.
    @MainActor
    private func handleLoadFailure(_ error: Error) async {
        if GroupActions.isCancellation(error) { return }
        if AuthStatusPolicy.shouldSignOut(after: error) {
            await onUnauthorized()
            return
        }
        // Silent: D9 — a background refresh never banners; the window already shown stays.
        state.recordError(error, context: "calendar", surface: false)
    }
}
