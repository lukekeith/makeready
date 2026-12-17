import Foundation
import Observation

/// calendar-lesson-edit D2: a tap on a scheduled lesson on the calendar opens Preview · Copy desktop link · Edit · Reschedule · Cancel.
/// Preview, Copy desktop link and Edit run once the menu has slid away (D22); Reschedule and Cancel do nothing yet (D5).
enum CalendarLessonMenu {
    enum Choice: String {
        case preview = "Preview lesson"
        case copyDesktopLink = "Copy desktop link"
        case edit = "Edit lesson"
        case reschedule = "Reschedule lesson"
        case cancel = "Cancel lesson"
    }

    static let rows: [ActionMenuOverlay.ActionItem] = [
        .init(glyph: "eye", label: Choice.preview.rawValue),
        .init(glyph: "copy", label: Choice.copyDesktopLink.rawValue),
        .init(glyph: "pencil", label: Choice.edit.rawValue),
        .init(glyph: "calendar-days", label: Choice.reschedule.rawValue),
        .init(glyph: "x-circle", label: Choice.cancel.rawValue)
    ]

    static let failedMessage = "Couldn't open the lesson"

    /// The call, injectable for tests.
    struct Ops {
        /// `GET /api/scheduled-lessons/:id/version` (the group's own copy) → its id and activities.
        var openVersion: @MainActor (_ scheduleId: String) async throws -> (versionId: String, activities: [ContentActivity])
        /// desktop-preview C15: `GET /api/scheduled-lessons/:id/desktop-link`. A 401 runs `onUnauthorized` and throws `CancellationError`.
        var copyLink: @MainActor (_ scheduleId: String, _ onUnauthorized: @escaping @MainActor () async -> Void) async throws -> URL

        static var live: Ops {
            Ops(
                openVersion: { scheduleId in
                    let opened = try await EnrollmentActions().openScheduledLessonVersion(scheduleId: scheduleId)
                    return (opened.id, AppState.shared.activities(forVersion: opened.id))
                },
                copyLink: { scheduleId, onUnauthorized in
                    try await LessonPreviewActions(onUnauthorized: onUnauthorized).desktopLink(for: .scheduledLesson(id: scheduleId))
                })
        }
    }

    @MainActor
    @Observable
    final class Model {
        private(set) var isOpen = false
        /// Where Preview and Edit go; the container binds it to the shell's navigator.
        var push: (UI2Destination) -> Void = { _ in }
        /// Where "Link copied" goes; the container binds it to the shell's navigator.
        var showToast: (String) -> Void = { _ in }
        /// A 401 on the link fetch; the container binds it to sign-out.
        var onUnauthorized: @MainActor () async -> Void = { }

        @ObservationIgnored private let ops: Ops
        @ObservationIgnored private let report: @MainActor (Error) -> Void
        @ObservationIgnored private let write: (URL) -> Void
        @ObservationIgnored private let reportCopy: @MainActor (Error, @escaping () -> Void) -> Void
        /// D23: the lesson as it was at the tap, so a refresh under the open menu can't change it.
        @ObservationIgnored private var held: CalendarEvent?
        @ObservationIgnored private var pending: Choice?
        /// From the choice or dismissal until `hidden()` runs, and while its call is in flight.
        @ObservationIgnored private var isBusy = false

        init(ops: Ops = .live, report: @escaping @MainActor (Error) -> Void = { error in
            AppState.shared.recordError(error, context: "CalendarLessonMenu", surface: true,
                                        friendlyMessage: CalendarLessonMenu.failedMessage)
        }, write: @escaping (URL) -> Void = UI2LinkCopy.write,
           reportCopy: @escaping @MainActor (Error, @escaping () -> Void) -> Void = { error, retry in
            AppState.shared.recordError(error, context: "CalendarLessonMenu.copyLink", surface: true,
                                        friendlyMessage: UI2LinkCopy.failedMessage, retry: retry)
        }) {
            self.ops = ops
            self.report = report
            self.write = write
            self.reportCopy = reportCopy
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
                case .preview: preview(event)
                case .copyDesktopLink:
                    // F14: the id is taken here, before any await — the `defer` below clears `held`.
                    if let scheduleId = event.scheduledLessonId { await copyLink(scheduleId) }
                case .edit: try await edit(event)
                case .reschedule, .cancel: break           // D5: nothing yet
                }
            } catch {
                if UI2ImageLoader.isCancellation(error) { return }
                report(error)
            }
        }

        private func preview(_ event: CalendarEvent) {
            // preview-hosting D3: the web viewer opens on the scheduled lesson (C2), loading nothing natively.
            guard let scheduleId = event.scheduledLessonId else { return }
            push(.lessonPreview(source: .scheduledLesson(id: scheduleId)))
        }

        /// desktop-preview D10, D21: fetch C15, write the pasteboard, toast; a failure reports with a retry on the same lesson.
        private func copyLink(_ scheduleId: String) async {
            let unauthorized = onUnauthorized
            await UI2LinkCopy.run(
                fetch: { try await ops.copyLink(scheduleId, unauthorized) },
                write: write,
                showToast: showToast,
                report: { [self] error in reportCopy(error) { Task { await self.copyLink(scheduleId) } } })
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
