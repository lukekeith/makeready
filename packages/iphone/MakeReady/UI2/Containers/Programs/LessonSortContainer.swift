import SwiftUI

/// lesson-sort D1-D4, D7-D10, D12, D13, D15, D17, D19-D21: the `.lessonSort` destination. Joins the model
/// (`LessonSortModel`), the d2m screens (`ActivitySortScreen` for the grid, `LessonPreviewScreen` for the
/// overlay), the stores that hold the lessons and their images, and the shell's back and sign-out. The grid
/// opens from the lessons the program page reads, so it is there when the push animates in; the load runs under it.
struct LessonSortContainer: View {
    let programId: String

    /// A banner: its words, and whether it offers Retry.
    struct Banner: Equatable {
        let message: String
        let retries: Bool
    }

    static let title = "Sort lessons"
    static let saveFailedMessage = "Couldn't save the order"
    static let changedElsewhereMessage = "This program changed. Reopen Sort lessons to try again."
    static let loadFailedMessage = "Couldn't load the lessons"

    @Environment(AuthManager.self) private var authManager
    @Environment(\.ui2Navigator) private var navigator
    /// D13: this page's veto on the shell's edge swipe.
    @Environment(\.ui2BackSwipeGuard) private var backSwipe
    @Environment(\.ui2HostsOverlays) private var hosted
    @State private var model: LessonSortModel
    /// The overlay's 220 pt pages: only the showing lesson's window stays cached (D9, D20).
    @State private var pageImages = LessonPageImages()
    /// Bumped when an image lands in the cache, so the grid and the overlay re-read it.
    @State private var imagesSeeded = 0
    /// D13: the C-066 "Discard changes" confirmation is up.
    @State private var discardMenuOpen = false

    /// D19: the model starts from the lessons the program page reads, so the grid is there at once.
    init(programId: String) {
        self.programId = programId
        _model = State(initialValue: LessonSortModel(programId: programId,
                                                     lessons: AppState.shared.lessonsFor(programId: programId)))
    }

    private var destination: UI2Destination { .lessonSort(programId: programId) }

    // MARK: - Pure helpers

    /// A lesson's first page, nil for an empty lesson.
    private static func firstPage(_ lesson: Lesson) -> ActivitySummary? { LessonSortModel.pages(of: lesson).first }

    /// D1-D4, D21: the cards in working order. A picture is used only once cached.
    @MainActor
    static func screenState(_ model: LessonSortModel, media: [String: MediaMapEntry], catalogue: DesignCatalogue,
                            isCached: (String) -> Bool) -> ActivitySortScreen.State {
        let first = model.lessons.map(firstPage)
        let images = first.enumerated().map { place, page -> String in
            guard let page else { return "" }
            // D20: a cover is the lesson's first card, drawn with its title and its day in the working order.
            let image = StudyProgramHomeMapper.slideImage(page, media: media, lessonTitle: model.lessons[place].title, day: place + 1,
                                                         in: catalogue)
            return !image.isEmpty && isCached(image) ? image : ""
        }
        return .init(itemIDs: model.lessons.map(\.id),
                     itemImages: images,
                     itemGlyphs: first.map { $0.map { ActivityEntry.slideGlyph(for: $0.kind) } ?? "" },
                     itemLabels: model.lessons.enumerated().map { place, lesson in
                         let title = lesson.title ?? ""
                         return title.isEmpty ? "Day \(place + 1)" : title
                     },
                     saving: model.isSaving,
                     saveEnabled: model.saveEnabled,
                     dragEnabled: model.dragEnabled,
                     title: Self.title)
    }

