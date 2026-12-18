import SwiftUI

/// Where the Text tile sends the leader once the activity exists: swaps the picker for the editor in place.
@MainActor
protocol ActivityNewNavigating: AnyObject {
    func replace(with destination: UI2Destination)
    /// bible-verse-picker D2/D15: the Bible tile pushes Books, returning to this page's depth.
    func push(_ destination: UI2Destination)
    var depth: Int { get }
}

extension ActivityNewNavigating {
    func push(_ destination: UI2Destination) {}
    var depth: Int { 0 }
}

/// program-lesson-add-activity D10/D17, text-activity D15/D16/D39: the `.activityNew` destination — the
/// activity-type picker for one lesson. The Text tile creates a `text` activity on the lesson's draft and swaps to
/// the editor; the other tiles stay visible, dimmed and inert (`unavailableTypes`); a slide tap opens that activity
/// through `ActivityEntry`; back pops.
struct ActivityNewContainer: View {
    let programId: String
    let lessonId: String

    /// D15 (Bible verse is enabled by bible-verse-picker D15; Video by video-recorder D18; Poll by poll-activity D19f;
    /// Write by write-activity D4; YouTube by youtube-activity D9): none left — C-086 raw case names.
    static let unavailableTypes: [String] = []

    @Environment(\.ui2Navigator) private var navigator
    @State private var model: Model
    /// Bumped when a chip screenshot lands in the image cache, so the strip re-reads it.
    @State private var imagesSeeded = 0

    init(programId: String, lessonId: String) {
        self.programId = programId
        self.lessonId = lessonId
        _model = State(initialValue: Model(lessonId: lessonId))
    }

    var body: some View {
        let _ = imagesSeeded
        return ActivityNewScreen(
            state: ActivityNewMapper.state(lesson: AppState.shared.lessons[lessonId], media: AppState.shared.mediaMap,
                                           catalogue: AppState.shared.designCatalogue, pendingType: model.pendingType),
            onBack: { navigator.pop() },
            onSelect: { type in
                switch type {
                case .text: Task { await model.selectText() }
                case .poll: Task { await model.selectPoll() }
                case .write: Task { await model.selectWrite() }
                case .youtube: Task { await model.selectYouTube() }
                case .bibleVerse: model.selectBible()
                case .video: Task { await model.selectVideo() }
                default: return
                }
            },
            onSelectSlide: { id in openSlide(id) }
        )
        .ui2PushedPageFill()
        // The chips' screenshots, seeded as the editor seeds its own: rendered thumbnails for canvas kinds,
        // posters and stills otherwise. A seed re-renders the page through `imagesSeeded`.
        .task(id: chipImageKey) {
            let app = AppState.shared
            let activities = app.lessons[lessonId]?.activities ?? []
            let context = ActivityThumbnail.lessonContext(lessonId)
            var seeded = await ActivityThumbnail.seed(activities, media: app.mediaMap,
                                                      lessonTitle: context.title, day: context.day)
            if await UI2ImageLoader.seed(chipImageKey.filter { $0.hasPrefix("http") }, context: "ActivityNewContainer.chips") {
                seeded = true
            }
            if seeded { imagesSeeded += 1 }
        }
        // D2: Select returns the pick through the mailbox once the picker has popped.
        .onChange(of: model.pendingFlowId.flatMap { BiblePassagePick.shared.pending[$0] }) { _, pick in
            if pick != nil { Task { await model.receiveBiblePick() } }
        }
        .onAppear { model.navigator = LiveNavigator(navigator: navigator, current: .activityNew(programId: programId, lessonId: lessonId)) }
    }

    /// Changes whenever a chip's screenshot could.
    private var chipImageKey: [String] {
        ActivityNewMapper.state(lesson: AppState.shared.lessons[lessonId], media: AppState.shared.mediaMap,
                                catalogue: AppState.shared.designCatalogue).slideImages
    }

