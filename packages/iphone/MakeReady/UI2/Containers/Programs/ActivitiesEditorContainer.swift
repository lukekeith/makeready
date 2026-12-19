import SwiftUI

/// Where the editor sends the leader: the viewer and the image pick (push), another activity or the
/// type picker (in place), back (pop).
@MainActor
protocol ActivitiesEditorNavigating: AnyObject {
    func push(_ destination: UI2Destination)
    /// bible-verse-picker D12: push several pages, in order, as one path write.
    func pushAll(_ destinations: [UI2Destination])
    func replace(with destination: UI2Destination)
    func pop()
    /// bible-verse-picker D2: the stack depth a Bible pick returns to.
    var depth: Int { get }
}

extension ActivitiesEditorNavigating {
    var depth: Int { 0 }
    func pushAll(_ destinations: [UI2Destination]) { destinations.forEach(push) }
}

/// text-activity D16/D17/D22/D33/D39/D40/D46: the `.activitiesEditor` destination. It owns the
/// activity's edit buffer — the whole document, patched by each of the screen's object edits so every
/// field the screen doesn't edit passes through — maps it to `ActivitiesEditorScreen.State`, and saves
/// it whole on Done, optimistically: the canvas commits at once and the PUT runs behind (§3 Saving).
/// A save refused with 409 `NOT_DRAFT` reloads the draft, finds the activity by `activityKey` and
/// re-PUTs once; a failure after that raises the screen's "Couldn't save activity" alert (D46).
/// Backing out of an untouched activity deletes it (D16).
struct ActivitiesEditorContainer: View {
    /// The destination this page is, for `replace` and `pop`.
    private let route: UI2Destination

    static let loadContext = "ActivitiesEditorContainer.load"

    @Environment(\.ui2Navigator) private var navigator
    @Environment(\.scenePhase) private var scenePhase
    /// This page's veto on the shell's edge swipe: leaving always runs `back()` (save or D16 delete).
    @Environment(\.ui2BackSwipeGuard) private var backSwipe
    @Environment(AuthManager.self) private var authManager: AuthManager?
    @State private var model: Model
    /// Bumped when the background image lands in Ui2ImageCache, which SwiftUI does not observe.
    @State private var imagesSeeded = 0
    /// How far the keyboard reaches up the screen: the screen lifts its slide strip by this (§2 item 6), and the
    /// cover's Text panel rises with it.
    @State private var coverKeyboardOverlap: CGFloat = 0
    /// What the cover's Background panel shows for the Image option (editor-thumb-and-bar, as activities-editor §56).
    enum ImageControl: Equatable {
        /// Colour or Gradient is selected: nothing.
        case none
        /// D12: Image is selected with no image yet — one button that opens the chooser (Uploading…, disabled, while
        /// a picked photo is read and uploaded).
        case choose(label: String, enabled: Bool)
        /// Image is selected with an image set: its thumbnail beside the Image option; a tap opens the chooser. While
        /// a photo uploads it is disabled under a spinner.
        case thumbnail(uploading: Bool)
    }

    /// theme-backgrounds D22: only text and Bible pages (`.activity`) and the lesson cover have a background-image
    /// control; poll, write, YouTube and video pages are colour only.
    static func offersBackgroundImage(canvasContent: Model.CanvasContent) -> Bool {
        switch canvasContent {
        case .activity, .cover: return true
        case .typeGrid, .readOnly, .videoRecorder, .videoPending, .poll, .write, .youtube: return false
        }
    }

    static func imageControl(option: String, hasImage: Bool, uploading: Bool) -> ImageControl {
        guard option == "image" else { return .none }
        if hasImage { return .thumbnail(uploading: uploading) }
        return uploading ? .choose(label: "Uploading…", enabled: false) : .choose(label: "Choose image", enabled: true)
    }

    /// `pinnedVersionId` is the calendar's: the editor then stays on that one version (calendar-lesson-edit D16).
    /// The route carries it, so Done and Back pop this very page.
    /// cover-designs D18: `scheduledDate` is the calendar's date for the lesson — its covers' date line; nil is today.
    init(activityId: String, pinnedVersionId: String? = nil, scheduledDate: Date? = nil) {
        route = .activitiesEditor(activityId: activityId, pinnedVersionId: pinnedVersionId, scheduledDate: scheduledDate)
        let model = Model.resolving(activityId: activityId, pinnedVersionId: pinnedVersionId)
        model.scheduledDate = scheduledDate
        _model = State(initialValue: model)
    }

    /// video-recorder D18: the `.lessonVideo` destination — the editor on the inline recorder, for a new video activity.
    init(recordingIn lessonId: String, versionId: String) {
        route = .lessonVideo(lessonId: lessonId, versionId: versionId)
        _model = State(initialValue: Model.recording(lessonId: lessonId, versionId: versionId))
    }

