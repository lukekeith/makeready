import SwiftUI

/// lesson-polish D8, lesson-cover D1/D10/D11: the `.editLessonTitle` destination — EditLessonScreen over one lesson's
/// title, cover toggle and cover theme. The model owns the Save rule and the saving and error state; this joins it
/// to the store, the navigator and sign-out. Back discards all three silently: the typed text lives only in the
/// screen and the toggle and theme only in the model.
struct LessonTitleEditContainer: View {
    let programId: String
    let lessonId: String

    @Environment(AuthManager.self) private var authManager
    @Environment(\.ui2Navigator) private var navigator
    @State private var model: LessonTitleEditModel
    /// D10: the "Remove the cover sheet?" confirm is up.
    @State private var askingToRemoveCover = false

    init(programId: String, lessonId: String) {
        self.programId = programId
        self.lessonId = lessonId
        _model = State(initialValue: LessonTitleEditModel(
            stored: AppState.shared.lessons[lessonId]?.title,
            rename: { title in
                try await ProgramActions().updateLessonTitle(programId: programId, lessonId: lessonId, title: title)
            },
            cover: Self.storedCover(lessonId: lessonId),
            coverOps: .live(lessonId: lessonId),
            coverLoaded: AppState.shared.draftVersionId(forLesson: lessonId).map { AppState.shared.lessonVersions[$0] != nil } ?? false))
    }

    var body: some View {
        EditLessonScreen(state: model.lessonState, onBack: { navigator.pop() },
                         onSave: { text in Task { await save(text) } }, canSave: model.canSave,
                         onCoverToggle: { on in
                             if Self.toggleCover(on, model: model, dismissKeyboard: { UI2Keyboard.dismiss() }) { askingToRemoveCover = true }
                         },
                         onCoverTheme: { model.setTheme($0) })
            .background(Token.layoutBackground.ignoresSafeArea())
            .task { await loadDraft() }
            .actionMenuPresentation(isPresented: askingToRemoveCover, onDismiss: { askingToRemoveCover = false }) {
                ActionMenuOverlay(
                    title: LessonTitleEditModel.removeCoverTitle,
                    message: LessonTitleEditModel.removeCoverBody,
                    actions: [.init(glyph: "", label: LessonTitleEditModel.removeCoverConfirm, tone: .destructive)],
                    doneLabel: LessonTitleEditModel.removeCoverKeep,
                    onSelect: { _ in
                        model.confirmRemoveCover()
                        askingToRemoveCover = false
                    },
                    onDone: { askingToRemoveCover = false })
            }
    }

    /// The toggle's tap. True when the D10 confirm must be asked — and then the keyboard goes first: the title field
    /// holds focus from the moment the page opens and Return keeps it (D22), while the confirm is drawn at the foot
    /// of the screen, under the keyboard (agent walk round 1).
    @MainActor
    static func toggleCover(_ on: Bool, model: LessonTitleEditModel, dismissKeyboard: () -> Void) -> Bool {
        guard model.setCover(on) else { return false }
        dismissKeyboard()
        return true
    }

    /// The lesson's cover in the draft the store already holds; nil when it has none or the draft is not loaded.
    private static func storedCover(lessonId: String) -> StoredCover? {
        AppState.shared.draftVersionId(forLesson: lessonId).flatMap { StoredCover.from(AppState.shared.activities(forVersion: $0)) }
    }

    /// The toggle waits for the draft: its cover decides whether the toggle starts on.
    @MainActor
    private func loadDraft() async {
        guard !model.isCoverLoaded else { return }
        do {
            try await ActivityActions().loadDraft(lessonId: lessonId)
            model.adoptStoredCover(Self.storedCover(lessonId: lessonId))
        } catch {
            // A failed read leaves the toggle locked rather than guessing; the leader can still rename (console only).
            AppState.shared.recordError(error, context: "LessonTitleEditContainer.loadDraft", surface: false)
        }
    }

    @MainActor
    private func save(_ text: String) async {
        let destination = UI2Destination.editLessonTitle(programId: programId, lessonId: lessonId)
        switch await model.save(text) {
        case .saved:
            WatchLog.note("lesson title: save ok")
            navigator.popIfTop(destination)
        case .failed:
            WatchLog.note("lesson title: save failed")
            // The inline line is the leader's feedback; the console records why (ios-error-surface).
            AppState.shared.recordError(model.lastError ?? APIError.invalidResponse,
                                        context: "LessonTitleEditContainer.save", surface: false)
        case .gone:
            WatchLog.note("lesson title: save failed")
            // D8: the lesson is gone or out of scope — forget it, say so, back to the program page.
            ProgramActions().forgetLesson(programId: programId, lessonId: lessonId)
            AppState.shared.recordError(model.lastError ?? APIError.invalidResponse,
                                        context: "LessonTitleEditContainer.save", surface: true,
                                        friendlyMessage: LessonTitleEditModel.goneMessage)
            navigator.popIfTop(destination)
        case .signOut:
            // ui2-shell D27: a 401 ends the session; UI2Root then shows Login.
            do { try await authManager.signOut() } catch {
                AppState.shared.recordError(error, context: "LessonTitleEditContainer.signOut", surface: false)
            }
        case .cancelled, .ignored:
            break
        }
    }
}

/// The cover to change is not in the store (it was deleted elsewhere); the save fails and says so.
private struct MissingCover: Error {}

extension LessonTitleEditModel.CoverOps {
    /// The cover writes on the lesson's draft, loaded first when it is not in state (as the New Activity page does).
    static func live(lessonId: String) -> Self {
        let drafts = ActivityNewContainer.Actions.live
        return Self(
            create: { theme in
                let versionId = try await drafts.draftVersionId(lessonId)
                try await ActivityActions().create(versionId: versionId, kind: "cover", title: ActivityDocument.coverTitle,
                                                   document: .cover(theme: theme))
                // The server put the cover first and shifted the rest; the store follows.
                do { _ = try await ActivityActions().reloadVersion(id: versionId) } catch {
                    AppState.shared.recordError(error, context: "LessonTitleEditContainer.createCover", surface: false)
                }
            },
            setTheme: { activityId, theme in
                guard let activity = AppState.shared.activities[activityId] else { throw MissingCover() }
                let document = activity.document.updating { $0[path: ["content", "theme"]] = .string(theme.rawValue) }
                try await ActivityActions().save(activityId: activityId, title: nil, document: document)
            },
            delete: { activityId in
                try await ActivityActions().delete(activityId: activityId)
            },
            existing: {
                let versionId = try await drafts.draftVersionId(lessonId)
                return StoredCover.from(try await ActivityActions().reloadVersion(id: versionId))
            })
    }
}

/// Ends text entry wherever it is: the first responder resigns and the keyboard goes.
enum UI2Keyboard {
    @MainActor
    static func dismiss() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}