    /// D39: a slide tap opens that activity; the placeholder chip is the one being created and does nothing.
    private func openSlide(_ id: String) {
        guard let activity = AppState.shared.lessons[lessonId]?.activities.first(where: { $0.id == id }) else { return }
        ActivityEntry.open(kind: activity.kind, activityId: activity.id, push: navigator.push)
    }

    /// The live seam: `UI2Navigator.replaceTop` needs the page being replaced.
    @MainActor
    private final class LiveNavigator: ActivityNewNavigating {
        let navigator: UI2Navigator
        let current: UI2Destination

        init(navigator: UI2Navigator, current: UI2Destination) {
            self.navigator = navigator
            self.current = current
        }

        func replace(with destination: UI2Destination) { navigator.replaceTop(current, destination) }
        func push(_ destination: UI2Destination) { navigator.push(destination) }
        var depth: Int { navigator.depth() }
    }

    // MARK: - Starter document

    /// D16: the new Text activity's document — an empty canvas on a generated blob gradient
    /// (text-activity-v2 D3/D5), a share chrome, and 02 §2's fallback. `title` is the fallback's title.
    static func textDocument(title: String) -> ActivityDocument {
        var rng = SystemRandomNumberGenerator()
        return textDocument(title: title, palette: nil, rng: &rng)
    }

    /// The starter with an injectable palette (nil = a random curated one) and RNG, so tests are deterministic.
    static func textDocument<R: RandomNumberGenerator>(title: String, palette: [String]?, rng: inout R) -> ActivityDocument {
        let gradient = ActivityBackgroundGenerator.make(
            palette: palette ?? ActivityBackgroundGenerator.randomPalette(rng: &rng), rng: &rng)
        return ActivityDocument(raw: .object([
            "schemaVersion": .number(1),
            "kind": .string("text"),
            "background": .object(["color": .string(gradient.base), "gradient": gradient.jsonValue]),
            "content": .object([
                "type": .string("canvas"),
                "verticalAnchor": .string("center"),
                "objects": .array([])
            ]),
            "actions": .array([]),
            "chrome": .object(["topAction": .string("share")]),
            "fallback": .object(["title": .string(title), "body": .string(ActivityDocument.fallbackBody)])
        ]))
    }

    /// poll-activity D8, D9: the new Poll's document — the empty poll (responses required, results shown, one
    /// answer) on the base colour of a generated gradient, the colour logic `textDocument` uses.
    static func pollDocument() -> ActivityDocument {
        var rng = SystemRandomNumberGenerator()
        let gradient = ActivityBackgroundGenerator.make(palette: ActivityBackgroundGenerator.randomPalette(rng: &rng), rng: &rng)
        return .poll(.empty, background: gradient.base)
    }

    /// write-activity D8: the new Write's document — the empty write (an answer required) on the base colour of a
    /// generated gradient, picked as `pollDocument` picks it; the write page ignores it.
    static func writeDocument() -> ActivityDocument {
        var rng = SystemRandomNumberGenerator()
        let gradient = ActivityBackgroundGenerator.make(palette: ActivityBackgroundGenerator.randomPalette(rng: &rng), rng: &rng)
        return .write(.empty, background: gradient.base)
    }

    /// youtube-activity D11: the new YouTube's document — the empty video on the default background.
    static func youtubeDocument() -> ActivityDocument {
        .youtube(videoId: "", startSeconds: nil, previous: nil, background: ActivityBackground.default.color, videoTitle: "")
    }

    // MARK: - Model

