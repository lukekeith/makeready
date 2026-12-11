import SwiftUI

/// lesson-polish D8: the `.editLessonTitle` destination — EditTextSingleFieldScreen over one lesson's title.
/// The model owns the Save rule and the saving and error state; this joins it to the store, the navigator and
/// sign-out. Back discards silently: the typed text lives only in the screen.
struct LessonTitleEditContainer: View {
    let programId: String
    let lessonId: String

    @Environment(AuthManager.self) private var authManager
    @Environment(\.ui2Navigator) private var navigator
    @State private var model: LessonTitleEditModel

    init(programId: String, lessonId: String) {
        self.programId = programId
        self.lessonId = lessonId
        _model = State(initialValue: LessonTitleEditModel(
            stored: AppState.shared.lessons[lessonId]?.title,
            rename: { title in
                try await ProgramActions().updateLessonTitle(programId: programId, lessonId: lessonId, title: title)
            }))
    }

    var body: some View {
        EditTextSingleFieldScreen(state: model.state, onBack: { navigator.pop() },
                                  onSave: { text in Task { await save(text) } }, canSave: model.canSave)
            .background(Token.layoutBackground.ignoresSafeArea())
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
