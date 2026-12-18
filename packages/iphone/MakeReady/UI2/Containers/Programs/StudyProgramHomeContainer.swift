import PhotosUI
import SwiftUI

/// ui2-programs §iphone Program page: the pushed `.studyProgramHome` page (D5–D7). It owns its
/// ScrollView and pins C-040 above it (`showsHeader: false`, the GroupDetailContainer precedent);
/// the ScrollView's pull-down reloads — the page's only retry (owner 2026-10-28). Cache-first: the
/// stores render at once under the pushed name while the program (every lesson page) and its
/// enrollments load in parallel.
struct StudyProgramHomeContainer: View {
    let programId: String
    let name: String

    /// D5: the banner when the program turns out to be gone.
    static let goneMessage = "This program is no longer available"
    /// D9: the banner when adding a lesson fails.
    static let addLessonFailedMessage = "Couldn't add a lesson"
    /// program-lesson-add-activity D8/D9/D16: the delete confirmation and the failure banner.
    static let deleteLessonConfirmTitle = "Delete lesson?"
    static let deleteLessonConfirmMessage = "This lesson and its activities will be permanently deleted."
    static let deleteLessonFailedMessage = "Couldn't delete the lesson"
    static let deleteLessonConfirmAction = ActionMenuOverlay.ActionItem(glyph: "", label: "Delete lesson", tone: .destructive)
    /// D5: how long the push takes to settle before a 404 pops it.
    static let pushSettle: Duration = .milliseconds(400)

    @Environment(AuthManager.self) private var authManager
    @Environment(\.ui2Navigator) private var navigator
    /// Bumped when images land in Ui2ImageCache, which SwiftUI does not observe (D6).
    @State private var imagesSeeded = 0
    /// D5: the program load failed this visit (with nothing cached, the page says pull to refresh).
    @State private var failed = false
    /// D7: the selected DayChip.
    @State private var activeDay = 1
    /// D9: one add in flight.
    @State private var addingLesson = false
    /// lesson-theme-picker D1: the Lesson theme sheet's part of the page; made on the first **+**.
    @State private var themeFlow: ThemeSheetFlow?
    /// lesson-add-scroll-to-new (owner 2026-12-18): the day number of the lesson **Select** just added, until the
    /// scroll reader brings its card into view.
    @State private var addedLessonDay: Int?
    /// program-lesson-add-activity D15: one delete in flight.
    @State private var deletingLesson = false
    /// D16: the lesson the chevron was tapped on — held so a background reload can't retarget the action.
    @State private var heldLessonId: String?
    @State private var lessonMenuOpen = false
    /// True from the menu's dismissal until `onHidden` — taps reach the page during the slide-out.
    @State private var lessonMenuHiding = false
    @State private var lessonMenuRows = StudyProgramHomeContainer.lessonMenuRows(lessonCount: 2)
    @State private var pendingLessonChoice: LessonMenuChoice?
    @State private var deleteConfirmOpen = false
    // activity-slide-menu: the held slide, its menu, the chosen row and the delete confirmation.
    @State private var heldActivity: ActivitySummary?
    @State private var heldActivityLessonId: String?
    @State private var activityMenuOpen = false
    @State private var activityMenuHiding = false
    @State private var pendingActivityChoice: ActivitySlideMenu.Choice?
    @State private var activityDeleteConfirmOpen = false
    /// D11 (group-cover-image D1–D3): the system photo picker and its selection.
    @State private var pickerOpen = false
    @State private var pickedItem: PhotosPickerItem?
    /// D11: the cover menu, and the row chosen in it — acted on once the menu has slid out.
    @State private var coverMenuOpen = false
    /// media-library D9: the rows the cover menu shows — with a cover, or the no-cover pair.
    @State private var coverMenuRows = GroupDetailContainer.coverActions
    @State private var pendingCoverChoice: GroupDetailContainer.CoverChoice?
    /// D11: the viewer's URL while it is up.
    @State private var viewerURL: String?
    /// image-viewer-zoom-dismiss: the cover's on-screen frame — the viewer grows from it and flies
    /// back into it.
    /// The cover's on-screen frame, for the cover viewer's grow-in and fly-back. Held in an unobserved box: the
    /// cover reports its global frame on every scroll frame, and an observed @State re-rendered the whole page
    /// each frame (laggy on a long program). The viewer reads it when it opens, which re-renders the page anyway.
    @State private var coverFrame = CoverFrameBox()