    /// D7-D9: the overlay's state, nil when closed. A page shows its 220 pt render when cached, else the rail's
    /// image when cached, else nothing; an empty lesson passes empty lists.
    @MainActor
    static func previewState(_ model: LessonSortModel, media: [String: MediaMapEntry], catalogue: DesignCatalogue,
                             isCached: (String) -> Bool) -> LessonPreviewScreen.State? {
        guard let index = model.previewIndex else { return nil }
        let lesson = model.lessons[index]
        let pages = LessonSortModel.pages(of: lesson)
        let images = pages.map { page -> String in
            let wide = ActivityThumbnail.key(in: catalogue, for: page, width: ActivityThumbnail.pageWidth,
                                             lessonTitle: lesson.title, day: index + 1)
            if !wide.isEmpty, isCached(wide) { return wide }
            let rail = StudyProgramHomeMapper.slideImage(page, media: media, lessonTitle: lesson.title, day: index + 1,
                                                        in: catalogue)
            return !rail.isEmpty && isCached(rail) ? rail : ""
        }
        return .init(title: lesson.title ?? "",
                     dayLabel: "DAY \(index + 1)",
                     pageImages: images,
                     pageGlyphs: pages.map { ActivityEntry.slideGlyph(for: $0.kind) },
                     pageLabels: pages.map(\.title),
                     pageIndex: model.previewPage,
                     hasPrevious: index > 0,
                     hasNext: index < model.lessons.count - 1)
    }

    /// D12: the banner a save outcome shows, nil for none.
    static func saveBanner(for outcome: LessonSortModel.SaveOutcome) -> Banner? {
        switch outcome {
        case .failed: return Banner(message: saveFailedMessage, retries: true)
        case .changedElsewhere: return Banner(message: changedElsewhereMessage, retries: false)
        case .saved, .cancelled, .signOut, .ignored: return nil
        }
    }

    /// D19: the banner a load outcome shows, nil for none.
    static func loadBanner(for outcome: LessonSortModel.LoadOutcome) -> Banner? {
        switch outcome {
        case .failed: return Banner(message: loadFailedMessage, retries: true)
        case .gone: return Banner(message: StudyProgramHomeContainer.goneMessage, retries: false)
        case .loaded, .cancelled, .signOut, .ignored: return nil
        }
    }

    /// Every rail image the grid may draw.
    @MainActor
    private static func gridImageKeys(_ model: LessonSortModel, media: [String: MediaMapEntry],
                                      catalogue: DesignCatalogue) -> [String] {
        model.lessons.enumerated().compactMap { place, lesson in
            firstPage(lesson).map { StudyProgramHomeMapper.slideImage($0, media: media, lessonTitle: lesson.title, day: place + 1, in: catalogue) }
        }.filter { !$0.isEmpty }
    }

    /// What the overlay's pages draw from: each page's 220 pt render key (it changes with the document) and its poster
    /// URL. A load that lands under an open preview with an edited document changes it, so the pages draw again.
    @MainActor
    private static func previewImageKeys(_ model: LessonSortModel, media: [String: MediaMapEntry],
                                         catalogue: DesignCatalogue) -> [String] {
        windowPages(model).flatMap { entry -> [String] in
            let page = entry.page
            let poster = StudyProgramHomeMapper.slideImage(page, media: media, lessonTitle: entry.lessonTitle, day: entry.day, in: catalogue)
            let wide = ActivityThumbnail.key(in: catalogue, for: page, width: ActivityThumbnail.pageWidth,
                                             lessonTitle: entry.lessonTitle, day: entry.day)
            return [page.id, wide] + (poster.hasPrefix("http") ? [poster] : [])
        }
    }

    /// A page of the overlay's window with the lesson it is in: a cover draws that lesson's title and day (D20).
    private struct WindowPage {
        let page: ActivitySummary
        let lessonTitle: String?
        let day: Int
    }

    /// The pages of the showing lesson and its neighbours, in order (empty when closed), each with its lesson's title
    /// and its day in the working order.
    @MainActor
    private static func windowPages(_ model: LessonSortModel) -> [WindowPage] {
        model.previewWindow.flatMap { lesson -> [WindowPage] in
            let day = (model.lessons.firstIndex { $0.id == lesson.id } ?? 0) + 1
            return LessonSortModel.pages(of: lesson).map { WindowPage(page: $0, lessonTitle: lesson.title, day: day) }
        }
    }

