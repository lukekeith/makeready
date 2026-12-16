import SwiftUI

/// activity-sort D4-D6, D9-D11, D14-D16, D19, D20: the `.activitySort` destination. Joins the model
/// (`ActivitySortModel`), the d2m screen (`ActivitySortScreen`), the stores that hold the lesson row
/// and its images, and the shell's back and sign-out. The grid opens from the lesson row the rail
/// reads, so it is there when the push animates in; the draft loads under it.
struct ActivitySortContainer: View {
    let programId: String
    let lessonId: String

    /// A banner: its words, and whether it offers Retry.
    struct Banner: Equatable {
        let message: String
        let retries: Bool
    }

    static let saveFailedMessage = "Couldn't save the order"
    static let changedElsewhereMessage = "This lesson changed. Reopen Sort activities to try again."
    static let loadFailedMessage = "Couldn't load the activities"

    @Environment(AuthManager.self) private var authManager
    @Environment(\.ui2Navigator) private var navigator
    /// D11: this page's veto on the shell's edge swipe.
    @Environment(\.ui2BackSwipeGuard) private var backSwipe
    @State private var model: ActivitySortModel
    /// Bumped when an image lands in the cache, so the grid re-reads it.
    @State private var imagesSeeded = 0
    /// D11: the C-066 "Discard changes" confirmation is up.
    @State private var discardMenuOpen = false

    /// D19: the model starts from the lesson row the rail reads, so the grid is there at once.
    init(programId: String, lessonId: String) {
        self.programId = programId
        self.lessonId = lessonId
        _model = State(initialValue: ActivitySortModel(lessonId: lessonId,
                                                       rows: AppState.shared.lessons[lessonId]?.activities ?? []))
    }

    private var destination: UI2Destination { .activitySort(programId: programId, lessonId: lessonId) }

    // MARK: - Pure helpers

    /// D4, D15, D20: the previews in working order. An image is used only once cached; when the draft's
    /// copy of a page is not drawn yet, the opening row's image for the same `activityKey` stands in.
    @MainActor
    static func screenState(_ model: ActivitySortModel, media: [String: MediaMapEntry], catalogue: DesignCatalogue,
                            isCached: (String) -> Bool) -> ActivitySortScreen.State {
        let opening = Dictionary(model.openingRows.map { ($0.activityKey, StudyProgramHomeMapper.slideImage($0, media: media, in: catalogue)) },
                                 uniquingKeysWith: { first, _ in first })
        let images = model.rows.map { row -> String in
            let own = StudyProgramHomeMapper.slideImage(row, media: media, in: catalogue)
            if !own.isEmpty, isCached(own) { return own }
            if let earlier = opening[row.activityKey], !earlier.isEmpty, isCached(earlier) { return earlier }
            return ""
        }
        return .init(itemIDs: model.rows.map(\.activityKey),
                     itemImages: images,
                     itemGlyphs: model.rows.map { ActivityEntry.slideGlyph(for: $0.kind) },
                     itemLabels: model.rows.map(\.title),
                     saving: model.isSaving,
                     saveEnabled: model.saveEnabled,
                     dragEnabled: model.dragEnabled)
    }

    /// D10: the banner a save outcome shows, nil for none.
    static func saveBanner(for outcome: ActivitySortModel.SaveOutcome) -> Banner? {
        switch outcome {
        case .failed: return Banner(message: saveFailedMessage, retries: true)
        case .changedElsewhere: return Banner(message: changedElsewhereMessage, retries: false)
        case .saved, .cancelled, .signOut, .ignored: return nil
        }
    }

    /// D19: the banner a load outcome shows, nil for none.
    static func loadBanner(for outcome: ActivitySortModel.LoadOutcome) -> Banner? {
        switch outcome {
        case .failed: return Banner(message: loadFailedMessage, retries: true)
        case .gone: return Banner(message: loadFailedMessage, retries: false)
        case .loaded, .cancelled, .signOut, .ignored: return nil
        }
    }

    /// Every image the grid may draw: each row's own, and the opening row's.
    @MainActor
    private static func imageKeys(_ model: ActivitySortModel, media: [String: MediaMapEntry],
                                  catalogue: DesignCatalogue) -> [String] {
        (model.rows + model.openingRows).map { StudyProgramHomeMapper.slideImage($0, media: media, in: catalogue) }.filter { !$0.isEmpty }
    }

    // MARK: - Body

