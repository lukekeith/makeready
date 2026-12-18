import SwiftUI

/// poll-activity D1/D7/D13/D19: the `.pollEditor` destination — `poll-editor` over one poll activity. It maps the
/// activity's poll to `PollEditorScreen.State`, saves the leader's edit as the activity's whole document and pops
/// back to the poll page. A poll with answers is locked: the screen shows its own locked state, and a Save the
/// server refuses with 409 `POLL_LOCKED` reloads the draft so the screen locks, with no banner (D19c).
struct PollEditorContainer: View {
    /// The destination this page is, so Back and Save pop this page and no other.
    private let route: UI2Destination

    @Environment(\.ui2Navigator) private var navigator
    @State private var model: Model
    /// Pure UI: whether the screen's question, description or an answer row has the keyboard.
    @State private var inputFocused = false
    /// The leader's in-flight edit as the screen reports it (an edit buffer, not server data), and whether the
    /// pinned header's Done may save it (owner 2026-12-03).
    @State private var editedPoll: PollEditorScreen.Poll?
    @State private var doneEnabled = false

    init(activityId: String) {
        route = .pollEditor(activityId: activityId)
        _model = State(initialValue: Model(activityId: activityId))
    }

    var body: some View {
        // poll-editor §2: "the scroll and the pinned header are the host's at run time" — C-040 is
        // pinned under the status bar and the form scrolls beneath it (the GroupDetailContainer
        // precedent), so Back is always tappable and nothing scrolls under the clock.
        VStack(spacing: 0) {
            // Owner 2026-12-03: C-040's done check (C-159) shows while an input has the keyboard and drops it.
            PollEditorScreen.header(onBack: { model.pop() }, showsDone: inputFocused,
                                    onDone: PollEditorScreen.dismissKeyboard, doneEnabled: doneEnabled,
                                    onSave: { if let poll = editedPoll { Task { await model.save(poll) } } })
                .animation(.default, value: inputFocused)
            ScrollView(.vertical) {
                PollEditorScreen(
                    state: model.state,
                    showsHeader: false,
                    onBack: { model.pop() },
                    onSave: { poll in Task { await model.save(poll) } },
                    onFocusChange: { inputFocused = $0 },
                    onFormChange: { poll, canSave in
                        editedPoll = poll
                        doneEnabled = canSave
                    }
                )
                // The screen seeds its form from `State` once, at init; a reload (the lock) re-seeds it.
                .id(model.screenGeneration)
                // A re-seeded screen (the lock) starts unedited, so the pinned Done goes dark with it.
                .onChange(of: model.screenGeneration) { _, _ in editedPoll = nil; doneEnabled = false }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .ui2PushedPageFill()
        .onAppear { model.pop = { [navigator, route] in navigator.popIfTop(route) } }
    }

    @MainActor
    @Observable
    final class Model {
        let activityId: String
        /// The poll as the server last sent it: the base a Save keeps option ids from.
        private(set) var previous: PollContent
        private(set) var responseCount: Int
        /// Bumped when the screen must re-seed from `state` (see the container's `.id`).
        private(set) var screenGeneration = 0
        private(set) var isSaving = false
        /// Leaves the page: the poll page is underneath. The container wires the live navigator.
        var pop: () -> Void = {}

        private let actions: ActivityActionsProtocol
        private let report: (Error) -> Void
        private let lessonId: String?
        private let activityKey: String?
        /// The version the activity is stored in, and whether it is a program draft (a published one is reloaded by id, D16).
        private let storedVersionId: String?
        private let storedInADraft: Bool
        /// The page's background colour, kept on every Save.
        private var background: String
        /// The document the editor opened, kept so a Save carries the keys it doesn't edit (`style`, `lessonTheme`: D45, D20).
        private var opened: ActivityDocument?

        init(activityId: String, app: AppState? = nil, actions: ActivityActionsProtocol? = nil, report: ((Error) -> Void)? = nil) {
            let app = app ?? .shared
            let activity = app.activities[activityId]
            self.activityId = activityId
            if case .poll(let content)? = activity?.document.renderable {
                previous = content
            } else {
                previous = .empty
            }
            responseCount = activity?.responseCount ?? 0
            background = activity?.document.background.color ?? ActivityBackground.default.color
            opened = activity?.document
            activityKey = activity?.activityKey
            lessonId = activity.flatMap { app.lessonVersions[$0.lessonVersionId]?.lessonId }
            storedVersionId = activity?.lessonVersionId
            storedInADraft = activity.flatMap { app.lessonVersions[$0.lessonVersionId] }.map { $0.status == .draft } ?? true
            // Resolved here, not as default arguments: those are evaluated off the main actor.
            self.actions = actions ?? ActivityActions()
            self.report = report ?? Model.banner
        }

        /// A failed Save is user-initiated, so it surfaces the banner (/ios-error-surface). The form keeps the
        /// leader's edit, so Save again is the retry.
        private static func banner(_ error: Error) {
            AppState.shared.recordError(error, context: "PollEditorContainer.save", surface: true,
                                        friendlyMessage: "Couldn't save poll")
        }

        var state: PollEditorScreen.State { Self.state(previous, responseCount: responseCount) }

        // MARK: Mapping

        /// An empty poll seeds the two blank answers the editor needs (2–6 rows); the editing, swiped and
        /// dragging rows start at none.
        static func state(_ content: PollContent, responseCount: Int) -> PollEditorScreen.State {
            var answers = content.options.map(\.label)
            while answers.count < 2 { answers.append("") }
            return PollEditorScreen.State(
                question: content.question, description: content.description, answers: answers,
                choice: content.multiple ? "several" : "one",
                required: content.responseRequired, showResults: content.showResults,
                editingIndex: -1, swipedIndex: -1, draggingIndex: -1, responseCount: responseCount)
        }

        /// D13: labels are trimmed and a blank answer is dropped (so an untouched poll saves as the empty document); an answer whose label is unchanged keeps its option's id (each id once),
        /// any other gets a new one.
        static func content(from poll: PollEditorScreen.Poll, previous: PollContent, newID: () -> String) -> PollContent {
            var unclaimed = previous.options
            let labels = poll.answers
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            let options = labels.map { label -> PollContent.PollOption in
                if let kept = unclaimed.firstIndex(where: { $0.label == label }) {
                    return PollContent.PollOption(id: unclaimed.remove(at: kept).id, label: label)
                }
                return PollContent.PollOption(id: newID(), label: label)
            }
            return PollContent(
                question: poll.question.trimmingCharacters(in: .whitespacesAndNewlines),
                description: poll.description.trimmingCharacters(in: .whitespacesAndNewlines),
                options: options, multiple: poll.choice == "several",
                responseRequired: poll.required, showResults: poll.showResults)
        }

        // MARK: Save

        /// Saves the poll as the activity's whole document, then pops to the poll page (D7).
        func save(_ poll: PollEditorScreen.Poll) async {
            guard !isSaving else { return }
            isSaving = true
            defer { isSaving = false }
            let content = Self.content(from: poll, previous: previous, newID: { UUID().uuidString })
            do {
                try await actions.save(activityId: activityId, title: nil, document: .poll(content, background: background, previous: opened))
                pop()
            } catch ActivityActionsError.pollLocked {
                await showLocked()
            } catch {
                report(error)
            }
        }

        /// D19c: a member answered while this page was open. Reloads the draft and re-seeds the screen, which
        /// is locked from the count; the server refused with `POLL_LOCKED`, so the count is at least one even
        /// when the reloaded row carries none.
        private func showLocked() async {
            do {
                guard let lessonId else { throw LoadFailed() }
                // D16: a group's own (published) version is reloaded by its id; the lesson's draft is not its version.
                let rows: [ContentActivity]
                if !storedInADraft, let storedVersionId {
                    rows = try await actions.reloadVersion(id: storedVersionId)
                } else {
                    rows = try await actions.reloadDraft(lessonId: lessonId)
                }
                let row = rows.first { $0.activityKey == activityKey }
                if case .poll(let content)? = row?.document.renderable { previous = content; opened = row?.document }
                responseCount = max(row?.responseCount ?? responseCount, 1)
                screenGeneration += 1
            } catch {
                report(error)
            }
        }

        private struct LoadFailed: Error {}
    }
}