    // MARK: - Body

    var body: some View {
        let _ = imagesSeeded
        let media = AppState.shared.mediaMap
        let catalogue = AppState.shared.designCatalogue
        let preview = Self.previewState(model, media: media, catalogue: catalogue, isCached: Self.isCached)
        return ActivitySortScreen(
            state: Self.screenState(model, media: media, catalogue: catalogue, isCached: Self.isCached),
            onMove: { from, to in
                if model.move(from: from, to: to) { WatchLog.note(LessonSortModel.moveNote(from: from, to: to)) }
            },
            onBack: back,
            onSave: { Task { await save() } },
            onTap: openPreview
        )
        .ui2PushedPageFill()
        .lessonPreviewPresentation(preview.map { state in
            LessonPreviewScreen(state: state,
                                onPage: { model.showPage($0) },
                                onPreviousLesson: { stepLesson(by: -1) },
                                onNextLesson: { stepLesson(by: 1) },
                                onClose: closePreview)
        }, hosted: hosted)
        // D13: "Discard changes" as the main button, Done keeps the page. Hosted by the shell's `.ui2OverlayHost()`.
        .actionMenuPresentation(isPresented: discardMenuOpen, onDismiss: { discardMenuOpen = false }) {
            ActionMenuOverlay(
                actions: [],
                onDone: { discardMenuOpen = false },
                confirmLabel: EditGroupCoverContainer.discardLabel,
                onConfirm: {
                    discardMenuOpen = false
                    // A save the banner's Retry started is already in flight; the order is not discarded then.
                    guard EditGroupCoverContainer.discardPops(isSaving: model.isSaving) else { return }
                    leave()
                }
            )
        }
        .onAppear { installBackSwipeGuard() }
        // An unvetoed edge swipe pops without Back: a banner's Retry must not reload or save for a page that is gone.
        .onDisappear {
            model.close()
            pageImages.clear()
        }
        .task { await load() }
        // D2: the grid's images, seeded as the program page does it; the page redraws when one lands.
        .task(id: Self.gridImageKeys(model, media: media, catalogue: catalogue)) {
            let app = AppState.shared
            var seeded = false
            for (place, lesson) in model.lessons.enumerated() {
                guard let first = Self.firstPage(lesson) else { continue }
                if await ActivityThumbnail.seed([first], media: app.mediaMap, lessonTitle: lesson.title, day: place + 1) { seeded = true }
            }
            let remote = Self.gridImageKeys(model, media: app.mediaMap, catalogue: app.designCatalogue).filter { $0.hasPrefix("http") }
            if await UI2ImageLoader.seed(remote, context: "LessonSortContainer") { seeded = true }
            if seeded { imagesSeeded += 1 }
        }
        // D9, D20: the overlay's pages for the showing lesson and its neighbours; again when the window moves.
        .task(id: Self.previewImageKeys(model, media: media, catalogue: catalogue)) {
            await showPreviewImages()
        }
    }

    private static func isCached(_ url: String) -> Bool {
        URL(string: url).map { Ui2ImageCache.shared.image(for: $0) != nil } ?? false
    }

    // MARK: - The overlay (D7-D9, D17, D20)

    private func openPreview(at index: Int) {
        if model.openPreview(at: index) { WatchLog.note("lesson sort: preview open") }
    }

    private func closePreview() {
        model.closePreview()
        pageImages.clear()
        WatchLog.note("lesson sort: preview closed")
    }

    /// D8: a step changes the lesson and its page in the same call, so the screen's sliding flag never outlives the inputs.
    private func stepLesson(by delta: Int) {
        let from = model.previewIndex
        guard model.stepLesson(by: delta), let from, let to = model.previewIndex else { return }
        WatchLog.note(LessonSortModel.stepNote(from: from, to: to))
    }