    /// False while the ▾ menu is open or sliding out, or a choice or confirmation is pending (D7).
    private var lessonTapsAllowed: Bool {
        !lessonMenuOpen && !lessonMenuHiding && pendingLessonChoice == nil && !deleteConfirmOpen
    }

    var body: some View {
        let app = AppState.shared
        let mapped = StudyProgramHomeMapper.state(
            .init(name: name, program: app.programs[programId], lessons: app.lessonsFor(programId: programId),
                  enrollments: app.programEnrollmentsFor(programId: programId), failed: failed, activeDay: activeDay, media: app.mediaMap,
                  catalogue: app.designCatalogue),
            timeZone: .current
        )
        let _ = imagesSeeded
        let state = Self.cachedImages(mapped)
        VStack(spacing: 0) {
            PageHeader(
                style: .twoIcons,
                title: "Study program",
                showTitle: true,
                showIcons: false,
                leadingGlyph: .back,
                rightButtons: [],
                onLeading: { navigator.pop() }
            )
            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    StudyProgramHomeScreen(
                        state: state,
                        showsHeader: false,
                        onBack: { navigator.pop() },
                        // D10: a settings row → that field's edit page ("Lessons" maps to nothing, D7).
                        onEditField: { label in
                            guard let next = Self.editDestination(programId: programId, label: label,
                                                                  program: AppState.shared.programs[programId]) else { return }
                            navigator.push(next)
                        },
                        // ui2-enrollment-create D2: enrollments `add` → the checklist with this program preloaded.
                        onAddEnrollment: { EnrollEntry.open(groupId: nil, studyProgramId: programId, push: navigator.push) },
                        // ui2-enrollments-browse D28: an Active-enrollments row pushes that enrollment's
                        // page (the rows map `programEnrollmentsFor` in order — StudyProgramHomeMapper).
                        onOpenEnrollment: { index in
                            let enrollments = AppState.shared.programEnrollmentsFor(programId: programId)
                            guard enrollments.indices.contains(index) else { return }
                            let programName = AppState.shared.programs[programId]?.name ?? name
                            navigator.push(.enrollmentHome(id: enrollments[index].id, name: programName))
                        },
                        onAddLesson: { openThemeSheet() },
                        // lesson-sort D5/D15: the Lessons header's sort glyph pushes the sort page.
                        onSortLessons: { navigator.push(.lessonSort(programId: programId)) },
                        // D7/OQ-11: select the chip and bring that day's card into view.
                        onSelectDay: { day in
                            activeDay = day
                            withAnimation { proxy.scrollTo(StudyProgramHomeScreen.lessonScrollID(day), anchor: .top) }
                        },
                        // lesson-polish D7: a tap on a lesson's title block opens its Edit lesson page.
                        onOpenLesson: { index in
                            guard lessonTapsAllowed,
                                  let lessonId = Self.lessonID(at: index, in: AppState.shared.lessonsFor(programId: programId)) else { return }
                            navigator.push(.editLessonTitle(programId: programId, lessonId: lessonId))
                        },
                        // text-activity D39: a slide of a kind the editor opens pushes it; any other kind says it can't be edited yet.
                        onOpenActivity: { lessonIndex, slideIndex in
                            let lessons = AppState.shared.lessonsFor(programId: programId)
                            guard let lessonId = Self.lessonID(at: lessonIndex, in: lessons),
                                  let activity = Self.activity(at: slideIndex, inLesson: lessonId) else { return }
                            ActivityEntry.open(kind: activity.kind, activityId: activity.id, push: navigator.push)
                        },
                        // D11: no cover → the picker; a cover → Edit · Change · View.
                        onCoverTap: { handleCoverTap() },
                        onRetry: { Task { await reload() } },
                        onCoverFrameChange: { coverFrame.frame = $0 },
                        // D2: the "+" card pushes the picker at once.
                        onAddActivity: { index in
                            guard let lessonId = Self.lessonID(at: index, in: AppState.shared.lessonsFor(programId: programId)) else { return }
                            navigator.push(.activityNew(programId: programId, lessonId: lessonId))
                        },
                        // D4/D16: the chevron holds that lesson's id and opens the menu.
                        onOpenLessonMenu: { index in
                            // One lesson at a time: ignore a tap while a menu is open or sliding out,
                            // or a choice or confirmation is pending, so the held id can't be retargeted.
                            guard lessonTapsAllowed else { return }
                            guard let lessonId = Self.lessonID(at: index, in: AppState.shared.lessonsFor(programId: programId)) else { return }
                            heldLessonId = lessonId
                            lessonMenuRows = Self.lessonMenuRows(lessonCount: state.lessonCount, lesson: AppState.shared.lessons[lessonId])
                            lessonMenuOpen = true
                        },
                        // activity-slide-menu: touch-and-hold a slide → Edit · Duplicate · Delete.
                        onActivityMenu: { lessonIndex, slideIndex in
                            guard !activityMenuOpen, !activityMenuHiding, pendingActivityChoice == nil,
                                  !activityDeleteConfirmOpen, !lessonMenuOpen, !deleteConfirmOpen else { return }
                            let lessons = AppState.shared.lessonsFor(programId: programId)
                            guard let lessonId = Self.lessonID(at: lessonIndex, in: lessons),
                                  let activity = Self.activity(at: slideIndex, inLesson: lessonId) else { return }
                            heldActivity = activity
                            heldActivityLessonId = lessonId
                            activityMenuOpen = true
                        },
                        // lesson-polish D5: a lesson's sort icon opens Sort activities for it.
                        onSortLesson: { index in
                            guard lessonTapsAllowed,
                                  let lessonId = Self.lessonID(at: index, in: AppState.shared.lessonsFor(programId: programId)) else { return }
                            navigator.push(.activitySort(programId: programId, lessonId: lessonId))
                        }
                    )
                }
                .scrollIndicators(.hidden)
                .pullDownRefresh { await reload() }
                // lesson-add-scroll-to-new (owner 2026-12-18): after Select adds a lesson, select its day and bring
                // its card into view — exactly what a DayChip tap does (D7/OQ-11).
                .onChange(of: addedLessonDay) { _, day in
                    guard let day else { return }
                    addedLessonDay = nil
                    activeDay = day
                    withAnimation { proxy.scrollTo(StudyProgramHomeScreen.lessonScrollID(day), anchor: .top) }
                }
            }
        }
        .background(Token.layoutBackground.ignoresSafeArea())
        // D11 (group-cover-image D2): the chosen row runs after the menu has finished hiding — the
        // overlay host keeps only the first presented overlay.
        .actionMenuPresentation(isPresented: coverMenuOpen, onDismiss: { coverMenuOpen = false },
                                onHidden: { runPendingCoverChoice() }) {
            ActionMenuOverlay(
                actions: coverMenuRows,
                onSelect: { item in
                    pendingCoverChoice = GroupDetailContainer.CoverChoice(label: item.label)
                    coverMenuOpen = false
                },
                onDone: { coverMenuOpen = false }
            )
        }
        // program-lesson-add-activity D4/D16: Add activity · Delete lesson; Done stays. The chosen row
        // runs once the menu has hidden, as the cover menu does.
        .actionMenuPresentation(isPresented: lessonMenuOpen, onDismiss: { closeLessonMenu() },
                                onHidden: { runPendingLessonChoice() }) {
            ActionMenuOverlay(
                actions: lessonMenuRows,
                onSelect: { item in
                    pendingLessonChoice = LessonMenuChoice(rawValue: item.label)
                    WatchLog.note("menu: lesson menu → \(item.label)")
                    closeLessonMenu()
                },
                onDone: { closeLessonMenu() },
                menuTitle: heldLessonId.flatMap { AppState.shared.lessons[$0] }.map {
                    Self.lessonMenuTitle(dayNumber: $0.position, title: $0.title)
                }
            )
        }
        // activity-slide-menu: Edit · Duplicate · Delete; the chosen row runs once the menu has hidden.
        .actionMenuPresentation(isPresented: activityMenuOpen, onDismiss: { closeActivityMenu() },
                                onHidden: { runPendingActivityChoice() }) {
            ActionMenuOverlay(
                actions: heldActivity.map { ActivitySlideMenu.rows(for: $0) } ?? [],
                onSelect: { item in
                    pendingActivityChoice = ActivitySlideMenu.Choice(rawValue: item.label)
                    closeActivityMenu()
                },
                onDone: { closeActivityMenu() },
                menuTitle: heldActivity?.title
            )
        }
        // activity-slide-menu: the delete confirmation — one destructive action, Cancel keeps it.
        .actionMenuPresentation(isPresented: activityDeleteConfirmOpen, onDismiss: { cancelActivityDelete() }) {
            let confirm = heldActivity.map { ActivitySlideMenu.deleteConfirm(for: $0) }
            ActionMenuOverlay(
                title: confirm?.title ?? ActivitySlideMenu.deleteConfirmTitle,
                message: confirm?.message ?? ActivitySlideMenu.deleteConfirmMessage,
                actions: [confirm?.action ?? ActivitySlideMenu.deleteConfirmAction],
                doneLabel: confirm?.cancelLabel ?? "Cancel",
                onSelect: { _ in confirmActivityDelete() },
                onDone: { cancelActivityDelete() }
            )
        }
        // D8/D16: the delete confirmation — one destructive action, Cancel keeps the lesson.
        .actionMenuPresentation(isPresented: deleteConfirmOpen, onDismiss: { cancelDelete() }) {
            ActionMenuOverlay(
                title: Self.deleteLessonConfirmTitle,
                message: Self.deleteLessonConfirmMessage,
                actions: [Self.deleteLessonConfirmAction],
                doneLabel: "Cancel",
                onSelect: { _ in confirmDelete() },
                onDone: { cancelDelete() }
            )
        }
        // The system picker — a modifier, not .sheet/.fullScreenCover; no permission prompt.
        .photosPicker(isPresented: $pickerOpen, selection: $pickedItem, matching: .images)
        .onChange(of: pickedItem) { _, item in
            guard let item else { return }
            pickedItem = nil
            Task { await openPicked(item) }
        }
        .coverViewerPresentation(url: viewerURL, sourceFrame: coverFrame.frame, accessibilityLabel: "Program cover", onClose: { viewerURL = nil })
        // D1, D48: the sheet a **+** opens; Select creates the lesson, Cancel creates nothing.
        .lessonThemeSheet(isPresented: themeFlow?.isOpen ?? false, generation: themeFlow?.openings ?? 0,
                          lessons: app.lessonsFor(programId: programId),
                          onSelect: { theme in Task { await themeFlow?.confirm(theme: theme) } },
                          onCancel: { themeFlow?.cancel() })
        .task { await reload() }
        .task(id: Self.imageURLs(mapped)) {
            if await UI2ImageLoader.seed(Self.imageURLs(mapped), context: "StudyProgramHomeContainer") { imagesSeeded += 1 }
        }
        // text-activity D26: canvas-kind rail slides render their document once and cache it under the slide's key.
        .task(id: mapped.lessonSlideImages.flatMap { $0 }) {
            for lesson in app.lessonsFor(programId: programId) {
                if await ActivityThumbnail.seed(lesson.activities, media: app.mediaMap,
                                                lessonTitle: lesson.title, day: lesson.position) { imagesSeeded += 1 }
            }
        }
        .task(id: mapped.enrollmentPhotoURLs) {
            if await CoverImageLoader.seedList(mapped.enrollmentPhotoURLs) { imagesSeeded += 1 }
        }
    }

    // MARK: - Load (D5)

    /// What a failed program load means for the page.
    enum LoadFailure: Equatable { case cancelled, signOut, gone, failed }

    static func loadFailure(for error: Error) -> LoadFailure {
        if GroupActions.isCancellation(error) { return .cancelled }
        if AuthStatusPolicy.shouldSignOut(after: error) { return .signOut }
        if let http = error as? APIHTTPError, http.status == 404 { return .gone }
        return .failed
    }

    /// D5: the program (every lesson page) and its enrollments, at once.
    @MainActor
    private func reload() async {
        async let enrollments: () = loadEnrollments()
        do {
            try await ProgramActions().loadProgram(id: programId)
            failed = false
        } catch {
            await handleProgramFailure(error)
        }
        _ = await enrollments
    }

    @MainActor
    private func handleProgramFailure(_ error: Error) async {
        switch Self.loadFailure(for: error) {
        case .cancelled:
            return
        case .signOut:
            await signOut()
        case .gone:
            // D5: forget it and go back to the list once the push has settled.
            ProgramActions().forgetProgram(id: programId)
            AppState.shared.recordError(error, context: "StudyProgramHomeContainer.loadProgram", surface: true,
                                        friendlyMessage: Self.goneMessage)
            try? await Task.sleep(for: Self.pushSettle)
            navigator.popTo(0)
        case .failed:
            failed = true
            AppState.shared.recordError(error, context: "StudyProgramHomeContainer.loadProgram", surface: false)
        }
    }

    /// D5/D16: a failure keeps the rest of the page and is recorded, console-only.
    @MainActor
    private func loadEnrollments() async {
        do {
            _ = try await ProgramActions().getProgramEnrollments(programId: programId, forceRefresh: true)
        } catch {
            switch Self.loadFailure(for: error) {
            case .cancelled: return
            case .signOut: await signOut()
            case .gone, .failed:
                AppState.shared.recordError(error, context: "StudyProgramHomeContainer.loadEnrollments", surface: false)
            }
        }
    }

    // MARK: - Cover (D11)

    private var coverOwner: CoverOwner { .program(programId) }

    private func handleCoverTap() {
        switch CoverOwner.coverTap(coverOwner.fields) {
        case .none: break
        case .picker:
            coverMenuRows = GroupDetailContainer.noCoverActions
            coverMenuOpen = true
        case .menu:
            coverMenuRows = GroupDetailContainer.coverActions
            coverMenuOpen = true
        }
    }

    private func runPendingCoverChoice() {
        guard let choice = pendingCoverChoice else { return }
        pendingCoverChoice = nil
        if let destination = Self.route(for: choice, owner: coverOwner) {
            navigator.push(destination)
            return
        }
        switch choice {
        case .change, .photos: pickerOpen = true
        case .view: viewerURL = coverOwner.fields.flatMap(CoverOwner.viewerURL)
        case .library, .backgrounds, .edit: break
        }
    }

    /// theme-backgrounds D9/D24: the page a cover choice pushes; nil for the choices handled in place.
    static func route(for choice: GroupDetailContainer.CoverChoice, owner: CoverOwner) -> UI2Destination? {
        switch choice {
        case .library: .chooseCoverFromLibrary(owner: owner)
        case .backgrounds: .chooseCoverFromLibrary(owner: owner, source: .backgrounds)
        case .edit: owner.destination(.stored)
        case .change, .photos, .view: nil
        }
    }

    /// Load the pick, make it upright and ≤ 2400px, then Edit cover. Dismissing the picker changes
    /// nothing; an unreadable pick surfaces a banner and stays here.
    @MainActor
    private func openPicked(_ item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = CoverImageRendering.uprightDownsampled(data) else {
                throw APIError.invalidResponse
            }
            navigator.push(coverOwner.destination(.newPick(image, takenAt: CaptureDate.read(from: data))))
        } catch {
            if GroupActions.isCancellation(error) { return }
            AppState.shared.recordError(error, context: "StudyProgramHomeContainer.openPicked", surface: true,
                                        friendlyMessage: "Couldn't open that photo")
        }
    }

    // MARK: - Lessons + (D9)

    /// D1: **+** opens the Lesson theme sheet; the lesson is created by its Select.
    private func openThemeSheet() {
        guard !addingLesson, AppState.shared.programs[programId] != nil else { return }
        if themeFlow == nil {
            themeFlow = ThemeSheetFlow(add: { theme in try await addLesson(theme: theme) },
                                       onFailure: { error, retry in surfaceAddFailure(error, retry: retry) })
        }
        themeFlow?.open()
    }

    /// D9: today's guarded add, now in `theme` (nil = none); the page reloads after it.
    @MainActor
    private func addLesson(theme: String?) async throws {
        guard !addingLesson, AppState.shared.programs[programId] != nil else { return }
        addingLesson = true
        defer { addingLesson = false }
        let lesson = try await ProgramActions().addLesson(programId: programId, theme: theme)
        await reload()
        // lesson-add-scroll-to-new: the reloaded page holds the new card; the scroll reader takes it from here.
        addedLessonDay = lesson.position
    }

    /// D47: a failed add shows the banner; its Retry re-posts with the same theme, the sheet staying closed.
    @MainActor
    private func surfaceAddFailure(_ error: Error, retry: @escaping () -> Void) {
        switch Self.loadFailure(for: error) {
        case .cancelled: return
        case .signOut: Task { await signOut() }
        case .gone, .failed:
            AppState.shared.recordError(error, context: "StudyProgramHomeContainer.addLesson", surface: true,
                                        friendlyMessage: Self.addLessonFailedMessage, retry: retry)
        }
    }

    // MARK: - Lesson menu (program-lesson-add-activity D4, D8, D15, D16)

    // MARK: - activity-slide-menu

    private func closeActivityMenu() {
        activityMenuOpen = false
        activityMenuHiding = true
    }

    private func runPendingActivityChoice() {
        activityMenuHiding = false
        guard let choice = pendingActivityChoice, let activity = heldActivity, let lessonId = heldActivityLessonId else {
            clearHeldActivity(); return
        }
        pendingActivityChoice = nil
        switch choice {
        case .edit:
            ActivityEntry.open(kind: activity.kind, activityId: activity.id, push: navigator.push)
            clearHeldActivity()
        case .duplicate:
            clearHeldActivity()
            Task { await duplicateActivity(activityKey: activity.activityKey, lessonId: lessonId) }
        case .delete:
            activityDeleteConfirmOpen = true
        }
    }

    private func clearHeldActivity() {
        heldActivity = nil
        heldActivityLessonId = nil
    }

    private func cancelActivityDelete() {
        activityDeleteConfirmOpen = false
        clearHeldActivity()
    }

    private func confirmActivityDelete() {
        let key = heldActivity?.activityKey
        let lessonId = heldActivityLessonId
        cancelActivityDelete()
        guard let key, let lessonId else { return }
        Task { await deleteActivity(activityKey: key, lessonId: lessonId) }
    }

    /// The leader asked for it, so a failure is the banner with a retry (/ios-error-surface); the page reloads either way.
    @MainActor
    private func duplicateActivity(activityKey: String, lessonId: String) async {
        do {
            try await ActivitySlideMenu.duplicate(activityKey: activityKey, lessonId: lessonId)
        } catch {
            if UI2ImageLoader.isCancellation(error) { return }
            AppState.shared.recordError(error, context: "StudyProgramHomeContainer.duplicateActivity", surface: true,
                                        friendlyMessage: ActivitySlideMenu.duplicateFailedMessage,
                                        retry: { Task { await duplicateActivity(activityKey: activityKey, lessonId: lessonId) } })
        }
        await reload()
    }

    @MainActor
    private func deleteActivity(activityKey: String, lessonId: String) async {
        do {
            try await ActivitySlideMenu.delete(activityKey: activityKey, lessonId: lessonId)
        } catch {
            if UI2ImageLoader.isCancellation(error) { return }
            AppState.shared.recordError(error, context: "StudyProgramHomeContainer.deleteActivity", surface: true,
                                        friendlyMessage: ActivitySlideMenu.deleteFailedMessage,
                                        retry: { Task { await deleteActivity(activityKey: activityKey, lessonId: lessonId) } })
        }
        await reload()
    }

    private func closeLessonMenu() {
        lessonMenuOpen = false
        lessonMenuHiding = true
    }

    private func runPendingLessonChoice() {
        lessonMenuHiding = false
        guard let choice = pendingLessonChoice else { heldLessonId = nil; return }
        pendingLessonChoice = nil
        switch choice {
        case .previewLesson:
            if let lesson = heldLessonId.flatMap({ AppState.shared.lessons[$0] }),
               let destination = Self.previewDestination(for: lesson) {
                navigator.push(destination)
            }
            heldLessonId = nil
        case .copyDesktopLink:
            // F14: the id is captured before the async copy, and again in its retry.
            let lessonId = heldLessonId
            heldLessonId = nil
            if let lessonId { Task { await copyDesktopLink(lessonId) } }
        case .addActivity:
            if let lessonId = heldLessonId { navigator.push(.activityNew(programId: programId, lessonId: lessonId)) }
            heldLessonId = nil
        case .editLesson:
            if let lessonId = heldLessonId { navigator.push(.editLessonTitle(programId: programId, lessonId: lessonId)) }
            heldLessonId = nil
        case .deleteLesson:
            deleteConfirmOpen = true
        }
    }

    /// D8: Cancel (button, scrim or swipe) keeps the lesson, sends nothing and clears the held id.
    private func cancelDelete() {
        deleteConfirmOpen = false
        heldLessonId = nil
    }

    private func confirmDelete() {
        let lessonId = heldLessonId
        cancelDelete()
        guard let lessonId else { return }
        Task { await deleteLesson(lessonId) }
    }

    /// D15: success is the server's `{ success: true }`; the page then reloads. A failure shows the
    /// banner and reloads too, so a row deleted elsewhere or a stale count corrects itself.
    @MainActor
    private func deleteLesson(_ lessonId: String) async {
        guard !deletingLesson else { return }
        deletingLesson = true
        defer { deletingLesson = false }
        do {
            try await ProgramActions().deleteLesson(programId: programId, lessonId: lessonId)
            await reload()
        } catch {
            switch Self.deleteFailure(for: error) {
            case .silent: return
            case .signOut: await signOut()
            case .banner:
                AppState.shared.recordError(error, context: "StudyProgramHomeContainer.deleteLesson", surface: true,
                                            friendlyMessage: Self.deleteLessonFailedMessage,
                                            retry: { Task { await deleteLesson(lessonId) } })
                await reload()
            }
        }
    }

    /// desktop-preview D10: C15 → pasteboard → "Link copied". A 401 signs out with no banner; any other failure
    /// surfaces "Couldn't copy the link" with Retry.
    @MainActor
    private func copyDesktopLink(_ lessonId: String) async {
        let actions = LessonPreviewActions(onUnauthorized: { await signOut() })
        await UI2LinkCopy.run(
            fetch: { try await actions.desktopLink(for: .lesson(id: lessonId)) },
            write: UI2LinkCopy.write,
            showToast: navigator.showToast,
            report: { error in
                AppState.shared.recordError(error, context: "StudyProgramHomeContainer.copyDesktopLink", surface: true,
                                            friendlyMessage: UI2LinkCopy.failedMessage,
                                            retry: { Task { await copyDesktopLink(lessonId) } })
            })
    }

    /// ui2-shell D27: a 401 ends the session; UI2Root then shows Login.
    @MainActor
    private func signOut() async {
        do { try await authManager.signOut() } catch {
            AppState.shared.recordError(error, context: "StudyProgramHomeContainer.signOut", surface: false)
        }
    }

    // MARK: - Pure helpers

    /// D4/D16: the chevron menu's choices, by row label.
    enum LessonMenuChoice: String {
        case previewLesson = "Preview lesson"
        case copyDesktopLink = "Copy desktop link"
        case addActivity = "Add activity"
        case editLesson = "Edit lesson"
        case deleteLesson = "Delete lesson"
    }

    /// D4/D16, lesson-polish D6: Add activity, Edit lesson, then Delete lesson unless it is the only lesson.
    /// member-preview D2, D33, P16: Preview lesson (eye) comes first when `lesson` has a draft or a published version.
    static func lessonMenuRows(lessonCount: Int, lesson: Lesson? = nil) -> [ActionMenuOverlay.ActionItem] {
        var rows: [ActionMenuOverlay.ActionItem] = []
        if let lesson, previewVersionId(of: lesson) != nil {
            rows.append(.init(glyph: "eye", label: LessonMenuChoice.previewLesson.rawValue))
            rows.append(.init(glyph: "copy", label: LessonMenuChoice.copyDesktopLink.rawValue))
        }
        rows.append(.init(glyph: "add-large-carbon", label: LessonMenuChoice.addActivity.rawValue))
        rows.append(.init(glyph: "edit", label: LessonMenuChoice.editLesson.rawValue))
        if lessonCount > 1 {
            rows.append(.init(glyph: "trash-2", label: LessonMenuChoice.deleteLesson.rawValue, tone: .destructive))
        }
        return rows
    }

    /// member-preview D2: the version a preview shows — the program draft, else the latest published one.
    static func previewVersionId(of lesson: Lesson) -> String? {
        lesson.draftVersionId ?? lesson.publishedVersionId
    }

    /// preview-hosting D3: Preview lesson always opens the web viewer (C1). Nil when the lesson has no version.
    static func previewDestination(for lesson: Lesson) -> UI2Destination? {
        guard previewVersionId(of: lesson) != nil else { return nil }
        return .lessonPreview(source: .lesson(id: lesson.id))
    }

    /// program-day-rail-sticky: the menu's title — "Day 15 · It is evident", or "Day 15" alone when
    /// the lesson has no title, so no dot hangs off the end.
    static func lessonMenuTitle(dayNumber: Int, title: String?) -> String {
        let name = (title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "Day \(dayNumber)" : "Day \(dayNumber) · \(name)"
    }

    /// D16: the id at a screen index — the screen's lesson arrays run in `dayNumber` order.
    static func lessonID(at index: Int, in lessons: [Lesson]) -> String? {
        let ordered = lessons.sorted { $0.position < $1.position }
        return ordered.indices.contains(index) ? ordered[index].id : nil
    }

    /// D39: the activity a rail slide stands for — the lesson's activities run in `position` order, as the slides do.
    @MainActor
    static func activity(at index: Int, inLesson lessonId: String) -> ActivitySummary? {
        let ordered = (AppState.shared.lessons[lessonId]?.activities ?? []).sorted { $0.position < $1.position }
        return ordered.indices.contains(index) ? ordered[index] : nil
    }

    /// D15: what a failed delete means — cancelled is silent, 401 signs out, anything else (a 404
    /// included) is the banner.
    enum DeleteFailure: Equatable { case silent, signOut, banner }

    static func deleteFailure(for error: Error) -> DeleteFailure {
        switch loadFailure(for: error) {
        case .cancelled: return .silent
        case .signOut: return .signOut
        case .gone, .failed: return .banner
        }
    }

    /// D10: the row label's edit page — nil for "Lessons"/unknown labels, or while the program has
    /// not loaded (nothing to edit yet).
    static func editDestination(programId: String, label: String, program: StudyProgram?) -> UI2Destination? {
        guard program != nil, let field = ProgramField(label: label) else { return nil }
        return .editProgramField(programId: programId, field: field)
    }

    /// D6: the full-size images the container seeds — the cover (≤1200px) and the lesson slides.
    /// The enrollment rows' group covers are list copies (cover-image-sizes, CoverImageLoader).
    static func imageURLs(_ state: StudyProgramHomeScreen.State) -> [String] {
        ([state.coverURL] + state.lessonSlideImages.flatMap { $0 }).filter { !$0.isEmpty }
    }

    /// Each image URL already in Ui2ImageCache, else "" (the component's empty look until it lands).
    @MainActor
    static func cachedImages(_ mapped: StudyProgramHomeScreen.State) -> StudyProgramHomeScreen.State {
        var s = mapped
        s.coverURL = MemberProfileContainer.cachedCoverURLs([mapped.coverURL]).first ?? ""
        s.lessonSlideImages = mapped.lessonSlideImages.map { MemberProfileContainer.cachedCoverURLs($0) }
        s.enrollmentPhotoURLs = CoverImageLoader.cachedListURLs(mapped.enrollmentPhotoURLs)
        return s
    }
}