    /// The two calls the Text tile makes, as a seam: the live ones go through `ActivityActions`.
    struct Actions {
        /// The lesson's draft version id, loading the draft first when it is not in state.
        var draftVersionId: @MainActor (_ lessonId: String) async throws -> String
        /// D46: reloads the lesson's draft from the server and returns its id (a cached one was frozen).
        var reloadDraftVersionId: @MainActor (_ lessonId: String) async throws -> String = { _ in throw MissingDraft() }
        /// `POST /api/lesson-versions/:id/activities` → the created activity's id.
        var create: @MainActor (_ versionId: String, _ kind: String, _ title: String, _ document: ActivityDocument) async throws -> String
        /// text-activity-v2 D37: `PATCH /api/lesson-versions/:id/activities/order` — the draft's activities in this order.
        var reorder: @MainActor (_ versionId: String, _ activityIds: [String]) async throws -> Void = { _, _ in }
        /// bible-verse-picker D14: `PUT /api/content-activities/:id` - a changed passage replaces the original, last.
        var update: @MainActor (_ activityId: String, _ title: String?, _ document: ActivityDocument) async throws -> Void = { _, _, _ in }
        /// lesson-theme-picker D6, D40: the lesson's theme for the version a page is posted to; unthemed by default.
        var themeContext: @MainActor (_ lessonId: String, _ versionId: String) async -> LessonThemeCreation.Context = { _, _ in .unthemed }
        /// calendar-lesson-edit D16: the one version these Actions create in, when the editor is pinned; nil = the lesson's draft.
        var pinnedVersionId: String?

        static var live: Actions {
            Actions(
                draftVersionId: { lessonId in
                    // The program read names the draft without loading it; a draft not in state is loaded first, so
                    // the created activity's version is known (the rail refreshes and the editor opens from cache).
                    if let id = AppState.shared.draftVersionId(forLesson: lessonId), AppState.shared.lessonVersions[id] != nil {
                        return id
                    }
                    try await ActivityActions().loadDraft(lessonId: lessonId)
                    guard let id = AppState.shared.draftVersionId(forLesson: lessonId) else { throw MissingDraft() }
                    return id
                },
                reloadDraftVersionId: { lessonId in
                    try await ActivityActions().loadDraft(lessonId: lessonId)
                    guard let id = AppState.shared.draftVersionId(forLesson: lessonId) else { throw MissingDraft() }
                    return id
                },
                create: { versionId, kind, title, document in
                    try await ActivityActions().create(versionId: versionId, kind: kind, title: title, document: document).id
                },
                reorder: { versionId, ids in
                    try await ActivityActions().reorder(versionId: versionId, activityIds: ids)
                },
                update: { id, title, document in
                    try await ActivityActions().save(activityId: id, title: title, document: document)
                },
                themeContext: LessonThemeCreation.context)
        }

        /// D16: the live calls with the version fixed — `draftVersionId` answers the pin at once and the reload reads
        /// that version, so neither asks for (or reads) the lesson's draft; create, reorder and update are the live ones.
        static func pinned(to versionId: String) -> Actions {
            var actions = Actions.live
            actions.draftVersionId = { _ in versionId }
            actions.reloadDraftVersionId = { _ in
                try await ActivityActions().loadVersion(id: versionId)
                return versionId
            }
            actions.pinnedVersionId = versionId
            return actions
        }
    }

    private struct MissingDraft: Error {}

    /// The Text tile's state: whether its request is in flight, and what to do with the result.
    @MainActor
    @Observable
    final class Model {
        static let textTitle = "Text"
        static let pollTitle = "Poll"
        static let writeTitle = "Write"
        static let youtubeTitle = "YouTube"

        let lessonId: String
        private let actions: Actions
        var navigator: ActivityNewNavigating?
        private let report: @MainActor (Error) -> Void
        /// D14: the Bible save's failure, with the Retry the banner offers.
        private let reportBible: @MainActor (Error, @escaping () -> Void) -> Void

        private(set) var isCreating = false
        private var isCreatingPoll = false
        /// write-activity D21: set for the whole Write create, so a double tap makes one activity.
        private var isCreatingWrite = false
        /// youtube-activity D9: set for the whole YouTube create, so a double tap makes one activity.
        private var isCreatingYouTube = false
        private var isCreatingBible = false
        private var isOpeningVideo = false
        /// The open picker's flow id, until its pick arrives (D2).
        private(set) var pendingFlowId: UUID?
        /// D37: the activity the new one follows (the editor's grid sets it); nil = last, the New Activity page's
        /// placeholder slot.
        var afterActivityId: String?
        /// A stopped Bible save, for Retry to resume (D14); the pick re-plans it onto a reloaded draft (D46).
        private var stopped: (pick: BiblePick, plan: BibleSave.Plan, failure: BibleSave.Failure)?
        /// text-activity-v2 D27: set by the editor's in-place grid — the created activity opens there
        /// instead of replacing the page.
        var onCreated: ((String) -> Void)?