    @MainActor
    private func showPreviewImages() async {
        guard model.previewLessonId != nil else {
            pageImages.clear()
            return
        }
        let app = AppState.shared
        let window = Self.windowPages(model)
        let pages = window.map(\.page)
        let context = Dictionary(window.map { ($0.page.id, (title: $0.lessonTitle, day: Optional($0.day))) },
                                 uniquingKeysWith: { first, _ in first })
        // A page's URL string changes when its 220 pt render lands (rail stand-in, then the render), so the swap shows.
        await pageImages.show(pages, media: app.mediaMap, catalogue: app.designCatalogue, context: { context[$0.id] ?? (nil, nil) },
                              onLanded: { imagesSeeded += 1 })
        let posters = window.map { StudyProgramHomeMapper.slideImage($0.page, media: app.mediaMap, lessonTitle: $0.lessonTitle, day: $0.day, in: app.designCatalogue) }
            .filter { $0.hasPrefix("http") }
        if await UI2ImageLoader.seed(posters, context: "LessonSortContainer.preview") { imagesSeeded += 1 }
    }

    // MARK: - Back (D13)

    private func back() {
        switch model.backAction {
        case .pop: leave()
        case .confirmDiscard: discardMenuOpen = true
        case .ignore: break
        }
    }

    private func leave() {
        model.close()
        pageImages.clear()
        navigator.pop()
    }

    /// D13: the edge swipe is vetoed unless it would simply pop; a vetoed swipe asks to discard as Back does,
    /// and does nothing while the overlay is open or a save runs.
    private func installBackSwipeGuard() {
        backSwipe?.blocksBackSwipe = { [weak model] in model?.swipeAction != .pop }
        backSwipe?.onBlockedBackSwipe = { [weak model] in
            if model?.swipeAction == .confirmDiscard { discardMenuOpen = true }
        }
    }

    // MARK: - Load (D19)

    @MainActor
    private func load() async {
        let outcome = await model.load()
        switch outcome {
        case .signOut: await signOut()
        case .gone:
            surface(Self.loadBanner(for: outcome), context: "LessonSortContainer.load", retry: nil)
            // D19: back to the program page once the push has settled; a page already left pops nothing.
            try? await Task.sleep(for: StudyProgramHomeContainer.pushSettle)
            navigator.popIfTop(destination)
        case .failed:
            surface(Self.loadBanner(for: outcome), context: "LessonSortContainer.load", retry: { Task { await load() } })
        case .loaded, .cancelled, .ignored: break
        }
    }

    // MARK: - Save (D10, D12)

    @MainActor
    private func save() async {
        let outcome = await model.save()
        switch outcome {
        case .saved:
            WatchLog.note("lesson sort: saved")
            // The program page reads the store's new order, so no reload; only if this page is still the top one.
            pageImages.clear()
            navigator.popIfTop(destination)
        case .signOut: await signOut()
        case .failed, .changedElsewhere:
            WatchLog.note("lesson sort: save failed")
            let banner = Self.saveBanner(for: outcome)
            surface(banner, context: "LessonSortContainer.save", retry: banner?.retries == true ? { Task { await save() } } : nil)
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
            AppState.shared.recordError(error, context: "LessonSortContainer.signOut", surface: false)
        }
    }
}

/// D7: the overlay is handed up to the shell's `.ui2OverlayHost()` when it hosts overlays, else drawn in place.
/// It crossfades by the host's default; never a sheet or a full-screen cover.
private struct LessonPreviewPresentation: ViewModifier {
    let screen: LessonPreviewScreen?
    let hosted: Bool

    func body(content: Content) -> some View {
        if hosted {
            content.hostedOverlay(screen.map { UI2HostedOverlay(view: AnyView($0)) })
        } else {
            content.overlay { if let screen { screen } }
        }
    }
}

private extension View {
    func lessonPreviewPresentation(_ screen: LessonPreviewScreen?, hosted: Bool) -> some View {
        modifier(LessonPreviewPresentation(screen: screen, hosted: hosted))
    }
}