/// A cover's last reported frame, read on demand and never observed — so reporting it re-renders nothing.
final class CoverFrameBox {
    var frame: CGRect?
}

// MARK: - The Lesson theme sheet's flow (lesson-theme-picker D1, D4, D47)

extension StudyProgramHomeContainer {
    /// Owns the sheet's part of the page: open, cancel, and Select — which closes at once, then creates once.
    @Observable
    @MainActor
    final class ThemeSheetFlow {
        private(set) var isOpen = false
        /// Counts openings, so each one builds its own sheet model (D41).
        private(set) var openings = 0
        @ObservationIgnored private var creating = false
        @ObservationIgnored private let add: (String?) async throws -> Void
        @ObservationIgnored private let onFailure: (Error, @escaping () -> Void) -> Void

        /// `add` creates the lesson in a theme id (nil = none); `onFailure` gets the error and a retry that re-posts it.
        init(add: @escaping (String?) async throws -> Void, onFailure: @escaping (Error, @escaping () -> Void) -> Void) {
            self.add = add
            self.onFailure = onFailure
        }

        func open() {
            openings += 1
            isOpen = true
        }

        func cancel() { isOpen = false }

        /// D4, D47: closes at once, then creates; a second call while one runs does nothing.
        func confirm(theme: String?) async {
            isOpen = false
            await create(theme)
        }

        private func create(_ theme: String?) async {
            guard !creating else { return }
            creating = true
            defer { creating = false }
            do {
                try await add(theme)
            } catch {
                onFailure(error) { [weak self] in Task { await self?.create(theme) } }
            }
        }
    }
}