    var body: some View {
        let _ = imagesSeeded
        return ActivitySortScreen(
            state: Self.screenState(model, media: AppState.shared.mediaMap, catalogue: AppState.shared.designCatalogue, isCached: Self.isCached),
            onMove: { from, to in
                if model.move(from: from, to: to) { WatchLog.note(ActivitySortModel.moveNote(from: from, to: to)) }
            },
            onBack: back,
            onSave: { Task { await save() } }
        )
        .ui2PushedPageFill()
        // D11: "Discard changes" as the main button, Done keeps the page. Hosted by the shell's `.ui2OverlayHost()`.
        .actionMenuPresentation(isPresented: discardMenuOpen, onDismiss: { discardMenuOpen = false }) {
            ActionMenuOverlay(
                actions: [],
                onDone: { discardMenuOpen = false },
                confirmLabel: EditGroupCoverContainer.discardLabel,
                onConfirm: {
                    discardMenuOpen = false
                    // D11: a save the banner's Retry started is already in flight; the order is not discarded then.
                    guard EditGroupCoverContainer.discardPops(isSaving: model.isSaving) else { return }
                    model.close()
                    navigator.pop()
                }
            )
        }
        .onAppear { installBackSwipeGuard() }
        // An unvetoed edge swipe pops without Back: a banner's Retry must not reload or save for a page that is gone.
        .onDisappear { model.close() }
        .task { await load() }
        // D4: the rail's images, seeded as the program page does it; the page redraws when one lands.
        .task(id: Self.imageKeys(model, media: AppState.shared.mediaMap, catalogue: AppState.shared.designCatalogue)) {
            let app = AppState.shared
            var seeded = await ActivityThumbnail.seed(model.rows + model.openingRows, media: app.mediaMap)
            let remote = Self.imageKeys(model, media: app.mediaMap, catalogue: app.designCatalogue).filter { $0.hasPrefix("http") }
            if await UI2ImageLoader.seed(remote, context: "ActivitySortContainer") { seeded = true }
            if seeded { imagesSeeded += 1 }
        }
    }

    private static func isCached(_ url: String) -> Bool {
        URL(string: url).map { Ui2ImageCache.shared.image(for: $0) != nil } ?? false
    }

    // MARK: - Back (D11)

    private func back() {
        switch model.backAction {
        case .pop:
            model.close()
            navigator.pop()
        case .confirmDiscard: discardMenuOpen = true
        case .ignore: break
        }
    }

    /// D11: the edge swipe is vetoed while a change or a save is in the way; a vetoed swipe asks to
    /// discard as Back does, or does nothing while saving.
    private func installBackSwipeGuard() {
        backSwipe?.blocksBackSwipe = { [weak model] in model?.blocksBack ?? false }
        backSwipe?.onBlockedBackSwipe = { [weak model] in
            if model?.backAction == .confirmDiscard { discardMenuOpen = true }
        }
    }

    // MARK: - Load (D19)

    @MainActor
    private func load() async {
        let outcome = await model.load()
        switch outcome {
        case .signOut: await signOut()
        case .gone:
            surface(Self.loadBanner(for: outcome), context: "ActivitySortContainer.load", retry: nil)
            // D19: back to the program page once the push has settled; a page already left pops nothing.
            try? await Task.sleep(for: StudyProgramHomeContainer.pushSettle)
            navigator.popIfTop(destination)
        case .failed:
            surface(Self.loadBanner(for: outcome), context: "ActivitySortContainer.load", retry: { Task { await load() } })
        case .loaded, .cancelled, .ignored: break
        }
    }

    // MARK: - Save (D9, D10)

    @MainActor
    private func save() async {
        let outcome = await model.save()
        switch outcome {
        case .saved:
            WatchLog.note("sort: saved")
            // The rail reads the store's new order; only if this page is still the top one.
            navigator.popIfTop(destination)
        case .signOut: await signOut()
        case .failed, .changedElsewhere:
            WatchLog.note("sort: save failed")
            let banner = Self.saveBanner(for: outcome)
            surface(banner, context: "ActivitySortContainer.save", retry: banner?.retries == true ? { Task { await save() } } : nil)
        case .cancelled, .ignored: break
        }
    }

    /// The top banner, for an action the leader just took (ios-error-surface).
    @MainActor
    private func surface(_ banner: Banner?, context: String, retry: (() -> Void)?) {
        guard let banner else { return }
        AppState.shared.recordError(model.lastError ?? APIError.invalidResponse, context: context, surface: true,
                                    friendlyMessage: banner.message, retry: retry)
    }

    /// ui2-shell D27: a 401 ends the session; UI2Root then shows Login.
    @MainActor
    private func signOut() async {
        do { try await authManager.signOut() } catch {
            AppState.shared.recordError(error, context: "ActivitySortContainer.signOut", surface: false)
        }
    }
}