        /// C-086 `pendingType`: the tile whose request is in flight; "" = interactive.
        var pendingType: String {
            if isCreatingBible { return ActivityTypeGrid.ActivityType.bibleVerse.rawValue }
            if isOpeningVideo { return ActivityTypeGrid.ActivityType.video.rawValue }
            if isCreatingPoll { return ActivityTypeGrid.ActivityType.poll.rawValue }
            if isCreatingWrite { return ActivityTypeGrid.ActivityType.write.rawValue }
            if isCreatingYouTube { return ActivityTypeGrid.ActivityType.youtube.rawValue }
            return isCreating ? ActivityTypeGrid.ActivityType.text.rawValue : ""
        }

        init(lessonId: String, actions: Actions = .live, navigator: ActivityNewNavigating? = nil,
             report: @escaping @MainActor (Error) -> Void = Model.surface,
             reportBible: @escaping @MainActor (Error, @escaping () -> Void) -> Void = Model.surfaceBible) {
            self.lessonId = lessonId
            self.actions = actions
            self.navigator = navigator
            self.report = report
            self.reportBible = reportBible
        }

        /// D16: create the activity at once, titled "Text", then swap to its editor. A second tap while the
        /// request is in flight is ignored; a failure surfaces the banner and leaves the tile enabled.
        func selectText() async {
            guard !isCreating, !isCreatingPoll, !isCreatingWrite, !isCreatingYouTube else { return }
            isCreating = true
            defer { isCreating = false }
            await create(kind: "text", title: Self.textTitle, document: ActivityNewContainer.textDocument(title: Self.textTitle))
        }

        /// poll-activity D8: the same, for the Poll tile — kind `poll`, titled "Poll", the empty poll document.
        func selectPoll() async {
            guard !isCreating, !isCreatingPoll, !isCreatingWrite, !isCreatingYouTube else { return }
            isCreatingPoll = true
            defer { isCreatingPoll = false }
            await create(kind: "poll", title: Self.pollTitle, document: ActivityNewContainer.pollDocument())
        }

        /// write-activity D4, D8, D21: the same, for the Write tile — kind `write`, titled "Write", the empty write
        /// document; the editor opens on it straight away.
        func selectWrite() async {
            guard !isCreating, !isCreatingPoll, !isCreatingWrite, !isCreatingYouTube else { return }
            isCreatingWrite = true
            defer { isCreatingWrite = false }
            await create(kind: "write", title: Self.writeTitle, document: ActivityNewContainer.writeDocument())
        }

        /// youtube-activity D9, D11: the same, for the YouTube tile — kind `youtube`, titled "YouTube", the empty
        /// document; `youtube-editor` opens on it straight away.
        func selectYouTube() async {
            guard !isCreating, !isCreatingPoll, !isCreatingWrite, !isCreatingYouTube else { return }
            isCreatingYouTube = true
            defer { isCreatingYouTube = false }
            await create(kind: "youtube", title: Self.youtubeTitle, document: ActivityNewContainer.youtubeDocument())
        }

