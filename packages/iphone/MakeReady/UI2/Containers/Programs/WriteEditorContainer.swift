import SwiftUI

/// write-activity D1/D2/D18/D20/D22: the `.writeEditor` destination — `write-editor` over one write activity. It maps
/// the activity's write to `WriteEditorScreen.State`, saves the leader's edit as the activity's whole document and
/// pops back to the write page. A write with responses is locked: the screen shows its own locked state, and a Save
/// the server refuses with 409 `WRITE_LOCKED` reloads the draft so the screen locks, with no banner.
struct WriteEditorContainer: View {
    /// The destination this page is, so Back and Save pop this page and no other.
    private let route: UI2Destination

    @Environment(\.ui2Navigator) private var navigator
    @State private var model: Model
    /// Pure UI: whether the screen's title or description has the keyboard.
    @State private var inputFocused = false
    /// The leader's in-flight edit as the screen reports it (an edit buffer, not server data), and whether the
    /// pinned header's Done may save it.
    @State private var editedWrite: WriteEditorScreen.Write?
    @State private var doneEnabled = false

    init(activityId: String) {
        route = .writeEditor(activityId: activityId)
        _model = State(initialValue: Model(activityId: activityId))
    }

    var body: some View {
        // The header is pinned under the status bar and the form scrolls beneath it, as the poll editor does.
        VStack(spacing: 0) {
            WriteEditorScreen.header(locked: model.state.responseCount > 0, onBack: { model.pop() }, showsDone: inputFocused,
                                     onDone: WriteEditorScreen.dismissKeyboard, doneEnabled: doneEnabled,
                                     onSave: { if let write = editedWrite { Task { await model.save(write) } } })
                .animation(.default, value: inputFocused)
            ScrollView(.vertical) {
                WriteEditorScreen(
                    state: model.state,
                    showsHeader: false,
                    onBack: { model.pop() },
                    onSave: { write in Task { await model.save(write) } },
                    onFocusChange: { inputFocused = $0 },
                    onFormChange: { write, canSave in
                        editedWrite = write
                        doneEnabled = canSave
                    }
                )
                // The screen seeds its form from `State` once, at init; a reload (the lock) re-seeds it.
                .id(model.screenGeneration)
                // A re-seeded screen (the lock) starts unedited, so the pinned Done goes dark with it.
                .onChange(of: model.screenGeneration) { _, _ in editedWrite = nil; doneEnabled = false }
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
        /// The write as the server last sent it: the base a Save keeps the placeholder from.
        private(set) var previous: WriteContent
        private(set) var responseCount: Int
        /// Bumped when the screen must re-seed from `state` (see the container's `.id`).
        private(set) var screenGeneration = 0
        private(set) var isSaving = false
        /// Leaves the page: the write page is underneath. The container wires the live navigator.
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
            if case .write(let content)? = activity?.document.renderable {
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
            AppState.shared.recordError(error, context: "WriteEditorContainer.save", surface: true,
                                        friendlyMessage: "Couldn't save write")
        }

        var state: WriteEditorScreen.State { Self.state(previous, responseCount: responseCount) }

        // MARK: Mapping

        /// D20: the saved values seed from the stored content too, so an untouched write (a legacy one included)
        /// keeps Done dim.
        static func state(_ content: WriteContent, responseCount: Int) -> WriteEditorScreen.State {
            WriteEditorScreen.State(
                title: content.title, description: content.description, required: content.responseRequired,
                responseCount: responseCount, focused: false,
                savedTitle: content.title, savedDescription: content.description, savedRequired: content.responseRequired)
        }

        /// D8: title and description are trimmed; the placeholder is kept from the stored write.
        static func content(from write: WriteEditorScreen.Write, previous: WriteContent) -> WriteContent {
            WriteContent(
                title: write.title.trimmingCharacters(in: .whitespacesAndNewlines),
                description: write.description.trimmingCharacters(in: .whitespacesAndNewlines),
                responseRequired: write.required, placeholder: previous.placeholder)
        }

        // MARK: Save

        /// Saves the write as the activity's whole document, then pops to the write page (D18).
        func save(_ write: WriteEditorScreen.Write) async {
            guard !isSaving else { return }
            isSaving = true
            defer { isSaving = false }
            let content = Self.content(from: write, previous: previous)
            do {
                try await actions.save(activityId: activityId, title: nil, document: .write(content, background: background, previous: opened))
                pop()
            } catch ActivityActionsError.writeLocked {
                await showLocked()
            } catch {
                report(error)
            }
        }

        /// D2/D22: a member answered while this page was open. Reloads the draft and re-seeds the screen, which
        /// is locked from the count; the server refused with `WRITE_LOCKED`, so the count is at least one even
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
                if case .write(let content)? = row?.document.renderable { previous = content; opened = row?.document }
                responseCount = max(row?.responseCount ?? responseCount, 1)
                screenGeneration += 1
            } catch {
                report(error)
            }
        }

        private struct LoadFailed: Error {}
    }
}
