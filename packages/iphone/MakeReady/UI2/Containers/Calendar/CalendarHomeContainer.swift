//
//  CalendarHomeContainer.swift
//  MakeReady
//
//  calendar-home: the Calendar tab's `CalendarHomeScreen`. Reads `AppState.calendarWindow`, refreshes it on
//  every visit (D9) and hands tab switches and + up to the shell (D7, D8, D18). The screen seeds its mode and
//  selection once in `init`, so it never gets an `.id()` — a data-keyed id would reset the day view on refresh.
//

import SwiftUI

struct CalendarHomeContainer: View {

    @Environment(AuthManager.self) private var authManager
    /// This visit's load failed (D9): ends `loading` while there is still no window.
    @State private var loadFailed = false
    @Environment(\.ui2Navigator) private var navigator
    /// calendar-lesson-edit D2: Preview · Edit · Reschedule · Cancel for a tapped lesson.
    @State private var lessonMenu = CalendarLessonMenu.Model()

    private let onSelectTab: (TabBar.Tab) -> Void
    private let onAdd: () -> Void
    private let actionsOverride: CalendarActions?
    private let now: () -> Date
    private let timeZone: TimeZone

    init(
        onSelectTab: @escaping (TabBar.Tab) -> Void = { _ in },
        onAdd: @escaping () -> Void = {},
        actions: CalendarActions? = nil,
        now: @escaping () -> Date = Date.init,
        timeZone: TimeZone = .current
    ) {
        self.onSelectTab = onSelectTab
        self.onAdd = onAdd
        self.actionsOverride = actions
        self.now = now
        self.timeZone = timeZone
    }

    var body: some View {
        CalendarHomeScreen(
            state: CalendarHomeMapper.state(
                window: AppState.shared.calendarWindow, loadFailed: loadFailed, now: now(), timeZone: timeZone),
            onOpenEvent: { id in                                // calendar-lesson-edit D2/D23: only a scheduled lesson opens the menu
                lessonMenu.open(CalendarHomeMapper.event(forScreenId: id, in: AppState.shared.calendarWindow))
            },
            onSearch: { _ in },                                 // D5: search is not reachable
            onSelectTab: onSelectTab,
            onAdd: onAdd,
            onModeChange: { WatchLog.note("calendar: mode \($0)") },
            onSelectedDayChange: { WatchLog.note("calendar: day \($0.formatted(date: .complete, time: .omitted))") }
        )
        .ignoresSafeArea(.container, edges: .bottom)            // D18: the screen's own 84 pt bar sits on the edge
        .actionMenuPresentation(isPresented: lessonMenu.isOpen, onDismiss: { lessonMenu.dismiss() },
                                onHidden: {
            lessonMenu.push = navigator.push
            lessonMenu.showToast = navigator.showToast
            lessonMenu.onUnauthorized = { [authManager] in
                do { try await authManager.signOut() } catch {
                    AppState.shared.recordError(error, context: "CalendarHomeContainer.signOut", surface: false)
                }
            }
            Task { await lessonMenu.hidden() }                  // D22: the chosen row runs once the menu has slid away
        }) {
            ActionMenuOverlay(
                actions: CalendarLessonMenu.rows,
                onSelect: { item in lessonMenu.choose(item.label) },
                onDone: { lessonMenu.dismiss() }
            )
        }
        .task {
            loadFailed = false
            await AppState.shared.loadInitialData()             // D15: waits for the org, as Home does
            loadFailed = await Self.visit(actions: actions, now: now(), calendar: calendar)
        }
    }

    // MARK: - Effects

    /// D9: one refresh. True when the load did not land; a window already shown stays (the mapper only
    /// shows `loading` while there is none).
    @MainActor
    static func visit(actions: CalendarActions, now: Date, calendar: Calendar) async -> Bool {
        !(await actions.loadWindow(now: now, calendar: calendar))
    }

    private var calendar: Calendar {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = timeZone
        return gregorian
    }

    private var actions: CalendarActions {
        actionsOverride ?? CalendarActions(onUnauthorized: { [authManager] in
            // D9: a 401 ends the session; UI2Root then shows Login.
            do { try await authManager.signOut() } catch {
                AppState.shared.recordError(error, context: "CalendarHomeContainer.signOut", surface: false)
            }
        })
    }
}