    var body: some View {
        let _ = imagesSeeded
        let state = Self.screenState(model, app: AppState.shared)
        let pendingVideos = Self.pendingVideos(AppState.shared, versionId: model.lessonVersionId)
        editorScreen(state: state)
        // The screen seeds its sheets' buffers and its alert from `State` once, at init; a new
        // generation (loaded, a failed save, a discard) re-seeds them.
        .id(model.screenGeneration)
        .ui2PushedPageFill()
        // D13: the count of highlights a change removes, before anything saves.
        .actionMenuPresentation(isPresented: model.isChangeConfirmationOpen, onDismiss: { model.cancelPresentation() }) {
            confirmationOverlay(model.shownChangeConfirmation, onConfirm: { Task { await model.confirmChange() } })
        }
        // activity-preview-edit D33: deleting a scripture block deletes its passage too, after asking.
        .actionMenuPresentation(isPresented: model.isDeleteConfirmationOpen, onDismiss: { model.cancelPresentation() }) {
            confirmationOverlay(BiblePassageMenu.deleteConfirmation, onConfirm: { Task { await model.confirmDelete() } })
        }
        // lesson-cover D10: deleting the cover asks first, and deletes at once on Remove.
        .actionMenuPresentation(isPresented: model.isRemoveCoverOpen, onDismiss: { model.cancelPresentation() }) {
            ActionMenuOverlay(
                title: LessonTitleEditModel.removeCoverTitle,
                message: LessonTitleEditModel.removeCoverBody,
                actions: [.init(glyph: "", label: LessonTitleEditModel.removeCoverConfirm, tone: .destructive)],
                doneLabel: LessonTitleEditModel.removeCoverKeep,
                onSelect: { _ in Task { await model.confirmRemoveCover() } },
                onDone: { model.cancelPresentation() }
            )
        }
        // cover-editor-polish D12: Reset asks first, as Remove cover does; Reset applies it and saves.
        .actionMenuPresentation(isPresented: model.isResetCoverOpen, onDismiss: { model.cancelPresentation() }) {
            ActionMenuOverlay(
                title: Model.resetCoverTitle,
                message: Model.resetCoverBody,
                actions: [.init(glyph: "", label: Model.resetCoverConfirm, tone: .destructive)],
                doneLabel: Model.resetCoverKeep,
                onSelect: { _ in Task { await model.confirmResetCover() } },
                onDone: { model.cancelPresentation() }
            )
        }
        // cover-designs D3, D19: the Design tool's ThemeSheet, through the shell's overlay host — Edit mode only.
        // text-themes D18: a canvas text page's Theme tool opens the same sheet, with its own cards.
        // line-art-editing D11: the line-art picker shares the slot.
        .themeSheetPresentation(isPresented: (model.themeSheetOpen && model.themeSheetInEdit) || model.lineArtPicker != nil) { onHidden in
            Group {
                if let picker = model.lineArtPicker ?? model.lineArtPickerLast {
                    lineArtPickerSheet(picker, onHidden: onHidden)
                } else if model.canvasContent == .cover {
                    themeSheet(onHidden: onHidden)
                } else if model.document.flow != nil {
                    bibleThemeSheet(onHidden: onHidden)
                } else {
                    textThemeSheet(onHidden: onHidden)
                }
            }
        }
        .onAppear {
            model.navigator = LiveNavigator(navigator: navigator, current: route)
            // line-art-editing D27: a 401 while the library loads ends the session, as every other load does.
            model.loadLineArt = { [authManager] app in
                await LineArtActions(state: app, onUnauthorized: {
                    do { try await authManager?.signOut() } catch {
                        AppState.shared.recordError(error, context: "ActivitiesEditorContainer.signOut", surface: false)
                    }
                }).loadLibrary()
            }
            model.makeRecorder = { [authManager] entry in
                VideoRecorderModel.live(entry: entry, userId: authManager?.currentUser?.id)
            }
            model.openPendingRecorder()
            backSwipe?.blocksBackSwipe = { true }
            backSwipe?.onBlockedBackSwipe = { [model] in Task { await model.back() } }
            // D40: the Media pick mode delivers here; the page is back on top.
            model.takeBackgroundPick()
            // D26: a text activity just created opens in Edit — it simply appears there, no strip/bar swap.
            var appearing = Transaction()
            appearing.disablesAnimations = true
            withTransaction(appearing) { model.takeNewTextNote() }
        }
        // D12, activity-preview-edit D6: a changed or an added passage returns the same way, keyed by its flow's id.
        .onChange(of: model.passageRequest.flatMap { BiblePassagePick.shared.pending[$0.flowId] }) { _, pick in
            if pick != nil { Task { await model.receivePassagePick() } }
        }
        // D2: the Bible picker's Select delivers its pick through the mailbox; the grid's model saves it.
        .onChange(of: model.bibleGrid?.pendingFlowId.flatMap { BiblePassagePick.shared.pending[$0] }) { _, pick in
            if pick != nil { Task { await model.bibleGrid?.receiveBiblePick() } }
        }
        // D3: the video stops when the app goes to the background and when the page goes.
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { model.pauseVideo() }
        }
        .onDisappear { model.closeVideo() }
        .task { await model.load() }
        // Round 6: the chips' screenshots — rendered thumbnails for canvas kinds, posters and stills otherwise.
        .task(id: chipImageKey) {
            let app = AppState.shared
            let slides = app.activities(forVersion: model.lessonVersionId)
            let context = ActivityThumbnail.lessonContext(model.lessonId)
            var seeded = await ActivityThumbnail.seed(ActivitiesEditorMapper.slideSummaries(slides), media: app.mediaMap,
                                                      lessonTitle: context.title, day: context.day, date: model.scheduledDate)
            let others = ActivitiesEditorMapper.slideImages(slides, media: app.mediaMap, lessonTitle: context.title,
                                                            day: context.day, date: model.scheduledDate,
                                                            in: app.designCatalogue).filter { $0.hasPrefix("http") }
            if await UI2ImageLoader.seed(others, context: "ActivitiesEditorContainer.chips") { seeded = true }
            if seeded { imagesSeeded += 1 }
        }
        // D18: the pending video on screen is now an activity, or will never be one.
        .onChange(of: pendingVideos.map(\.id), initial: true) {
            Task { await model.settlePendingVideo() }
        }
        .task(id: posterURLs(of: state, pending: pendingVideos)) {
            if await Self.seedPosters(posterURLs(of: state, pending: pendingVideos)) { imagesSeeded += 1 }
        }
        // D16: a video page with no still follows the video; leaving the page cancels the wait.
        .task(id: model.missingStillVideoId(app: AppState.shared)) {
            await model.followMissingStill()
        }
        // The page's own pictures: its background image, or a video page's still (which a reload can bring).
        .task(id: Self.pageImageURLs(of: state)) {
            if await UI2ImageLoader.seed(Self.pageImageURLs(of: state), context: "ActivitiesEditorContainer") { imagesSeeded += 1 }
        }
        // cover-editor-polish D2: the cover's picture, when the cover is the page a Preview swipe brings back in.
        .task(id: Self.coverNeighbourImageURLs(model)) {
            if await UI2ImageLoader.seed(Self.coverNeighbourImageURLs(model), context: "ActivitiesEditorContainer.coverNeighbour") { imagesSeeded += 1 }
        }
        // youtube-activity D10: the YouTube page's cover, fetched when the page shows.
        // Silent: the cover draws its unresolved frame when it will not load (the loader records it console-only).
        .task(id: Self.youtubeCoverURLs(model: model, activityId: model.activityId)) {
            if await UI2ImageLoader.seed(Self.youtubeCoverURLs(model: model, activityId: model.activityId), context: "ActivitiesEditorContainer.youtubeCover") { imagesSeeded += 1 }
        }
        // A YouTube neighbour slides in with its cover already drawn (Every activity behaves the same, rule 2).
        .task(id: Self.neighbourYoutubeCoverURLs(model)) {
            if await UI2ImageLoader.seed(Self.neighbourYoutubeCoverURLs(model), context: "ActivitiesEditorContainer.neighbourYoutubeCover") { imagesSeeded += 1 }
        }
    }

    /// The screen, with every handler wired to the model.
    private func editorScreen(state: ActivitiesEditorScreen.State) -> some View {
        var screen = ActivitiesEditorScreen(
            state: state,
            catalogue: AppState.shared.designCatalogue,
            onBack: { Task { await model.back() } },
            onCancel: { Task { await model.cancel() } },
            onDone: { Task { await model.done() } },
            onSelectSlide: { id in Task { await model.selectSlide(id) } },
            onAdd: { Task { await model.addActivity() } },
            onPickType: { type in Task { await model.pickType(type) } },
            onTapEmpty: { point in model.tapEmpty(at: point) },
            onTapObject: { index in Task { await model.tapObject(index) } },
            onEditObject: { edit in model.edit(edit) },
            onLoadFailed: { message in Self.surfaceLoadFailure(message) },
            onTapOff: { Task { await model.tapOff() } },
            onBackground: { command in model.changeBackground(command) },
            onActionsChange: { actions in model.changeActions(actions) },
            onPageRailsClosed: { Task { await model.closePageRails() } },
            onDeleteHighlight: { Task { await model.deleteSelectedHighlight() } },
            onRetry: { Task { await model.retry() } },
            onDiscard: { model.discard() },
            onEndHighlighting: { Task { await model.endHighlighting() } },
            // D48: a text dropped on the trash circle is deleted and saved.
            onDeleteObject: { index in Task { await model.dropDelete(objectIndex: index) } },
            onReplaceVideo: { model.replaceVideo() },
            onVideoTap: { model.videoTapped() },
            onVideoMenu: { model.pauseVideo() },
            onDelete: { Task { await model.openDeleteConfirm() } },
            onDeleteEverywhereToggle: { model.setDeleteEverywhere($0) },
            onDeleteConfirmed: { Task { await model.confirmVideoDelete() } },
            onVideoSeek: { model.seekVideo(to: $0) },
            onVideoScrubbingChange: { model.setVideoScrubbing($0) },
            onReviewSave: { Task { await model.saveReview() } },
            onEnterEdit: { point in model.enterEdit(at: point) },
            onExitEdit: { Task { await model.exitEdit() } },
            onSelectBlock: { id in Task { await model.selectBlock(id) } },
            onTypeBlock: { id in model.typeBlock(id) },
            onInsertBlock: { gap in Task { await model.insertBlock(atGap: gap) } },
            onPageCommand: { command in Task { await model.pageCommand(command) } },
            onBlockCommand: { id, command in
                // A keystroke reaches the buffer before the next state build, or its echo would undo the keystroke after it.
                if case .text(let text) = command { return model.setText(text, ofBlock: id) }
                Task { await model.blockCommand(id, command) }
            },
            videoLayer: model.videoLayer,
            videoRecorder: { inlineRecorder },
            pollPage: { pollPage },
            writePage: { writePage },
            youtubePage: { youtubePage },
            coverNeighbour: { coverNeighbour },
            // cover-editor-polish (owner walk 2026-12-12): the cover is drawn full screen, as a text page's canvas is,
            // in Preview and Edit — its texts sit where the player puts them and never move when the rail leaves.
            coverPage: { coverPage },
            // A poll, write or YouTube page sliding in is drawn as it is hosted, never a blank ground (rule 2).
            hostedNeighbour: { side in hostedNeighbour(side) }
        )
        // text-themes D18: the page bar's Theme opens the Themes sheet.
        screen.onTheme = {
            Task { if model.document.flow != nil { await model.openBibleThemeSheet() } else { await model.openTextThemeSheet() } }
        }
        // line-art-editing D4, D5, D6, D9, D11, D12: the Line art tool, a selected drawing's tools and its gestures.
        screen.onLineArt = { Task { await model.openLineArtPicker(swap: nil, app: AppState.shared) } }
        screen.onArtwork = { Task { await model.openLineArtPicker(swap: model.selectedLineArtID, app: AppState.shared) } }
        screen.onLineArtSelect = { model.selectLineArt($0) }
        screen.onLineArtEdit = { model.editLineArt($0) }
        screen.onLineArtDelete = { id in Task { await model.deleteLineArt(id) } }
        screen.onLineArtColor = { model.setLineArtColor($0) }
        screen.onPageScroll = { model.notePageScroll($0) }
        return screen
    }

    /// cover-designs D3: the sheet — every catalogue design as this lesson's cover, the current one ringed.
    private func themeSheet(onHidden: @escaping () -> Void) -> some View {
        let items = Self.coverDesignSheetItems(AppState.shared.designCatalogue, lessonTheme: model.lessonThemeEntry)
        // line-art-editing D21: a tap only marks; Select applies and closes; Cancel closes with nothing changed.
        return ThemeSheet(title: "Cover themes", items: items, markedID: model.markedThemeID,
                          selectEnabled: model.themeSheetSelectEnabled, visible: model.themeSheetOpen,
                          onMark: { id in model.markTheme(id) },
                          onSelect: { Task { await model.confirmThemeSheet() } },
                          onCancel: { Task { await model.cancelThemeSheet() } }, onHidden: onHidden) { item in
            ThemeCard(state: model.themeCards[item.id])
        }
    }

    /// line-art-editing D11, D21: the picker — Cancel · "Line art" · Select over the library's drawings in the page's line
    /// colour on its ground; a tap only marks, Select applies, Cancel changes nothing.
    private func lineArtPickerSheet(_ picker: LineArtPickerModel, onHidden: @escaping () -> Void) -> some View {
        let document = model.document
        var color = LineArtPalette.defaultColor(for: document, in: AppState.shared.designCatalogue)
        if case .swap(let id, _) = picker.mode, let entry = model.lineArtEntry(id) { color = entry.color }
        let ground = document.background.color
        let items = picker.results.map { drawing in
            LineArtPickerSheet.Item(
                id: drawing.key, name: drawing.name, w: drawing.w, h: drawing.h,
                strokes: drawing.strokes.map { LineArtLayer.Stroke(d: $0.d, tone: $0.tone, opacity: $0.opacity, dash: $0.dash, fill: $0.fill) },
                color: color, ground: ground)
        }
        return LineArtPickerSheet(
            phase: picker.phase, search: picker.search, tags: picker.tags, activeTag: picker.activeTag, items: items,
            markedID: picker.markedKey, visible: model.lineArtPicker != nil,
            onSearch: { picker.setSearch($0) },
            onTag: { tag in if let tag = tag ?? picker.activeTag { picker.toggleTag(tag) } },
            onMark: { picker.mark($0) },
            onSelect: { Task { await model.confirmLineArtPicker() } },
            onCancel: { model.cancelLineArtPicker() },
            onRetry: { Task { await model.retryLineArtPicker() } },
            onHidden: onHidden)
    }

    /// text-themes D3, D18: the Themes sheet — Blank slate, then every theme as this page; the page's own theme ringed.
    private func textThemeSheet(onHidden: @escaping () -> Void) -> some View {
        // line-art-editing D21: a tap only marks (Blank slate too); Select applies and closes; Cancel changes nothing.
        ThemeSheet(title: "Text activity themes", items: Self.textThemeSheetItems(AppState.shared.designCatalogue, lessonTheme: model.lessonThemeEntry), markedID: model.markedThemeID,
                   selectEnabled: model.themeSheetSelectEnabled, visible: model.themeSheetOpen,
                   onMark: { id in model.markTheme(id) },
                   onSelect: { Task { await model.confirmThemeSheet() } },
                   onCancel: { Task { await model.cancelThemeSheet() } }, onHidden: onHidden) { item in
            TextThemeCard(state: model.textThemeCards[item.id])
        }
    }

    /// bible-themes D5, D7: the Themes sheet on a Bible page — Blank slate, then the 24, each this page; its own theme ringed.
    private func bibleThemeSheet(onHidden: @escaping () -> Void) -> some View {
        // line-art-editing D21: a tap only marks; Select applies and closes; Cancel changes nothing.
        ThemeSheet(title: "Bible activity themes", items: Self.bibleThemeSheetItems(AppState.shared.designCatalogue, lessonTheme: model.lessonThemeEntry), markedID: model.markedThemeID,
                   selectEnabled: model.themeSheetSelectEnabled, visible: model.themeSheetOpen,
                   onMark: { id in model.markTheme(id) },
                   onSelect: { Task { await model.confirmThemeSheet() } },
                   onCancel: { Task { await model.cancelThemeSheet() } }, onHidden: onHidden) { item in
            FlowThemeCard(state: model.bibleThemeCards[item.id])
        }
    }

    /// lesson-theme-picker D42: the id of the lesson's own card — synthetic, never the underlying design's id.
    static let lessonThemeItemID = "lesson-theme"

    /// D7: the lesson's card, titled with the theme's name; leads each sheet in a themed lesson.
    private static func lessonCardItem<Card: View>(_ theme: LessonThemeCreation.Theme) -> ThemeSheet<Card>.Item {
        .init(id: lessonThemeItemID, title: theme.name)
    }

    /// D42: whether the page still has the lesson's piece — text and Bible by their stored theme id, a cover by its
    /// `lessonTheme` and its design being the theme's own.
    static func lessonCardIsChecked(document: ActivityDocument, kind: String, theme: LessonThemeCreation.Theme) -> Bool {
        switch kind {
        case "cover":
            guard document.lessonTheme == theme.id, case .string(let design)? = document.raw[path: ["content", "theme"]] else { return false }
            return design == theme.cover.design
        case "text": return document.themeId == theme.text
        case "bible": return document.themeId == theme.bible
        default: return false
        }
    }

    /// D11: the cover designs a picker lists — the catalogue's drawable ones, in served order; D7: the lesson's card first.
    static func coverDesignSheetItems(_ catalogue: DesignCatalogue, lessonTheme: LessonThemeCreation.Theme? = nil) -> [ThemeSheet<ThemeCard>.Item] {
        (lessonTheme.map { [lessonCardItem($0)] } ?? [])
            + catalogue.drawableCoverDesigns.map { .init(id: $0.id, title: themeTitle(CoverTheme(rawValue: $0.id))) }
    }

    /// D5, D11: Blank slate first (the built-in `blank`, never served), then the catalogue's drawable Bible themes in
    /// served order.
    static func bibleThemeSheetItems(_ catalogue: DesignCatalogue, lessonTheme: LessonThemeCreation.Theme? = nil) -> [ThemeSheet<FlowThemeCard>.Item] {
        let blank = BibleTheme.named("blank", in: catalogue).map { [ThemeSheet<FlowThemeCard>.Item(id: $0.id, title: "Blank slate")] } ?? []
        // The built-in catalogue holds Blank slate as an entry too; it leads once, whatever the catalogue.
        return (lessonTheme.map { [lessonCardItem($0)] } ?? []) + blank + catalogue.drawableBibleThemes.filter { $0.id != "blank" }.map { .init(id: $0.id, title: $0.name) }
    }

    /// D6: Blank slate's card id — an action, not a theme id (`TextTheme.named` never knows it).
    static let blankSlateItemID = Model.blankSlateID

    /// D3, D18, D11: Blank slate first, then the catalogue's drawable text themes in served order.
    static func textThemeSheetItems(_ catalogue: DesignCatalogue, lessonTheme: LessonThemeCreation.Theme? = nil) -> [ThemeSheet<TextThemeCard>.Item] {
        (lessonTheme.map { [lessonCardItem($0)] } ?? []) + [.init(id: blankSlateItemID, title: "Blank slate")] + catalogue.drawableTextThemes.map { .init(id: $0.id, title: $0.name) }
    }

    /// D11: the theme ids the text Themes sheet lists besides Blank slate, as the app holds the catalogue.
    @MainActor
    static func textThemePickerIDs(state: AppState) -> [String] {
        textThemeSheetItems(state.designCatalogue).map(\.id).filter { $0 != blankSlateItemID }
    }

    /// D11: the Bible theme ids the Bible Themes sheet lists besides Blank slate, as the app holds the catalogue.
    @MainActor
    static func bibleThemePickerIDs(state: AppState) -> [String] {
        bibleThemeSheetItems(state.designCatalogue).map(\.id).filter { $0 != "blank" }
    }

    /// D11: the cover design ids the Cover themes sheet lists, as the app holds the catalogue.
    @MainActor
    static func coverDesignPickerIDs(state: AppState) -> [String] {
        coverDesignSheetItems(state.designCatalogue).map(\.id)
    }

    /// D11, D22: the design a cover of theme `id` draws — an unknown id, or an entry this build cannot draw, draws as `middle`.
    @MainActor
    static func coverDesign(for id: String, state: AppState) -> CoverDesign {
        CoverDesign.resolve(id: id, in: state.designCatalogue)
    }

    /// text-edit-in-place D10 (was text-themes D18's medium sample): what the cards draw on a page with no text — the
    /// themes' shared demo line, the placeholder the page's box shows once a theme is chosen; never stored.
    static func textThemeSampleText(_ catalogue: DesignCatalogue) -> String {
        catalogue.textThemes.first.flatMap { TextTheme.named($0.id, in: catalogue) }?.placeholder ?? ""
    }

    /// D18: the page the cards draw — this page, or with no text, one object holding the sample text.
    static func textThemeCardPage(_ page: ActivityDocument, catalogue: DesignCatalogue) -> ActivityDocument {
        guard TextThemeEngine.characterCount(page.textObjects.map(\.text)) == 0 else { return page }
        var sample = page
        while !ActivitiesEditorMapper.rawObjects(sample).isEmpty { sample = ActivitiesEditorMapper.removeObject(at: 0, from: sample) }
        let added = ActivitiesEditorMapper.appendObject(to: sample, centerY: 478, in: catalogue)
        return ActivitiesEditorMapper.apply(.init(index: added.index, text: textThemeSampleText(catalogue)), to: added.document, in: catalogue)
    }

    /// "Middle", "Lake" — the design's name under its card.
    static func themeTitle(_ theme: CoverTheme) -> String { theme.rawValue.capitalized }

    /// D3: a card's page — this lesson's cover drawn in `theme`: the cover's own image, else the design's starter,
    /// with the design's wash and every text on its defaults. Applied to a copy; the cover itself is untouched.
    @MainActor
    static func themeCardState(_ theme: CoverTheme, model: Model, app: AppState) -> CoverPage.State? {
        let starter = CoverDesign.resolve(id: theme.rawValue, in: app.designCatalogue).starterStockId.flatMap { app.stockPhotos[$0]?.mediaId }
        return coverCardState(model: model, app: app) { $0.applyDesign(theme, starterMediaId: starter) }
    }

    /// D7: the lesson's own card — this cover with the lesson's piece applied, as picking it would draw it.
    @MainActor
    static func lessonThemeCardState(_ lesson: LessonThemeCreation.Theme, model: Model, app: AppState) -> CoverPage.State? {
        coverCardState(model: model, app: app) { $0.applyLessonTheme(lesson, stock: Array(app.stockPhotos.values)) }
    }

    @MainActor
    private static func coverCardState(model: Model, app: AppState, apply: (CoverEditModel) -> Void) -> CoverPage.State? {
        guard let cover = model.cover else { return nil }
        // D29: a card shows the design alone — absent lineArt gives a line-art design its default and any other none.
        let ownArtOnly = model.document.updating { $0[path: ["content", "lineArt"]] = nil }
        let preview = CoverEditModel(document: ownArtOnly, lessonTitle: cover.lessonTitle, catalogue: app.designCatalogue)
        apply(preview)
        guard case .cover(let content) = preview.document.renderable else { return nil }
        let context = ActivityThumbnail.lessonContext(model.lessonId)
        return ActivityViewerMapper.coverState(
            content, lessonTitle: cover.lessonTitle, day: context.day, date: model.scheduledDate ?? Date(), mode: .thumbnail,
            background: ActivityViewerMapper.coverBackground(preview.document.background, media: app.mediaMap),
            catalogue: app.designCatalogue)
    }

    /// D19: the pictures the cards draw — the cover's own image and the five starters.
    static func themeSheetImageURLs(_ model: Model, app: AppState) -> [String] {
        var urls = app.stockPhotos.values.map(\.url)
        if let image = model.document.background.image, let url = app.mediaMap[image.mediaId]?.url { urls.append(url) }
        return urls.filter { !$0.isEmpty }
    }

    /// cover-editor-polish D2: the cover sliding back in from the activity after it, drawn as Preview draws it.
    @ViewBuilder private var coverNeighbour: some View {
        if let cover = Self.previousCover(model, app: AppState.shared),
           let state = Self.coverNeighbourState(cover, lessonId: model.lessonId, date: model.scheduledDate, app: AppState.shared) {
            CoverPage(state: state, design: CoverDesign.resolve(id: state.theme.rawValue, in: AppState.shared.designCatalogue))
        }
    }

    /// The pictures the page on screen needs in the image cache: its background image and a video page's still.
    /// The cover's picture and whether it is in Ui2ImageCache yet: changes when a new picture is set and again when it lands.
    static func coverPictureKey(_ background: ActivityCanvas<AnyView>.Background, cache: Ui2ImageCache = .shared) -> String {
        guard let url = background.image?.imageURL else { return "none" }
        return "\(url.absoluteString)|\(cache.image(for: url) != nil)"
    }

    static func pageImageURLs(of state: ActivitiesEditorScreen.State) -> [String] {
        // Screen §47.6: the neighbours' backgrounds too, so a Preview swipe slides them in already drawn.
        let neighbours = (state.previousPage + state.nextPage).map(\.pageImageURL)
        return ([state.pageImageURL, state.readOnlyPosterURL] + neighbours).filter { !$0.isEmpty }
    }

    /// poll-activity D18/D7: the poll page — C-162 or C-163 by what the poll holds; a tap pushes `poll-editor`.
    /// It reads the stored activity, so a save from `poll-editor` shows on return; a taller poll scrolls.
    @ViewBuilder private var pollPage: some View {
        if model.canvasContent == .poll {
            let document = AppState.shared.activities[model.activityId]?.document ?? model.document
            Self.hostedPage(.poll, activityId: model.activityId, document: document, app: .shared,
                            onEdit: { model.openPollEditor() })
            // Owner 2026-12-03: a tap anywhere on the poll page opens `poll-editor`, not only on the poll itself
            // (the screen's own C-162 / C-163 taps still win where they are).
            .contentShape(Rectangle())
            .onTapGesture { model.openPollEditor() }
        }
    }

    /// lesson-cover D6: the cover is the screen's `coverPage` (activities-editor §52) — full screen, under the header and
    /// the chips rail in Preview and under cover-editor's own bar in Edit, as the player draws it (D3).
    @ViewBuilder private var coverPage: some View {
        if model.canvasContent == .cover, model.coverPageMode == .preview,
           let preview = Self.coverPreviewState(model, app: AppState.shared) {
            // cover-preview-mode: Preview draws the cover as the player does (C-173 `player`: no strip, no
            // placeholders, no text taps); a tap anywhere enters Edit, as on a text page (activity-preview-edit D2).
            CoverPage(state: preview, design: CoverDesign.resolve(id: preview.theme.rawValue, in: AppState.shared.designCatalogue))
                .ignoresSafeArea(.container)
                .contentShape(Rectangle())
                .onTapGesture { model.enterCoverEdit() }
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("Edit the cover")
                .ui2Element("Cover preview")
        } else if model.canvasContent == .cover, let state = Self.coverState(model, app: AppState.shared) {
            ZStack(alignment: .bottom) {
                CoverEditorScreen(
                    state: Self.lifted(state, keyboardOverlap: coverKeyboardOverlap, catalogue: AppState.shared.designCatalogue),
                    catalogue: AppState.shared.designCatalogue,
                    onFont: { Task { await model.selectCoverTool(.font) } },
                    onColour: { Task { await model.selectCoverTool(.colour) } },
                    onBackground: { Task { await model.selectCoverTool(.background) } },
                    onDesign: { Task { await model.selectCoverTool(.design) } },
                    onElements: { Task { await model.selectCoverTool(.elements) } },
                    onLineArt: { Task { await model.selectCoverTool(.lineArt) } },
                    onArtwork: { Task { await model.selectCoverTool(.artwork) } },
                    onReset: { Task { await model.openResetCover() } },
                    onDone: { Task { await model.coverDone() } },
                    onTapText: { slot in Task { await model.tapCoverText(slot) } },
                    onChangeText: { slot, text in model.changeCoverText(slot, text) },
                    // A tap off the text being edited keeps what was typed and saves.
                    onTapPage: { Task { await model.endCoverTextEdit() } },
                    // cover-editor-polish D5: the rail shows each frame, and writes and saves once on lift.
                    onSizeChange: { value in model.changeCoverSize(value) },
                    onSizeEnded: { Task { await model.endCoverSize() } },
                    // line-art-editing D4, D5, D6, D9, D11, D12: the Line art tool, a selected drawing's tools and its gestures.
                    onLineArtSelect: { model.selectLineArt($0) },
                    onLineArtEdit: { model.editLineArt($0) },
                    onLineArtDelete: { id in Task { await model.deleteLineArt(id) } },
                    onLineArtColor: { model.setLineArtColor($0) })
                // Owner walk 2026-12-13: C-173 reads its picture from Ui2ImageCache, which SwiftUI does not observe, and the
                // screen hands it the same closures every pass, so a picture landing after the page is drawn never reached
                // it (dark until another edit). A new key once the picture is cached makes it read the cache again.
                .id(Self.coverPictureKey(state.background))

                if model.coverTool == .background, model.document.background.image != nil {
                    CoverFocalDragLayer(model: model)
                        .padding(.bottom, Self.coverPanelBottomInset + Self.coverStripLift(
                            editing: model.coverEditingSlot != nil, keyboardOverlap: coverKeyboardOverlap,
                            safeBottom: Self.windowSafeBottom))
                }
                if let tool = model.coverTool {
                    CoverToolPanel(tool: tool, model: model, state: state)
                        .padding(.bottom, Self.coverPanelBottomInset + Self.coverStripLift(
                            editing: model.coverEditingSlot != nil, keyboardOverlap: coverKeyboardOverlap,
                            safeBottom: Self.windowSafeBottom))
                }
            }
            // Owner walk 2026-12-12 (simulator walk): the keyboard never resizes the cover; the container moves the strip
            // and the page itself (`stripLift`, `pageLift`). Top-aligned, so nothing re-centres when the keyboard comes.
            // cover-editor-polish (owner walk 2026-12-12): with the chips rail gone for all of Edit the cover reaches the
            // screen's bottom, so the bottom safe area is ignored too and `stripLift` alone seats the bar — one measure
            // from the screen's bottom edge with and without the keyboard (it had been 34 pt low at rest).
            .ignoresSafeArea(.keyboard)
            .ignoresSafeArea(.container, edges: .bottom)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            // A lifted page slides under the header, never over it, and never takes the header's taps.
            .clipped()
            .contentShape(Rectangle())
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
                guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
                let duration = note.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double ?? 0
                // The frame is in its screen's coordinates; the notification's object is that screen.
                let screenBottom = (note.object as? UIScreen ?? UIScreen.main).bounds.maxY
                withAnimation(.easeOut(duration: duration)) {
                    coverKeyboardOverlap = Self.coverKeyboardOverlap(screenBottom: screenBottom, keyboardTop: frame.minY)
                }
            }
        }
    }

    /// Owner walk 2026-12-12: the screen's state with the page lifted for the text being edited.
    static func lifted(_ state: CoverEditorScreen.State, keyboardOverlap: CGFloat,
                       catalogue: DesignCatalogue) -> CoverEditorScreen.State {
        var state = state
        state.pageLift = coverPageLift(theme: state.theme, slot: state.editingSlot, keyboardOverlap: keyboardOverlap,
                                       catalogue: catalogue)
        state.stripLift = coverStripLift(editing: state.editingSlot != nil, keyboardOverlap: keyboardOverlap,
                                         safeBottom: windowSafeBottom)
        return state
    }

    /// The window's bottom safe-area inset (the home indicator); 0 when there is no window.
    @MainActor static var windowSafeBottom: CGFloat {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).first { $0.isKeyWindow }?.safeAreaInsets.bottom ?? 0
    }

    /// cover-editor-polish (owner walk 2026-12-12): the bar stands `space-page-margin` above the home indicator at
    /// rest and above the keyboard while a text is typed — exactly where a text page's Edit bar stands
    /// (`ActivitiesEditorScreen.barBottomPadding`). Measured from the screen's bottom edge: the larger of the two.
    static func coverStripLift(editing: Bool, keyboardOverlap: CGFloat, safeBottom: CGFloat) -> CGFloat {
        editing ? max(keyboardOverlap, safeBottom) : safeBottom
    }

    /// FLAGGED LITERAL — C-173 `Geometry.bottomAnchor`: the cover's bottom texts end this far above the page's bottom.
    static let coverBottomTextInset: CGFloat = 85
    /// What the strip takes above the keyboard while a text is typed: its 40 height, the page margin it stands on, and
    /// the gap kept above it.
    static let coverStripClearance: CGFloat = 40 + Token.Space.pageMargin + Token.Space.elementGap

    /// Owner walk 2026-12-12: how far the cover slides up so the text being edited stays in sight above the strip and
    /// the keyboard. A text the theme anchors to the bottom (title and subtitle in `bottom`, the small line in `top` and
    /// `center`) rises until it clears the strip. A centred block (everything in `middle`, title and subtitle in
    /// `center`) rises by half as much, so it stays centred in the room left. A text anchored to the top stays put.
    static func coverPageLift(theme: CoverTheme, slot: CoverPage.Slot?, keyboardOverlap: CGFloat,
                              catalogue: DesignCatalogue) -> CGFloat {
        guard let slot, keyboardOverlap > 0 else { return 0 }
        let covered = keyboardOverlap + coverStripClearance
        // cover-designs D17: the slot's anchor comes from the design's recipe.
        switch CoverDesign.resolve(id: theme.rawValue, in: catalogue).slot(slot).anchor {
        case .bottom:
            return max(0, covered - coverBottomTextInset)
        case .centre:
            return covered / 2
        case .top:
            return 0
        }
    }

    /// FLAGGED LITERAL: the strip's 40 height plus the page margin it stands on, and the gap above it.
    static let coverPanelBottomInset: CGFloat = 40 + Token.Space.pageMargin + Token.Space.elementGap

    /// The space under a cover tool's panel: it rests above the tool strip; while the keyboard is up the screen lifts
    /// its slide strip (C-081) by the keyboard's overlap, and the panel stands a gap above that strip. The page ends
    /// where the strip rests, so the strip's lift is the panel's. (Agent walk round 1: the field and chips were typed
    /// blind under the keyboard; round 2: stood on the keyboard's top alone, the lifted strip covered them.)
    static func coverPanelBottomPadding(keyboardOverlap: CGFloat) -> CGFloat {
        max(coverPanelBottomInset, keyboardOverlap + Token.Space.elementGap)
    }

    /// The screen's own measure of the keyboard (`ActivitiesEditorScreen.keyboardOverlap`): from the keyboard's top to
    /// the bottom of the screen, 0 while it is down or off screen.
    static func coverKeyboardOverlap(screenBottom: CGFloat, keyboardTop: CGFloat) -> CGFloat {
        max(screenBottom - keyboardTop, 0)
    }

    /// write-activity D3/D15: the write page — C-162 zero or C-166 filled by the trimmed title; a tap anywhere opens
    /// `write-editor`. It reads the stored activity, so a save from `write-editor` shows on return, and draws the
    /// screen's own ground, never the document's stored background.
    @ViewBuilder private var writePage: some View {
        if model.canvasContent == .write {
            let document = AppState.shared.activities[model.activityId]?.document ?? model.document
            Self.hostedPage(.write, activityId: model.activityId, document: document, app: .shared,
                            onEdit: { model.openWriteEditor(for: model.activityId) })
            .contentShape(Rectangle())
            .onTapGesture { model.openWriteEditor(for: model.activityId) }
        }
    }

    /// The cover the YouTube page on screen needs in the image cache; none when another page shows.
    @MainActor
    static func youtubeCoverURLs(model: Model, activityId: String) -> [String] {
        guard model.canvasContent == .youtube else { return [] }
        let cover = youtubeState(activityId: activityId, fallback: model.document, app: .shared).coverURL
        return cover.isEmpty ? [] : [cover]
    }

    /// youtube-activity D10/D17: the YouTube page — C-162 zero or C-167 filled, from the stored activity; a tap
    /// anywhere opens `youtube-editor`. It draws the screen's own ground, never the document's stored background.
    @ViewBuilder private var youtubePage: some View {
        if model.canvasContent == .youtube {
            Self.hostedPage(.youtube, activityId: model.activityId, document: model.document, app: .shared,
                            onEdit: { model.editYouTube() })
                .contentShape(Rectangle())
                .onTapGesture { model.editYouTube() }
        }
    }

    /// One hosted page as the screen's page slot shows it — the page on screen and a neighbour sliding in alike, so the
    /// incoming page is exactly the page that snaps in. `document` is the stored activity's (a YouTube page reads its
    /// summary from `app` too).
    @MainActor @ViewBuilder
    static func hostedPage(_ kind: HostedKind, activityId: String, document: ActivityDocument, app: AppState,
                           onEdit: @escaping () -> Void) -> some View {
        switch kind {
        case .poll:
            let state = PollActivityMapper.state(pollContent(of: document), ground: document.storedGround, style: document.pageStyle)
            ScrollView { PollActivityScreen(state: state, onEdit: onEdit) }
        case .write:
            let state = WriteActivityMapper.state(writeContent(of: document), ground: document.storedGround, style: document.pageStyle)
            ScrollView { WriteActivityScreen(state: state, onEdit: onEdit) }
        case .youtube:
            let state = youtubeState(activityId: activityId, fallback: document, app: app)
            // Owner walk 2026-12-12: a new YouTube activity (no video yet, C-162) never scrolls; a filled one (C-167)
            // keeps its scroll for a long summary.
            if youtubeScrolls(state) {
                ScrollView { YoutubeActivityScreen(state: state, onEdit: onEdit) }
            } else {
                // editor-thumb-and-bar: the zero state draws a fixed 775-tall page; laid over the room the screen
                // gives (never sizing it), it stays centred there and can never push the chips rail down.
                ActivityPageStyle.groundColor(state.ground)
                    .overlay { YoutubeActivityScreen(state: state, onEdit: onEdit) }
                    .clipped()
            }
        }
    }

    /// The poll, write or YouTube page beside the one on screen (`side` -1 / +1), drawn as it is hosted; nothing for
    /// any other kind. The screen draws it in the page area while it slides in, so it takes no taps.
    @ViewBuilder private func hostedNeighbour(_ side: Int) -> some View {
        if let activity = Self.neighbourActivity(model, side: side, app: .shared),
           let kind = Self.hostedKind(of: activity.kind) {
            Self.hostedPage(kind, activityId: activity.id, document: activity.document, app: .shared, onEdit: {})
        }
    }

    /// The covers a YouTube neighbour needs in the image cache, so it slides in already drawn.
    @MainActor
    static func neighbourYoutubeCoverURLs(_ model: Model) -> [String] {
        [-1, 1].compactMap { side -> String? in
            guard let activity = neighbourActivity(model, side: side, app: .shared), activity.kind == "youtube" else {
                return nil
            }
            let cover = youtubeState(activityId: activity.id, fallback: activity.document, app: .shared).coverURL
            return cover.isEmpty ? nil : cover
        }
    }

    /// Owner walk 2026-12-12: only a YouTube page with a video scrolls; the new, empty one (C-162, no title) is fixed.
    static func youtubeScrolls(_ state: YoutubeActivityScreen.State) -> Bool {
        !state.title.isEmpty
    }

    /// The YouTube page's state for an activity: its stored document and summary, else the buffer.
    @MainActor
    static func youtubeState(activityId: String, fallback: ActivityDocument,
                             app: AppState) -> YoutubeActivityScreen.State {
        let activity = app.activities[activityId]
        var videoId = ""
        let document = activity?.document ?? fallback
        if case .youtube(let clip) = document.renderable { videoId = clip.youtubeVideoId }
        return YoutubeActivityMapper.state(videoId: videoId, summary: activity?.youtube, activityTitle: activity?.title ?? "",
                                           ground: document.storedGround)
    }

    /// The write a document holds; an empty one when it holds none.
    static func writeContent(of document: ActivityDocument) -> WriteContent {
        if case .write(let write) = document.renderable { return write }
        return WriteContent(title: "")
    }

    /// The poll a document holds; an empty one when it holds none.
    static func pollContent(of document: ActivityDocument) -> PollContent {
        if case .poll(let poll) = document.renderable { return poll }
        return .empty
    }

    /// P3: the recorder over the page area, whole on any phone: its preview states its own height for its width.
    @ViewBuilder private var inlineRecorder: some View {
        if let recorder = model.recorder {
            GeometryReader { area in
                VideoRecorderContainer(model: recorder, layout: .lessonInline)
                    .id(ObjectIdentifier(recorder))
                    .frame(width: min(area.size.width, area.size.height * Self.previewWidthPerHeight))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    /// C-152 §2: 440 × 781.
    private static let previewWidthPerHeight: CGFloat = 440.0 / 781.0

    private func posterURLs(of state: ActivitiesEditorScreen.State,
                            pending: [ActivitiesEditorMapper.PendingVideoActivity]) -> [URL] {
        pending.compactMap(\.posterURL) + (state.videoPendingPosterURL.map { [$0] } ?? [])
    }

    /// Puts the pending videos' local poster frames where the screen reads its images.
    private static func seedPosters(_ urls: [URL]) async -> Bool {
        var seeded = false
        for url in urls where Ui2ImageCache.shared.image(for: url) == nil {
            // The file goes with its queue item: no picture is then the right look.
            guard let image = await Task.detached(operation: { UIImage(contentsOfFile: url.path)?.preparingForDisplay() }).value else { continue }
            Ui2ImageCache.shared.seed(image, for: url)
            seeded = true
        }
        return seeded
    }

    /// D18: the new video activities this version waits for.
    @MainActor
    static func pendingVideos(_ app: AppState, versionId: String) -> [ActivitiesEditorMapper.PendingVideoActivity] {
        ActivitiesEditorMapper.pendingVideoActivities(
            queued: app.videoUploads?.pendingItems ?? [], saving: app.videoSaves?.saving ?? [], versionId: versionId,
            attachedVideoIds: Set(app.activities(forVersion: versionId).compactMap(ActivitiesEditorMapper.videoId)))
    }

    private func confirmationOverlay(_ confirmation: BiblePassageMenu.Confirmation,
                                     onConfirm: @escaping () -> Void) -> some View {
        ActionMenuOverlay(
            title: confirmation.title,
            message: confirmation.message,
            actions: [confirmation.action],
            doneLabel: confirmation.cancel,
            onSelect: { _ in onConfirm() },
            onDone: { model.cancelPresentation() }
        )
    }

    /// Changes whenever a chip's screenshot could: a saved document, an added activity, a new poster.
    private var chipImageKey: [String] {
        let context = ActivityThumbnail.lessonContext(model.lessonId)
        return ActivitiesEditorMapper.slideImages(AppState.shared.activities(forVersion: model.lessonVersionId),
                                                  media: AppState.shared.mediaMap, lessonTitle: context.title, day: context.day,
                                                  date: model.scheduledDate, in: AppState.shared.designCatalogue)
    }

    /// D37: the chips with the new activity's empty placeholder right after `after` (at the end when it is not a
    /// chip), made the active chip. The placeholder is the New Activity page's own id and label.
    static func withPlaceholder(_ state: ActivitiesEditorScreen.State, after: String?) -> ActivitiesEditorScreen.State {
        var state = state
        let slot = after.flatMap { state.slideIDs.firstIndex(of: $0) }.map { $0 + 1 } ?? state.slideIDs.count
        state.slideIDs.insert(ActivityNewMapper.placeholderID, at: slot)
        state.slideLabels.insert(ActivityNewMapper.placeholderLabel, at: min(slot, state.slideLabels.count))
        if state.slideImages.count >= slot { state.slideImages.insert("", at: slot) }
        state.activeID = ActivityNewMapper.placeholderID
        return state
    }

    /// The screen's state: the buffer mapped over the version's slides, plus the mode and flags.
    @MainActor
    static func screenState(_ model: Model, app: AppState) -> ActivitiesEditorScreen.State {
        let context = ActivityThumbnail.lessonContext(model.lessonId)
        var state = ActivitiesEditorMapper.state(document: model.document, media: app.mediaMap,
                                                 slides: app.activities(forVersion: model.lessonVersionId),
                                                 activeID: model.activityId, kind: model.kind,
                                                 lessonTitle: context.title, day: context.day, date: model.scheduledDate,
                                                 catalogue: app.designCatalogue)
        state = ActivitiesEditorMapper.withBackgroundRail(state, document: model.document)
        state.editorMode = model.editingIndex >= 0 ? "editing" : "idle"
        // activity-preview-edit D8: Highlight enters the mode on one scripture block, by its id.
        if let id = model.highlightingObjectID, state.blocks.contains(where: { $0.id == id }) {
            state.editorMode = "highlighting"
            state.highlightingObjectID = id
            state.selectedHighlightID = model.selectedHighlightID
        }
        state.editingIndex = model.editingIndex
        applyPageMode(model, to: &state)
        // line-art-editing D4, D10, D24: the selected drawing, the tool's state and the first swatch page — on a text page
        // and, theme-artwork D8, a Bible page.
        if model.kind == "text" || model.kind == "bible", model.canvasContent == .activity {
            state.selectedLineArtID = model.selectedLineArtID
            state.lineArtToolEnabled = model.lineArtToolEnabled
            state.designSwatches = model.lineArtSwatches ?? []
        }
        applyNeighbourPages(model, app: app, to: &state)
        // Owner 2026-12-10: page actions aren't fully supported yet — hide the tool on text and Bible pages, keep the feature.
        state.showsActionsTool = false
        state.saving = model.isSaving
        state.photoUploading = model.isPhotoUploading
        state.saveFailed = model.saveError != nil
        state.loadFailed = model.phase == .failed
        // D26–D28: what the canvas area shows — the activity, the type grid in place, or a read-only page.
        switch model.canvasContent {
        case .activity: state.canvasContent = "activity"
        case .typeGrid: state.canvasContent = "typeGrid"
        case .readOnly: state.canvasContent = "readOnly"
        case .videoRecorder: state.canvasContent = "videoRecorder"
        case .videoPending: state.canvasContent = "videoPending"
        case .poll:
            state.canvasContent = "poll"
            // Owner 2026-12-12 (every activity behaves the same outside Edit, rule 1): the poll page swipes like a page.
            state.pollPreview = true
        case .write:
            state.canvasContent = "write"
            // Owner 2026-12-12 (rule 1): the write page swipes like a page.
            state.writePreview = true
        case .youtube:
            state.canvasContent = "youtube"
            // Owner walk 2026-12-12 (every activity behaves the same outside Edit): the YouTube page swipes like a page.
            state.youtubePreview = true
        // lesson-cover: the cover is hosted in the poll slot (see `coverPage`).
        case .cover:
            state.canvasContent = "poll"
            // Owner walk 2026-12-12: while a cover text is edited the header is Cancel · the purple check.
            state.coverTextEditing = model.coverEditingSlot != nil
            // cover-editor-polish D1: in Preview the hosted cover swipes like a page; in Edit nothing swipes.
            state.coverPreview = model.coverPageMode == .preview
            // cover-editor-polish D7: in cover Edit with nothing typed, header Done is live and returns to Preview.
            state.coverEditing = model.coverPageMode == .edit && model.coverEditingSlot == nil
        }
        let pending = pendingVideos(app, versionId: model.lessonVersionId)
        state = ActivitiesEditorMapper.withPendingVideos(state, pending)
        if model.canvasContent == .videoPending {
            state.videoPendingPosterURL = pending.first { $0.id == model.activityId }?.posterURL
        }
        if model.canvasContent == .videoRecorder {
            // No page is open: none of its tools show.
            state.blockPage = false
            state.videoRecorderHidesChrome = model.recorder.map { $0.isCapturing || $0.isCountingDown } ?? false
            // D6, D18: Done becomes the purple check while the recorder is in Review.
            state.reviewSaving = model.recorder?.showsSaveCheck ?? false
            // The server appends the new activity.
            if model.recordingActivityId == nil { state = withPlaceholder(state, after: nil) }
        }
        // D37: while the grid shows, an empty placeholder chip follows the activity it was opened from and is active.
        if model.canvasContent == .typeGrid {
            state = withPlaceholder(state, after: model.insertAfterID)
        }
        state.unavailableTypes = ActivityNewContainer.unavailableTypes
        state.pendingType = model.pendingType
        if model.canvasContent == .readOnly, let activity = app.activities[model.activityId] {
            // D9: a replaced video shows at once, still uploading.
            if let replacement = ActivitiesEditorMapper.pendingReplacement(
                queued: app.videoUploads?.pendingItems ?? [], saving: app.videoSaves?.saving ?? [],
                versionId: model.lessonVersionId, activityId: model.activityId) {
                state.canvasContent = "videoPending"
                state.videoPendingPosterURL = replacement.posterURL
            }
            state.readOnlyKind = activity.kind
            // D1: a video page draws its still and no title.
            if case .video(let video) = activity.document.renderable {
                state.readOnlyTitle = ""
                state.readOnlyPosterURL = ActivitiesEditorMapper.videoStillURL(video, media: app.mediaMap)
            } else {
                state.readOnlyTitle = activity.title
            }
        }
        // D5, D11: the Delete confirm's second row follows what the counts allow.
        state.deleteEverywhereEnabled = model.deleteEverywhereState.enabled
        state.deleteEverywhereNote = model.deleteEverywhereState.note
        state.deleteEverywhereOn = model.deleteEverywhereOn
        state.videoPlaying = model.videoPlaying
        state.videoElapsed = model.videoElapsed
        state.videoDuration = model.videoDuration
        state.videoScrubberVisible = model.videoScrubberVisible
        // Owner 2026-11-08: the Idle Done is muted until there is something to save.
        state.canSave = model.phase == .ready && (model.document != model.savedDocument || model.hasUnsavedCoverTitle)
        // editor-cancel-save: in Edit the header's trailing action reads "Save" once the page differs from its start.
        state.editChanged = model.phase == .ready && model.editChanged
        return state
    }

    /// D1, D27, D29: a text or Bible page is in Preview or Edit. A text page draws what the player draws — its labels,
    /// effects and marks — over the page height the player takes; a Bible page's blocks are the mapper's, and the selected
    /// and typed ones are the model's. Every other kind keeps `""`.
    @MainActor
    private static func applyPageMode(_ model: Model, to state: inout ActivitiesEditorScreen.State) {
        guard model.hasPageModes else { return }
        state.pageMode = model.pageMode == .edit ? "edit" : "preview"
        guard model.kind == "text" else {
            state.selectedBlockID = model.selectedBlockID
            state.typingBlockID = model.typingBlockID
            return
        }
        state.textContentExtent = ActivityViewerMapper.objectExtent(of: model.document, in: AppState.shared.designCatalogue)
        state = ActivitiesEditorMapper.withTextObjectPresentation(state, document: model.document)
    }

    /// Screen §47.6 (owner 2026-12-10): in Preview a sideways swipe slides the neighbouring activity in, so pass the
    /// previous and next pages as Preview draws them. Only a text or Bible page has one; any other kind stays empty and the
    /// screen slides in a blank page.
    /// cover-editor-polish D1, D2: the cover in Preview swipes too, so it gets the page after it; a page whose previous
    /// activity is the cover says so, and the screen draws the container's cover there (`coverNeighbour`).
    @MainActor
    static func applyNeighbourPages(_ model: Model, app: AppState, to state: inout ActivitiesEditorScreen.State) {
        let coverPreview = model.canvasContent == .cover && model.coverPageMode == .preview
        // Owner walk 2026-12-12: the YouTube, poll and write pages have no Edit mode here, so they always swipe and always
        // have neighbours.
        let hostedPreview = coverPreview || hostsSwipingPage(model)
        guard hostedPreview || (model.hasPageModes && model.pageMode == .preview) else { return }
        let slides = app.activities(forVersion: model.lessonVersionId).sorted { $0.position < $1.position }
        guard let index = slides.firstIndex(where: { $0.id == model.activityId }) else { return }
        state.neighbourLineArt = ActivitiesEditorMapper.neighbourLineArt(
            previous: index > 0 ? slides[index - 1].document : nil,
            next: index + 1 < slides.count ? slides[index + 1].document : nil,
            catalogue: app.designCatalogue)
        if index > 0 {
            if slides[index - 1].kind == "cover" {
                state.previousIsCover = true
            } else if hostedKind(of: slides[index - 1].kind) != nil {
                state.previousHosted = true
            } else {
                state.previousPage = neighbourPage(slides[index - 1], slides: slides, app: app)
            }
        }
        if index + 1 < slides.count {
            if hostedKind(of: slides[index + 1].kind) != nil {
                state.nextHosted = true
            } else {
                state.nextPage = neighbourPage(slides[index + 1], slides: slides, app: app)
            }
        }
    }

    /// The pages the container hosts that have no Edit mode in this editor (a tap opens their own editor), so they are
    /// always in Preview: they swipe and carry neighbours (rule 1).
    static func hostsSwipingPage(_ model: Model) -> Bool {
        [.youtube, .poll, .write].contains(model.canvasContent)
    }

    /// The kinds the container hosts in the screen's page slots (poll, write, YouTube) — drawn by the container, never
    /// by the screen's canvas, so a neighbour of one of these kinds comes in through `hostedNeighbour`.
    enum HostedKind: Equatable { case poll, write, youtube }

    static func hostedKind(of kind: String) -> HostedKind? {
        switch kind {
        case "poll": return .poll
        case "write": return .write
        case "youtube": return .youtube
        default: return nil
        }
    }

    /// The activity beside the one on screen (`side` -1 before, +1 after), in lesson order; nil past the ends.
    @MainActor
    static func neighbourActivity(_ model: Model, side: Int, app: AppState) -> ContentActivity? {
        let slides = app.activities(forVersion: model.lessonVersionId).sorted { $0.position < $1.position }
        guard let index = slides.firstIndex(where: { $0.id == model.activityId }),
              slides.indices.contains(index + side) else { return nil }
        return slides[index + side]
    }

    /// cover-editor-polish D2: the cover right before the page on screen, while that page is in Preview.
    @MainActor
    static func previousCover(_ model: Model, app: AppState) -> ContentActivity? {
        guard (model.hasPageModes && model.pageMode == .preview) || hostsSwipingPage(model) else { return nil }
        let slides = app.activities(forVersion: model.lessonVersionId).sorted { $0.position < $1.position }
        guard let index = slides.firstIndex(where: { $0.id == model.activityId }), index > 0,
              slides[index - 1].kind == "cover" else { return nil }
        return slides[index - 1]
    }

    /// cover-editor-polish D2: a stored cover as Preview draws it — C-173 in `player` mode, resolved as the player does.
    @MainActor
    static func coverNeighbourState(_ activity: ContentActivity, lessonId: String, date: Date? = nil,
                                    app: AppState) -> CoverPage.State? {
        guard case .cover(let content) = activity.document.renderable else { return nil }
        let context = ActivityThumbnail.lessonContext(lessonId)
        return ActivityViewerMapper.coverState(
            content, lessonTitle: context.title, day: context.day, date: date ?? Date(), mode: .player,
            background: ActivityViewerMapper.coverBackground(activity.document.background, media: app.mediaMap),
            catalogue: app.designCatalogue)
    }

    /// The picture the incoming cover needs in the image cache; none when no cover is the previous page.
    @MainActor
    static func coverNeighbourImageURLs(_ model: Model) -> [String] {
        guard let cover = previousCover(model, app: .shared),
              let state = coverNeighbourState(cover, lessonId: model.lessonId, date: model.scheduledDate, app: .shared),
              let url = state.background.image?.imageURL else { return [] }
        return [url.absoluteString]
    }

    @MainActor
    static func neighbourPage(_ activity: ContentActivity, slides: [ContentActivity],
                              app: AppState) -> [ActivitiesEditorScreen.State] {
        guard activity.kind == "text" || activity.kind == "bible",
              ActivitiesEditorMapper.isEditable(activity.document) else { return [] }
        var page = ActivitiesEditorMapper.state(document: activity.document, media: app.mediaMap, slides: slides,
                                                activeID: activity.id, kind: activity.kind, catalogue: app.designCatalogue)
        // The gradient background is set here, not in `state()` — without it the page draws only its base colour.
        page = ActivitiesEditorMapper.withBackgroundRail(page, document: activity.document)
        page.pageMode = "preview"
        if activity.kind == "text" {
            page.textContentExtent = ActivityViewerMapper.objectExtent(of: activity.document, in: app.designCatalogue)
            page = ActivitiesEditorMapper.withTextObjectPresentation(page, document: activity.document)
        }
        return [page]
    }

    /// D33 item 4 (/ios-error-surface): the leader opened this activity, so its load failure is a banner.
    @MainActor
    static func surfaceLoadFailure(_ message: String) {
        AppState.shared.recordError(LoadFailed(), context: loadContext, surface: true, friendlyMessage: message)
    }

    private struct LoadFailed: Error {}

    /// The live seam: `UI2Navigator.replaceTop` needs the page being replaced.
    @MainActor
    private final class LiveNavigator: ActivitiesEditorNavigating {
        let navigator: UI2Navigator
        let current: UI2Destination

        init(navigator: UI2Navigator, current: UI2Destination) {
            self.navigator = navigator
            self.current = current
        }

        func push(_ destination: UI2Destination) { navigator.push(destination) }
        func pushAll(_ destinations: [UI2Destination]) { navigator.pushAll(destinations) }
        func replace(with destination: UI2Destination) { navigator.replaceTop(current, destination) }
        func pop() { navigator.popIfTop(current) }
        var depth: Int { navigator.depth() }
    }

    /// The grid's model pushes Books through the editor's own navigator.
    @MainActor
    private final class GridNavigator: ActivityNewNavigating {
        let editor: ActivitiesEditorNavigating
        init(editor: ActivitiesEditorNavigating) { self.editor = editor }
        func replace(with destination: UI2Destination) { editor.replace(with: destination) }
        func push(_ destination: UI2Destination) { editor.push(destination) }
        var depth: Int { editor.depth }
    }

    // MARK: - Model

    /// The edit buffer and its save, conflict and back-out rules.
    @MainActor
    @Observable
    final class Model {
        enum Phase { case loading, ready, failed }

        /// D46's alert: its title and its two buttons, in order.
        struct SaveError: Equatable {
            let message: String
            let options: [String]
        }

        static let saveFailed = SaveError(message: "Couldn't save activity", options: ["Retry", "Discard changes"])

        private(set) var activityId: String
        private(set) var activityKey: String
        private(set) var lessonId: String
        private(set) var lessonVersionId: String
        /// calendar-lesson-edit D16: the one version this editor loads, reloads, remaps, creates in and deletes from —
        /// never the lesson's draft. Nil for every program entry.
        let pinnedVersionId: String?
        /// cover-designs D18: the calendar's date for this lesson, which its covers' date line shows; nil is today.
        var scheduledDate: Date?
        /// The open activity's kind: `bible` shows the highlight tool and locks its scripture (D21).
        private(set) var kind: String
        /// The edit buffer: the whole document, as the next Done will PUT it.
        private(set) var document: ActivityDocument
        /// The document as the server last accepted it (Discard changes goes back to it).
        private(set) var savedDocument: ActivityDocument
        private(set) var phase: Phase
        /// The object being edited; −1 = Idle.
        private(set) var editingIndex = -1 {
            didSet { if editingIndex != oldValue { WatchLog.note(editingIndex >= 0 ? "editor: typing text \(editingIndex + 1)" : "editor: text edit ended") } }
        }
        /// activity-preview-edit D1: how a text or Bible page shows — drawn as the player draws it, or editable.
        enum PageMode: Equatable { case preview, edit }
        /// D26: a page opens in Preview; the image and passage pickers leave the mode alone, a chip resets it.
        /// Changing it never bumps `screenGeneration`, which would cut the view's transition (D2).
        private(set) var pageMode: PageMode = .preview {
            didSet {
                guard pageMode != oldValue else { return }
                WatchLog.note("editor: \(pageMode == .edit ? "edit" : "preview")")
                // line-art-editing D21: leaving Edit drops the selection and closes the picker with the page unchanged.
                if pageMode != .edit { selectedLineArtID = nil; lineArtPicker = nil }
                if pageMode == .edit { editSessionStart = (document: document, title: nil) } else { editSessionStart = nil }
            }
        }
        /// editor-cancel-save (owner 2026-12-14): the page — and, on a cover, the lesson title — as it was when Edit
        /// began. The header reads "Save" once the page differs from it, and Cancel puts it back. Nil outside Edit.
        private(set) var editSessionStart: (document: ActivityDocument, title: String?)?
        /// editor-cancel-save: something changed since Edit began (edits save as they are made, so this is measured
        /// against the Edit's start, not against the last save).
        var editChanged: Bool {
            guard let start = editSessionStart else { return false }
            // A box or block this edit added and nobody has typed in yet is not a change.
            var page = document
            if isAddedBlockEmpty {
                page = BibleFlowEditing.remove(typingBlockID, in: page)
            } else if isAddedObjectEmpty {
                page = ActivitiesEditorMapper.removeObject(at: editingIndex, from: page)
            }
            if page != start.document { return true }
            guard let title = start.title else { return false }
            return (cover?.lessonTitle ?? title) != title
        }
        private(set) var isSaving = false
        private(set) var saveError: SaveError?
        /// Bumped whenever the screen must re-seed from `State` (see the container's `.id`).
        private(set) var screenGeneration = 0
        var navigator: ActivitiesEditorNavigating?

        private let actions: ActivityActionsProtocol
        private let log: (Error, String) -> Void
        /// The document before the current edit began (Cancel restores it) and whether the edited
        /// object was added by this edit (Done drops it when left empty).
        private var editStart: ActivityDocument?
        private var editAddedObject = false
        private var inFlight: Task<Bool, Never>?

        init(activityId: String, activityKey: String, document: ActivityDocument = ActivityDocument(raw: .object([:])),
             lessonId: String = "", lessonVersionId: String = "", phase: Phase = .ready, kind: String = "text",
             pinnedVersionId: String? = nil,
             actions: ActivityActionsProtocol? = nil,
             newActivityActions: ActivityNewContainer.Actions? = nil,
             log: ((Error, String) -> Void)? = nil) {
            self.pinnedVersionId = pinnedVersionId
            self.newActivityActions = newActivityActions ?? pinnedVersionId.map { .pinned(to: $0) } ?? .live
            self.activityId = activityId
            self.activityKey = activityKey
            self.document = document
            self.savedDocument = document
            self.lessonId = lessonId
            self.lessonVersionId = lessonVersionId
            self.phase = phase
            self.kind = kind
            // Resolved here, not as default arguments: those are evaluated off the main actor.
            self.actions = actions ?? ActivityActions()
            self.log = log ?? Model.record
        }

        /// Cache-first: an activity of a loaded draft opens at once; otherwise `load()` resolves it.
        /// Pinned (D16), an activity of the pinned version opens at once whatever that version's status.
        static func resolving(activityId: String, pinnedVersionId: String? = nil, app: AppState? = nil) -> Model {
            let app = app ?? .shared
            if let activity = app.activities[activityId],
               let version = app.lessonVersions[activity.lessonVersionId],
               pinnedVersionId.map({ $0 == version.id }) ?? (version.status == .draft),
               let content = openingContent(of: activity.document) {
                let model = Model(activityId: activity.id, activityKey: activity.activityKey, document: activity.document,
                                  lessonId: version.lessonId, lessonVersionId: version.id, kind: activity.kind,
                                  pinnedVersionId: pinnedVersionId)
                model.canvasContent = content
                return model
            }
            return Model(activityId: activityId, activityKey: "", phase: .loading, pinnedVersionId: pinnedVersionId)
        }

        /// What the editor opens this document as: its canvas, a video read-only (D18), or nil for one it cannot open.
        private static func openingContent(of document: ActivityDocument) -> CanvasContent? {
            if case .cover = document.renderable { return .cover }
            if ActivitiesEditorMapper.isEditable(document) { return .activity }
            if ActivitiesEditorMapper.isPoll(document) { return .poll }
            if ActivitiesEditorMapper.isWrite(document) { return .write }
            if ActivitiesEditorMapper.isYouTube(document) { return .youtube }
            return ActivitiesEditorMapper.isVideo(document) ? .readOnly : nil
        }

        /// Console-only record of a failure this model shows itself (the alert) or that the leader
        /// didn't ask for (an empty activity's delete on back).
        static func record(_ error: Error, context: String) {
            AppState.shared.recordError(error, context: context, surface: false)
        }

        // MARK: Load

        /// Opens an activity that isn't in a loaded draft: finds its lesson (a program-home slide, or a
        /// loaded version), loads the lesson's draft and takes the activity with the same `activityKey`.
        /// Anything that fails, or a document this build can't edit, is the screen's Load-failed state.
        func load(app: AppState? = nil) async {
            let app = app ?? .shared
            guard phase == .loading else { return }
            if let pin = pinnedVersionId { return await loadPinned(pin, app: app) }
            let lesson: (id: String, key: String)? = {
                if let activity = app.activities[activityId] {
                    if let version = app.lessonVersions[activity.lessonVersionId] {
                        return (version.lessonId, activity.activityKey)
                    }
                    // A new activity on a draft that was never loaded: only the program read's draft id names its lesson.
                    if let lesson = app.lessons.all.first(where: { $0.draftVersionId == activity.lessonVersionId }) {
                        return (lesson.id, activity.activityKey)
                    }
                }
                for lesson in app.lessons.all {
                    if let slide = lesson.activities.first(where: { $0.id == activityId }) { return (lesson.id, slide.activityKey) }
                }
                return nil
            }()
            guard let lesson else { return fail() }
            do {
                let rows = try await actions.reloadDraft(lessonId: lesson.id)
                guard let row = rows.first(where: { $0.activityKey == lesson.key }),
                      let content = Self.openingContent(of: row.document) else { return fail() }
                activityId = row.id
                activityKey = row.activityKey
                lessonId = lesson.id
                lessonVersionId = row.lessonVersionId
                kind = row.kind
                document = row.document
                savedDocument = row.document
                canvasContent = content
                phase = .ready
                screenGeneration += 1
            } catch {
                if GroupActions.isCancellation(error) { return }
                log(error, ActivitiesEditorContainer.loadContext)
                fail()
            }
        }

        /// D16: reads the pinned version, never the lesson's draft, and takes the row with this id, else this key.
        private func loadPinned(_ pin: String, app: AppState) async {
            do {
                let rows = try await actions.reloadVersion(id: pin)
                let key = app.activities[activityId]?.activityKey ?? activityKey
                guard let row = rows.first(where: { $0.id == activityId })
                        ?? rows.first(where: { !key.isEmpty && $0.activityKey == key }),
                      let content = Self.openingContent(of: row.document) else { return fail() }
                activityId = row.id
                activityKey = row.activityKey
                lessonId = app.lessonVersions[pin]?.lessonId ?? lessonId
                lessonVersionId = pin
                kind = row.kind
                document = row.document
                savedDocument = row.document
                canvasContent = content
                phase = .ready
                screenGeneration += 1
            } catch {
                if UI2ImageLoader.isCancellation(error) { return }
                log(error, ActivitiesEditorContainer.loadContext)
                fail()
            }
        }

        private func fail() {
            phase = .failed
        }

        /// The rows of the version this editor is on again: the pinned one, else the lesson's newest draft.
        private func reloadOwnVersion() async throws -> [ContentActivity] {
            if let pinnedVersionId { return try await actions.reloadVersion(id: pinnedVersionId) }
            return try await actions.reloadDraft(lessonId: lessonId)
        }

        // MARK: Editing

        /// D1: text and Bible pages are the two with a Preview and an Edit.
        var hasPageModes: Bool { (kind == "text" || kind == "bible") && canvasContent == .activity }

        /// D27: a page in Preview — a tap enters Edit and nothing else responds.
        private var isPreviewing: Bool { hasPageModes && pageMode == .preview }

        /// D2, D26: a tap on a page in Preview enters Edit; a text page with no objects also starts a new text there,
        /// as a tap on an empty page does. A Bible page selects nothing (D23).
        func enterEdit(at point: CGPoint) {
            guard phase == .ready, hasPageModes else { return }
            pageMode = .edit
            if kind == "text", ActivitiesEditorMapper.rawObjects(document).isEmpty { tapEmpty(at: point) }
        }

        /// D13, D31: ✓ commits an open text edit, which saves as Done does, and returns to Preview. It adds no save.
        func exitEdit() async {
            guard hasPageModes else { return }
            pageMode = .preview
            // Leaving Edit closes an open Themes sheet, which saves its choice as the sheet's Done does.
            await closeThemeSheet()
            let ended = finishBlockEdit()
            select("")
            if ended { _ = await saveIfChanged() }
            await commitEdit()
        }

        /// D26: the text activity just created opens in Edit. Taken in `onAppear`, never in `resolving`,
        /// which SwiftUI may run many times.
        func takeNewTextNote() {
            if NewTextActivity.shared.take(activityId) { pageMode = .edit }
        }

        /// Idle: a tap on the empty canvas starts a new object there.
        func tapEmpty(at point: CGPoint) {
            // A flow page has no objects: a text there is a block (`insertBlock`).
            guard phase == .ready, editingIndex < 0, !isPreviewing, document.flow == nil else { return }
            selectedLineArtID = nil   // line-art-editing D26: one selection at a time
            editStart = document
            let added = ActivitiesEditorMapper.appendObject(to: document, centerY: Double(point.y), in: designCatalogue)
            document = added.document
            editingIndex = added.index
            editAddedObject = true
        }

        /// Idle: a tap on an object edits it. While another object is being edited, that edit is
        /// committed first, exactly as tap-off does, then the tapped object opens (text-activity-v2 D20).
        func tapObject(_ index: Int) async {
            guard phase == .ready else { return }
            selectedLineArtID = nil   // line-art-editing D26: selecting a text clears the drawing's selection
            guard index != editingIndex, !isPreviewing else { return }
            var target = index
            if editingIndex >= 0 {
                let droppedIndex = await commitEdit()
                // A dropped empty object before the tapped one shifts it down by one.
                if let droppedIndex, droppedIndex < target { target -= 1 }
            }
            guard target >= 0, target < ActivitiesEditorMapper.rawObjects(document).count else { return }
            editStart = document
            editingIndex = target
            editAddedObject = false
        }

        /// Editing: a tap on the empty canvas ends the edit the way Done does and saves (text-activity-v2 D10).
        func tapOff() async {
            guard editingIndex >= 0 else { return }
            _ = await commitEdit()
        }

        /// D33: one object edit patches only its fields.
        func edit(_ edit: ActivitiesEditorScreen.ObjectEdit) {
            guard !isPreviewing else { return }
            document = ActivitiesEditorMapper.apply(edit, to: document, in: designCatalogue)
        }

        /// The header's Cancel. On a page with Preview and Edit it undoes the whole Edit session — the text being typed
        /// included — and returns to Preview in one tap (editor-cancel-save; monday 13549079680, owner 2026-12-18:
        /// closing only the open text and staying in Edit read as stuck). Elsewhere it restores only the edited
        /// object — an added one is removed, an existing one goes back to how it was — and keeps every page edit made
        /// meanwhile, saving them if any (text-activity-v2 D19). text-themes D19: on a themed page a re-resolve moved
        /// every object and the anchor, so the object's restore takes the whole document from the edit's start.
        func cancel() async {
            if cancelBlockEdit() { return }
            if canvasContent == .cover, coverEditingSlot != nil { return cancelCoverTextEdit() }
            guard !isDeleting else { return }
            // editor-cancel-save: with no text being typed, the header's Cancel leaves Edit and undoes the session.
            guard editingIndex >= 0 else { return await cancelEditSession() }
            if let editStart, ActivitiesEditorMapper.isThemedTextPage(editStart) {
                document = editStart
            } else if editAddedObject {
                document = ActivitiesEditorMapper.removeObject(at: editingIndex, from: document)
            } else if let editStart {
                let originals = ActivitiesEditorMapper.rawObjects(editStart)
                if originals.indices.contains(editingIndex) {
                    document = ActivitiesEditorMapper.replacingObject(at: editingIndex, with: originals[editingIndex], in: document)
                }
            }
            endEditing()
            // One Cancel, one restore: the session's start goes back and the page returns to Preview, saving once.
            if hasPageModes, pageMode == .edit { return await cancelEditSession() }
            if document != savedDocument { _ = await saveIfChanged() }
        }

        /// /phone-watch: the activity on screen, as "editor: activity 2/5 text (activity)".
        private func noteShownActivity() {
            guard WatchLog.isOn else { return }
            let slides = AppState.shared.activities(forVersion: lessonVersionId).sorted { $0.position < $1.position }
            let index = slides.firstIndex { $0.id == activityId }.map { "\($0 + 1)/\(slides.count)" } ?? "new"
            WatchLog.note("editor: activity \(index) \(kind) (\(canvasContent))")
        }

        /// Done: commits the edit (a new object left empty is dropped) and saves the whole document.
        /// editor-cancel-save (owner 2026-12-14): Cancel in Edit puts the page back as it was when Edit began — every
        /// change since, saved or not — returns to Preview and stays in the editor. On a cover the lesson title goes
        /// back with it. Outside Edit it does nothing.
        func cancelEditSession() async {
            guard phase == .ready else { return }
            if canvasContent == .cover {
                guard coverPageMode == .edit else { return }
                WatchLog.note("editor: cover Cancel")
                if let start = editSessionStart {
                    document = start.document
                    cover?.replaceDocument(start.document)
                    if let title = start.title, cover?.lessonTitle != title { cover?.setTitle(title) }
                }
                coverTool = nil
                coverPageMode = .preview
                _ = await saveCover()
                return
            }
            guard hasPageModes, pageMode == .edit else { return }
            WatchLog.note("editor: header Cancel")
            let start = editSessionStart
            // Closed without its own save: the one save below writes the restored page.
            themeSheetOpen = false
            _ = cancelBlockEdit()
            resetBlockEditing()
            select("")
            if let start { document = start.document }
            pageMode = .preview
            _ = await saveIfChanged()
        }

        func done() async {
            WatchLog.note("editor: header Done")
            guard !isDeleting else { return }
            if canvasContent == .cover, coverEditingSlot != nil { return await endCoverTextEdit() }
            // activity-preview-edit D31: while a block is typed or highlighted, Done ends that and saves; it doesn't leave.
            if finishBlockEdit() {
                _ = await saveIfChanged()
                return
            }
            // Owner 2026-11-08: the Idle header's Done saves, then leaves the editor. A failed save
            // stays on the page with the alert, so the edits are not lost.
            guard editingIndex >= 0 else {
                guard phase == .ready else { return }
                // Owner 2026-12-12 (supersedes 2026-12-10's "Done leaves"): on a text or Bible page in Edit, Done ends
                // Edit — back to Preview, saved — and stays in the editor, as the cover's does (cover-editor-polish D7).
                if hasPageModes && pageMode == .edit {
                    await exitEdit()
                    _ = await saveIfChanged()
                    return
                }
                // cover-editor-polish D7: in cover Edit, Done finishes the cover — Preview, saved — and stays.
                if canvasContent == .cover, coverPageMode == .edit { return await coverDone() }
                // lesson-cover: Done saves the cover and its renamed lesson, then leaves (D8: in Preview, unchanged).
                if canvasContent == .cover {
                    if await leave() { navigator?.pop() }
                    return
                }
                guard document != savedDocument else { return }
                guard await saveIfChanged() else { return }
                navigator?.pop()
                return
            }
            _ = await commitEdit()
        }

        /// Ends the text edit and saves the whole document (one PUT): a new object left empty is dropped.
        /// Done, tap-off and a tap on another object all end an edit this way (text-activity-v2 D10, D20).
        /// Returns the index of the dropped object, if one was dropped.
        @discardableResult
        func commitEdit() async -> Int? {
            guard editingIndex >= 0 else { return nil }
            let dropped = endTextEditing()
            _ = await commit()
            return dropped
        }

        /// Ends the text edit without saving: a new object left empty is dropped. Returns the dropped object's index.
        private func endTextEditing() -> Int? {
            var dropped: Int?
            if isAddedObjectEmpty || isThemedObjectEmpty, !ActivitiesEditorMapper.keepsEmptyObject(document) {
                document = ActivitiesEditorMapper.removeObject(at: editingIndex, from: document)
                // text-themes D12: one object fewer is a text change — the rest restack in the zone.
                if ActivitiesEditorMapper.isThemedTextPage(document) { document = TextThemeDocument.reresolve(document, in: designCatalogue) }
                dropped = editingIndex
            }
            endEditing()
            return dropped
        }

        /// The text being edited was added by this edit and holds no words.
        private var isAddedObjectEmpty: Bool {
            guard editingIndex >= 0, editAddedObject, let text = ActivitiesEditorMapper.text(at: editingIndex, in: document) else { return false }
            return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        /// text-themes D19: on a themed page, where nothing is dragged to delete, any object left without words is removed.
        private var isThemedObjectEmpty: Bool {
            guard editingIndex >= 0, ActivitiesEditorMapper.isThemedTextPage(document),
                  let text = ActivitiesEditorMapper.text(at: editingIndex, in: document) else { return false }
            return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        private func endEditing() {
            editingIndex = -1
            editStart = nil
            editAddedObject = false
        }

        // MARK: Bible blocks (activity-preview-edit D8–D12, D25, D31–D33)

        /// The block the edit bar acts on and the one being typed; "" = none. The typed block is always the selected one.
        private(set) var selectedBlockID = ""
        private(set) var typingBlockID = "" {
            didSet { if typingBlockID != oldValue { WatchLog.note(typingBlockID.isEmpty ? "editor: block typing ended" : "editor: typing block") } }
        }
        /// What Cancel puts back: the typed block's words, and the highlights of the page the mode opened on.
        private var typingStartText = ""
        private var highlightingStart: ActivityDocument?
        /// The typed block was added by this edit: Cancel removes it, and so does leaving it empty (D11).
        private var typingAddedBlock = false
        /// The scripture block the delete confirmation is asking about.
        private var blockToDelete: String?

        /// D27: a Bible page takes commands in Edit alone.
        private var isEditingBlocks: Bool {
            phase == .ready && hasPageModes && pageMode == .edit && document.flow != nil
        }

        private func block(_ id: String) -> FlowBlock? { document.flow?.blocks.first { $0.id == id } }

        private func select(_ id: String) {
            guard id != selectedBlockID else { return }
            selectedBlockID = id
            WatchLog.note("editor: selected \(block(id)?.kind.rawValue ?? "nothing")")
        }

        /// D32: a tap on a block, or "" to deselect. Typing or highlighting in another block ends first, and saves.
        func selectBlock(_ id: String) async {
            guard isEditingBlocks, id != selectedBlockID, id.isEmpty || block(id) != nil else { return }
            if !id.isEmpty { selectedLineArtID = nil }   // theme-artwork D9: one thing selected at a time
            let ended = finishBlockEdit()
            select(id)
            if ended { _ = await saveIfChanged() }
        }

        /// D8: a second tap on the selected text block opens it for typing.
        func typeBlock(_ id: String) {
            guard isEditingBlocks, id == selectedBlockID, typingBlockID.isEmpty, let block = block(id), block.kind == .text else { return }
            selectedLineArtID = nil   // theme-artwork D9: starting to type deselects the drawing
            startTyping(id, text: block.text, added: false)
        }

        private func startTyping(_ id: String, text: String, added: Bool) {
            typingStartText = text
            typingAddedBlock = added
            typingBlockID = id
        }

        /// Each keystroke patches the buffer. A report that lands after the edit ended is not taken, or it would undo Cancel.
        func setText(_ text: String, ofBlock id: String) {
            guard isEditingBlocks, id == typingBlockID else { return }
            document = BibleFlowEditing.apply(.text(text), toBlock: id, in: document)
        }

        /// D11: a tap in a gap puts a new text block there and opens it for typing.
        func insertBlock(atGap gap: Int) async {
            await addBlock(typed: true) { BibleFlowEditing.insertText(atGap: gap, in: $0) }
        }

        /// D20: nothing is added past the limits.
        private func addBlock(typed: Bool, _ add: (ActivityDocument) -> (document: ActivityDocument, id: String)) async {
            guard isEditingBlocks else { return }
            if finishBlockEdit() { _ = await saveIfChanged() }
            guard isEditingBlocks, BibleFlowEditing.limits(of: document).canAddBlock else { return }
            let added = add(document)
            document = added.document
            select(added.id)
            if typed { startTyping(added.id, text: "", added: true) }
        }

        /// The page control bar. Nothing here saves (D31); a verse does, once it is picked.
        func pageCommand(_ command: ActivitiesEditorScreen.PageCommand) async {
            guard isEditingBlocks else { return }
            switch command {
            case .addVerse:
                await startAddVerse()
            case .addText:
                await addBlock(typed: true) { BibleFlowEditing.appendText(in: $0) }
            case .addSpacer:
                await addBlock(typed: false) { BibleFlowEditing.appendSpacer(in: $0) }
            case .padding(let padding):
                document = BibleFlowEditing.setPadding(Double(padding), in: document)
            case .verticalAlignment(let code):
                guard let alignment = TextObject.VerticalAlignment(rawValue: code) else { return }
                document = BibleFlowEditing.setVerticalAlignment(alignment, in: document)
            }
        }

        /// A block's edit bar, by the block's id. Only a delete saves here; a highlight saves when its mode ends (D31).
        func blockCommand(_ id: String, _ command: ActivitiesEditorScreen.BlockCommand) async {
            guard isEditingBlocks, let block = block(id) else { return }
            switch command {
            case .text(let text):
                setText(text, ofBlock: id)
            case .moveUp:
                document = BibleFlowEditing.move(id, by: -1, in: document)
            case .moveDown:
                document = BibleFlowEditing.move(id, by: 1, in: document)
            case .delete where block.kind == .scripture:
                blockToDelete = id
                presentation = .delete(BiblePassageMenu.deleteConfirmation)
            case .delete:
                await deleteBlock(id)
            case .highlight:
                await startHighlighting(block)
            case .highlightRange(let start, let end):
                highlightRange(in: block, start: start, end: end)
            case .changePassage:
                await startChangePassage(ofBlock: id)
            default:
                guard let edit = ActivitiesEditorMapper.blockEdit(for: command) else { return }
                document = BibleFlowEditing.apply(edit, toBlock: id, in: document)
            }
        }

        private func deleteBlock(_ id: String) async {
            if typingBlockID == id { typingBlockID = "" }
            if highlightingObjectID == id { endHighlightingMode() }
            document = BibleTheming.retier(BibleFlowEditing.remove(id, in: document), from: document, in: designCatalogue)
            if selectedBlockID == id { select("") }
            _ = await saveIfChanged()
        }

        /// D8: highlighting on one scripture block; `endHighlighting` ends it.
        private func startHighlighting(_ block: FlowBlock) async {
            guard block.kind == .scripture, block.id != highlightingObjectID else { return }
            let ended = finishBlockEdit()
            select(block.id)
            highlightingStart = document
            selectedHighlightID = ""
            highlightingObjectID = block.id
            if ended { _ = await saveIfChanged() }
        }

        private func highlightRange(in block: FlowBlock, start: Int, end: Int) {
            guard block.id == highlightingObjectID,
                  let list = togglingHighlight(in: block.highlights, start: start, end: end, length: block.text.utf16.count) else { return }
            document = BibleFlowEditing.apply(.highlights(list), toBlock: block.id, in: document)
        }

        private func endHighlightingMode() {
            highlightingObjectID = nil
            highlightingStart = nil
            selectedHighlightID = ""
        }

        /// Ends the typing or highlighting in progress, without saving: an added text left empty goes (D11). False when
        /// there was none.
        private func finishBlockEdit() -> Bool {
            guard document.flow != nil else { return false }
            if highlightingObjectID != nil {
                endHighlightingMode()
                return true
            }
            guard !typingBlockID.isEmpty else { return false }
            let id = typingBlockID, isUnused = isAddedBlockEmpty
            typingBlockID = ""
            if isUnused { dropAddedBlock(id) }
            return true
        }

        /// D31: Cancel puts the block's words (or its highlights) back, or removes a block this edit added. Every other
        /// change stays in the buffer and nothing is saved. False when no block was being edited.
        private func cancelBlockEdit() -> Bool {
            guard document.flow != nil else { return false }
            if let id = highlightingObjectID {
                if let highlightingStart {
                    document = BibleFlowEditing.restoringHighlights(ofBlock: id, from: highlightingStart, in: document)
                }
                endHighlightingMode()
                return true
            }
            guard !typingBlockID.isEmpty else { return false }
            let id = typingBlockID
            typingBlockID = ""
            if typingAddedBlock {
                dropAddedBlock(id)
            } else {
                document = BibleFlowEditing.apply(.text(typingStartText), toBlock: id, in: document)
            }
            return true
        }

        /// The block being typed was added by this edit and holds no words (D11).
        private var isAddedBlockEmpty: Bool {
            guard typingAddedBlock, let block = block(typingBlockID) else { return false }
            return block.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        private func dropAddedBlock(_ id: String) {
            document = BibleFlowEditing.remove(id, in: document)
            if selectedBlockID == id { select("") }
        }

        /// Another page, or the saved one again: nothing is selected, typed or highlighted.
        private func resetBlockEditing() {
            selectedBlockID = ""
            typingBlockID = ""
            blockToDelete = nil
            endHighlightingMode()
        }

        /// The Background sheet's live changes; saved with the next Done or on leaving.
        /// The Background rail's choices patch the buffer live; they save when the rail closes (D19).
        /// Gradient/Colour/Shuffle/palette per D13, D14, D17, D18; the Image option pushes the
        /// chooser (the rail's old commands are no-ops, D13).
        func changeBackground(_ command: ActivitiesEditorScreen.BackgroundCommand, app: AppState? = nil) {
            switch command {
            case .gradient:
                document = ActivitiesEditorMapper.showingGradient(in: document, rng: &random)
            case .colour(let hex):
                // The Colour option alone shows the page colour as it is; a swatch sets it.
                document = ActivitiesEditorMapper.choosingColour(hex ?? document.background.color, in: document)
            case .shuffle:
                document = ActivitiesEditorMapper.shuffling(in: document, rng: &random)
            case .palette(let index):
                guard ActivityBackgroundPalettes.all.indices.contains(index) else { return }
                document = ActivitiesEditorMapper.choosingPalette(ActivityBackgroundPalettes.all[index], in: document, rng: &random)
            case .moreImages:
                pickImage()
            case .image, .photoLibrary, .loadMoreImages:
                break // D13: the Image option opens the chooser; the rail's commands are no longer sent
            case .focal(let x, let y):
                document = ActivitiesEditorMapper.settingFocal(x: x, y: y, in: document)
            case .wash(let color, let opacity):
                document = ActivitiesEditorMapper.settingWash(color: color, opacity: opacity, in: document)
            }
        }

        /// The randomness behind Gradient, Shuffle and a palette chip; tests swap in a seeded one.
        var random = AnyRandomNumberGenerator(SystemRandomNumberGenerator())

        /// The Actions rail's live edits patch the buffer; nothing is saved until the rail closes or the
        /// text edit commits (text-activity-v2 D19).
        func changeActions(_ edited: [ActivitiesEditorScreen.PageAction]) {
            document = ActivitiesEditorMapper.applyActions(edited, to: document)
        }

        /// A Background or Actions rail closed: actions left without a label are dropped, then in Idle the
        /// page saves once if it changed. During a text edit the page edits ride that edit's commit (D19).
        func closePageRails() async {
            document = ActivitiesEditorMapper.droppingUnlabelledActions(in: document)
            guard phase == .ready, editingIndex < 0, typingBlockID.isEmpty else { return }
            // Read when its turn comes: the save ahead may have put a new passage or title on the page.
            _ = await enqueue { [self] in
                let page = pageWithoutUnfinishedAdditions
                return page == savedDocument ? true : await put(page)
            }
        }

        /// The page without what the leader has begun and not filled in: an action with no label, and the text this
        /// edit added while it is empty. The buffer and the edit itself are left alone.
        private var pageWithoutUnfinishedAdditions: ActivityDocument {
            let page = ActivitiesEditorMapper.droppingUnlabelledActions(in: document)
            if isAddedBlockEmpty { return BibleFlowEditing.remove(typingBlockID, in: page) }
            if isAddedObjectEmpty, !ActivitiesEditorMapper.keepsEmptyObject(page) {
                return ActivitiesEditorMapper.removeObject(at: editingIndex, from: page)
            }
            return page
        }

        /// D40: the Background sheet's image button opens the Media pick mode for this activity.
        func pickImage() {
            navigator?.push(.chooseActivityBackground(activityId: activityId))
        }

        /// editor-thumb-and-bar: the image thumbnail beside the Image option opens the chooser (what Change image did);
        /// while a photo uploads nothing opens.
        func tapImageThumbnail() {
            guard !isPhotoUploading else { return }
            pickImage()
        }

        /// D5: choosing the Image option on a page with no background image opens the chooser; with one set the
        /// thumbnail beside the option does that instead. While a photo uploads nothing opens, as on the d2m screen.
        func selectImageOption() {
            guard document.background.image == nil, !isPhotoUploading else { return }
            pickImage()
        }

        /// A picked photo is being read and uploaded; the Image button reads "Uploading…" meanwhile.
        private(set) var isPhotoUploading = false
        /// Uploads a picked photo to the primary org's library; tests swap in their own.
        var uploadPhoto: (_ image: UIImage, _ data: Data) async throws -> MediaActions.UploadedPhoto = { image, data in
            try await MediaActions().uploadPhoto(image: image, sourceData: data)
        }

        /// D6/D10: a photo picked in the chooser is read, then uploaded, both under Uploading… (`isPhotoUploading` is on
        /// before the loader runs). A photo that cannot be read leaves the background as it was and says so.
        func uploadBackgroundPhoto(loading load: @MainActor () async throws -> Data) async {
            isPhotoUploading = true
            defer { isPhotoUploading = false }
            let data: Data
            do {
                data = try await load()
            } catch {
                if UI2ImageLoader.isCancellation(error) { return }
                recordUnreadablePhoto(error)
                return
            }
            await uploadReadPhoto(data)
        }

        /// Retry for a failed upload: the bytes are still captured, so it runs the upload again.
        func uploadBackgroundPhoto(_ data: Data) async {
            isPhotoUploading = true
            defer { isPhotoUploading = false }
            await uploadReadPhoto(data)
        }

        /// The photo goes into the MakeReady library, then becomes this page's background image, as a library pick does.
        /// A failed upload leaves the background as it was and says so.
        private func uploadReadPhoto(_ data: Data) async {
            guard let image = CoverImageRendering.uprightDownsampled(data) else {
                recordUnreadablePhoto(PhotoUnreadable())
                return
            }
            do {
                let photo = try await uploadPhoto(image, data)
                AppState.shared.mergeMedia([photo.id: MediaMapEntry(url: photo.url, width: nil, height: nil, kind: "image",
                                                                    playbackUrl: nil, posterUrl: nil, durationSeconds: nil,
                                                                    uploaderName: nil)])
                document = ActivitiesEditorMapper.settingBackgroundImage(mediaId: photo.id, in: document)
            } catch {
                if UI2ImageLoader.isCancellation(error) { return }
                AppState.shared.recordError(error, context: "ActivitiesEditorContainer.uploadPhoto", surface: true,
                                            friendlyMessage: "Couldn't upload the photo",
                                            retry: { Task { await self.uploadBackgroundPhoto(data) } })
            }
        }

        private func recordUnreadablePhoto(_ error: Error) {
            AppState.shared.recordError(error, context: "ActivitiesEditorContainer.uploadPhoto", surface: true,
                                        friendlyMessage: "Couldn't read that photo")
        }

        private struct PhotoUnreadable: Error {}

        /// D40/D10: a pick delivered while the chooser was on top becomes the background image, or, for a photo, is
        /// read and uploaded under Uploading….
        func takeBackgroundPick(_ mailbox: ActivityBackgroundPick? = nil) {
            let mailbox = mailbox ?? .shared
            switch mailbox.take(for: activityId) {
            case .media(let mediaId)?:
                document = ActivitiesEditorMapper.settingBackgroundImage(mediaId: mediaId, in: document)
            case .photo(let load)?:
                Task { await uploadBackgroundPhoto(loading: load) }
            case nil:
                return
            }
        }

        // MARK: Saving

        /// D46: Retry runs the save again; Discard changes goes back to the saved document.
        func retry() async {
            saveError = nil
            _ = await commit()
        }

        func discard() {
            document = savedDocument
            saveError = nil
            endEditing()
            resetBlockEditing()
            screenGeneration += 1
        }

        /// One save at a time: a save waits until no save is in flight, then PUTs the buffer as it is now.
        private func commit() async -> Bool {
            await waitForSaves()
            let snapshot = document
            return await enqueue { [self] in await put(snapshot) }
        }

        /// Runs `save` once the saves already started have ended, and before any that starts after it.
        private func enqueue(_ save: @escaping @MainActor () async -> Bool) async -> Bool {
            let previous = inFlight
            let task = Task {
                _ = await previous?.value
                return await save()
            }
            inFlight = task
            let saved = await task.value
            // Another caller may have started its save once this one finished; that one stays guarded.
            if inFlight == task { inFlight = nil }
            return saved
        }

        /// Waits out every save in flight, including one started by another waiter as the last ended
        /// (each waiter resumes on its own, so a single `await` could see a newer save begin).
        private func waitForSaves() async {
            while let task = inFlight {
                _ = await task.value
                if inFlight == task { inFlight = nil }
            }
        }

        /// The save, and what the page does with its outcome.
        private func put(_ snapshot: ActivityDocument) async -> Bool {
            isSaving = true
            defer { isSaving = false }
            do {
                markSaved(try await remappingOnce { try await send(snapshot) })
                return true
            } catch {
                // Silent: a cancelled save leaves the buffer as it is; the next Done or back saves it.
                if UI2ImageLoader.isCancellation(error) { return false }
                log(error, "ActivitiesEditorContainer.save")
                saveError = Self.saveFailed
                screenGeneration += 1
                return false
            }
        }

        /// `send`, with D46's one refetch-and-remap on 409 `NOT_DRAFT` or a 404 (the draft was deleted). Returns the
        /// document as it was sent.
        private func remappingOnce(_ send: () async throws -> ActivityDocument) async throws -> ActivityDocument {
            do {
                return try await send()
            } catch ActivityActionsError.notDraft {
                try await remapToTheNewDraft()
            } catch ActivityActionsError.gone {
                try await remapToTheNewDraft()
            }
            return try await send()
        }

        private func send(_ snapshot: ActivityDocument) async throws -> ActivityDocument {
            let settled = titled(snapshot)
            try await actions.save(activityId: activityId, title: settled.title, document: settled.document)
            return settled.document
        }

        /// activity-preview-edit D34: `document` with its fallback title settled, and the activity title to send with it;
        /// nil leaves the stored one alone. Both follow the first passage since the last saved document.
        private func titled(_ document: ActivityDocument) -> (document: ActivityDocument, title: String?) {
            BibleFlowEditing.followingTitle(from: savedDocument, to: document,
                                            title: AppState.shared.activities[activityId]?.title ?? "")
        }

        /// The server holds `saved`. The buffer may have been edited since it was sent, so it takes only the fallback
        /// title the save wrote.
        private func markSaved(_ saved: ActivityDocument) {
            savedDocument = saved
            let path: [JSONPathComponent] = ["fallback", "title"]
            guard document.raw[path: path] != saved.raw[path: path] else { return }
            document = document.updating { $0[path: path] = saved.raw[path: path] }
        }

        /// Another leader published: the activity now lives in a new draft, under the same key.
        private func remapToTheNewDraft() async throws {
            let rows = try await reloadOwnVersion()
            guard let row = rows.first(where: { $0.activityKey == activityKey }) else { throw ActivityActionsError.notDraft }
            activityId = row.id
            lessonVersionId = pinnedVersionId ?? row.lessonVersionId
        }

        // MARK: Bible scripture (bible-verse-picker D11–D14)

        /// The menu or confirmation over the canvas, if any.
        private(set) var presentation: BiblePassageMenu.Presentation?
        /// D12: the block Highlight put in highlighting mode (an id in `State.objectIDs` or `State.blocks`).
        private(set) var highlightingObjectID: String?
        /// The highlight just added in highlighting mode, selected for the Selection row.
        private(set) var selectedHighlightID = ""
        /// The open picker's request, until its pick arrives (D2).
        private(set) var passageRequest: PassageRequest?
        /// The last change confirmation shown, so the overlay keeps its words while it slides out.
        private(set) var shownChangeConfirmation = BiblePassageMenu.changeConfirmation(removed: 0)
        /// A change waiting for the leader's confirmation, and one whose save failed (Retry runs it again).
        private var pendingChange: PassageChange?
        private var stoppedChange: PassageChange?

        var isChangeConfirmationOpen: Bool { if case .change = presentation { return true } else { return false } }
        var isDeleteConfirmationOpen: Bool { if case .delete = presentation { return true } else { return false } }

        /// Dismisses whatever is showing without acting on it.
        func cancelPresentation() {
            isRemoveCoverOpen = false
            isResetCoverOpen = false
            if case .change? = presentation { pendingChange = nil }
            blockToDelete = nil
            presentation = nil
        }

        // Highlighting (D21)

        /// `highlights` with the range toggled, the added one selected; nil for a range that is not in the `length` UTF-16 units.
        private func togglingHighlight(in highlights: [TextObject.Highlight], start: Int, end: Int,
                                       length: Int) -> [TextObject.Highlight]? {
            guard start < end, start >= 0, end <= length else { return nil }
            var list = highlights
            if let hit = list.firstIndex(where: { $0.start <= start && end <= $0.end }) {
                list.remove(at: hit)
                selectedHighlightID = ""
            } else {
                let added = TextObject.Highlight(id: "h" + UUID().uuidString.prefix(8).lowercased(), start: start, end: end)
                list.append(added)
                selectedHighlightID = added.id
            }
            return list
        }

        /// The Selection row's trash.
        func deleteSelectedHighlight() async {
            guard !selectedHighlightID.isEmpty else { return }
            if let id = highlightingObjectID, let block = block(id) {
                document = BibleFlowEditing.apply(.highlights(block.highlights.filter { $0.id != selectedHighlightID }), toBlock: id, in: document)
            }
            selectedHighlightID = ""
        }

        /// Tool 5 again, or Done, while highlighting: the mode ends and the highlights save.
        func endHighlighting() async {
            endHighlightingMode()
            _ = await saveIfChanged()
        }

        // Passages (activity-preview-edit D6, D20, D31, D33)

        /// What an open Bible picker was opened for: the scripture block to change, or nil to add a passage to the page.
        struct PassageRequest: Equatable {
            let flowId: UUID
            let blockID: String?
        }

        /// A picked passage for one scripture block of one activity.
        private struct PassageChange {
            let activityKey: String
            let blockID: String
            let pick: BiblePick
            /// The highlights the leader agreed to lose.
            var agreedLosses: [TextObject.Highlight] = []
        }

        /// D6, D20: Books for one more passage, with every passage of the lesson marked; nothing on a full page.
        private func startAddVerse() async {
            if finishBlockEdit() { _ = await saveIfChanged() }
            guard let navigator, isEditingBlocks, BibleFlowEditing.limits(of: document).canAddVerse else { return }
            let flowId = openPicker(.addToPage(activityId: activityId), blockID: nil, pagePassages: document.passages,
                                    initial: nil, navigator: navigator)
            navigator.push(.bibleBooks(flowId: flowId))
        }

        /// D12, D33: pushes the picker at the block's passage — Books with the Reader at the passage's first verse on top,
        /// in one path write, so the Reader's Back goes to Books; the Reader shows `initial` selected.
        private func startChangePassage(ofBlock id: String) async {
            if finishBlockEdit() { _ = await saveIfChanged() }
            guard let navigator, isEditingBlocks, let index = document.flow?.passageIndex(ofBlock: id) else { return }
            var others = document.passages
            let passage = others.remove(at: index)
            let flowId = openPicker(.change(activityId: activityId), blockID: id, pagePassages: others,
                                    initial: passage, navigator: navigator)
            navigator.pushAll([
                .bibleBooks(flowId: flowId),
                .bibleReader(book: passage.bookNumber, chapter: passage.chapterStart, verse: passage.verseStart, flowId: flowId)
            ])
        }

        /// Starts a picker's flow. `used` is the lesson's other activities as stored, then `pagePassages` from the buffer.
        private func openPicker(_ caller: BiblePickFlow.Caller, blockID: String?, pagePassages: [BiblePassage],
                                initial: BiblePassage?, navigator: ActivitiesEditorNavigating) -> UUID {
            let app = AppState.shared
            let flowId = UUID()
            let others = app.activities(forVersion: lessonVersionId).filter { $0.id != activityId }
            app.biblePickFlows[flowId] = BiblePickFlow(caller: caller, returnDepth: navigator.depth,
                                                       used: BibleScripture.used(in: others) + pagePassages, initial: initial)
            passageRequest = PassageRequest(flowId: flowId, blockID: blockID)
            return flowId
        }

        /// D2: takes the pick Select delivered and applies it to what the picker was opened for.
        func receivePassagePick() async {
            guard let request = passageRequest, let pick = BiblePassagePick.shared.take(for: request.flowId) else { return }
            passageRequest = nil
            if let blockID = request.blockID {
                await changePassage(pick: pick, ofBlock: blockID)
            } else {
                await addVerse(pick: pick)
            }
        }

        /// D6, D31: the passage goes last, selected, and saves at once; a failed save keeps it and raises the alert.
        /// bible-themes D9: on a `bottom` theme its citation goes below it, as the theme placed the others.
        func addVerse(pick: BiblePick) async {
            guard phase == .ready, BibleFlowEditing.limits(of: document).canAddVerse else { return }
            let citationAfter = BibleTheming.theme(of: document, in: designCatalogue)?.cite == .bottom
            document = BibleTheming.retier(BibleFlowEditing.addVerse(pick, citationAfter: citationAfter, in: document), from: document,
                                           in: designCatalogue)
            select(document.flow?.blocks.last { $0.kind == .scripture }?.id ?? "")
            _ = await saveIfChanged()
        }

        /// D13, D33: the pick replaces block `id`'s passage. If any of its highlights would be lost the leader is asked
        /// first, otherwise the change saves.
        func changePassage(pick: BiblePick, ofBlock id: String) async {
            guard phase == .ready, let block = block(id), block.kind == .scripture else { return }
            await runAgreedChange(PassageChange(activityKey: activityKey, blockID: id, pick: pick))
        }

        /// Saves `change`, once the leader has agreed to every highlight it removes.
        private func runAgreedChange(_ change: PassageChange) async {
            let lost = highlightsLost(by: change)
            guard lost.contains(where: { !change.agreedLosses.contains($0) }) else { return await runChange(change) }
            var asking = change
            asking.agreedLosses = lost
            pendingChange = asking
            shownChangeConfirmation = BiblePassageMenu.changeConfirmation(removed: lost.count)
            presentation = .change(shownChangeConfirmation)
        }

        /// The block's highlights `change` would remove: every one, when its words no longer match its old passage.
        private func highlightsLost(by change: PassageChange) -> [TextObject.Highlight] {
            let highlights = block(change.blockID)?.highlights ?? []
            guard let old = BibleFlowEditing.pick(ofBlock: change.blockID, in: document) else { return highlights }
            return highlights.filter { BibleScripture.reanchor(highlights: [$0], old: old, new: change.pick).kept.isEmpty }
        }

        /// The block's highlights moved onto the picked passage. None, when its words no longer match its old passage.
        private func highlightsKept(by change: PassageChange, in document: ActivityDocument) -> [TextObject.Highlight] {
            guard let old = BibleFlowEditing.pick(ofBlock: change.blockID, in: document),
                  let block = document.flow?.blocks.first(where: { $0.id == change.blockID }) else { return [] }
            return BibleScripture.reanchor(highlights: block.highlights, old: old, new: change.pick).kept
        }

        private func applying(_ change: PassageChange, to document: ActivityDocument) -> ActivityDocument {
            // bible-themes D3, D8: the verse count changed, so a themed page takes its tier again.
            BibleTheming.retier(BibleFlowEditing.replacePassage(ofBlock: change.blockID, with: change.pick,
                                                                highlights: highlightsKept(by: change, in: document), in: document),
                                from: document, in: designCatalogue)
        }

        /// The confirmation's Change.
        func confirmChange() async {
            guard case .change? = presentation, let change = pendingChange else { return }
            presentation = nil
            pendingChange = nil
            await runChange(change)
        }

        /// The banner's Retry: the change again, on the page as it is now, asking again when that loses a highlight the
        /// leader has not agreed to. Nothing once the page or the block is gone.
        func retryChange() async {
            guard let change = stoppedChange, change.activityKey == activityKey, block(change.blockID) != nil else { return }
            await runAgreedChange(change)
        }

        private func runChange(_ change: PassageChange) async {
            stoppedChange = nil
            _ = await enqueue { [self] in await saveChange(change) }
        }

        /// One PUT of the page with the change made. The buffer takes it only once it is saved, over any edit made
        /// meanwhile; a failure leaves the page as it was, under the Retry banner.
        private func saveChange(_ change: PassageChange) async -> Bool {
            let changed = applying(change, to: document)
            do {
                let saved = try await remappingOnce {
                    let settled = titled(changed)
                    let plan = BibleSave.plan(change: activityId, document: settled.document, title: settled.title, version: lessonVersionId)
                    if case .failure(let failure) = await BibleSave.run(plan, actions: newActivityActions, from: 0) { throw failure.underlying }
                    return settled.document
                }
                document = applying(change, to: document)
                // Cancel puts highlights back on the new words, not where the old ones were.
                highlightingStart = highlightingStart.map { applying(change, to: $0) }
                markSaved(saved)
                return true
            } catch {
                stoppedChange = change
                // Silent: a cancelled save leaves the page as it was.
                if UI2ImageLoader.isCancellation(error) { return false }
                AppState.shared.recordError(error, context: "ActivitiesEditorContainer.changePassage", surface: true,
                                            friendlyMessage: "Couldn't change the passage",
                                            retry: { [weak self] in Task { await self?.retryChange() } })
                return false
            }
        }

        // Delete (D11)

        /// Deletes the scripture block the leader confirmed, with its passage; its citation stays (activity-preview-edit D33).
        func confirmDelete() async {
            guard case .delete? = presentation, let id = blockToDelete else { return }
            presentation = nil
            blockToDelete = nil
            await deleteBlock(id)
        }

        /// D48: a text object dropped on the trash circle is deleted at once, no confirmation, and saved.
        func dropDelete(objectIndex: Int) async {
            guard !isPreviewing else { return }
            let before = document
            document = ActivitiesEditorMapper.removeObject(at: objectIndex, from: document)
            guard document != before else { return }
            endEditing()
            highlightingObjectID = nil
            screenGeneration += 1
            _ = await saveIfChanged()
        }

        // MARK: Leaving

        /// Back: unsaved changes save first (an open edit commits), and a failed save stays on the page with
        /// the alert. No activity is ever deleted on the way out (D16, superseded round 5).
        func back() async {
            guard !isDeleting else { return }
            closeVideo()
            if closeRecorder(then: { [weak self] in await self?.back() }) { return }
            guard await leave() else { return }
            navigator?.pop()
        }

        /// D26/D27/D28: what the canvas area shows.
        enum CanvasContent: Equatable {
            /// The selected activity's editable canvas.
            case activity
            /// The activity-type grid, in place of the canvas (＋ is disabled meanwhile).
            case typeGrid
            /// A kind this editor can't edit yet, drawn read-only.
            case readOnly
            /// video-recorder P3: the inline recorder.
            case videoRecorder
            /// video-recorder D18: a new video the upload queue has yet to attach; `activityId` is its `local:` id.
            case videoPending
            /// poll-activity D18: a poll's page (C-162 / C-163); tapping it pushes `poll-editor`.
            case poll
            /// write-activity D3: a write's page (C-162 / C-166); tapping it pushes `write-editor`.
            case write
            /// youtube-activity D10: a YouTube activity's page (C-162 / C-167); tapping it pushes `youtube-editor`.
            case youtube
            /// lesson-cover D6: the lesson's cover, edited in C-173's `editor` mode under the cover tool strip.
            case cover
        }

        private(set) var canvasContent: CanvasContent = .activity {
            didSet { if canvasContent != oldValue { adoptCoverModel() } }
        }

        /// D27: the in-place grid's create runs the New Activity page's own create.
        let newActivityActions: ActivityNewContainer.Actions
        /// C-086 `pendingType` while the grid's create is in flight; "" = interactive.
        private(set) var pendingType = ""

        /// D26: a chip swaps the canvas to that activity in place — the current one saves first, nothing
        /// navigates. D28: a kind the editor can't edit shows read-only. While the grid shows, a chip
        /// closes it (D27).
        func selectSlide(_ id: String, app: AppState? = nil,
                         pending: [ActivitiesEditorMapper.PendingVideoActivity]? = nil) async {
            let app = app ?? .shared
            let pending = pending ?? ActivitiesEditorContainer.pendingVideos(app, versionId: lessonVersionId)
            let pendingVideo = pending.first { $0.id == id }
            guard !isDeleting else { return }
            guard pendingVideo != nil || app.activities[id] != nil else { return }
            guard id != activityId || [.typeGrid, .videoRecorder].contains(canvasContent) else { return }
            closeVideo()
            if closeRecorder(then: { [weak self] in await self?.selectSlide(id, app: app) }) { return }
            guard await leave() else { return }
            if let pendingVideo { return show(pendingVideo) }
            guard let target = app.activities[id] else { return }
            recorder = nil
            open(target)
        }

        /// Shows `target` in place: its document is the buffer, a kind the editor can't edit shows read-only (D28).
        func open(_ target: ContentActivity) {
            let editable = ActivityEntry.canvasKinds.contains(target.kind) && ActivitiesEditorMapper.isEditable(target.document)
            closeVideo()
            activityId = target.id
            activityKey = target.activityKey
            lessonVersionId = target.lessonVersionId
            kind = target.kind
            document = target.document
            savedDocument = target.document
            resetBlockEditing()
            presentation = nil
            endEditing()
            saveError = nil
            if case .cover = target.document.renderable {
                canvasContent = .cover
            } else if ActivitiesEditorMapper.isPoll(target.document) {
                canvasContent = .poll
            } else if ActivitiesEditorMapper.isWrite(target.document) {
                canvasContent = .write
            } else if ActivitiesEditorMapper.isYouTube(target.document) {
                canvasContent = .youtube
            } else {
                canvasContent = editable ? .activity : .readOnly
            }
            // D26: a chip resets to Preview, unless this is the text just created.
            pageMode = NewTextActivity.shared.take(target.id) ? .edit : .preview
            screenGeneration += 1
            // /phone-watch: which activity the editor now shows.
            noteShownActivity()
        }

        /// D37: the activity the grid was opened from — its placeholder chip, and the new activity, follow it.
        private(set) var insertAfterID: String?

        /// poll-activity D7: a tap on the poll page opens `poll-editor` over this page — pushed, never an overlay.
        func openPollEditor() {
            guard canvasContent == .poll, phase == .ready, !isDeleting else { return }
            navigator?.push(.pollEditor(activityId: activityId))
        }

        /// write-activity D4: a new write opens `write-editor` over this page — pushed, never an overlay.
        /// `created` guards the push: the editor must actually be on the new write (selecting it can bail).
        func openWriteEditor(for created: String) {
            guard phase == .ready, !isDeleting, !created.isEmpty, activityId == created else { return }
            navigator?.push(.writeEditor(activityId: created))
        }

        /// youtube-activity D9: a new YouTube opens `youtube-editor` over this page, once the editor is on it.
        func openYouTubeEditor(for created: String) {
            guard activityId == created, !created.isEmpty else { return }
            editYouTube()
        }

        /// youtube-activity D10/D17: a tap on the YouTube page opens `youtube-editor` over this page — pushed, never an overlay.
        func editYouTube() {
            guard canvasContent == .youtube, phase == .ready, !isDeleting else { return }
            navigator?.push(.youtubeEditor(activityId: activityId))
        }

        /// D27: ＋ shows the type grid in place of the canvas, once the current activity has saved.
        func addActivity() async {
            guard canvasContent != .typeGrid, !isDeleting else { return }
            closeVideo()
            if closeRecorder(then: { [weak self] in await self?.addActivity() }) { return }
            guard await leave() else { return }
            recorder = nil
            insertAfterID = activityId
            canvasContent = .typeGrid
            screenGeneration += 1
        }

        /// bible-verse-picker D15: the grid's model while its Bible picker is open or its save is running; the
        /// view watches it for the pick Select delivers.
        private(set) var bibleGrid: ActivityNewContainer.Model?

        /// D15: the Bible tile pushes Books; the pick saves in the background (D25) and the first part opens in place.
        private func pickBible() {
            guard let navigator else { return }
            let grid = ActivityNewContainer.Model(lessonId: lessonId, actions: newActivityActions,
                                                  navigator: GridNavigator(editor: navigator))
            grid.afterActivityId = insertAfterID
            grid.onCreated = { [weak self] id in Task { await self?.selectSlide(id) } }
            bibleGrid = grid
            grid.selectBible()
        }

        // MARK: Still arriving (video-activity-basics D16)

        /// Waits for a video to be ready; live over `VideoActions.waitUntilReady`.
        var waitForVideo: (String) async throws -> Bool = { try await VideoActions().waitUntilReady(id: $0) }

        /// The open video page's video id when it has no still and no replacement is uploading.
        func missingStillVideoId(app: AppState) -> String? {
            guard canvasContent == .readOnly, let activity = app.activities[activityId],
                  case .video(let video) = activity.document.renderable,
                  ActivitiesEditorMapper.videoStillURL(video, media: app.mediaMap).isEmpty,
                  ActivitiesEditorMapper.pendingReplacement(
                    queued: app.videoUploads?.pendingItems ?? [], saving: app.videoSaves?.saving ?? [],
                    versionId: lessonVersionId, activityId: activityId) == nil else { return nil }
            return video.videoId
        }

        /// Follows the missing still: once the video is ready the draft reloads (and merges its media). Not ready, a
        /// failure or a cancel leaves the page as it is; failures are console-only (nobody asked for this work).
        func followMissingStill(app: AppState? = nil) async {
            guard let videoId = missingStillVideoId(app: app ?? .shared) else { return }
            do {
                guard try await waitForVideo(videoId), !Task.isCancelled else { return }
                let rows = try await reloadOwnVersion()
                // Another leader may have published: the page's row lives in the new draft, under the same key.
                if let row = rows.first(where: { $0.activityKey == activityKey }) {
                    activityId = row.id
                    lessonVersionId = pinnedVersionId ?? row.lessonVersionId
                }
            } catch {
                if UI2ImageLoader.isCancellation(error) { return }
                log(error, "ActivitiesEditorContainer.followMissingStill")
            }
        }

        // MARK: Inline video (video-activity-basics D3, D12)

        /// Builds the inline player: aspect-fill like the still, muted under capture and tests by its own default.
        var makePlayer: () -> VideoPlaying = { AVVideoPlayer(videoGravity: .resizeAspectFill) }
        private var videoPlayer: VideoPlaying?
        /// The layer the video page shows over its still; nil until the first play on this page.
        private(set) var videoLayer: CALayer?

        /// The open video page's video, as the page draws it: from the store, which a Replace or a reload updates
        /// (the buffer `document` does not follow them).
        private func openVideo(app: AppState) -> VideoContent? {
            guard canvasContent == .readOnly, let activity = app.activities[activityId],
                  case .video(let video) = activity.document.renderable else { return nil }
            return video
        }

        /// The video id the player was built for.
        private var playerVideoId: String?

        /// A tap plays or pauses the video page's stream; the first one loads it. No stream, no player.
        func videoTapped(app: AppState? = nil) {
            guard !isDeleting, let video = openVideo(app: app ?? .shared) else { return }
            if videoPlayer != nil, playerVideoId != video.videoId {
                videoPlayer?.stop()
                videoPlayer = nil
                videoLayer = nil
            }
            if videoPlayer == nil {
                let entry = (app ?? .shared).mediaMap[video.videoId]
                guard let playback = entry?.playbackUrl, !playback.isEmpty, let url = URL(string: playback) else { return }
                let opened = makePlayer()
                opened.load(url: url, duration: entry?.durationSeconds ?? 0)
                videoDuration = entry?.durationSeconds ?? 0
                videoPlayer = opened
                playerVideoId = video.videoId
                videoLayer = opened.layer
            }
            guard let videoPlayer else { return }
            if videoPlayer.isPlaying { videoPlayer.pause() } else { videoPlayer.play() }
        }

        /// The hold menu opened or the app went to the background.
        func pauseVideo() { videoPlayer?.pause() }

        /// Owner walk 2026-11-25: the play glyph hides while this is true.
        var videoPlaying: Bool { videoPlayer?.isPlaying ?? false }
        /// The scrubber shows once the video has been loaded on this page.
        var videoScrubberVisible: Bool { videoPlayer != nil }
        var videoElapsed: TimeInterval { videoPlayer?.elapsed ?? 0 }
        private(set) var videoDuration: TimeInterval = 0
        /// The video was playing when the finger went down on the scrubber; it resumes on lift.
        private var resumeAfterScrub = false

        func seekVideo(to seconds: TimeInterval) { videoPlayer?.seek(to: seconds) }

        func setVideoScrubbing(_ scrubbing: Bool) {
            guard let videoPlayer else { return }
            if scrubbing {
                resumeAfterScrub = videoPlayer.isPlaying
                videoPlayer.pause()
            } else if resumeAfterScrub {
                resumeAfterScrub = false
                videoPlayer.play()
            }
        }

        /// Leaving the page: stops the video, drops the player and forgets the Delete confirm's answer (D11).
        func closeVideo() {
            videoPlayer?.stop()
            videoPlayer = nil
            videoLayer = nil
            playerVideoId = nil
            videoDuration = 0
            resumeAfterScrub = false
            deleteCheckedVideoId = nil
            deleteCheck += 1
            deleteEverywhereState = .checking
        }

        // MARK: Delete a video (video-activity-basics D4, D5, D7, D11, D15)

        /// Reads whether the video may be deleted everywhere; live over `VideoActions`.
        var readDeleteEverywhere: (String) async throws -> VideoDeleteEverywhere = { try await VideoActions().deleteEverywhere(id: $0) }
        /// Reads the open version's status from the server, leaving the stores alone (D20); live over `ActivityActions`.
        var readVersionStatus: (String) async throws -> LessonVersion.Status = { try await ActivityActions().versionStatus(id: $0) }
        /// Deletes the library video; live over `VideoActions`.
        var deleteVideo: (String) async throws -> Void = { try await VideoActions().deleteOrRemove(id: $0, decision: .delete) }
        /// Shows a user-initiated failure as the banner (/ios-error-surface).
        var report: (Error, String) -> Void = { error, text in
            AppState.shared.recordError(error, context: "ActivitiesEditorContainer.removeVideo", surface: true, friendlyMessage: text)
        }

        /// What the confirm's "Delete video everywhere" row shows; `checking` until the read answers.
        private(set) var deleteEverywhereState = VideoDeleteEverywhere.checking {
            didSet { if !deleteEverywhereState.enabled { deleteEverywhereOn = false } }
        }
        /// Owner walk 2026-11-25: the confirm's "Delete video everywhere" toggle; off each time it opens,
        /// and only on while deleting everywhere is allowed.
        private(set) var deleteEverywhereOn = false

        func setDeleteEverywhere(_ on: Bool) { deleteEverywhereOn = on && deleteEverywhereState.enabled }

        /// The confirm's one Delete: everywhere when the toggle is on, else from the lesson only.
        func confirmVideoDelete(app: AppState? = nil) async {
            await removeVideo(everywhere: deleteEverywhereOn && deleteEverywhereState.enabled, app: app)
        }
        /// True while a removal runs: Replace, Delete, both confirm choices and a tap are ignored.
        private(set) var isDeleting = false
        /// Names the read in flight, so an answer that arrives after the page was left is dropped.
        private var deleteCheck = 0
        /// The video the confirm's read was made for: a removal deletes only that one.
        private var deleteCheckedVideoId: String?

        /// Delete was chosen: the video pauses and the confirm reads where the video is used. A failed read is
        /// `unknown` (console-only: the leader asked to delete, not to check). An open version the server
        /// no longer has as a draft turns `allowed` into `published`: the removal's new draft leaves the published row
        /// naming the video (D19), and a publish elsewhere leaves the cached status stale (D20).
        func openDeleteConfirm(app: AppState? = nil) async {
            let app = app ?? .shared
            if canvasContent == .cover { return askToRemoveCover() }
            guard !isDeleting, let video = openVideo(app: app) else { return }
            pauseVideo()
            let versionId = lessonVersionId
            deleteEverywhereState = .checking
            deleteEverywhereOn = false
            deleteCheckedVideoId = video.videoId
            deleteCheck += 1
            let check = deleteCheck
            do {
                async let status = readVersionStatus(versionId)
                var answer = try await readDeleteEverywhere(video.videoId)
                // The counts' own reason comes first, whatever the status read says.
                if answer == .allowed, try await status != .draft { answer = .published }
                if check == deleteCheck { deleteEverywhereState = answer }
            } catch {
                guard check == deleteCheck else { return }
                log(error, "ActivitiesEditorContainer.openDeleteConfirm")
                deleteEverywhereState = .unknown
            }
        }

        /// Remove from lesson deletes the activity; everywhere deletes the video after it (D7). The activity delete
        /// retries once by key when the draft was frozen or deleted (D15); then the editor opens the activity now at
        /// the removed one's place, else the previous, else the type grid. The removed document is never saved.
        func removeVideo(everywhere: Bool, app: AppState? = nil) async {
            let app = app ?? .shared
            guard !isDeleting, let video = openVideo(app: app), deleteCheckedVideoId == video.videoId,
                  !everywhere || deleteEverywhereState.enabled else { return }
            let videoId = video.videoId
            isDeleting = true
            defer { isDeleting = false }
            let key = activityKey
            var index = app.activities(forVersion: lessonVersionId).firstIndex { $0.id == activityId } ?? 0
            closeVideo()
            await waitForSaves()
            do {
                try await deleteActivity(key: key, index: &index, app: app)
            } catch {
                report(error, "Couldn't remove the video")
                return
            }
            let remaining = app.activities(forVersion: lessonVersionId).filter { $0.activityKey != key }
            if activityKey != key || canvasContent != .readOnly {
                // The page changed under the removal: leave it be.
            } else if remaining.indices.contains(index) {
                open(remaining[index])
            } else if let last = remaining.last {
                open(last)
            } else {
                showTypeGrid()
            }
            guard everywhere else { return }
            do { try await deleteVideo(videoId) } catch {
                report(error, "Removed from the lesson, but couldn't delete the video")
            }
        }

        /// The activity delete: once, and once more on the draft's row with the same key after a frozen or deleted draft.
        private func deleteActivity(key: String, index: inout Int, app: AppState) async throws {
            do {
                try await actions.delete(activityId: activityId)
            } catch ActivityActionsError.notDraft, ActivityActionsError.gone {
                let rows = try await reloadOwnVersion()
                // The page follows the new draft, even an empty one (its rows carry no version id).
                if pinnedVersionId != nil {
                    // D16: a pinned page stays on its version, whatever the reload holds.
                } else if let first = rows.first {
                    lessonVersionId = first.lessonVersionId
                } else if let draft = app.lessonVersions.all.filter({ $0.lessonId == lessonId && $0.status == .draft && $0.enrollmentId == nil })
                    .max(by: { $0.number < $1.number }) {
                    lessonVersionId = draft.id
                }
                // A key gone from the new draft was removed already.
                guard let at = rows.firstIndex(where: { $0.activityKey == key }) else { return }
                activityId = rows[at].id
                index = at
                try await actions.delete(activityId: rows[at].id)
            }
        }

        // MARK: Cover (lesson-cover D6-D10)

        /// The cover's working copy and what each tool writes; set while `canvasContent` is `.cover`.
        private(set) var cover: CoverEditModel?
        /// The tool whose panel is open, and the text a font or colour change applies to (the one being edited).
        private(set) var coverTool: CoverEditorScreen.Tool?
        private(set) var coverSlot: CoverPage.Slot = .title
        /// cover-preview-mode (owner 2026-12-12): the cover opens in Preview, as a text page does; a tap enters Edit.
        private(set) var coverPageMode: PageMode = .preview {
            didSet {
                guard coverPageMode != oldValue else { return }
                WatchLog.note("editor: cover \(coverPageMode == .edit ? "edit" : "preview")")
                // line-art-editing D21: leaving Edit drops the selection and closes the picker with the page unchanged.
                if coverPageMode != .edit { selectedLineArtID = nil; lineArtPicker = nil }
                if coverPageMode == .edit {
                    editSessionStart = (document: document, title: cover?.lessonTitle ?? "")
                } else {
                    editSessionStart = nil
                }
            }
        }
        /// The text being edited in place on the page, or nil when none is.
        private(set) var coverEditingSlot: CoverPage.Slot? {
            didSet { if coverEditingSlot != oldValue { WatchLog.note(coverEditingSlot.map { "editor: cover typing \($0)" } ?? "editor: cover typing ended") } }
        }
        /// What the leader has typed into the text being edited, exactly as typed. The cover model trims as it writes,
        /// so the page shows this instead, or a typed space would vanish under the caret.
        private(set) var coverDraft = ""
        /// cover-editor-polish D5: the size the rail is being dragged to, shown on the page and written on lift.
        private(set) var coverSizeDraft: Int?
        /// The cover as it was when the current text edit started, and the lesson title then: Cancel puts them back.
        private var coverEditStart: (document: ActivityDocument, title: String)?
        /// cover-designs D3, D19: the ThemeSheet is open (Edit mode only). It flips true only once the stock list is
        /// loaded, the pictures are in the image cache and the cards are built, so its first frame is complete.
        private(set) var themeSheetOpen = false {
            // line-art-editing D11: the slot shows one sheet at a time; a theme sheet opening retires the picker's slide-out.
            didSet { if themeSheetOpen { lineArtPickerLast = nil } }
        }
        private var themeSheetOpening = false
        /// The 24 cards' pages by design id, built when the sheet opens and again when the cover's image or words
        /// change — never per read (F11). The sheet only reads this.
        private(set) var themeCards: [String: CoverPage.State] = [:]
        /// How many times the cards were built; a test reads it to prove a read builds nothing.
        private(set) var themeCardBuilds = 0
        private var themeCardsKey = ""
        private var themeSheetApp: AppState = .shared
        /// member-preview D11: the catalogue the page's themes and designs are read from — the app's served one.
        private var designCatalogue: DesignCatalogue { themeSheetApp.designCatalogue }
        /// text-themes D3, D18: the Themes sheet's cards by item id (Blank slate's included), built when the sheet opens
        /// and again only when the page's text or own image changes (F11). The sheet only reads this.
        private(set) var textThemeCards: [String: TextThemeCard.State] = [:]
        private var textThemeCardsKey = ""
        /// bible-themes D5: the Themes sheet's cards on a Bible page by theme id (Blank slate's `blank`), built when the sheet
        /// opens and again only when the page's words or own image change. The sheet only reads this.
        private(set) var bibleThemeCards: [String: FlowThemeCard.State] = [:]
        private var bibleThemeCardsKey = ""
        /// Puts the sheet's pictures into the image cache; tests swap in their own.
        var seedImages: ([String]) async -> Void = { urls in
            _ = await UI2ImageLoader.seed(urls, context: "ActivitiesEditorContainer.themeSheet")
        }
        /// cover-designs D4: loads the starter photos into `AppState.stockPhotos`; tests swap in their own.
        var loadStock: () async throws -> Void = { try await MediaActions().loadStockPhotos() }
        /// D10: the "Remove the cover sheet?" confirm is up.
        private(set) var isRemoveCoverOpen = false
        /// cover-editor-polish D12: the "Reset the cover?" confirm is up.
        private(set) var isResetCoverOpen = false
        /// Renames the lesson (D8); tests swap in their own.
        var renameLesson: (_ programId: String, _ lessonId: String, _ title: String) async throws -> Void = { programId, lessonId, title in
            try await ProgramActions().updateLessonTitle(programId: programId, lessonId: lessonId, title: title)
        }

        private func adoptCoverModel() {
            coverTool = nil
            selectedLineArtID = nil
            lineArtPicker = nil
            themeSheetOpen = false
            themeSheetOpening = false
            themeCards = [:]
            themeCardsKey = ""
            textThemeCards = [:]
            textThemeCardsKey = ""
            bibleThemeCards = [:]
            bibleThemeCardsKey = ""
            coverPageMode = .preview
            coverEditingSlot = nil
            coverDraft = ""
            coverSizeDraft = nil
            coverEditStart = nil
            isRemoveCoverOpen = false
            isResetCoverOpen = false
            guard canvasContent == .cover else { cover = nil; return }
            cover = CoverEditModel(document: document, lessonTitle: ActivityThumbnail.lessonContext(lessonId).title ?? "",
                                   catalogue: designCatalogue)
        }

        /// D8: a title the leader typed on the cover that the lesson does not hold yet.
        private var pendingCoverTitle: String? {
            guard let change = cover?.titleChange, !change.isEmpty,
                  change != AppState.shared.lessons[lessonId]?.title else { return nil }
            return change
        }

        var hasUnsavedCoverTitle: Bool { canvasContent == .cover && pendingCoverTitle != nil }

        /// A tool tap opens its panel, or closes it when it is the open one; the panel being left saves.
        func selectCoverTool(_ tool: CoverEditorScreen.Tool, app: AppState? = nil) async {
            guard canvasContent == .cover, phase == .ready, coverPageMode == .edit else { return }
            let previous = coverTool
            // line-art-editing D12, D4: Line art and Artwork open the picker, never a panel above the bar.
            if tool == .lineArt || tool == .artwork {
                if tool == .artwork, selectedLineArtID == nil { return }
                coverTool = nil
                await openLineArtPicker(swap: tool == .artwork ? selectedLineArtID : nil, app: app ?? .shared)
                if previous != nil { _ = await saveCover() }
                return
            }
            // cover-designs D3, D19: Design opens the ThemeSheet over the page, never a panel above the bar.
            if tool == .design {
                coverTool = nil
                // Owner 2026-12-14: the sheet opens first — the closed panel's save must not hold it back.
                await openThemeSheet(app: app ?? .shared)
                if previous != nil { _ = await saveCover() }
                return
            }
            coverTool = previous == tool ? nil : tool
            // D26: a panel opening deselects the drawing — except Colour, which recolours it (D4).
            if coverTool != nil, !(tool == .colour && selectedLineArtID != nil) { selectedLineArtID = nil }
            if previous != nil { _ = await saveCover() }
        }

        /// Owner 2026-12-14 (supersedes D19's "opens after loading"): the sheet opens the moment it is asked for, its
        /// cards drawn as skeletons; the stock list and the pictures load behind it and the cards are built when they
        /// are in (a failed stock load still builds them, without starters). Cards never draw image-less: until its
        /// state is built a card is a skeleton. A sheet reopened with nothing changed shows its cards at once.
        private func openThemeSheet(app: AppState) async {
            guard !themeSheetOpen, !themeSheetOpening else {
                WatchLog.note("editor: designs sheet not opened (open \(themeSheetOpen), opening \(themeSheetOpening))")
                return
            }
            themeSheetApp = app
            if themeCards.isEmpty || themeCardsKeyNow() != themeCardsKey { themeCards = [:] }
            await openSheetThenLoad(app: app, wanted: { $0.canvasContent == .cover && $0.phase == .ready && $0.coverPageMode == .edit },
                                    rebuild: { $0.rebuildThemeCards() })
        }

        /// Opens the sheet at once, then loads what its cards draw and builds them — unless the leader closed the sheet,
        /// left Edit or left the page while it loaded.
        private func openSheetThenLoad(app: AppState, wanted: (Model) -> Bool, rebuild: (Model) -> Void) async {
            themeSheetOpening = true
            defer { themeSheetOpening = false }
            markedThemeID = currentThemeID
            themeSheetOpen = true
            WatchLog.note("editor: theme sheet open, cards loading")
            await loadStockForSheet(app: app)
            await seedImages(ActivitiesEditorContainer.themeSheetImageURLs(self, app: app))
            guard themeSheetOpen, wanted(self) else {
                WatchLog.note("editor: theme sheet cards dropped (closed or left Edit while loading)")
                return
            }
            rebuild(self)
            WatchLog.note("editor: theme sheet cards built")
        }

        /// Builds the 24 cards' pages once; `editCover` calls it again only when what they draw has changed.
        private func rebuildThemeCards() {
            themeCardsKey = themeCardsKeyNow()
            themeCardBuilds += 1
            var cards = Dictionary(uniqueKeysWithValues: themeSheetApp.designCatalogue.drawableCoverDesigns.compactMap { entry in
                ActivitiesEditorContainer.themeCardState(CoverTheme(rawValue: entry.id), model: self, app: themeSheetApp)
                    .map { (entry.id, $0) }
            })
            if let lesson = lessonThemeEntry {
                cards[ActivitiesEditorContainer.lessonThemeItemID] =
                    ActivitiesEditorContainer.lessonThemeCardState(lesson, model: self, app: themeSheetApp)
            }
            themeCards = cards
        }

        /// What a card draws that a design tap does not change: the cover's image and words, and the starters held.
        private func themeCardsKeyNow() -> String {
            let paths: [[JSONPathComponent]] = [["background", "image", "mediaId"], ["content", "subtitle", "text"],
                                     ["content", "eyebrow", "format"]]
            let parts = paths.map { String(describing: document.raw[path: $0]) } + [cover?.lessonTitle ?? "", "\(themeSheetApp.stockPhotos.count)"]
            return parts.joined(separator: "|")
        }

        /// The sheet's Done (or a tap on its dim or grabber): it closes, and what the designs or themes changed saves —
        /// once, one PUT (text-themes D18).
        /// text-edit-in-place D7: the text Themes sheet's own Done passes `opensEmptyBox` — a page in Edit whose only box
        /// is empty opens it for typing. Leaving Edit (`exitEdit`) closes the sheet without it.
        func closeThemeSheet(opensEmptyBox: Bool = false) async {
            guard themeSheetOpen else { return }
            themeSheetOpen = false
            if canvasContent == .cover {
                _ = await saveCover()
            } else {
                _ = await saveIfChanged()
            }
            if opensEmptyBox, opensEmptyBoxAfterThemes { await tapObject(0) }
        }

        /// D7: a text canvas page in Edit, nothing being typed, holding one object with no words.
        private var opensEmptyBoxAfterThemes: Bool {
            phase == .ready && kind == "text" && canvasContent == .activity && pageMode == .edit && editingIndex < 0
                && ActivitiesEditorMapper.keepsEmptyObject(document)
                && (ActivitiesEditorMapper.text(at: 0, in: document) ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        // MARK: line-art-editing — line art on a text page (D4, D5, D6, D10, D11, D12, D21, D23, D24, D26, D27)

        /// The drawing the page's bar acts on (Color, Artwork); nil = none. One selection at a time with a text (D26).
        private(set) var selectedLineArtID: String?
        /// The picker, while it is open; nil closes it. Its slide-out keeps drawing from `lineArtPickerLast`.
        private(set) var lineArtPicker: LineArtPickerModel?
        private(set) var lineArtPickerLast: LineArtPickerModel?
        private var lineArtPickerApp: AppState = .shared
        /// D12: where a new drawing is centred — the page's horizontal middle and the visible canvas's vertical middle (wu).
        private static let lineArtCenter = CGPoint(x: 220, y: 478)
        /// D27: puts the library into `app.lineArt`; the container swaps in one that signs out on a 401, tests their own.
        var loadLineArt: (AppState) async -> Bool = { app in await LineArtActions(state: app).loadLibrary() }

        /// The id a cover's implicit default drawing is selected and edited under, until its first edit writes it (D14).
        static let implicitLineArtID = "design"

        /// A `text` page drawn as a canvas takes line art, themed or not (D23), and so does a cover in Edit — and, theme-artwork
        /// D8, a Bible page the app reads as flow, in Edit; no other kind does (D28).
        private var takesLineArt: Bool {
            guard phase == .ready else { return false }
            if canvasContent == .cover { return coverPageMode == .edit }
            guard canvasContent == .activity else { return false }
            if kind == "bible" { return document.flow != nil && pageMode == .edit }
            return kind == "text" && document.flow == nil
        }

        /// theme-artwork D8: the Bible page's scroll (wu), as the screen reports it — where a new drawing is centred. Not
        /// observed: it changes every scrolled frame and nothing draws from it.
        @ObservationIgnored private var pageScroll: CGFloat = 0

        /// theme-artwork D8: the screen's page scroll, reported as it changes.
        func notePageScroll(_ scroll: CGFloat) { pageScroll = scroll }

        /// D12, theme-artwork D8: where a drawing added from the picker is centred — x 220 and the visible canvas's vertical
        /// middle; on a Bible page the middle of what the scrolled page shows, held inside the page.
        private var lineArtAddCenter: CGPoint {
            guard document.flow != nil, let height = BibleScripture.stack(of: document)?.height else { return Self.lineArtCenter }
            return CGPoint(x: Self.lineArtCenter.x, y: min(max(pageScroll + Self.lineArtCenter.y, 0), CGFloat(height)))
        }

        /// D24: the Line art tool is enabled while the page draws fewer than 12 drawings — a design's or theme's implicit
        /// default counts (D24, theme-artwork D5).
        var lineArtToolEnabled: Bool {
            LineArtMapper.placements(for: document, in: designCatalogue).count < LineArtDocument.maxEntries
        }

        /// D10: the first swatch page — the cover design's or the text theme's colours; nil on an unthemed text page.
        var lineArtSwatches: [String]? {
            if canvasContent == .cover { return cover.map { LineArtPalette.coverPage($0.theme, in: designCatalogue) } }
            // theme-artwork D13: a Bible page's first page is its theme's colours.
            if document.flow != nil { return LineArtPalette.biblePage(themeId: document.themeId, in: designCatalogue) }
            return LineArtPalette.textPage(themeId: document.themeId, in: designCatalogue)
        }

        /// The drawing `id` names on this page, as it draws: its own entry, or its design's or theme's implicit default
        /// (`design`, D14; theme-artwork D5 on a text or Bible page too); nil when there is none.
        func lineArtEntry(_ id: String) -> LineArtPlacement? {
            LineArtMapper.placements(for: document, in: designCatalogue).first { $0.id == id }
        }

        /// D14, theme-artwork D11: one line-art change on any page. The document is prepared first — the reading rule, then
        /// the implicit default written out marked — and the change lands on the entry's id there, which a selection on
        /// `design` follows. A cover's change runs through `CoverEditModel.editLineArt`. Returns the id the change ran on.
        @discardableResult
        private func editLineArtEntry(_ id: String, _ change: (String, ActivityDocument) -> ActivityDocument) -> String {
            let ready = LineArtDocument.prepared(document, editing: id, in: designCatalogue)
            if canvasContent == .cover {
                editCover { cover in cover.editLineArt { _ in change(ready.id, ready.document) } }
            } else {
                document = change(ready.id, ready.document)
            }
            if ready.id != id, selectedLineArtID == id { selectedLineArtID = ready.id }
            return ready.id
        }

        /// D5, D26: a tap or drag on a drawing selects it (nil deselects); text selection and typing end.
        func selectLineArt(_ id: String?) {
            if let id {
                guard takesLineArt, lineArtEntry(id) != nil else { return }
                if canvasContent == .cover {
                    // D26: a drawing and a cover panel or an edited text never hold the selection together.
                    coverTool = nil
                    if coverEditingSlot != nil { finishCoverText(); UI2Keyboard.dismiss() }
                } else {
                    if editingIndex >= 0 { _ = endTextEditing() }
                    // theme-artwork D9: on a Bible page a drawing's selection ends a block's typing (the keyboard goes
                    // down) and highlighting, saved as a tap on another block saves it.
                    if finishBlockEdit() {
                        UI2Keyboard.dismiss()
                        Task { _ = await saveIfChanged() }
                    }
                    select("")
                }
            }
            selectedLineArtID = id
        }

        /// D6, D23: a move, resize or rotation, themed pages included; the document saves with the page, as text edits do.
        /// theme-artwork D10: on a Bible page the centre is held inside 0…440 × 0…the page's height.
        func editLineArt(_ edit: LineArtEdit) {
            var x = edit.x.map(Double.init)
            var y = edit.y.map(Double.init)
            if document.flow != nil, let height = BibleScripture.stack(of: document)?.height {
                x = x.map { min(max($0, 0), 440) }
                y = y.map { min(max($0, 0), height) }
            }
            let transform = { (id: String, document: ActivityDocument) in
                LineArtDocument.transforming(id: id, x: x, y: y, width: edit.width.map(Double.init), rotation: edit.rotation,
                                             in: document)
            }
            editLineArtEntry(edit.id, transform)
        }

        /// D9: the selected drawing's colour.
        func setLineArtColor(_ hex: String) {
            guard let id = selectedLineArtID else { return }
            editLineArtEntry(id) { LineArtDocument.recoloring(id: $0, hex: hex, in: $1) }
        }

        /// D6: dropped on the delete target — removed, deselected and saved.
        func deleteLineArt(_ id: String) async {
            let before = document
            let target = editLineArtEntry(id) { LineArtDocument.removing(id: $0, from: $1) }
            if selectedLineArtID == target || selectedLineArtID == id { selectedLineArtID = nil }
            guard document != before else { return }
            if canvasContent == .cover { _ = await saveCover() } else { _ = await saveIfChanged() }
        }

        /// D11, D12: the Line art tool (`swap` nil) or Artwork (the selected drawing's id). An add does nothing at 12 (D24).
        func openLineArtPicker(swap id: String?, app: AppState) async {
            guard takesLineArt, lineArtPicker == nil, !themeSheetOpen else { return }
            let mode: LineArtPickerModel.Mode
            if let id {
                guard let entry = lineArtEntry(id) else { return }
                mode = .swap(id: id, artKey: entry.artKey)
            } else {
                guard lineArtToolEnabled else { return }
                mode = .add
            }
            let picker = LineArtPickerModel(mode: mode)
            lineArtPickerApp = app
            lineArtPicker = picker
            lineArtPickerLast = picker
            await picker.open(app: app, load: { await loadLineArt(app) })
        }

        /// D11: Retry in the failed state.
        func retryLineArtPicker() async {
            guard let picker = lineArtPicker else { return }
            let app = lineArtPickerApp
            await picker.retry(app: app, load: { await loadLineArt(app) })
        }

        /// D21, D11, D12: Select — an add places the marked drawing selected, a swap changes it in place; then closes and
        /// saves once. A swap marked unchanged just closes.
        func confirmLineArtPicker() async {
            guard let picker = lineArtPicker, picker.selectEnabled, let drawing = picker.markedDrawing else { return }
            let onCover = canvasContent == .cover
            switch picker.mode {
            case .add:
                let color = LineArtPalette.defaultColor(for: document, in: designCatalogue)
                if onCover {
                    // D14: the design's implicit drawing is written first, so the new one lands beside it, not instead.
                    var placedID: String?
                    editCover { cover in
                        cover.editLineArt { document in
                            guard let placed = LineArtDocument.placing(drawing, in: document, center: Self.lineArtCenter, color: color) else { return document }
                            placedID = placed.id
                            return placed.document
                        }
                    }
                    if let placedID { selectLineArt(placedID) }
                } else if let placed = LineArtDocument.placing(drawing, in: LineArtDocument.prepared(document, in: designCatalogue),
                                                               center: lineArtAddCenter, color: color) {
                    // theme-artwork D11: the theme's implicit default is written first, marked, so the new one lands beside it.
                    document = placed.document
                    selectLineArt(placed.id)
                }
            case .swap(let id, let artKey):
                if drawing.key != artKey {
                    editLineArtEntry(id) { LineArtDocument.swapping(id: $0, with: drawing, in: $1) }
                }
            }
            lineArtPicker = nil
            if onCover { _ = await saveCover() } else { _ = await saveIfChanged() }
        }

        /// D21: Cancel, the dim and a drag down close the picker with the page as it was.
        func cancelLineArtPicker() { lineArtPicker = nil }

        // MARK: line-art-editing D21 — a tap marks, Select applies, Cancel changes nothing

        /// D6: Blank slate's card id — an action, not a theme id (`TextTheme.named` never knows it).
        static let blankSlateID = "blank"

        /// The card a tap marked; the open sheet starts with the page's current one (nil when it has none).
        private(set) var markedThemeID: String?

        /// The open sheet's title: the cover's, a Bible page's or a text page's.
        var themeSheetTitle: String {
            if canvasContent == .cover { return "Cover themes" }
            return document.flow != nil ? "Bible activity themes" : "Text activity themes"
        }

        /// Select is enabled exactly while a card is marked.
        var themeSheetSelectEnabled: Bool { markedThemeID != nil }

        /// What the page has now, in the open sheet's ids.
        private var currentThemeID: String? {
            if let lesson = lessonThemeEntry,
               ActivitiesEditorContainer.lessonCardIsChecked(document: document, kind: sheetKind, theme: lesson) {
                return ActivitiesEditorContainer.lessonThemeItemID
            }
            if canvasContent == .cover { return cover?.theme.rawValue }
            return document.flow != nil ? bibleThemeSelectedId : textThemeSelectedId
        }

        /// lesson-theme-picker D7, D40: the lesson's theme as this editor knows it; nil for none or an id the catalogue lacks (D39).
        var lessonThemeEntry: LessonThemeCreation.Theme? {
            designCatalogue.lessonTheme(themeSheetApp.lessonThemeId(forLesson: lessonId, versionId: lessonVersionId))
        }

        /// The kind the open sheet's page is, in `lessonCardIsChecked`'s words.
        private var sheetKind: String {
            if canvasContent == .cover { return "cover" }
            return document.flow != nil ? "bible" : "text"
        }

        /// A card tapped: it only becomes the marked one — no document change, no save.
        func markTheme(_ id: String) { markedThemeID = id }

        /// Select: applies the marked card, closes, and saves once. theme-artwork D20: Select with the page's own theme still
        /// marked runs only the line-art restore — a missing shape comes back, nothing else changes, and the page saves only
        /// when it did change. A real switch clears the drawing selection (D12).
        func confirmThemeSheet(app: AppState? = nil) async {
            guard themeSheetOpen else { return }
            let app = app ?? themeSheetApp
            if let id = markedThemeID, id == currentThemeID {
                let restored = LineArtDocument.restoringTheme(document, themeId: LineArtDocument.themeId(of: document),
                                                              default: LineArtMapper.defaultPlacement(for: document, in: designCatalogue))
                if restored != document {
                    if canvasContent == .cover { editCover { $0.replaceDocument(restored) } } else { document = restored }
                    selectedLineArtID = nil
                }
            } else if let id = markedThemeID {
                selectedLineArtID = nil
                if id == ActivitiesEditorContainer.lessonThemeItemID {
                    await selectLessonTheme(app: app)
                } else if canvasContent == .cover {
                    await selectDesign(CoverTheme(rawValue: id), app: app)
                } else if document.flow != nil {
                    await selectBibleTheme(id, app: app)
                } else if id == Self.blankSlateID {
                    await selectBlankSlate()
                } else {
                    await selectTextTheme(id, app: app)
                }
            }
            markedThemeID = nil
            await closeThemeSheet(opensEmptyBox: canvasContent != .cover && document.flow == nil)
        }

        /// D7, D42: the lesson's card — re-applies the lesson's piece for this page's kind (the cover in full, D31).
        /// Text and Bible pages keep `lessonTheme`; a cover gets it back with the lesson's design.
        private func selectLessonTheme(app: AppState) async {
            guard let lesson = lessonThemeEntry else { return }
            if canvasContent == .cover {
                guard phase == .ready, coverPageMode == .edit else { WatchLog.note("editor: lesson card refused (cover not in Edit)"); return }
                await loadStockForSheet(app: app)
                editCover { $0.applyLessonTheme(lesson, stock: Array(app.stockPhotos.values)) }
            } else if document.flow != nil {
                guard takesBibleThemes else { WatchLog.note("editor: lesson card refused (page takes no Bible themes)"); return }
                document = LessonThemeCreation.themed(document, kind: "bible", theme: lesson, stock: Array(app.stockPhotos.values), in: designCatalogue)
                refreshBibleThemeCards()
            } else {
                guard takesTextThemes else { WatchLog.note("editor: lesson card refused (page takes no text themes)"); return }
                document = LessonThemeCreation.themed(document, kind: "text", theme: lesson, stock: Array(app.stockPhotos.values), in: designCatalogue)
                refreshTextThemeCards()
                // Same starter step as picking the theme's own card (D14): a photo theme whose stock list isn't loaded yet.
                if let theme = TextTheme.named(lesson.text, in: designCatalogue),
                   Self.starterStockID(of: theme) != nil, document.background.image == nil {
                    await placeTextStarter(for: theme, app: app)
                }
            }
        }

        /// Cancel (and the dim, and a drag down): closes with nothing applied and nothing saved.
        func cancelThemeSheet() async {
            guard themeSheetOpen else { return }
            markedThemeID = nil
            themeSheetOpen = false
        }

        /// Whether the open sheet's page is in Edit: the cover's Edit, or a text page's.
        var themeSheetInEdit: Bool { canvasContent == .cover ? coverPageMode == .edit : pageMode == .edit }

        // MARK: text-themes — the Themes sheet on a text page (D3, D6, D10, D14, D18, D19)

        /// D18: the Theme tool's page — a `text` page drawn as a canvas, in Edit, with nothing being typed.
        private var takesTextThemes: Bool {
            phase == .ready && kind == "text" && canvasContent == .activity && document.flow == nil
                && pageMode == .edit && editingIndex < 0
        }

        /// D10, D18: the ringed card — the page's theme when this build knows it; unthemed or unknown rings none, and
        /// Blank slate (an action) never is.
        var textThemeSelectedId: String? {
            document.themeId.flatMap { TextTheme.named($0, in: designCatalogue)?.id }
        }

        /// D18: the bar's Theme. The sheet opens once the stock list is loaded (a failure still opens it), the pictures
        /// are seeded and the cards are built, so its first frame is complete (cover-designs D19).
        func openTextThemeSheet(app: AppState? = nil) async {
            guard takesTextThemes, !themeSheetOpen, !themeSheetOpening else { return }
            let app = app ?? .shared
            themeSheetApp = app
            // Owner 2026-12-14: open at once with skeleton cards, then load and build them (see `openThemeSheet`).
            if textThemeCards.isEmpty || textThemeCardsKeyNow() != textThemeCardsKey { textThemeCards = [:] }
            await openSheetThenLoad(app: app, wanted: { $0.takesTextThemes }, rebuild: { $0.rebuildTextThemeCards() })
        }

        /// D3, D18: a theme card tapped — the theme applies to the working copy at once; nothing saves until the sheet
        /// closes. A photo theme's starter that hasn't loaded lands once the stock list has (D14). An id this build
        /// doesn't know does nothing.
        func selectTextTheme(_ id: String, app: AppState? = nil) async {
            guard takesTextThemes, let theme = TextTheme.named(id, in: designCatalogue) else { return }
            let app = app ?? themeSheetApp
            document = TextThemeDocument.apply(theme, to: document, stock: Array(app.stockPhotos.values),
                                               in: designCatalogue)
            refreshTextThemeCards()
            if Self.starterStockID(of: theme) != nil, document.background.image == nil {
                await placeTextStarter(for: theme, app: app)
            }
        }

        /// D6, D18: Blank slate — no theme, the plain defaults, at once; saved when the sheet closes.
        func selectBlankSlate() async {
            guard takesTextThemes else { return }
            document = TextThemeDocument.blankSlate(document, in: designCatalogue)
            refreshTextThemeCards()
        }

        /// D14: loads the stock list, then gives the page the theme's starter when the theme is still the page's and the
        /// page has no image. A failed load surfaces with Retry and leaves the theme without its photo.
        private func placeTextStarter(for theme: TextTheme, app: AppState) async {
            guard let stockID = Self.starterStockID(of: theme) else { return }
            do {
                try await loadStock()
            } catch {
                if UI2ImageLoader.isCancellation(error) { return }
                app.recordError(error, context: "ActivitiesEditorContainer.loadStock", surface: true,
                                friendlyMessage: "Couldn't load the starter photos",
                                retry: { [weak self] in Task { await self?.placeTextStarter(for: theme, app: app) } })
                return
            }
            // The leader may have chosen another theme, or an image, while the list loaded.
            guard document.themeId == theme.id, document.background.image == nil,
                  let mediaId = app.stockPhotos[stockID]?.mediaId else { return }
            document = document.updating { $0[path: ["background", "image"]] = .object(["mediaId": .string(mediaId)]) }
            refreshTextThemeCards()
            // A starter that lands after Done was never saved by it.
            if !themeSheetOpen { _ = await saveIfChanged() }
        }

        /// D14: the stock photo a theme starts from; nil for solid and gradient themes.
        private static func starterStockID(of theme: TextTheme) -> String? {
            switch theme.background {
            case .photo(let stockID, _), .tint(let stockID, _), .window(_, let stockID): return stockID
            case .solid, .gradient: return nil
            }
        }

        /// Builds every card once; `refreshTextThemeCards` builds them again only when what they draw has changed.
        private func rebuildTextThemeCards() {
            textThemeCardsKey = textThemeCardsKeyNow()
            let catalogue = designCatalogue
            let page = ActivitiesEditorContainer.textThemeCardPage(document, catalogue: catalogue)
            let stock = Array(themeSheetApp.stockPhotos.values)
            let media = themeSheetApp.mediaMap
            var cards = [ActivitiesEditorContainer.blankSlateItemID:
                            TextThemeCard.state(nil, page: page, stock: stock, media: media, catalogue: catalogue)]
            for entry in catalogue.drawableTextThemes {
                guard let theme = TextTheme.named(entry.id, in: catalogue) else { continue }
                cards[theme.id] = TextThemeCard.state(theme, page: page, stock: stock, media: media, catalogue: catalogue)
            }
            if let lesson = lessonThemeEntry, let theme = TextTheme.named(lesson.text, in: catalogue) {
                cards[ActivitiesEditorContainer.lessonThemeItemID] =
                    TextThemeCard.state(theme, page: page, stock: stock, media: media, catalogue: catalogue)
            }
            textThemeCards = cards
        }

        private func refreshTextThemeCards() {
            guard themeSheetOpen, textThemeCardsKeyNow() != textThemeCardsKey else { return }
            rebuildTextThemeCards()
        }

        /// What a card draws that a theme tap does not change: the page's words, a leader's own image, the starters held.
        private func textThemeCardsKeyNow() -> String {
            let ownImage = TextThemeDocument.isStockImage(document, stock: Array(themeSheetApp.stockPhotos.values))
                ? "" : document.background.image?.mediaId ?? ""
            return (document.textObjects.map(\.text) + [ownImage, "\(themeSheetApp.stockPhotos.count)"]).joined(separator: "\u{1F}")
        }

        // MARK: bible-themes — the Themes sheet on a Bible page (D3, D5, D7, D10)

        /// The Theme tool's page — a flow `bible` page, in Edit, with nothing being typed.
        private var takesBibleThemes: Bool {
            phase == .ready && kind == "bible" && canvasContent == .activity && document.flow != nil
                && pageMode == .edit && typingBlockID.isEmpty
        }

        /// D7: the ringed card — the page's theme when this build knows it; unthemed or unknown rings none.
        var bibleThemeSelectedId: String? {
            document.themeId.flatMap { BibleTheme.named($0, in: designCatalogue)?.id }
        }

        /// The bar's Theme: the sheet opens once the stock list is loaded (a failure still opens it), the pictures are seeded
        /// and the cards are built, so its first frame is complete.
        func openBibleThemeSheet(app: AppState? = nil) async {
            guard takesBibleThemes, !themeSheetOpen, !themeSheetOpening else { return }
            let app = app ?? .shared
            themeSheetApp = app
            // Owner 2026-12-14: open at once with skeleton cards, then load and build them (see `openThemeSheet`).
            if bibleThemeCards.isEmpty || bibleThemeCardsKeyNow() != bibleThemeCardsKey { bibleThemeCards = [:] }
            await openSheetThenLoad(app: app, wanted: { $0.takesBibleThemes }, rebuild: { $0.rebuildBibleThemeCards() })
        }

        /// D5: a card tapped — the theme (or Blank slate, `blank`) applies to the working copy at once; it saves once when
        /// the sheet closes. An id this build doesn't know does nothing (D7).
        func selectBibleTheme(_ id: String, app: AppState? = nil) async {
            guard takesBibleThemes, let theme = BibleTheme.named(id, in: designCatalogue) else { return }
            let app = app ?? themeSheetApp
            document = BibleTheming.apply(theme, to: document, stock: Array(app.stockPhotos.values),
                                          in: designCatalogue)
            refreshBibleThemeCards()
        }

        private func rebuildBibleThemeCards() {
            bibleThemeCardsKey = bibleThemeCardsKeyNow()
            let stock = Array(themeSheetApp.stockPhotos.values)
            let media = themeSheetApp.mediaMap
            let catalogue = designCatalogue
            let themes = [BibleTheme.named("blank", in: catalogue)].compactMap { $0 }
                + catalogue.drawableBibleThemes.filter { $0.id != "blank" }.compactMap { BibleTheme.named($0.id, in: catalogue) }
            var cards = Dictionary(uniqueKeysWithValues: themes.map { theme in
                (theme.id, FlowThemeCard.state(theme, page: document, stock: stock, media: media, catalogue: catalogue))
            })
            if let lesson = lessonThemeEntry, let theme = BibleTheme.named(lesson.bible, in: catalogue) {
                cards[ActivitiesEditorContainer.lessonThemeItemID] =
                    FlowThemeCard.state(theme, page: document, stock: stock, media: media, catalogue: catalogue)
            }
            bibleThemeCards = cards
        }

        private func refreshBibleThemeCards() {
            guard themeSheetOpen, bibleThemeCardsKeyNow() != bibleThemeCardsKey else { return }
            rebuildBibleThemeCards()
        }

        /// What a card draws that a theme tap does not change: the page's words, a leader's own image, the starters held.
        private func bibleThemeCardsKeyNow() -> String {
            let ownImage = TextThemeDocument.isStockImage(document, stock: Array(themeSheetApp.stockPhotos.values))
                ? "" : document.background.image?.mediaId ?? ""
            let words = (document.flow?.blocks.map(\.text) ?? []) + [ownImage, "\(themeSheetApp.stockPhotos.count)"]
            return words.joined(separator: "\u{1F}")
        }

        /// cover-designs D4: a card tapped — the design applies at once; its starter photo follows when the stock list
        /// holds it, else once the list has loaded. A failed load surfaces with Retry and leaves the design without a photo.
        func selectDesign(_ theme: CoverTheme, app: AppState? = nil) async {
            guard canvasContent == .cover, phase == .ready, coverPageMode == .edit else {
                WatchLog.note("editor: design \(theme.rawValue) refused (content \(canvasContent), phase \(phase), mode \(coverPageMode == .edit ? "edit" : "preview"))")
                return
            }
            WatchLog.note("editor: design \(theme.rawValue)")
            let app = app ?? .shared
            let known = CoverDesign.resolve(id: theme.rawValue, in: app.designCatalogue).starterStockId.flatMap { app.stockPhotos[$0]?.mediaId }
            editCover { $0.applyDesign(theme, starterMediaId: known) }
            // theme-artwork D12: a design switch clears the drawing selection (the untouched default it named may be gone).
            selectedLineArtID = nil
            if known == nil { await placeStarter(for: theme, app: app) }
        }

        /// Loads the stock list, then gives a photo design with no image its starter (D4). Solid designs take none.
        private func placeStarter(for theme: CoverTheme, app: AppState) async {
            let design = CoverDesign.resolve(id: theme.rawValue, in: app.designCatalogue)
            guard design.solidColor == nil, let stockId = design.starterStockId,
                  document.raw[path: ["background", "image"]] == nil else { return }
            do {
                try await loadStock()
            } catch {
                if UI2ImageLoader.isCancellation(error) { return }
                app.recordError(error, context: "ActivitiesEditorContainer.loadStock", surface: true,
                                friendlyMessage: "Couldn't load the starter photos",
                                retry: { [weak self] in Task { await self?.placeStarter(for: theme, app: app) } })
                return
            }
            // The leader may have chosen another design, or an image, while the list loaded.
            guard self.cover?.theme == theme, let mediaId = app.stockPhotos[stockId]?.mediaId else { return }
            editCover { $0.setStarterImage(mediaId) }
            // A starter that lands after Done was never saved by it.
            if !themeSheetOpen { _ = await saveCover() }
        }

        /// The sheet's cards need the starters' urls: loads the list when it is not held. Silent: a failure here shows no
        /// banner — the leader has not asked for anything yet, and tapping a card tries again (D4).
        func loadStockForSheet(app: AppState? = nil) async {
            let app = app ?? .shared
            guard app.stockPhotos.isEmpty else { return }
            do { try await loadStock() } catch {
                Log.media.error("stock photos for the sheet failed: \(error.localizedDescription, privacy: .public)")
            }
        }

        // D7: the Elements panel's rows write through the cover model, as every other tool does.
        func setEyebrowVisible(_ visible: Bool) { editCover { $0.setEyebrowVisible(visible) } }
        func setSubtitleVisible(_ visible: Bool) { editCover { $0.setSubtitleVisible(visible) } }
        func setEyebrowFormat(_ format: CoverDateLine.Format) { editCover { $0.setEyebrowFormat(format) } }

        /// D20a: the bar's tone for the cover as it is now.
        var coverToolbarTone: ToolbarTone { ActivitiesEditorContainer.coverToolbarTone(of: document, catalogue: designCatalogue) }

        /// cover-preview-mode: a tap on the cover in Preview enters Edit with nothing being edited.
        func enterCoverEdit() {
            guard canvasContent == .cover, phase == .ready, coverPageMode == .preview else { return }
            coverPageMode = .edit
        }

        /// cover-preview-mode: in Edit, a tap on one of the page's texts edits it in place, as a text page's text is
        /// edited. A Font or Colour panel stays open and follows it; a Background or Design panel closes.
        func tapCoverText(_ slot: CoverPage.Slot) async {
            // D7: the date line is never a tap target.
            guard canvasContent == .cover, phase == .ready, coverPageMode == .edit, slot != .eyebrow else { return }
            // Owner walk 2026-12-13: with a panel open and nothing being typed, a tap on a text is a tap off the panel —
            // it closes the panel and opens nothing.
            if coverEditingSlot == nil, coverTool != nil { return await closeCoverTool() }
            selectedLineArtID = nil   // line-art-editing D26: editing a text deselects the drawing
            if coverEditingSlot != nil, coverEditingSlot != slot { finishCoverText() }
            if coverTool == .background || coverTool == .design {
                coverTool = nil
                _ = await saveCover()
            }
            coverSlot = slot
            coverEditingSlot = slot
            coverDraft = coverText(of: slot)
            coverEditStart = (document, cover?.lessonTitle ?? "")
        }

        /// Owner walk 2026-12-12: a tap off the text being edited, or the header's purple check, keeps what was
        /// typed, ends the edit, dismisses the keyboard and saves. The cover stays in Edit.
        /// Owner walk 2026-12-13: a tap off an open cover panel (Background, Font, Colour, Elements) closes it and saves
        /// what it changed, as tapping its tool again does.
        func closeCoverTool() async {
            guard canvasContent == .cover, coverTool != nil, coverEditingSlot == nil else { return }
            coverTool = nil
            _ = await saveCover()
        }

        func endCoverTextEdit() async {
            guard canvasContent == .cover, coverEditingSlot != nil else { return await closeCoverTool() }
            finishCoverText()
            coverTool = nil
            UI2Keyboard.dismiss()
            _ = await saveCover()
        }

        /// Owner walk 2026-12-12: the header's Cancel puts the text back as it was when its edit started (and the
        /// lesson title with it) and ends the edit. Edits made before this text was tapped stay.
        func cancelCoverTextEdit() {
            guard canvasContent == .cover, coverEditingSlot != nil else { return }
            if let start = coverEditStart {
                document = start.document
                cover?.replaceDocument(start.document)
                cover?.setTitle(start.title)
            }
            coverEditingSlot = nil
            coverDraft = ""
            coverEditStart = nil
            coverTool = nil
            UI2Keyboard.dismiss()
        }

        /// An edit of the text being edited: the page shows it as typed, the cover stores it (lesson-cover D7, D8).
        func changeCoverText(_ slot: CoverPage.Slot, _ text: String) {
            guard canvasContent == .cover, coverEditingSlot == slot else { return }
            coverDraft = text
            editCover { cover in
                switch slot {
                case .eyebrow: break // cover-designs D7: the date line is never typed
                case .title: cover.setTitle(text)
                case .subtitle: cover.setSubtitle(text)
                }
            }
        }

        /// The ✓: with a text being edited it ends that edit, as the ✓ on a text page's bar does; with none, it
        /// returns the cover to Preview. Either way the cover saves.
        func coverDone() async {
            guard canvasContent == .cover, phase == .ready, coverPageMode == .edit else { return }
            if coverEditingSlot != nil { return await endCoverTextEdit() }
            coverPageMode = .preview
            coverTool = nil
            _ = await saveCover()
        }

        /// cover-editor-polish D5: a frame of the size rail (0…1, top largest) for the title or subtitle being typed —
        /// shown on the page only, in whole points within the text's range.
        func changeCoverSize(_ value: CGFloat) {
            guard canvasContent == .cover, let slot = coverEditingSlot,
                  let range = CoverEditModel.sizeRange(of: slot) else { return }
            let span = Double(range.upperBound - range.lowerBound)
            coverSizeDraft = range.lowerBound + Int((min(max(Double(value), 0), 1) * span).rounded())
        }

        /// cover-editor-polish D5: the finger lifts off the rail — the size is written and saved, once.
        func endCoverSize() async {
            guard canvasContent == .cover, let slot = coverEditingSlot, let size = coverSizeDraft else { return }
            coverSizeDraft = nil
            editCover { $0.setSize(size, slot: slot) }
            _ = await saveCover()
        }

        /// The text a slot starts editing from.
        private func coverText(of slot: CoverPage.Slot) -> String {
            guard case .cover(let content) = document.renderable else { return "" }
            switch slot {
            case .eyebrow: return "" // D7: the date line is never typed
            case .title: return cover?.lessonTitle ?? ""
            case .subtitle: return content.subtitleText
            }
        }

        /// Ends the text being edited.
        private func finishCoverText() {
            coverEditingSlot = nil
            coverDraft = ""
            coverSizeDraft = nil
            coverEditStart = nil
        }

        /// Runs one cover tool's write on the working copy (current with the buffer) and takes the result as the buffer.
        func editCover(_ change: (CoverEditModel) -> Void) {
            guard canvasContent == .cover, let cover else { return }
            cover.replaceDocument(document)
            change(cover)
            document = cover.document
            if themeSheetOpen, themeCardsKeyNow() != themeCardsKey { rebuildThemeCards() }
        }

        /// The cover's document, then its renamed lesson (D8): in that order, saved like any editor change.
        private func saveCover() async -> Bool {
            let saved = await saveIfChanged()
            // D11: document first, then the title; a failed document save leaves the rename for the next try.
            guard saved, let title = pendingCoverTitle else { return saved }
            // Silent: a lesson with no program in the store has nothing to rename; the document save above still ran.
            guard let programId = AppState.shared.lessons[lessonId]?.studyProgramId else { return saved }
            do {
                try await renameLesson(programId, lessonId, title)
                return saved
            } catch {
                if UI2ImageLoader.isCancellation(error) { return false }
                AppState.shared.recordError(error, context: "ActivitiesEditorContainer.coverTitle", surface: true,
                                            friendlyMessage: "Couldn't rename the lesson")
                return false
            }
        }

        /// cover-editor-polish D12: the Reset confirm's words.
        static let resetCoverTitle = "Reset the cover?"
        static let resetCoverBody = "Every text's font, colour and size, and the date line and subtitle switches, go back to the design's. Your words, the background and the design stay. Any line art you added or moved goes back to the design's own."
        static let resetCoverConfirm = "Reset"
        static let resetCoverKeep = "Cancel"

        /// cover-editor-polish D10, D12: Reset closes any open panel (saving what it changed), then asks first.
        func openResetCover() async {
            guard canvasContent == .cover, phase == .ready, coverPageMode == .edit, coverEditingSlot == nil else { return }
            if coverTool != nil {
                coverTool = nil
                _ = await saveCover()
            }
            isResetCoverOpen = true
        }

        /// cover-editor-polish D11: Reset puts the look back — the ground and every text's font, colour and size — and
        /// saves. The theme and the words stay.
        func confirmResetCover() async {
            guard isResetCoverOpen, canvasContent == .cover else { return }
            isResetCoverOpen = false
            editCover { $0.resetToDesign() }
            selectedLineArtID = nil   // line-art-editing D25: the drawings go back to the design's own
            _ = await saveCover()
        }

        /// D10: deleting the cover from the page menu asks first.
        func askToRemoveCover() {
            guard canvasContent == .cover, phase == .ready, !isDeleting else { return }
            isRemoveCoverOpen = true
        }

        /// D10: Remove deletes the cover at once, then the editor opens the activity that is now first, else the type grid.
        func confirmRemoveCover(app: AppState? = nil) async {
            let app = app ?? .shared
            guard isRemoveCoverOpen, canvasContent == .cover, !isDeleting else { return }
            isRemoveCoverOpen = false
            isDeleting = true
            defer { isDeleting = false }
            let key = activityKey
            var index = 0
            await waitForSaves()
            do {
                try await deleteActivity(key: key, index: &index, app: app)
            } catch {
                report(error, "Couldn't remove the cover sheet")
                return
            }
            guard activityKey == key, canvasContent == .cover else { return }
            if let first = app.activities(forVersion: lessonVersionId).filter({ $0.activityKey != key })
                .min(by: { $0.position < $1.position }) {
                open(first)
            } else {
                showTypeGrid()
            }
        }

        // MARK: Video recorder (video-recorder D18)

        /// The inline recorder, while `canvasContent` is `.videoRecorder`.
        private(set) var recorder: VideoRecorderModel?
        /// The activity whose video is being replaced; nil records a new one.
        private(set) var recordingActivityId: String?
        /// Builds the recorder; nil when it could not open (the banner says why).
        var makeRecorder: (VideoRecorderEntry) -> VideoRecorderModel? = { _ in nil }
        /// Where the leader was going when the recorder asked to discard.
        private var afterRecorder: (() async -> Void)?

        /// The New Activity page's Video tile: no activity yet, so the editor opens on the recorder.
        static func recording(lessonId: String, versionId: String) -> Model {
            let model = Model(activityId: "", activityKey: "", document: blankVideo, lessonId: lessonId,
                              lessonVersionId: versionId, kind: "video")
            model.canvasContent = .videoRecorder
            return model
        }

        private static var blankVideo: ActivityDocument { LiveVideoUploadAPI.videoDocument(videoId: "", title: "") }

        /// Opens the recorder an editor made by `recording` starts on; without one there is no page to show.
        func openPendingRecorder(app: AppState? = nil) {
            guard canvasContent == .videoRecorder, recorder == nil else { return }
            if !openRecorder(activityId: nil, app: app ?? .shared) { navigator?.pop() }
        }

        /// D6: the header's purple check saves the inline recording; nothing once Review has gone.
        func saveReview() async {
            guard let recorder, recorder.showsSaveCheck else { return }
            await recorder.save()
        }

        /// The attached video's menu: Replace video.
        func replaceVideo(app: AppState? = nil) {
            guard canvasContent == .readOnly, kind == "video", !isDeleting else { return }
            closeVideo()
            _ = openRecorder(activityId: activityId, app: app ?? .shared)
        }

        private func openRecorder(activityId target: String?, app: AppState) -> Bool {
            guard let opened = makeRecorder(.lesson(versionId: lessonVersionId, activityId: target)) else { return false }
            opened.onFinished = { [weak self] _ in self?.recorderSaved(app: app) }
            opened.onDiscarded = { [weak self] in self?.recorderDiscarded() }
            recorder = opened
            recordingActivityId = target
            canvasContent = .videoRecorder
            return true
        }

        /// D9: back to Edit lesson, on the video just saved.
        private func recorderSaved(app: AppState) {
            recorder = nil
            afterRecorder = nil
            screenGeneration += 1
            if recordingActivityId != nil {
                canvasContent = .readOnly
            } else if let saved = ActivitiesEditorContainer.pendingVideos(app, versionId: lessonVersionId).last {
                show(saved)
            } else {
                Task { await showFirstActivity(app: app) }
            }
        }

        /// True when the open recorder has to close first; `next` runs once it has, and not when the leader keeps recording.
        private func closeRecorder(then next: @escaping () async -> Void) -> Bool {
            guard canvasContent == .videoRecorder, let recorder, !recorder.isClosed else { return false }
            afterRecorder = next
            recorder.closeTapped()
            return true
        }

        /// The closed recorder stays on the page until `next` replaces it.
        private func recorderDiscarded() {
            guard let next = afterRecorder else { return }
            afterRecorder = nil
            Task { await next() }
        }

        private func show(_ pending: ActivitiesEditorMapper.PendingVideoActivity) {
            closeVideo()
            recorder = nil
            activityId = pending.id
            activityKey = ""
            kind = "video"
            document = Self.blankVideo
            savedDocument = document
            resetBlockEditing()
            presentation = nil
            endEditing()
            saveError = nil
            canvasContent = .videoPending
            screenGeneration += 1
        }

        /// The pending video on screen left the queue: its activity opens in place. With none (a refused attach, a
        /// deleted video) the first activity does, or the type grid.
        func settlePendingVideo(app: AppState? = nil, pending: [ActivitiesEditorMapper.PendingVideoActivity]? = nil,
                                serverId: ((String) -> String?)? = nil) async {
            let app = app ?? .shared
            let pending = pending ?? ActivitiesEditorContainer.pendingVideos(app, versionId: lessonVersionId)
            guard canvasContent == .videoPending, !pending.contains(where: { $0.id == activityId }) else { return }
            let localId = String(activityId.dropFirst(LibraryVideoDeletion.localPrefix.count))
            let videoId = serverId.map { $0(localId) } ?? app.videoUploads?.serverId(forLocalId: localId)
            if let videoId,
               let activity = app.activities(forVersion: lessonVersionId).first(where: { ActivitiesEditorMapper.videoId(of: $0) == videoId }) {
                await selectSlide(activity.id, app: app)
            } else {
                await showFirstActivity(app: app)
            }
        }

        private func showFirstActivity(app: AppState) async {
            if let first = app.activities(forVersion: lessonVersionId).first {
                await selectSlide(first.id, app: app)
            } else {
                showTypeGrid()
            }
        }

        /// The type grid with no insert point: the lesson has no activity to follow.
        private func showTypeGrid() {
            activityId = ""
            insertAfterID = nil
            canvasContent = .typeGrid
            screenGeneration += 1
        }

        /// D27: a type picked on the grid. Every type can be created;
        /// the new activity then opens in place through `selectSlide`. A Bible passage is placed by its own
        /// ordered save (`BibleSave`), so it skips `placeAfterInsertPoint`.
        func pickType(_ rawType: String, app: AppState? = nil) async {
            if rawType == ActivityTypeGrid.ActivityType.bibleVerse.rawValue {
                guard canvasContent == .typeGrid, pendingType.isEmpty else { return }
                pickBible()
                return
            }
            if rawType == ActivityTypeGrid.ActivityType.video.rawValue {
                guard canvasContent == .typeGrid, pendingType.isEmpty else { return }
                _ = openRecorder(activityId: nil, app: app ?? .shared)
                return
            }
            guard canvasContent == .typeGrid, pendingType.isEmpty,
                  rawType == ActivityTypeGrid.ActivityType.text.rawValue
                    || rawType == ActivityTypeGrid.ActivityType.poll.rawValue
                    || rawType == ActivityTypeGrid.ActivityType.write.rawValue
                    || rawType == ActivityTypeGrid.ActivityType.youtube.rawValue else { return }
            let grid = ActivityNewContainer.Model(lessonId: lessonId, actions: newActivityActions)
            var created: String?
            grid.onCreated = { created = $0 }
            pendingType = rawType
            if rawType == ActivityTypeGrid.ActivityType.poll.rawValue {
                await grid.selectPoll()
            } else if rawType == ActivityTypeGrid.ActivityType.write.rawValue {
                await grid.selectWrite()
            } else if rawType == ActivityTypeGrid.ActivityType.youtube.rawValue {
                await grid.selectYouTube()
            } else {
                await grid.selectText()
            }
            pendingType = ""
            guard let created else { return }
            await placeAfterInsertPoint(created, app: app ?? .shared)
            await selectSlide(created, app: app)
            // Owner 2026-12-03: a new poll has nothing to show yet, so it opens straight in `poll-editor`.
            if rawType == ActivityTypeGrid.ActivityType.poll.rawValue { openPollEditor() }
            // write-activity D4: a new write opens straight in `write-editor` too.
            if rawType == ActivityTypeGrid.ActivityType.write.rawValue { openWriteEditor(for: created) }
            // youtube-activity D9: a new YouTube opens straight in `youtube-editor` too.
            if rawType == ActivityTypeGrid.ActivityType.youtube.rawValue { openYouTubeEditor(for: created) }
        }

        /// D37: the server appends a created activity; move it to the placeholder's slot (right after the activity the
        /// grid was opened from). Already there — the last one was selected — needs no request. A failed reorder leaves
        /// it appended and surfaces the banner.
        private func placeAfterInsertPoint(_ created: String, app: AppState) async {
            guard let versionId = app.activities[created]?.lessonVersionId, let anchor = insertAfterID else { return }
            let current = app.activities(forVersion: versionId).sorted { $0.position < $1.position }.map(\.id)
            var order = current.filter { $0 != created }
            guard let at = order.firstIndex(of: anchor) else { return }
            order.insert(created, at: at + 1)
            order = ActivityOrder.coverFirst(order, coverId: app.activities(forVersion: versionId).first { $0.kind == "cover" }?.id)
            guard order != current else { return }
            do {
                try await newActivityActions.reorder(versionId, order)
            } catch {
                if UI2ImageLoader.isCancellation(error) { return }
                app.recordError(error, context: "ActivitiesEditorContainer.placeAfterInsertPoint", surface: true,
                                friendlyMessage: "Couldn't move the new activity")
            }
        }

        /// Whether the editor may move on (another activity, the grid, or out): an open edit commits, and
        /// unsaved changes save. A read-only activity or the grid has nothing to save.
        private func leave() async -> Bool {
            guard phase == .ready else { return true }
            if editingIndex >= 0 { _ = await commitEdit() }
            // activity-preview-edit D11: the save below takes what was typed or highlighted.
            _ = finishBlockEdit()
            await waitForSaves()
            if canvasContent == .cover { return await saveCover() }
            guard canvasContent == .activity else { return true }
            return await saveIfChanged()
        }

        private func saveIfChanged() async -> Bool {
            await waitForSaves()
            guard document != savedDocument else { return saveError == nil }
            return await commit()
        }
    }
}

// MARK: - Cover mode (lesson-cover D6-D9)

extension ActivitiesEditorContainer {
    /// The cover editor's props: C-173's state resolved as the player resolves it (D7, D8), plus the strip's tone
    /// (light ground → dark glyphs) and the open tool.
    @MainActor
    static func coverState(_ model: Model, app: AppState) -> CoverEditorScreen.State? {
        guard case .cover(let content) = model.document.renderable else { return nil }
        let context = ActivityThumbnail.lessonContext(model.lessonId)
        let page = ActivityViewerMapper.coverState(
            content, lessonTitle: model.cover?.lessonTitle ?? context.title, day: context.day, date: model.scheduledDate ?? Date(),
            mode: .editor,
            background: ActivityViewerMapper.coverBackground(model.document.background, media: app.mediaMap),
            catalogue: app.designCatalogue)
        var state = CoverEditorScreen.State(theme: page.theme, eyebrow: page.eyebrow, title: page.title,
                                            subtitle: page.subtitle, background: page.background)
        state.eyebrowStyle = page.eyebrowStyle
        state.titleStyle = page.titleStyle
        state.subtitleStyle = page.subtitleStyle
        // cover-editor §3: C-173's visibility and date-line inputs, passed through as the mapper resolves them.
        state.eyebrowVisible = page.eyebrowVisible
        state.subtitleVisible = page.subtitleVisible
        state.day = page.day
        state.eyebrowIsDay = page.eyebrowIsDay
        // cover-editor §3 `lineArt`: the screen now draws what it is given — the page's drawings as the mapper resolves them.
        state.lineArt = page.lineArt
        state.selectedLineArtID = model.selectedLineArtID
        state.lineArtToolEnabled = model.lineArtToolEnabled
        state.designSwatches = model.lineArtSwatches ?? []
        state.toolbarTone = coverToolbarTone(of: model.document, catalogue: app.designCatalogue)
        state.selectedTool = model.coverTool
        // cover-preview-mode: the text being edited shows what was typed, exactly; the cover model trims as it stores.
        if let slot = model.coverEditingSlot {
            state.editingSlot = slot
            switch slot {
            case .eyebrow: break // D7: never edited
            case .title: state.title = model.coverDraft
            case .subtitle: state.subtitle = model.coverDraft
            }
            // cover-editor-polish D5: the right-edge rail for the title or subtitle, at the size being dragged to,
            // else the stored size, else the theme's.
            if let range = CoverEditModel.sizeRange(of: slot) {
                let stored = slot == .title ? content.titleStyle.size : content.subtitleStyle.size
                let size = model.coverSizeDraft ?? stored ?? Int(CoverDesign.resolve(id: state.theme.rawValue, in: app.designCatalogue).slot(slot).size.rounded())
                if let draft = model.coverSizeDraft {
                    if slot == .title { state.titleStyle.size = CGFloat(draft) } else { state.subtitleStyle.size = CGFloat(draft) }
                }
                state.sizeValue = CGFloat(size - range.lowerBound) / CGFloat(range.upperBound - range.lowerBound)
            }
        }
        return state
    }

    /// D20a: a design with a base colour (the shaped ones) tones the bar from it; any other from its ground — dark glyphs
    /// on a light colour, light ones on a photo.
    static func coverToolbarTone(of document: ActivityDocument, catalogue: DesignCatalogue) -> ToolbarTone {
        if case .cover(let content) = document.renderable,
           let base = CoverDesign.resolve(id: content.theme.rawValue, in: catalogue).baseColor {
            return tone(forHex: base)
        }
        let background = document.background
        return background.image == nil ? tone(forHex: background.color) : .light
    }

    static func tone(forHex hex: String) -> ToolbarTone {
        CoverToolPanel.isLight(hex: hex) ? .dark : .light
    }

    /// cover-preview-mode: the cover as Preview draws it — C-173 in `player` mode, resolved as the player resolves it.
    @MainActor
    static func coverPreviewState(_ model: Model, app: AppState) -> CoverPage.State? {
        guard case .cover(let content) = model.document.renderable else { return nil }
        let context = ActivityThumbnail.lessonContext(model.lessonId)
        return ActivityViewerMapper.coverState(
            content, lessonTitle: model.cover?.lessonTitle ?? context.title, day: context.day, date: model.scheduledDate ?? Date(),
            mode: .player,
            background: ActivityViewerMapper.coverBackground(model.document.background, media: app.mediaMap),
            catalogue: app.designCatalogue)
    }
}

/// D6: the panel a cover tool opens over the page — Font, Colour, Background or Theme. It writes only through the
/// model's cover tools (no size, weight, effect or drag). cover-preview-mode: texts are typed in place on the page, so
/// there is no Text panel, and Font and Colour act on the text being edited.
private struct CoverToolPanel: View {
    let tool: CoverEditorScreen.Tool
    let model: ActivitiesEditorContainer.Model
    let state: CoverEditorScreen.State

    /// The Background option the leader picked, until the document follows it (Image with no image yet stays Image).
    @SwiftUI.State private var pickedOption: String?
    /// The swatch page shown; it opens on the page holding the stored colour.
    @SwiftUI.State private var palettePage = 0

    private static let fonts: [ChipStrip.Item] = [
        .init(id: "display", label: "Poppins", font: .display), .init(id: "sans", label: "Inter", font: .sans),
        .init(id: "serif", label: "Source Serif 4", font: .serif), .init(id: "mono", label: "Courier Prime", font: .mono),
        .init(id: "classic", label: "Playfair Display", font: .classic)
    ]
    /// The editor's Background tool, as the text pages offer it (§10.3): Gradient, Colour or Image.
    private static let backgroundOptions: [ChipStrip.Item] = [
        .init(id: "gradient", label: "Gradient"), .init(id: "colour", label: "Colour"), .init(id: "image", label: "Image")
    ]
    /// The wash a first colour pick lays over the image, until the slider sets it.
    private static let firstWashOpacity = 0.4
    private static let defaultWashHex = "#000000"
    /// The palette chip's size, as the editor's rail draws it.
    private static let paletteTile = CGSize(width: 33, height: 44)
    /// The blob layout a palette chip draws, as fractions of the chip's width (the editor rail's own).
    private static let tileBlobs: [(x: Double, y: Double, r: Double)] = [
        (0.15, 0.25, 0.95), (0.9, 0.55, 0.9), (0.25, 1.1, 0.9), (0.85, 1.3, 0.85), (0.5, 0.7, 0.6)
    ]

    var body: some View {
        VStack(spacing: Token.Space.elementGap) {
            switch tool {
            case .font:
                ChipStrip(items: Self.fonts, selectedID: style.font ?? design.font, onSelect: { id in
                    model.editCover { $0.setFont(id, slot: slot) }
                }, chipMaterial: true, toolbarTone: state.toolbarTone)
            case .colour:
                if let drawing = state.lineArt.first(where: { $0.id == state.selectedLineArtID }) {
                    drawingSwatchRow(selected: drawing.color)
                } else {
                    swatchRow(selected: style.color ?? design.color) { hex in model.editCover { $0.setColor(hex, slot: slot) } }
                }
            case .background:
                backgroundTool
            case .elements:
                elementsPanel
            case .design, .reset, .lineArt, .artwork:
                // Design opens the ThemeSheet (D3) and Reset asks first (D6): neither opens a panel above the bar.
                // Line art and Artwork (cover-editor §6) open the line-art picker: no panel above the bar either.
                EmptyView()
            }
        }
        .padding(Token.Space.elementGap)
        .background { RoundedRectangle(cornerRadius: Token.Radius.cardSm).fill(.ultraThinMaterial) }
        .padding(.horizontal, Token.Space.pageMargin)
        .environment(\.colorScheme, state.toolbarTone == .dark ? .light : .dark)
        .ui2Element("Cover tool panel")
    }

    private var slot: CoverPage.Slot { model.coverSlot }

    /// D17: the starting look of the text being edited — the design's, until the leader changes it.
    private var design: CoverDesign.SlotStyle {
        CoverDesign.resolve(id: state.theme.rawValue, in: AppState.shared.designCatalogue).slot(slot)
    }

    // MARK: The Elements panel (D7, D8)

    /// The most the panel takes of the page: it scrolls past this.
    private static let elementsMaxHeight: CGFloat = 360

    private var dateLineFormat: CoverDateLine.Format {
        guard case .cover(let content) = model.document.renderable else { return .day }
        return content.eyebrowFormat
    }

    /// Subtitle, then Date line with its five formats (each showing its live value) beneath it, as C-164 switch rows
    /// (owner walk 2026-12-13: the two switches together, Subtitle first).
    private var elementsPanel: some View {
        let day = ActivityThumbnail.lessonContext(model.lessonId).day
        let date = model.scheduledDate ?? Date()
        return ScrollView(.vertical) {
            VStack(spacing: 0) {
                ToggleField(title: "Subtitle", helper: "The line under the title", on: state.subtitleVisible,
                            onChange: { model.setSubtitleVisible($0) })
                ToggleField(title: "Date line", helper: "The line above the title", on: state.eyebrowVisible,
                            onChange: { model.setEyebrowVisible($0) })
                if state.eyebrowVisible {
                    ForEach(CoverDateLine.Format.allCases, id: \.self) { format in
                        RadioOptionRow(title: CoverDateLine.text(format: format, day: day, date: date, uppercase: false) ?? "Day",
                                       selected: dateLineFormat == format, onSelect: { model.setEyebrowFormat(format) })
                    }
                }
            }
            .padding(.horizontal, Token.Space.elementGap)
        }
        .scrollIndicators(.hidden)
        .frame(maxHeight: Self.elementsMaxHeight)
    }

    private var style: CoverContent.Style {
        guard case .cover(let content) = model.document.renderable else { return CoverContent.Style() }
        switch slot {
        case .eyebrow: return content.eyebrowStyle
        case .title: return content.titleStyle
        case .subtitle: return content.subtitleStyle
        }
    }

    // MARK: The Background tool — the editor's own commands (`BackgroundCommand`), the same buffer writes

    /// The option the tool shows: the leader's pick until the document follows it, else what the document holds.
    private var backgroundOption: String {
        if let pickedOption { return pickedOption }
        switch ActivitiesEditorMapper.backgroundOption(of: model.document) {
        case .gradient: return "gradient"
        case .colour: return "colour"
        case .image: return "image"
        }
    }

    private var imageControl: ActivitiesEditorContainer.ImageControl {
        ActivitiesEditorContainer.imageControl(option: backgroundOption, hasImage: model.document.background.image != nil,
                                               uploading: model.isPhotoUploading)
    }

    @ViewBuilder private var backgroundTool: some View {
        let strip = ChipStrip(items: Self.backgroundOptions, selectedID: backgroundOption, onSelect: { id in
            pickedOption = id
            guard id != currentOption else { return }
            if id == "gradient" { model.changeBackground(.gradient) }
            if id == "colour" { model.changeBackground(.colour(nil)) }
            if id == "image" { model.selectImageOption() }
        }, chipMaterial: true, toolbarTone: state.toolbarTone)
        if case .thumbnail(let uploading) = imageControl {
            // editor-thumb-and-bar, as activities-editor §56.1: the thumbnail sits `space-element-gap` right of the
            // Image chip. The strip hugs its chips (its 16pt content margins included), so the gap nets those margins
            // out, and the trailing margin balances the strip's leading one; the row stays centred.
            HStack(spacing: Token.Space.elementGap - Token.Space.pageMargin) {
                strip.fixedSize(horizontal: true, vertical: false)
                imageThumbnail(uploading: uploading)
            }
            .padding(.trailing, Token.Space.pageMargin)
            .frame(maxWidth: .infinity)
        } else {
            strip
        }
        switch backgroundOption {
        case "gradient": gradientRail
        case "image": imagePanel
        default:
            swatchRow(selected: model.document.background.image == nil ? model.document.background.color : nil) { hex in
                model.changeBackground(.colour(hex))
            }
        }
    }

    private var currentOption: String {
        switch ActivitiesEditorMapper.backgroundOption(of: model.document) {
        case .gradient: return "gradient"
        case .colour: return "colour"
        case .image: return "image"
        }
    }

    /// Gradient: shuffle, then one chip per palette — the palette the page holds outlined.
    private var gradientRail: some View {
        let palettes = ActivityBackgroundPalettes.all.map { palette -> [String] in
            let base = ActivityBackgroundPalettes.darkest(palette)
            return [base] + palette.filter { $0 != base }
        }
        let held = model.document.background.gradient.map { Set(ActivitiesEditorMapper.paletteColours(of: $0).map { $0.uppercased() }) }
        return HorizontalRail(showsIndicators: false) {
            HStack(spacing: Token.Space.elementGap) {
                SwiftUI.Button(action: { model.changeBackground(.shuffle) }) {
                    Image(systemName: "shuffle")
                        .frame(width: Self.paletteTile.width, height: Self.paletteTile.height)
                        .contentShape(RoundedRectangle(cornerRadius: Token.Radius.card))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Shuffle")
                ForEach(Array(palettes.enumerated()), id: \.offset) { index, palette in
                    paletteChip(palette, selected: held == Set(palette.map { $0.uppercased() })) {
                        model.changeBackground(.palette(index))
                    }
                }
            }
            .padding(.vertical, Token.Space.elementGap)
        }
    }

    private func paletteChip(_ palette: [String], selected: Bool, onTap: @escaping () -> Void) -> some View {
        let colours = palette.dropFirst().compactMap { Self.color(hex: $0) }
        let blobs = Self.tileBlobs.indices.compactMap { index -> ActivityCanvasGradient.Blob? in
            guard !colours.isEmpty else { return nil }
            let place = Self.tileBlobs[index]
            return .init(x: place.x, y: place.y, r: place.r, color: colours[index % colours.count])
        }
        let base = Self.color(hex: palette.first ?? "") ?? Token.activitySlidePlaceholder
        return SwiftUI.Button(action: onTap) {
            ZStack(alignment: .topLeading) {
                base
                ActivityBlobGradient(gradient: .init(base: base, hidden: false, blobs: blobs), pageSize: Self.paletteTile)
            }
            .frame(width: Self.paletteTile.width, height: Self.paletteTile.height)
            .clipShape(RoundedRectangle(cornerRadius: Token.Radius.card))
            .overlay {
                if selected { RoundedRectangle(cornerRadius: Token.Radius.card).strokeBorder(Token.white100, lineWidth: 1) }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Palette")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    /// Image: with no image yet, one button that opens the chooser (Choose image, or Uploading…); once an image is set,
    /// its wash colour and opacity (the thumbnail beside the Image option opens the chooser). The focal point moves by
    /// dragging the page (`CoverFocalDragLayer`).
    private var imagePanel: some View {
        let wash = model.document.background.wash
        let hasImage = model.document.background.image != nil
        return VStack(alignment: .leading, spacing: Token.Space.elementGap) {
            if case .choose(let label, let enabled) = imageControl {
                FilterChip(type: .button, active: false, label: label,
                           onSelect: { model.pickImage() }, toolbarTone: state.toolbarTone)
                    .disabled(!enabled)
            }
            if hasImage {
                swatchRow(selected: wash?.color) { hex in
                    model.changeBackground(.wash(color: hex, opacity: wash?.opacity ?? Self.firstWashOpacity))
                }
                SwiftUI.Slider(value: Binding(get: { wash?.opacity ?? 0 },
                                              set: { model.changeBackground(.wash(color: wash?.color ?? Self.defaultWashHex, opacity: $0)) }),
                               in: 0...1)
                    .accessibilityLabel("Wash opacity")
            }
        }
    }

    /// editor-thumb-and-bar, as activities-editor §56: a square thumbnail of the set image, the option chips' height,
    /// `radius-card` corners and a 2pt white border (black on a light page). A tap opens the chooser; while a photo
    /// uploads it is disabled and dimmed under a spinner.
    private func imageThumbnail(uploading: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Token.Radius.card)
        let ink = state.toolbarTone == .dark ? Token.black : Token.white100
        return SwiftUI.Button(action: { model.tapImageThumbnail() }) {
            ZStack {
                Token.activitySlidePlaceholder
                if let url = state.background.image?.imageURL, let picture = Ui2ImageCache.shared.image(for: url) {
                    Image(uiImage: picture)
                        .resizable()
                        .scaledToFill()
                        .frame(width: Self.thumbnailSide, height: Self.thumbnailSide)
                }
                if uploading {
                    (state.toolbarTone == .dark ? Token.white50 : Token.black50)
                    ActivitySpinner(size: Self.thumbnailSpinnerSize, color: ink)
                }
            }
            .frame(width: Self.thumbnailSide, height: Self.thumbnailSide)
            .clipShape(shape)
            .overlay { shape.strokeBorder(ink, lineWidth: Self.thumbnailBorder) }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .disabled(uploading)
        .accessibilityLabel("Change image")
        .ui2Element("Image thumbnail")
    }

    /// The option chips' height (C-035 `Font`: 8 + 18 + 8), as the text page's thumbnail (activities-editor §56).
    private static let thumbnailSide: CGFloat = 34
    private static let thumbnailBorder: CGFloat = 2
    private static let thumbnailSpinnerSize: CGFloat = 16

    /// cover-editor-polish D3: the text page's own swatches — `ActivitiesEditorScreen.palettePages`, six pages with
    /// their dots — for a cover text, the background colour and the wash. `selected` nil or on no page outlines none.
    private func swatchRow(selected: String?, onPick: @escaping (String) -> Void) -> some View {
        TextColorPalette(currentColor: CoverPalette.color(hex: selected) ?? .clear, swatches: CoverPalette.pages,
                         page: palettePage,
                         onSelect: { picked in
                             guard let hex = CoverPalette.hex(of: picked) else { return }
                             onPick(hex)
                         },
                         onPageChange: { palettePage = $0 },
                         showsWell: false, swatchMaterial: true, toolbarTone: state.toolbarTone)
            .onAppear { palettePage = CoverPalette.page(of: selected) }
    }

    /// line-art-editing D4, D10: the selected drawing's colours — the design's own page first, then the editor's pages. A tap on a
    /// design swatch resolves to that swatch's hex, any other to its preset's.
    private func drawingSwatchRow(selected: String) -> some View {
        let design = state.designSwatches.enumerated().compactMap { index, hex in
            Self.color(hex: hex).map { TextColorPalette.NamedColor(name: "Design color \(index + 1)", color: $0) }
        }
        let pages = design.isEmpty ? CoverPalette.pages : [design] + CoverPalette.pages
        return TextColorPalette(currentColor: Self.color(hex: selected) ?? .clear, swatches: pages, page: palettePage,
                                onSelect: { picked in
                                    let hex = state.designSwatches.first { Self.color(hex: $0) == picked } ?? CoverPalette.hex(of: picked)
                                    if let hex { model.setLineArtColor(hex) }
                                },
                                onPageChange: { palettePage = $0 },
                                showsWell: false, swatchMaterial: true, toolbarTone: state.toolbarTone)
            .onAppear { palettePage = 0 }
    }

    /// A stored `#RRGGBB` as a colour; nil for any other string.
    private static func color(hex: String) -> Color? {
        guard let rgb = components(hex: hex) else { return nil }
        return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }

    /// Relative luminance of a stored colour at or above one half: the strip's glyphs turn dark on it.
    static func isLight(hex: String) -> Bool {
        guard let rgb = components(hex: hex) else { return false }
        return 0.2126 * rgb.red + 0.7152 * rgb.green + 0.0722 * rgb.blue >= 0.5
    }

    private static func components(hex: String) -> (red: Double, green: Double, blue: Double)? {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        return (Double((value >> 16) & 0xFF) / 255, Double((value >> 8) & 0xFF) / 255, Double(value & 0xFF) / 255)
    }
}

/// cover-editor-polish D3: the colours a cover's text, background and wash rows offer — exactly the text page's
/// (`ActivitiesEditorScreen.palettePages`), each mapped back to the `#RRGGBB` it was built from.
enum CoverPalette {
    static let pages: [[TextColorPalette.NamedColor]] = ActivitiesEditorScreen.palettePages

    /// Every swatch's hex, in page order — read back from the colour the screen built from it.
    static let all: [(hex: String, color: Color)] = pages.flatMap { $0 }.compactMap { named in
        rgbHex(of: named.color).map { ($0, named.color) }
    }

    /// The swatch colour a stored `#RRGGBB` names, in either case; nil when it is on no page.
    static func color(hex: String?) -> Color? {
        guard let hex = hex?.uppercased() else { return nil }
        return all.first { $0.hex == hex }?.color
    }

    /// The hex a swatch colour was built from; nil for any other colour.
    static func hex(of color: Color) -> String? {
        all.first { $0.color == color }?.hex
    }

    /// The page (0-based) holding a stored colour; 0 when it is on none.
    static func page(of hex: String?) -> Int {
        guard let color = color(hex: hex) else { return 0 }
        return pages.firstIndex { page in page.contains { $0.color == color } } ?? 0
    }

    private static func rgbHex(of color: Color) -> String? {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        guard UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return nil }
        let byte = { (v: CGFloat) in Int((min(max(v, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(red), byte(green), byte(blue))
    }
}

/// The Background tool's focal point: while an image is set, a drag on the cover page moves it, as on a text page.
private struct CoverFocalDragLayer: View {
    let model: ActivitiesEditorContainer.Model
    @SwiftUI.State private var base: CGPoint?

    var body: some View {
        GeometryReader { proxy in
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    // pan-ok: moves the focal point on both axes, so a vertical drag must not scroll
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            let focal = model.document.background.image?.focal
                            let start = base ?? CGPoint(x: focal?.x ?? 0.5, y: focal?.y ?? 0.5)
                            base = start
                            model.changeBackground(.focal(
                                x: min(max(start.x - drag.translation.width / max(proxy.size.width, 1), 0), 1),
                                y: min(max(start.y - drag.translation.height / max(proxy.size.height, 1), 0), 1)))
                        }
                        .onEnded { drag in
                            base = nil
                            // Owner walk 2026-12-13: a tap (no movement) is a tap off the panel — it closes it.
                            if ActivitiesEditorContainer.isTap(drag.translation) { Task { await model.closeCoverTool() } }
                        })
                .accessibilityHidden(true)
        }
    }
}

extension ActivitiesEditorContainer {
    /// A drag that moved less than this is a tap (points).
    static let tapSlop: CGFloat = 6
    static func isTap(_ translation: CGSize) -> Bool {
        abs(translation.width) < tapSlop && abs(translation.height) < tapSlop
    }
}

/// A type-erased RNG, so the editor model can hold either the system generator or a seeded test one.
struct AnyRandomNumberGenerator: RandomNumberGenerator {
    private var base: any RandomNumberGenerator

    init(_ base: some RandomNumberGenerator) { self.base = base }

    mutating func next() -> UInt64 { base.next() }
}

// MARK: - ThemeSheet hosting (cover-designs D3, D19)

/// One card's picture: the cover page at the player's 440 × 956 wu, scaled to the card's width.
struct ThemeCard: View {
    let state: CoverPage.State?

    var body: some View {
        GeometryReader { proxy in
            if let state {
                CoverPage(state: state, design: CoverDesign.resolve(id: state.theme.rawValue, in: AppState.shared.designCatalogue))
                    .frame(width: Self.pageWidth, height: Self.pageHeight)
                    .scaleEffect(proxy.size.width / Self.pageWidth, anchor: .topLeading)
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                    .clipped()
                    .allowsHitTesting(false)
            } else {
                ThemeCardSkeleton()
            }
        }
    }

    private static let pageWidth: CGFloat = 440
    private static let pageHeight: CGFloat = 956
}

/// Owner 2026-12-14: what a theme card draws until its page is built — the sheet opens at once and its cards
/// fill in as their pictures load. A soft pulse on the card's own ground; decorative.
struct ThemeCardSkeleton: View {
    @State private var dimmed = false

    var body: some View {
        Token.white10
            .opacity(dimmed ? 0.45 : 1)
            .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: dimmed)
            .onAppear { dimmed = true }
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

extension View {
    /// Hands the ThemeSheet to the shell's `.ui2OverlayHost()` (D19) and keeps it mounted until its slide-out has
    /// finished; outside a host (previews, capture) it overlays the view in place — the way `.actionMenuPresentation` does.
    fileprivate func themeSheetPresentation<Sheet: View>(isPresented: Bool,
                                                         sheet: @escaping (_ onHidden: @escaping () -> Void) -> Sheet) -> some View {
        modifier(ThemeSheetPresentation(isPresented: isPresented, sheet: sheet))
    }
}

private struct ThemeSheetPresentation<Sheet: View>: ViewModifier {
    let isPresented: Bool
    let sheet: (_ onHidden: @escaping () -> Void) -> Sheet

    @Environment(\.ui2HostsOverlays) private var hosted
    @SwiftUI.State private var mounted = false

    func body(content: Content) -> some View {
        let layer = sheet { mounted = false }
        return Group {
            if hosted {
                content.hostedOverlay(mounted ? UI2HostedOverlay(view: AnyView(layer), transition: .identity) : nil)
            } else {
                content.overlay {
                    if mounted { layer }
                }
            }
        }
        .onChange(of: isPresented, initial: true) { _, presented in
            if presented { mounted = true }
        }
    }
}
