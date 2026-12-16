import Foundation
import Observation

/// calendar-lesson-edit D2: a tap on a scheduled lesson on the calendar opens Preview · Edit · Reschedule · Cancel.
/// Preview and Edit run once the menu has slid away (D22); Reschedule and Cancel do nothing yet (D5).
enum CalendarLessonMenu {
    enum Choice: String {
        case preview = "Preview lesson"
        case edit = "Edit lesson"
        case reschedule = "Reschedule lesson"
        case cancel = "Cancel lesson"
    }

    static let rows: [ActionMenuOverlay.ActionItem] = [
        .init(glyph: "eye", label: Choice.preview.rawValue),
        .init(glyph: "pencil", label: Choice.edit.rawValue),
        .init(glyph: "calendar-days", label: Choice.reschedule.rawValue),
        .init(glyph: "x-circle", label: Choice.cancel.rawValue)
    ]

    static let failedMessage = "Couldn't open the lesson"

    /// The two calls, injectable for tests.
    struct Ops {
        /// `GET /api/lesson-versions/:id`, then that version's activities in order.
        var loadVersion: @MainActor (_ versionId: String) async throws -> [ContentActivity]
        /// `GET /api/scheduled-lessons/:id/version` (the group's own copy) → its id and activities.
        var openVersion: @MainActor (_ scheduleId: String) async throws -> (versionId: String, activities: [ContentActivity])

        static var live: Ops {
            Ops(
                loadVersion: { id in try await ActivityActions().reloadVersion(id: id) },
                openVersion: { scheduleId in
                    let opened = try await EnrollmentActions().openScheduledLessonVersion(scheduleId: scheduleId)
                    return (opened.id, AppState.shared.activities(forVersion: opened.id))
                })
        }
    }

    @MainActor
    @Observable
    final class Model {
        private(set) var isOpen = false
        /// Where Preview and Edit go; the container binds it to the shell's navigator.
        var push: (UI2Destination) -> Void = { _ in }
        /// member-preview D8: whether Preview opens the web viewer — the app's environment flag.
        var webPreview: () -> Bool = { AppConfiguration.webLessonPreview }

        @ObservationIgnored private let ops: Ops
        @ObservationIgnored private let report: @MainActor (Error) -> Void
        /// D23: the lesson as it was at the tap, so a refresh under the open menu can't change it.
        @ObservationIgnored private var held: CalendarEvent?
        @ObservationIgnored private var pending: Choice?
        /// From the choice or dismissal until `hidden()` runs, and while its call is in flight.
        @ObservationIgnored private var isBusy = false

        init(ops: Ops = .live, report: @escaping @MainActor (Error) -> Void = { error in
            AppState.shared.recordError(error, context: "CalendarLessonMenu", surface: true,
                                        friendlyMessage: CalendarLessonMenu.failedMessage)
        }) {
            self.ops = ops
            self.report = report
        }

        func open(_ event: CalendarEvent?) {
            guard !isOpen, !isBusy, let event, event.type == "LESSON", event.scheduledLessonId != nil else {
                WatchLog.note("calendar: event tap ignored (\(event == nil ? "unknown event" : "not a scheduled lesson"))")
                return
            }
            held = event
            isOpen = true
            WatchLog.note("menu: lesson menu open")
        }

        func choose(_ label: String) {
            guard isOpen else { return }
            pending = Choice(rawValue: label)
            WatchLog.note("menu: lesson menu → \(label)")
            close()
        }

        func dismiss() {
            guard isOpen else { return }
            pending = nil
            WatchLog.note("menu: lesson menu dismissed")
            close()
        }

        private static let dayFormatter: DateFormatter = {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "yyyy-MM-dd"
            return f
        }()

        /// cover-designs D18: the event's `localDate` ("yyyy-MM-dd") as a date in the device's time zone, which is how the
        /// date line formats it; nil when it doesn't parse (the cover then shows today).
        static func scheduledDate(of event: CalendarEvent) -> Date? {
            dayFormatter.date(from: event.localDate)
        }

        private func close() {
            isOpen = false
            isBusy = true
        }

        /// Called once the menu has slid away: runs the chosen row, if any.
        func hidden() async {
            guard !isOpen else { return }
            let choice = pending
            let event = held
            pending = nil
            defer { held = nil; isBusy = false }
            guard let choice, let event else { return }
            do {
                switch choice {
                case .preview: try await preview(event)
                case .edit: try await edit(event)
                case .reschedule, .cancel: break           // D5: nothing yet
                }
            } catch {
                if UI2ImageLoader.isCancellation(error) { return }
                report(error)
            }
        }

        private func preview(_ event: CalendarEvent) async throws {
            // member-preview D8, D16: on Local the web viewer opens on the scheduled lesson (C2).
            if webPreview() {
                guard let scheduleId = event.scheduledLessonId else { return }
                push(.lessonPreview(source: .scheduledLesson(id: scheduleId)))
                return
            }
            guard let versionId = event.lessonVersionId else { return }
            let activities = try await ops.loadVersion(versionId)
            guard let first = activities.min(by: { $0.position < $1.position }) else { return }
            push(.activityViewer(lessonVersionId: versionId, activityId: first.id, scheduledDate: Self.scheduledDate(of: event)))
        }

        private func edit(_ event: CalendarEvent) async throws {
            guard let scheduleId = event.scheduledLessonId else { return }
            let opened = try await ops.openVersion(scheduleId)
            guard let first = opened.activities.min(by: { $0.position < $1.position }) else { return }
            push(.activitiesEditor(activityId: first.id, pinnedVersionId: opened.versionId,
                                    scheduledDate: Self.scheduledDate(of: event)))
        }
    }
}