        /// Posts the activity on the draft (reloading a frozen one once), then opens it; a failure surfaces the banner.
        private func create(kind: String, title: String, document: ActivityDocument) async {
            do {
                let versionId = try await actions.draftVersionId(lessonId)
                let id: String
                do {
                    let themed = await actions.themeContext(lessonId, versionId).themed(document, kind: kind)
                    id = try await actions.create(versionId, kind, title, themed)
                } catch ActivityActionsError.notDraft {
                    // D46: the cached draft was frozen by a publish made elsewhere; reload it and post once more.
                    let fresh = try await actions.reloadDraftVersionId(lessonId)
                    let themed = await actions.themeContext(lessonId, fresh).themed(document, kind: kind)
                    id = try await actions.create(fresh, kind, title, themed)
                }
                // activity-preview-edit D26: the editor opens a text just created in Edit, so it is noted first.
                if kind == "text" { NewTextActivity.shared.note(id) }
                if let onCreated {
                    onCreated(id)
                } else {
                    navigator?.replace(with: .activitiesEditor(activityId: id))
                    // Owner 2026-12-03: a new poll opens straight in `poll-editor`; Back lands on its poll page.
                    if kind == "poll" { navigator?.push(.pollEditor(activityId: id)) }
                    // write-activity D4: a new write opens straight in `write-editor`; Back lands on its write page.
                    if kind == "write" { navigator?.push(.writeEditor(activityId: id)) }
                    // youtube-activity D9: a new YouTube opens straight in `youtube-editor`; Back lands on its page.
                    if kind == "youtube" { navigator?.push(.youtubeEditor(activityId: id)) }
                }
            } catch {
                if UI2ImageLoader.isCancellation(error) { return }
                report(error)
            }
        }

        // MARK: Video tile (video-recorder D18)

        /// Swaps to the editor on the inline recorder, over the lesson's draft. Nothing is created here: the
        /// upload controller creates the activity once the video exists.
        func selectVideo() async {
            guard !isOpeningVideo, !isCreating, !isCreatingBible, !isCreatingWrite, !isCreatingYouTube else { return }
            isOpeningVideo = true
            defer { isOpeningVideo = false }
            do {
                let versionId = try await actions.draftVersionId(lessonId)
                navigator?.replace(with: .lessonVideo(lessonId: lessonId, versionId: versionId))
            } catch {
                if UI2ImageLoader.isCancellation(error) { return }
                report(error)
            }
        }

        // MARK: Bible tile (bible-verse-picker D14, D15)

        /// D15: opens Books for a new activity in this lesson; Back from there creates nothing and leaves the tile
        /// working — Books' Back ends the flow, so a pending id whose flow is gone with no pick waiting is stale.
        func selectBible() {
            let app = AppState.shared
            if let id = pendingFlowId, app.biblePickFlows[id] == nil, BiblePassagePick.shared.pending[id] == nil {
                pendingFlowId = nil
            }
            guard let navigator, pendingFlowId == nil, !isCreatingBible, !isCreatingWrite, !isCreatingYouTube else { return }
            let used = (actions.pinnedVersionId ?? app.draftVersionId(forLesson: lessonId))
                .map { BibleScripture.used(in: app.activities(forVersion: $0)) } ?? []
            let flowId = UUID()
            app.biblePickFlows[flowId] = BiblePickFlow(
                caller: .newActivity(lessonId: lessonId, afterActivityId: afterActivityId),
                returnDepth: navigator.depth, used: used, initial: nil)
            pendingFlowId = flowId
            navigator.push(.bibleBooks(flowId: flowId))
        }

        /// D2: takes the pick Select delivered and saves it.
        func receiveBiblePick() async {
            guard let flowId = pendingFlowId, let pick = BiblePassagePick.shared.take(for: flowId) else { return }
            pendingFlowId = nil
            await createBible(pick: pick)
        }

        /// D29: POST the pick as one activity, place it after the insert point, then open it.
        /// Select never waits on this (D25); a failure stops with a Retry.
        func createBible(pick: BiblePick) async {
            guard !isCreatingBible else { return }
            isCreatingBible = true
            defer { isCreatingBible = false }
            do {
                let versionId = try await actions.draftVersionId(lessonId)
                await runBible(pick: pick, plan: await planBible(pick, version: versionId), from: 0, created: [])
            } catch {
                if UI2ImageLoader.isCancellation(error) { return }
                report(error)
            }
        }

        /// Retry - resumes from the failed request, never re-POSTing the created activity.
        func retryBible() async {
            guard let stopped, !isCreatingBible else { return }
            isCreatingBible = true
            defer { isCreatingBible = false }
            await runBible(pick: stopped.pick, plan: stopped.plan, from: stopped.failure.step,
                           created: stopped.failure.created)
        }

        /// The pick's save onto `version`, placed after the insert point among that version's activities.
        private func planBible(_ pick: BiblePick, version: String) async -> BibleSave.Plan {
            let existing = AppState.shared.activities(forVersion: version).map(\.id)
            let context = await actions.themeContext(lessonId, version)
            return BibleSave.plan(new: pick, version: version, existing: existing, after: afterActivityId, context: context)
        }

        private func runBible(pick: BiblePick, plan: BibleSave.Plan, from step: Int, created: [String]) async {
            var plan = plan
            var outcome = await BibleSave.run(plan, actions: actions, from: step, created: created)
            // D46 (as the Text tile): the cached draft was frozen by a publish made elsewhere before the POST
            // landed; reload it, re-plan onto the fresh draft and post once more.
            if case .failure(let failure) = outcome, failure.created.isEmpty, Self.isNotDraft(failure.underlying) {
                do {
                    let fresh = try await actions.reloadDraftVersionId(lessonId)
                    plan = await planBible(pick, version: fresh)
                    outcome = await BibleSave.run(plan, actions: actions, from: 0, created: [])
                } catch {
                    stopped = (pick, plan, failure)
                    if UI2ImageLoader.isCancellation(error) { return }
                    reportBible(error) { [weak self] in Task { await self?.retryBible() } }
                    return
                }
            }
            switch outcome {
            case .success(let ids):
                stopped = nil
                guard let first = ids.first else { return }
                if let onCreated { onCreated(first) } else { navigator?.replace(with: .activitiesEditor(activityId: first)) }
            case .failure(let failure):
                stopped = (pick, plan, failure)
                if UI2ImageLoader.isCancellation(failure.underlying) { return }
                reportBible(failure.underlying) { [weak self] in Task { await self?.retryBible() } }
            }
        }

        /// D46: a 409 `NOT_DRAFT` — the version the request named is no longer the lesson's draft.
        static func isNotDraft(_ error: Error) -> Bool {
            (error as? ActivityActionsError) == .notDraft
        }

        /// The Bible save's banner, with the Retry that resumes it.
        static func surfaceBible(_ error: Error, retry: @escaping () -> Void) {
            AppState.shared.recordError(error, context: "ActivityNewContainer.createBible", surface: true,
                                        friendlyMessage: "Couldn't add the passage", retry: retry)
        }

        /// The error-banner channel (/ios-error-surface): a failed create is the leader's to retry by tapping again.
        static func surface(_ error: Error) {
            AppState.shared.recordError(error, context: "ActivityNewContainer.selectText", surface: true,
                                        friendlyMessage: "Couldn't add activity")
        }
    }
}

/// The picker's strip: the lesson's activities by `position`, then one placeholder chip, active (D17).
enum ActivityNewMapper {
    static let placeholderID = "placeholder"
    static let placeholderLabel = "New activity"

    static func state(lesson: Lesson?, media: [String: MediaMapEntry] = [:], catalogue: DesignCatalogue,
                      pendingType: String = "") -> ActivityNewScreen.State {
        let activities = (lesson?.activities ?? []).sorted { $0.position < $1.position }
        return ActivityNewScreen.State(
            slideIDs: activities.map(\.id) + [placeholderID],
            slideLabels: activities.map(\.title) + [placeholderLabel],
            // The existing chips show their screenshots, by the program-home rail's rule; the placeholder has none.
            slideImages: activities.map {
                StudyProgramHomeMapper.slideImage($0, media: media, lessonTitle: lesson?.title, day: lesson?.position, in: catalogue)
            } + [""],
            activeID: placeholderID,
            pendingType: pendingType,
            unavailableTypes: ActivityNewContainer.unavailableTypes,
            createFailed: false
        )
    }
}
