//
//  AppState.swift
//  MakeReady
//
//  Central @Observable store holding all normalized app data.
//  Provides fine-grained reactivity - only views accessing changed properties re-render.
//
//  Architecture:
//  - Entity stores hold normalized data (programs, groups, enrollments, etc.)
//  - Relationship indexes map parent→child relationships
//  - Loading states track per-entity and per-list loading status
//  - Persistence layer saves/loads from disk for instant UI on app launch
//

import Foundation

/// A recorded, user-relevant failure. Top-level (not nested in AppState)
/// so the type itself carries no actor isolation.
/// Rendering these is a deliberate no-op until the error-surface UI is
/// approved (Decision Point A) — recording happens now so failures stop
/// vanishing into logs.
/// How a surfaced message reads to the user. The banner styles itself from
/// this — `.error` is the historical (and default) behavior, so every existing
/// `recordError` call site is unchanged.
enum AppMessageKind {
    /// Something failed. Red, warning glyph.
    case error
    /// Nothing failed — the app is stating a fact the user needs
    /// ("All lessons in this study are already scheduled"). Emerald-700 in the 2.0 banner (owner 2026-10-29),
    /// no retry: there is nothing to re-run.
    case notice
    /// Nothing failed, but the user should know before going on (owner 2026-10-30: a schedule
    /// that overlaps the group's lessons). Amber-700 in the 2.0 banner, no retry.
    case warning
}

struct AppError: Identifiable {
    let id = UUID()
    /// Where the failure happened, e.g. "GroupActions.loadGroups"
    let context: String
    /// Human-readable description (error.localizedDescription)
    let message: String
    let occurredAt = Date()
    /// Styling/semantics for the banner. Defaults to `.error` so existing
    /// call sites keep their behavior.
    var kind: AppMessageKind = .error
    /// Whether this error shows the top error banner (Decision Point A:
    /// user-INITIATED failures surface; background refreshes stay
    /// console-only — the cache-first contract means users are looking at
    /// valid cached content when a silent refresh fails).
    var surface: Bool = false
    /// Optional retry for surfaced errors — when set, the banner shows a
    /// retry button that re-runs the failed operation. Only pass closures
    /// that are safe to re-run.
    var retry: (() -> Void)? = nil
}

/// Central observable state store for the entire app.
/// Uses @Observable for fine-grained reactivity (iOS 17+).
/// Main-actor isolated: every read and mutation happens on the main thread,
/// enforced by the compiler. Background work (uploads, encoding) must hop
/// via `await MainActor.run` / `Task { @MainActor in }` to touch state.
@MainActor
@Observable
final class AppState {

    // MARK: - Singleton

    /// Shared instance - use this throughout the app.
    /// Writable so the capture test target can replace with a fresh instance.
    static var shared = AppState()

    // MARK: - Entity Stores

    /// Study programs
    let programs = EntityStore<StudyProgram>()

    /// User groups
    let groups = EntityStore<UserGroup>()

    /// Enrollments (with study program details)
    let enrollments = EntityStore<EnrollmentWithProgram>()

    /// Videos in user's library
    let videos = EntityStore<Video>()

    /// The Library's video rows (D27). Which ones show, and in what order, is `videoLibraryWindow`.
    let libraryVideos = EntityStore<VideoSummary>()

    /// The ordered ids of the loaded Library video pages and the cursor of the next (D20).
    var videoLibraryWindow = VideoLibraryWindow()

    /// Group posts
    let posts = EntityStore<GroupPost>()

    /// Group members
    let members = EntityStore<GroupMember>()

    /// Lessons (loaded per-program)
    let lessons = EntityStore<Lesson>()

    /// Content activities (within lesson versions), loaded by `ActivityActions`. Read them per
    /// version through `activities(forVersion:)`.
    let activities = EntityStore<ContentActivity>()

    /// Lesson versions (drafts and published) the leader has opened.
    let lessonVersions = EntityStore<LessonVersion>()

    /// The media a loaded document names, keyed by media id (§Contract `MediaMap`); merged on every
    /// load and save, cleared with the session.
    var mediaMap: [String: MediaMapEntry] = [:]

    /// cover-designs D11: the licensed starter photos from the MakeReady media library, keyed by stock id
    /// (`GET /api/media/stock`); a photo design names its starter by stock id. Cleared with the session.
    var stockPhotos: [String: StockPhoto] = [:]
    /// Version id -> the owning lesson's theme id, from each version read (lesson-theme-picker D40). A
    /// version of an unthemed lesson has no key. Session-only: every editor open reads the version again.
    var versionLessonThemes: [String: String] = [:]

    /// The theme id of a lesson as the editor sees it: the loaded version's recorded theme, else the lesson's
    /// own from `lessons`, else nil (lesson-theme-picker D40: a calendar open has the version, not the lesson).
    func lessonThemeId(forLesson lessonId: String, versionId: String?) -> String? {
        if let versionId, let theme = versionLessonThemes[versionId] { return theme }
        return lessons[lessonId]?.theme
    }

    /// line-art-editing D27: the line-art library (`GET /api/line-art`), server order. Memory only — never
    /// persisted — loaded by `LineArtActions.loadLibrary()` and cleared with the session.
    var lineArt: [LineArtDrawing] = []

    /// member-preview D10, D11, D36: the served design catalogue (`GET /api/design-catalogue`) the editor's pickers
    /// and renderers and the native viewer read. Starts as the built-in catalogue (the offline and first-launch
    /// fallback); `DesignCatalogueActions.load()` puts the disk copy, then the served one, in its place.
    var designCatalogue: DesignCatalogue = .builtIn

    /// Scheduled lessons: the per-enrollment, dated lessons, each pointing at the lesson version its
    /// group reads. Their activities are the version's rail summaries, written by
    /// `EnrollmentActions.getEnrollmentDetails`.
    let scheduledLessons = EntityStore<ScheduledLesson>()

    /// Program enrollments (enrollments viewed from program perspective, includes group details)
    let programEnrollments = EntityStore<ProgramEnrollment>()

    /// Lesson templates
    let templates = EntityStore<LessonTemplate>()

    /// Media library items
    let mediaLibrary = EntityStore<MediaLibraryItem>()

    /// theme-backgrounds D24: MakeReady's Backgrounds collection and its server order. Written only by
    /// `MediaActions.loadBackgrounds()`, never upserted into `mediaLibrary` (whose page-1 swap would
    /// drop them) and never persisted.
    let backgrounds = EntityStore<MediaLibraryItem>()
    var backgroundIds: [String] = []

    /// The leader's notes (`GET /api/notes`). In memory it holds every loaded note; the disk snapshot
    /// keeps only the 200 most recently updated (notes D26).
    let studyNotes = EntityStore<StudyNote>()

    /// Organization ID (needed for media library API). Mirrors the first
    /// entry of `userOrganizations` for callers that only need the primary org.
    var organizationId: String?

    /// Home dashboard analytics cache (ui2-shell D20)
    var dashboard = DashboardSnapshot()

    // MARK: ui2-members-browse — member stores (D21: in memory only)
    // Personal data: `PersistedState` never encodes these, they are cache-first within the
    // session only, and `clearInMemory()` empties them on sign-out and environment switch.

    /// T10: the last Members directory load per org — the list, the query it answered, and the
    /// caller's D15 scope.
    var orgMembersByOrgId: [String: OrgMemberDirectory] = [:]

    /// T10: `GET /api/members/:id` payloads. Identity → an EntityStore. Not `members`
    /// (`EntityStore<GroupMember>`) and not `memberDirectory` (an unrelated Group flag).
    let memberDetails = EntityStore<MemberDetail>()

    /// Voice memos (D39): the list rows, disk-persisted through `PersistedState` (newest 200).
    let voiceMemos = EntityStore<VoiceMemoSummary>()

    /// Voice memo details (D39): memory only — the presigned `url` and the transcript expire or are heavy.
    let voiceMemoDetails = EntityStore<VoiceMemo>()

    /// The one upload queue, for the signed-in user and the current environment (D37). Built on
    /// sign-in; `clearInMemory()` cancels and releases it on sign-out and environment switch,
    /// and the files stay.
    var memoUploads: MemoUploadController?

    /// The video upload queue (video-recorder D12): built on sign-in like `memoUploads`, and its
    /// pending items merge into the Library as local rows.
    var videoUploads: VideoUploadController?

    /// Saves from the video recorder until `videoUploads` has them; built and released with it.
    var videoSaves: VideoSaver?

    /// `GET /api/members/:id/groups`, by member id.
    var memberGroupsById: [String: [MemberGroupItem]] = [:]

    /// `GET /api/members/:id/engagement`, by member id.
    var memberEngagementById: [String: MemberEngagement] = [:]

    /// `GET /api/home/days?memberId=` — the member page's D12 rail, by member id.
    var memberDaysById: [String: [HomeDay]] = [:]

    // MARK: calendar-home — the calendar window (D9: in memory only)

    /// `GET /api/calendar/events`: the last loaded window, kept while a refresh fails. nil until the
    /// first load lands; emptied by `clearInMemory()`.
    var calendarWindow: CalendarWindow?

    // MARK: master-search — the search domain (D26: in memory only)
    // `PersistedState` never encodes these and `clearInMemory()` empties them. Recents and results
    // are ordered arrays de-duplicated by `SearchItem.key`: a ranked list has no key to re-sort by.

    /// C2: recently opened results, newest first. Survives leaving the tab; refreshed on open.
    var searchRecents: [SearchItem] = []
    /// C1: the ranked rows for the query being typed. Cleared when the query goes.
    var searchResults: [SearchItem] = []
    var searchNextCursor: String?
    /// The trimmed query `searchResults` answers; nil until a response for the current query lands (D41).
    var searchAnsweredQuery: String?
    /// Moves whenever `searchResults` is replaced rather than extended: a first page landed, or the
    /// query was cancelled. The list starts over from its first row on each (agent walk round 3).
    var searchResultsGeneration = 0
    /// C5: the chips' options.
    var searchFilterOptions: SearchFilterOptions?
    /// The picks `searchRecents` was loaded with: a visit that filtered them must not leave a filtered
    /// list under at-rest chips on the next visit (D26).
    var searchRecentsFilters = SearchFilters()
    /// `SearchItem.key`s whose C4 has not settled; C2 merges skip them (D42).
    var searchPendingRemovals: Set<String> = []

    /// Request tokens (D42): a load applies its response only while its token is still current.
    @ObservationIgnored var searchRequestToken = UUID()
    @ObservationIgnored var searchRecentsToken = UUID()
    /// The token whose next page is in flight; a page is in flight while this equals `searchRequestToken`.
    @ObservationIgnored var searchNextPageToken: UUID?

    /// D42: drop every recent and result `isStale` matches (a deleted group, program or media item).
    func dropSearchItems(where isStale: (SearchItem) -> Bool) {
        searchRecents.removeAll(where: isStale)
        searchResults.removeAll(where: isStale)
    }

    // MARK: invites D22 — personal data, memory only (the UI2 D21/T14 exception)
    let invitations = EntityStore<InvitationFeedItem>()
    var invitationDetails: [String: InvitationDetail] = [:]
    var invitationFeedWindow: InvitationFeedWindow?
    var invitationFilters: InvitationFilters?
    var invitationFeedIsStale = true
    var invitationDetailsStale: Set<String> = []
    /// The latest requested query can differ from the last successfully loaded window.
    var invitationFeedQuery: InvitationQuery?
    var invitationFeedOperation: UUID?
    var invitationDetailOperations: [String: UUID] = [:]
    var invitationMutationOperations: [String: UUID] = [:]
    var invitationPendingRequestOperations: [String: UUID] = [:]
    var invitationRevision = UUID()
    var invitationUnauthorizedGeneration: Int?

    // MARK: ui2-groups-browse — group page stores (T14: in memory only)
    // `PersistedState` never encodes these; `clearInMemory()` empties them on sign-out and
    // environment switch.

    /// `GET /api/groups/:id/next-study`, by group id. A 204 (no lesson ahead) REMOVES the key.
    var nextStudyByGroupId: [String: NextStudy] = [:]

    /// `GET /api/groups/:id/history?limit=5` — the Timeline's latest events, by group id (D15).
    var historyByGroupId: [String: [GroupHistoryEvent]] = [:]

    /// `GET /api/home/days?groupId=` — the group page's rail series (D12), by group id.
    var groupDaysByGroupId: [String: [HomeDay]] = [:]

    /// D21's two single-metric analytics series, by group id (rail lines + chart).
    var groupChartByGroupId: [String: GroupChart] = [:]

    /// D3: `GET /api/organizations/my/organizations` for every role — the Groups Orgs chip.
    /// Separate from `userOrganizations`, which the shell's org scoping owns.
    var myOrganizations: [OrganizationData] = []

    /// D22: true once the Groups section's groups load succeeded this session — until then an
    /// empty list draws no line. Lives here (not in the container) so the shell's static
    /// pull-to-refresh (`GroupsHomeContainer.refresh`) sets it too.
    var groupsListLoaded = false

    /// ui2-programs D4: the Programs section's list load — succeeded this session (until then an
    /// empty list shows skeletons, not "No programs yet"), and whether the last one failed (with
    /// nothing cached, the inline Retry). Here, not in the container, so the shell's static
    /// pull-to-refresh (`StudyProgramsContainer.refresh`) sets them too.
    var programsListLoaded = false
    var programsListFailed = false

    /// All organizations the user belongs to. Drives the per-org buttons in
    /// UserMenu and the Org Home page. Loaded by `loadOrganization()`. Today
    /// the server only exposes the org the user owns; when multi-org listing
    /// is added server-side, this array grows without UI changes.
    var userOrganizations: [OrganizationData] = []

    /// Total media count from server (for pagination)
    var mediaLibraryTotal: Int = 0

    /// Keyset cursor for the next media library page (media plan M1.5).
    /// In-memory only — never persisted; a fresh launch restarts from page 1.
    /// nil means everything is loaded, a filter change reset it, or the
    /// server didn't return cursors (loadMoreLibrary falls back to
    /// page-derived paging for deploy-order safety).
    var mediaLibraryNextCursor: String? = nil

    /// media-page D17: the org whose whole photo library this session has loaded; nil = load on open.
    var mediaPhotosLoadedOrgId: String?

    /// media-library D4: MakeReady's library and the leader's orgs, from `GET /api/media/sources`.
    var mediaSources: [MediaSource] = []

    /// media-library D13: the Media page's uploads, owned here so leaving Media never cancels them.
    let mediaUploads = MediaUploadQueue()

    /// Bible translations
    var bibleTranslations: [BibleVersion] = knownBibleVersions

    /// D7: most popular first, unranked last, ties by name.
    var sortedBibleTranslations: [BibleVersion] {
        bibleTranslations.sorted { lhs, rhs in
            switch (lhs.popularity, rhs.popularity) {
            case let (l?, r?) where l != r: return l > r
            case (.some, nil): return true
            case (nil, .some): return false
            default: return lhs.name < rhs.name
            }
        }
    }

    /// bible-verse-picker: the last smart-search answer, kept while a newer query is in flight (D17).
    var bibleSearchResult: BibleSearchResult?

    /// The query whose answer `bibleSearchResult` may still be replaced by; a response for any other is dropped.
    var bibleSearchToken = UUID()

    /// Recent Bible searches, newest first (SPEC §Contract `GET /search/recent?type=bible`).
    var bibleRecents: [BibleRecent] = []

    /// Loaded chapters keyed `"\(translation)|\(book)|\(chapter)"` (see `bibleChapterKey`).
    var bibleChapters: [String: BibleChapter] = [:]

    static func bibleChapterKey(translation: String, book: Int, chapter: Int) -> String {
        "\(translation)|\(book)|\(chapter)"
    }

    /// Currently selected Bible translation code (persisted to UserDefaults)
    var selectedBibleTranslation: String = UserDefaults.standard.string(forKey: "selectedBibleTranslation") ?? "KJV" {
        didSet {
            UserDefaults.standard.set(selectedBibleTranslation, forKey: "selectedBibleTranslation")
        }
    }

    /// In-app notifications
    let notifications = EntityStore<AppNotification>()

    // MARK: - Relationship Indexes

    /// Program ID → Enrollment IDs (which groups are enrolled in a program)
    let programEnrollmentIndex = RelationshipIndex()

    /// Group ID → Enrollment IDs (which programs a group is enrolled in)
    let groupEnrollmentIndex = RelationshipIndex()

    /// Program ID → Lesson IDs
    let programLessonIndex = RelationshipIndex()

    /// Program ID → ProgramEnrollment IDs (enrollments with group details)
    let programProgramEnrollmentIndex = RelationshipIndex()

    /// Group ID → Post IDs
    let groupPostIndex = RelationshipIndex()

    /// Group ID → Member IDs
    let groupMemberIndex = RelationshipIndex()

    // MARK: - Join Requests

    /// Pending join requests keyed by group ID. Populated by
    /// `GroupActions.loadJoinRequests(groupId:)` and read by surfaces that
    /// show a "this group has pending requests" indicator (e.g. the red dot
    /// on group cards and the `person.2` icon in the group-home header).
    var pendingJoinRequestsByGroupId: [String: [JoinRequest]] = [:]

    /// A member's group cards (joined + locally "removed-but-still-shown"),
    /// keyed by the member's canonical id. Populated by
    /// `GroupActions.loadMemberProfile` and mutated by the membership-change
    /// actions (remove / rejoin / transfer) so the member profile's group cards
    /// re-render reactively. `removedAt != nil` = the destructive removed state.
    var memberGroupCardsById: [String: [MemberGroupCard]] = [:]

    /// Former members of an org (removed / rejected) keyed by organization id.
    /// Populated by `OrgActions.loadNonMembers` and shown under the Members
    /// tab's "Non-members" filter.
    var nonMembersByOrgId: [String: [NonMember]] = [:]

    /// True when the given group has at least one pending join request in
    /// the cache. The endpoint we hit (`/api/groups/:groupId/join-requests`)
    /// returns only pending requests, so any non-empty array means "show the
    /// dot." Callers that want stricter filtering can use the array directly.
    func hasPendingJoinRequests(forGroupId groupId: String) -> Bool {
        guard let requests = pendingJoinRequestsByGroupId[groupId] else { return false }
        return !requests.isEmpty
    }

    // MARK: - Group Invites

    /// Group invites (code + URL + QR payload) keyed by group ID. Populated
    /// by `GroupActions.loadGroupInvite(groupId:)` so GroupInvitePage can
    /// render synchronously from cache and ride slide-in animations instead
    /// of popping in when the fetch lands mid-flight. In-memory only — the
    /// QR payload is a large base64 blob and is cheap to refetch.
    var groupInvitesByGroupId: [String: GroupInviteData] = [:]

    // MARK: - Enrollment Details

    /// Full enrollment details (lesson schedules with activities) keyed by
    /// enrollment ID. Populated by `EnrollmentActions.getEnrollmentDetails(id:)`
    /// so EnrollmentSchedulePage renders synchronously from cache and rides
    /// slide/modal animations. GroupHomePage's `prefetchEnrollments` already
    /// fetches details for active enrollments, warming this for free.
    /// In-memory only — refreshed on every visit.
    var enrollmentDetailsById: [String: EnrollmentDetails] = [:]

    /// Study-sync status keyed by enrollment ID. Populated by
    /// `EnrollmentActions.getSyncStatus(enrollmentId:)` so EnrollmentSyncPage
    /// renders synchronously from cache and rides slide/modal animations
    /// (cache-first detail page contract). In-memory only.
    var enrollmentSyncStatusById: [String: EnrollmentSyncStatus] = [:]

    /// Per-lesson pending changes keyed by enrollment ID (Review Changes
    /// screen). Same cache-first contract as sync status. In-memory only.
    var enrollmentPendingChangesById: [String: EnrollmentPendingChanges] = [:]

    // MARK: - Loading States

    /// Per-entity and per-list loading states
    let loadingStates = LoadingStateManager()

    // MARK: - Error Channel

    /// Recent recorded failures, newest last, capped at `maxRecordedErrors`.
    /// No UI renders these yet (Decision Point A) — the queue exists so
    /// Actions stop swallowing errors into logs only.
    private(set) var errors: [AppError] = []

    private let maxRecordedErrors = 50

    /// The error currently shown in the top banner (Decision Point A).
    /// Set by `recordError(surface: true, ...)`; cleared by the banner host
    /// on auto-dismiss / swipe / tap. A new surfaced error replaces the
    /// current one.
    var activeSurfacedError: AppError? = nil

    /// Record a failure into the error channel (and log it). The single
    /// write path for error recording.
    ///
    /// - Parameters:
    ///   - surface: `true` shows the top error banner. Only pass `true` for
    ///     failures of actions the user just took (save, upload, delete,
    ///     send) — background refresh/prefetch failures stay console-only.
    ///   - friendlyMessage: optional user-facing wording for the banner
    ///     ("Couldn't save changes"); the raw localizedDescription still
    ///     goes to the log and the error history.
    ///   - retry: optional safe-to-re-run closure; the banner shows a retry
    ///     button when present.
    func recordError(
        _ error: Error,
        context: String,
        surface: Bool = false,
        friendlyMessage: String? = nil,
        operation: UserFacingErrorOperation = .generic,
        retry: (() -> Void)? = nil
    ) {
        let appError = AppError(
            context: context,
            message: friendlyMessage ?? UserFacingErrorFormatter.message(for: error, operation: operation),
            surface: surface,
            retry: retry
        )
        errors.append(appError)
        if errors.count > maxRecordedErrors {
            errors.removeFirst(errors.count - maxRecordedErrors)
        }
        if surface {
            activeSurfacedError = appError
        }
        Log.state.error("\(context, privacy: .public): \(error.localizedDescription, privacy: .public)")
    }

    /// Surface a neutral informational message in the top banner.
    ///
    /// Use when the user took an action that *succeeded in having no effect* —
    /// there is nothing left to do, and nothing went wrong. Routing these
    /// through `recordError(surface: true)` mis-reports a normal state as a
    /// failure (monday#12668501065).
    ///
    /// Deliberately has no `retry`: a notice describes a settled state, so
    /// there is nothing to re-run. It is not added to the `errors` history
    /// either — that queue is for failures.
    func showNotice(_ message: String, context: String) {
        activeSurfacedError = AppError(
            context: context,
            message: message,
            kind: .notice,
            surface: true
        )
        Log.state.info("\(context, privacy: .public): \(message, privacy: .public)")
    }

    /// A heads-up about what the user just did — allowed, but worth knowing (amber). Like a notice:
    /// no retry, not added to the `errors` history.
    func showWarning(_ message: String, context: String) {
        activeSurfacedError = AppError(context: context, message: message, kind: .warning, surface: true)
        Log.state.info("\(context, privacy: .public): \(message, privacy: .public)")
    }

    /// Drop all recorded errors (e.g. once a future surface has shown them).
    func clearErrors() {
        errors = []
        activeSurfacedError = nil
    }

    // MARK: - Home Stats

    /// Heatmap data (activity by day/hour)
    var homeHeatmapData: [HeatmapBucket] = []

    /// Weekly activity data (last 7 days)
    var homeWeeklyActivity: [DayActivityCount] = []

    /// Total unique members across all groups
    var homeTotalMembers: Int = 0

    /// Program Analytics tab payloads keyed by program id (memory-first
    /// cache; refreshed on tab select + pull-to-refresh — no disk
    /// persistence, low value at this payload size). The payload's
    /// freshAsOf renders as the tab's "As of …" caption, so stale views
    /// stay honestly labeled by construction.
    var programAnalyticsById: [String: ProgramAnalytics] = [:]

    /// Total groups count
    var homeTotalGroups: Int = 0

    /// Whether home stats have been loaded at least once
    var homeStatsLoaded: Bool = false

    // MARK: - Reference Collections

    // Org-scoped reference lists: server-derived, read by more than one screen,
    // and invalidated when a screen mutates them. They live here rather than in
    // a page's @State so a mutation has somewhere to publish — see
    // docs/features/state-management/ and the rule in .claude/CLAUDE.md.
    //
    // Plain @Observable properties, not EntityStore: these are reference lists
    // without identity semantics (you never look one up by id or relate it).
    // Memory-only by design — cheap to refetch, changes often, and persisting
    // them would only widen the window in which the filter dropdowns show
    // values the server has already forgotten.

    /// Every program tag in the org, ordered by usage count. Drives the Library
    /// Programs tab "All tags" filter; refreshed by the tag-mutating Actions.
    var allProgramTags: [String] = []

    /// Every media tag in the org, ordered by usage count. Drives the Library
    /// Media tab tags filter.
    var allMediaTags: [String] = []
    /// tag-categories D14: MakeReady-defined tag categories (global reference data), loaded by
    /// `MediaActions.loadTagCategories()`; Media's Tags filter groups and orders its options by them.
    var tagCategories: [TagCategory] = []

    /// Users with the Group Leader role in the org, with their program + media
    /// counts. Drives the Library "Group leaders" filter and Org Home's list.
    var groupLeaders: [GroupLeader] = []

    // MARK: - Enrollment drafts (ui2-enrollment-create D9/D13)

    /// One per open "New enrollment" flow, keyed by the flow id its routes carry. Memory-only:
    /// `PersistedState` never encodes it (D13); `clearInMemory()` empties it.
    var enrollmentDrafts: [UUID: EnrollmentDraft] = [:]

    func startEnrollmentDraft(groupId: String?, studyProgramId: String?) -> UUID {
        let id = UUID()
        enrollmentDrafts[id] = EnrollmentDraft(id: id, groupId: groupId, studyProgramId: studyProgramId)
        return id
    }

    func updateEnrollmentDraft(_ id: UUID, _ change: (inout EnrollmentDraft) -> Void) {
        guard var draft = enrollmentDrafts[id] else { return }
        change(&draft)
        enrollmentDrafts[id] = draft
    }

    // MARK: - Bible pick flows (bible-verse-picker D2)

    /// One per open Bible picker, keyed by the flow id its four routes carry. Memory-only like the
    /// enrollment drafts; `BiblePassagePick.take(for:)` ends the flow, `clearInMemory()` empties the map.
    var biblePickFlows: [UUID: BiblePickFlow] = [:]

    func endBiblePickFlow(_ id: UUID) {
        biblePickFlows[id] = nil
    }

    func endEnrollmentDraft(_ id: UUID) {
        enrollmentDrafts[id] = nil
        enrollmentDraftBaselines[id] = nil
    }

    /// D13: a flow whose checklist left every stack (back-swipe, Home re-tap) loses its LOCAL draft.
    /// ui2-enrollments-browse D2/R4: never a server request — a saved draft stays on the server.
    func pruneEnrollmentDrafts(keeping ids: Set<UUID>) {
        enrollmentDrafts = enrollmentDrafts.filter { ids.contains($0.key) }
        enrollmentDraftBaselines = enrollmentDraftBaselines.filter { ids.contains($0.key) }
    }

    // MARK: ui2-enrollments-browse — enrollment stores (memory-only: never PersistedState;
    // `clearInMemory()` empties them)

    /// `GET /api/enrollment-drafts?groupId=`, by group, newest `updatedAt` first (ISO text compares
    /// in time order — the server writes one format). Kept current by EnrollmentDraftActions and an enroll.
    var enrollmentDraftsByGroupId: [String: [DraftWire]] = [:]
    /// `GET /api/enrollments-feed`, one answer per filter. Every draft or enrollment mutation drops it whole.
    var enrollmentFeed: [EnrollmentFeedFilter: EnrollmentFeed] = [:]
    /// `GET /api/enrollments/:id/home`, by enrollment id (D20).
    var enrollmentHomes: [String: EnrollmentHome] = [:]
    /// D4: per flow, the draft as the server last acknowledged it — the PATCH diff's base.
    var enrollmentDraftBaselines: [UUID: EnrollmentDraft] = [:]

    /// D21: a flow seeded from a server draft — a new flow, or `flowId` overwritten in place (D6).
    /// D9/D23: a schedule that starts before `today` is cleared in the LOCAL draft and its baseline
    /// alike, so no request carries the clear; the server keeps its schedule until the next
    /// Schedule Select's PATCH.
    @discardableResult
    func seedEnrollmentDraft(_ wire: DraftWire, flowId: UUID? = nil, today: Date = Date()) -> UUID {
        let id = flowId ?? UUID()
        var draft = EnrollmentDraftMapping.draft(wire, flowId: id)
        draft.clearStaleStart(today: today)
        draft.listedGroup = enrollmentDrafts[id]?.listedGroup        // a re-seed keeps the listed names (D19)
        draft.listedProgram = enrollmentDrafts[id]?.listedProgram
        enrollmentDrafts[id] = draft
        enrollmentDraftBaselines[id] = draft
        return id
    }

    /// D21: the open flow already backed by server draft `serverId`.
    func enrollmentFlowId(forServerId serverId: String) -> UUID? {
        enrollmentDrafts.first { $0.value.serverId == serverId }?.key
    }

    /// The draft leaves every group's list and joins its own (a group change moves it), newest first.
    func upsertEnrollmentDraftWire(_ wire: DraftWire) {
        removeEnrollmentDraftWire(id: wire.id)
        var list = enrollmentDraftsByGroupId[wire.groupId] ?? []
        list.append(wire)
        enrollmentDraftsByGroupId[wire.groupId] = list.sorted { $0.updatedAt > $1.updatedAt }
    }

    func removeEnrollmentDraftWire(id: String) {
        for (groupId, list) in enrollmentDraftsByGroupId where list.contains(where: { $0.id == id }) {
            enrollmentDraftsByGroupId[groupId] = list.filter { $0.id != id }
        }
    }

    /// D11/D24: an enroll deletes the pair's drafts on the server.
    func removeEnrollmentDrafts(groupId: String, studyProgramId: String) {
        guard let list = enrollmentDraftsByGroupId[groupId] else { return }
        enrollmentDraftsByGroupId[groupId] = list.filter { $0.studyProgramId != studyProgramId }
    }

    /// Keyset cursor for each group's posts feed, keyed by group id — posts
    /// paginate per group, unlike the media library's singleton
    /// `mediaLibraryNextCursor`. The cursor lives here rather than on the page
    /// so "has more posts" is derived from state instead of owned by a view.
    ///
    /// `[String: String]`, NOT `[String: String?]`: the key is **removed** when
    /// the server returns no cursor, so `groupPostsNextCursor[id] != nil` means
    /// "more to load" rather than "we have looked at this group" — with a
    /// double optional that test silently answers the wrong question.
    var groupPostsNextCursor: [String: String] = [:]

    // MARK: - Calendar Data

    /// Scheduled lesson events keyed by date string ("yyyy-MM-dd"), today and future only
    var calendarEvents: [String: [SplitCalendarEvent]] = [:]

    /// Whether calendar events have been loaded at least once
    var calendarEventsLoaded: Bool = false

    // MARK: - Upload Progress

    /// Current video upload progress (if any)
    var uploadProgress: UploadProgress?

    // MARK: - Computed Properties (Ordered Lists)

    /// Programs sorted by most recently updated
    var orderedPrograms: [StudyProgram] {
        programs.all.sorted { $0.updatedAt > $1.updatedAt }
    }

    /// Groups sorted by most recently updated
    var orderedGroups: [UserGroup] {
        groups.all.sorted { $0.updatedAt > $1.updatedAt }
    }

    /// Videos sorted by most recently created
    var orderedVideos: [Video] {
        videos.all.sorted { $0.createdAt > $1.createdAt }
    }

    /// Media library items sorted by most recently created
    var orderedMedia: [MediaLibraryItem] {
        mediaLibrary.all.sorted { $0.createdAt > $1.createdAt }
    }

    /// Voice memos newest first by `recordedAt`, ties by `id` descending.
    var voiceMemosNewestFirst: [VoiceMemoSummary] {
        voiceMemos.all.sorted { ($0.recordedAt, $0.id) > ($1.recordedAt, $1.id) }
    }

    /// Templates sorted alphabetically by name
    var orderedTemplates: [LessonTemplate] {
        templates.all.sorted { $0.name < $1.name }
    }

    /// Notifications sorted newest first
    var orderedNotifications: [AppNotification] {
        notifications.all.sorted { $0.createdAt > $1.createdAt }
    }

    /// Count of unread notifications
    var unreadNotificationCount: Int {
        notifications.all.filter { !$0.isRead }.count
    }

    /// Get enrollments for a specific group
    func enrollmentsFor(groupId: String) -> [EnrollmentWithProgram] {
        let enrollmentIds = groupEnrollmentIndex.get(groupId)
        return enrollments.getMany(enrollmentIds).sorted { $0.startDate > $1.startDate }
    }

    /// Get enrollments for a specific program
    func enrollmentsFor(programId: String) -> [EnrollmentWithProgram] {
        let enrollmentIds = programEnrollmentIndex.get(programId)
        return enrollments.getMany(enrollmentIds).sorted { $0.startDate > $1.startDate }
    }

    /// Get lessons for a specific program (ordered by day number)
    func lessonsFor(programId: String) -> [Lesson] {
        let lessonIds = programLessonIndex.get(programId)
        return lessons.getMany(lessonIds).sorted { $0.position < $1.position }
    }

    /// The activities of one lesson version, in `position` order.
    func activities(forVersion versionId: String) -> [ContentActivity] {
        activities.all.filter { $0.lessonVersionId == versionId }.sorted { $0.position < $1.position }
    }

    /// The program draft of a lesson (the one an edit writes to): the id on the lesson row, which a
    /// program read or a draft load keeps fresh, else the newest loaded draft. Nil when it has none yet.
    func draftVersionId(forLesson lessonId: String) -> String? {
        if let id = lessons[lessonId]?.draftVersionId { return id }
        return lessonVersions.all
            .filter { $0.lessonId == lessonId && $0.status == .draft && $0.enrollmentId == nil }
            .max { $0.number < $1.number }?.id
    }

    /// Fold a loaded or written version's media into `mediaMap`.
    func mergeMedia(_ media: [String: MediaMapEntry]) {
        mediaMap.merge(media) { _, new in new }
    }

    /// Rebuild what a lesson row derives from its version's activities: the rail summaries, the
    /// estimate, the title and the draft id. A mutating Action calls this in the same call.
    func refreshLessonSummary(versionId: String) {
        guard let version = lessonVersions[versionId], var lesson = lessons[version.lessonId] else { return }
        // A group's own version, or a published version that is not the lesson's current one, is not what the
        // program's lesson row shows (calendar-lesson-edit D20).
        if version.enrollmentId != nil { return }
        if version.status == .published,
           draftVersionId(forLesson: version.lessonId) != nil
            || (lesson.publishedVersionId.map { $0 != versionId } ?? false) { return }
        let rows = activities(forVersion: versionId)
        lesson.activities = rows.map {
            ActivitySummary(id: $0.id, activityKey: $0.activityKey, position: $0.position,
                            kind: $0.kind, title: $0.title, document: $0.document,
                            responseCount: $0.responseCount, youtube: $0.youtube)
        }
        let seconds = rows.compactMap(\.estimatedSeconds).reduce(0, +)
        lesson.estimatedSeconds = seconds > 0 ? seconds : version.estimatedSeconds
        if version.status == .draft {
            lesson.draftVersionId = version.id
            lesson.title = version.title ?? lesson.title
        }
        lessons.upsert(lesson)
    }

    /// Get posts for a specific group (ordered by most recent)
    func postsFor(groupId: String) -> [GroupPost] {
        let postIds = groupPostIndex.get(groupId)
        return posts.getMany(postIds).sorted { $0.createdAt > $1.createdAt }
    }

    /// Get members for a specific group (ordered alphabetically)
    func membersFor(groupId: String) -> [GroupMember] {
        let memberIds = groupMemberIndex.get(groupId)
        return members.getMany(memberIds).sorted { $0.name.lowercased() < $1.name.lowercased() }
    }

    /// Get program enrollments for a specific program (ordered by start date)
    func programEnrollmentsFor(programId: String) -> [ProgramEnrollment] {
        let enrollmentIds = programProgramEnrollmentIndex.get(programId)
        return programEnrollments.getMany(enrollmentIds).sorted { $0.startDate > $1.startDate }
    }

    /// Whether we have cached program enrollments for a specific program
    func hasCachedProgramEnrollments(programId: String) -> Bool {
        !programProgramEnrollmentIndex.get(programId).isEmpty
    }

    // MARK: - Cache Status

    /// Whether we have any cached programs
    var hasCachedPrograms: Bool {
        !programs.isEmpty
    }

    /// Whether we have any cached groups
    var hasCachedGroups: Bool {
        !groups.isEmpty
    }

    /// Whether we have any cached videos
    var hasCachedVideos: Bool {
        !videos.isEmpty
    }

    /// Whether we have any cached media library items
    var hasCachedMedia: Bool {
        !mediaLibrary.isEmpty
    }

    /// Whether we have any cached templates
    var hasCachedTemplates: Bool {
        !templates.isEmpty
    }

    /// Whether we have cached home stats
    var hasCachedHomeStats: Bool {
        homeStatsLoaded
    }

    /// Whether we have cached calendar events
    var hasCachedCalendarEvents: Bool {
        calendarEventsLoaded
    }

    // MARK: - Initialization

    /// Internal init so the capture test target can create fresh instances.
    /// Production code uses `AppState.shared` exclusively.
    init() {
        loadFromDisk()
    }

    // MARK: - Voice memos

    /// The API environment a memo folder belongs to (D37): the dev switcher's pick, else the build's.
    static var memoEnvironmentName: String {
        AppConfiguration.devMode ? AppConfiguration.selectedEnvironment.rawValue : AppConfiguration.current.rawValue
    }

    /// `Memo n` for a new recording: cached memos plus unsent queue items (D11, D43).
    func nextMemoTitle() -> String {
        let titles = voiceMemos.all.map(\.title) + (memoUploads?.pending().map(\.title) ?? [])
        return MemoActions.nextDefaultTitle(prefix: "Memo", existingTitles: titles)
    }

    /// `Video n` for a new recording: the Library's videos plus the unsent queue's and those being saved (D14).
    func nextVideoTitle() -> String {
        let titles = libraryVideos.all.compactMap(\.title) + (videoUploads?.pending().map(\.title) ?? [])
            + (videoSaves?.saving.map(\.title) ?? [])
        return MemoActions.nextDefaultTitle(prefix: "Video", existingTitles: titles)
    }

    /// Builds the video queue for `userId` if there is none. Nil when the folder cannot be made.
    @discardableResult
    func startVideoUploads(userId: String) -> VideoUploadController? {
        if let videoUploads { return videoUploads }
        do {
            let folder = try VideoUploadController.folder(environment: Self.memoEnvironmentName, userId: userId)
            let api = LiveVideoUploadAPI(videos: VideoActions(state: self), activities: ActivityActions(state: self), state: self)
            let controller = VideoUploadController(
                api: api, transport: URLSessionVideoStreamTransport(), banner: AppStateVideoUploadBanner(state: self),
                directory: folder, ownerUserId: userId, environment: Self.memoEnvironmentName,
                defaultTitle: { [weak self] in self?.nextVideoTitle() ?? "Video 1" }, flushesOnEnqueue: true)
            videoUploads = controller
            return controller
        } catch {
            // Console-only: the queue is not a user action; Save reports a missing queue itself.
            Log.media.error("video folder unavailable: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// Builds the recorder's saves for `userId` if there are none. Throws when a folder cannot be made.
    @discardableResult
    func startVideoSaves(userId: String) throws -> VideoSaver {
        if let videoSaves { return videoSaves }
        guard let queue = startVideoUploads(userId: userId) else { throw CocoaError(.fileWriteUnknown) }
        let drafts = VideoDraftStore(root: try VideoDraftStore.folder(environment: Self.memoEnvironmentName, userId: userId))
        let saver = VideoSaver(
            drafts: drafts, queue: queue, nextTitle: { [weak self] in self?.nextVideoTitle() ?? "Video 1" },
            report: { [weak self] error, message, retry in
                self?.recordError(error, context: "VideoSaver", surface: true, friendlyMessage: message, retry: retry)
            })
        videoSaves = saver
        return saver
    }

    /// Launch work for a signed-in user: flush what a kill or a lost network left in the video queue.
    func launchVideoUploads(userId: String) async {
        guard let controller = startVideoUploads(userId: userId) else { return }
        do {
            try startVideoSaves(userId: userId).resume()
        } catch {
            // Console-only: the leader has asked for nothing yet; opening the recorder reports it.
            Log.media.error("video saves unavailable: \(error.localizedDescription, privacy: .public)")
        }
        controller.startPathMonitoring()
        await controller.resumeAfterSignIn()
    }

    /// Builds the queue for `userId` if there is none (D37). Nil when the folder cannot be made.
    @discardableResult
    func startMemoUploads(userId: String) -> MemoUploadController? {
        if let memoUploads { return memoUploads }
        do {
            let folder = try MemoStorage.folder(environment: Self.memoEnvironmentName, userId: userId)
            let controller = MemoUploadController(
                api: APIClient.shared, actions: MemoActions(state: self), transport: URLSessionMemoPutTransport(),
                directory: folder, ownerUserId: userId, environment: Self.memoEnvironmentName, flushesOnEnqueue: true)
            memoUploads = controller
            return controller
        } catch {
            // Console-only: no screen offers memos yet (D21, D28).
            Log.memo.error("memo folder unavailable: \(error.localizedDescription)")
            return nil
        }
    }

    /// Launch work for a signed-in user: salvage cut-off drafts, then flush the queue (D16, D22).
    func launchMemoUploads(userId: String) async {
        guard let controller = startMemoUploads(userId: userId) else { return }
        do {
            let folder = try MemoStorage.folder(environment: Self.memoEnvironmentName, userId: userId)
            let drafts = MemoDraftStore(directory: MemoStorage.draftsFolder(in: folder), ownerUserId: userId,
                                        environment: Self.memoEnvironmentName)
            await controller.recoverDrafts(drafts: drafts, transcriber: MemoTranscriber())
        } catch {
            Log.memo.error("memo drafts unavailable: \(error.localizedDescription)")
        }
        controller.startPathMonitoring()
        // Also clears a 401 pause left from before this sign-in (D41).
        await controller.resumeAfterSignIn()
    }

    // MARK: - Persistence

    /// Load state from disk (synchronous, called on init)
    private func loadFromDisk() {
        guard let persisted = StatePersistence.shared.load() else {
            NSLog("📦 AppState: No persisted state, starting fresh")
            return
        }

        // Restore entity stores
        programs.replaceAll(persisted.programs)
        groups.replaceAll(persisted.groups)
        enrollments.replaceAll(persisted.enrollments)
        videos.replaceAll(persisted.videos)
        libraryVideos.replaceAll(persisted.libraryVideos)
        // A search window is not the Library; only the whole-Library window survives a relaunch (D20).
        if let window = persisted.videoLibraryWindow, window.query == nil { videoLibraryWindow = window }

        // Restore posts and members by group
        var allPosts: [GroupPost] = []
        var allMembers: [GroupMember] = []
        for (_, groupPosts) in persisted.postsByGroup {
            allPosts.append(contentsOf: groupPosts)
        }
        for (_, groupMembers) in persisted.membersByGroup {
            allMembers.append(contentsOf: groupMembers)
        }
        posts.replaceAll(allPosts)
        members.replaceAll(allMembers)

        // Restore lessons
        var allLessons: [Lesson] = []
        for (_, programLessons) in persisted.lessonsByProgram {
            allLessons.append(contentsOf: programLessons)
        }
        lessons.replaceAll(allLessons)

        // Restore activities, their versions and the media they name
        activities.replaceAll(persisted.activities)
        lessonVersions.replaceAll(persisted.lessonVersions)
        mediaMap = persisted.mediaMap

        // Restore scheduled lessons (full aggregates with their activities inline).
        scheduledLessons.replaceAll(persisted.scheduledLessons)

        // Restore program enrollments
        var allProgramEnrollments: [ProgramEnrollment] = []
        for (_, enrollmentList) in persisted.programEnrollmentsByProgram {
            allProgramEnrollments.append(contentsOf: enrollmentList)
        }
        programEnrollments.replaceAll(allProgramEnrollments)

        // Restore templates
        templates.replaceAll(persisted.templates)

        // Restore media library
        mediaLibrary.replaceAll(persisted.mediaLibrary)
        studyNotes.replaceAll(persisted.studyNotes)
        voiceMemos.replaceAll(persisted.voiceMemos)
        organizationId = persisted.organizationId
        dashboard = persisted.dashboard

        // Restore relationship indexes
        programEnrollmentIndex.loadFromDictionary(persisted.programEnrollmentIndex)
        groupEnrollmentIndex.loadFromDictionary(persisted.groupEnrollmentIndex)
        programLessonIndex.loadFromDictionary(persisted.programLessonIndex)
        programProgramEnrollmentIndex.loadFromDictionary(persisted.programProgramEnrollmentIndex)

        // Rebuild post and member indexes from data
        for (groupId, _) in persisted.postsByGroup {
            let postIds = persisted.postsByGroup[groupId]?.map { $0.id } ?? []
            groupPostIndex.replace(parentId: groupId, childIds: postIds)
        }
        for (groupId, _) in persisted.membersByGroup {
            let memberIds = persisted.membersByGroup[groupId]?.map { $0.id } ?? []
            groupMemberIndex.replace(parentId: groupId, childIds: memberIds)
        }

        // Restore home stats
        homeHeatmapData = persisted.homeHeatmapData
        homeWeeklyActivity = persisted.homeWeeklyActivity
        homeTotalMembers = persisted.homeTotalMembers
        homeTotalGroups = persisted.homeTotalGroups
        homeStatsLoaded = !persisted.homeHeatmapData.isEmpty || !persisted.homeWeeklyActivity.isEmpty || persisted.homeTotalMembers > 0

        // Restore calendar events (filter out past dates on restore)
        let today = Calendar.current.startOfDay(for: Date())
        let dateKeyFormatter = DateFormatter()
        dateKeyFormatter.dateFormat = "yyyy-MM-dd"
        calendarEvents = persisted.calendarEvents.filter { key, _ in
            guard let date = dateKeyFormatter.date(from: key) else { return false }
            return date >= today
        }
        calendarEventsLoaded = !calendarEvents.isEmpty

        NSLog("📦 AppState: Loaded from disk - \(programs.count) programs, \(groups.count) groups, \(lessons.count) lessons, \(activities.count) activities, \(scheduledLessons.count) scheduled lessons")
    }

    /// Save state to disk (async with debounce)
    func persist() {
        let state = PersistedState(from: self)
        StatePersistence.shared.save(state)
    }

    /// Save state immediately (for app backgrounding)
    func persistImmediately() {
        let state = PersistedState(from: self)
        StatePersistence.shared.saveImmediately(state)
    }

    /// Clear all state (for logout) — wipes memory AND the current
    /// environment's persisted file.
    /// theme-backgrounds D24: resolves a media id for a pick — the library first, then Backgrounds.
    func mediaItem(id: String) -> MediaLibraryItem? {
        mediaLibrary[id] ?? backgrounds[id]
    }

    func clearAllData() {
        // SPEC D24/D26: the next sign-in loads its own initial data (org included); a load
        // still in flight is cancelled and its late results are dropped.
        initialLoad.reset()
        clearInMemory()
        StatePersistence.shared.clear()
        // SPEC D24: unsent note saves belong to the signed-out user.
        NoteSaveQueue.shared.clear()
        NSLog("📦 AppState: Cleared all state")
    }

    /// Swap all cached data when the dev environment switches: drop the
    /// in-memory stores (the outgoing environment's snapshot was already
    /// flushed to ITS file by the caller) and load whatever the incoming
    /// environment last persisted. Deletes nothing — each environment
    /// keeps its own snapshot file.
    func reloadForEnvironmentSwitch() {
        clearInMemory()
        initialLoad.reset()
        loadFromDisk()
        Log.state.info("swapped cached state for environment switch")
    }

    /// Wipe every in-memory store and index (no disk side effects).
    private func clearInMemory() {
        memoUploads?.cancel()
        memoUploads = nil
        videoSaves?.cancel()
        videoSaves = nil
        videoUploads?.cancel()
        videoUploads = nil
        programs.clear()
        groups.clear()
        enrollments.clear()
        videos.clear()
        libraryVideos.clear()
        videoLibraryWindow = VideoLibraryWindow()
        posts.clear()
        members.clear()
        lessons.clear()
        activities.clear()
        lessonVersions.clear()
        scheduledLessons.clear()
        mediaMap = [:]
        stockPhotos = [:]
        versionLessonThemes = [:]
        lineArt = []
        designCatalogue = .builtIn
        programEnrollments.clear()
        templates.clear()
        notifications.clear()
        mediaLibrary.clear()
        backgrounds.clear()
        backgroundIds = []
        studyNotes.clear()
        voiceMemos.clear()
        voiceMemoDetails.clear()
        memberGroupCardsById = [:]
        nonMembersByOrgId = [:]
        organizationId = nil
        dashboard = DashboardSnapshot()
        orgMembersByOrgId = [:]
        memberDetails.clear()
        memberGroupsById = [:]
        memberEngagementById = [:]
        memberDaysById = [:]
        calendarWindow = nil
        invitations.clear()
        invitationDetails = [:]
        invitationFeedWindow = nil
        invitationFilters = nil
        invitationFeedIsStale = true
        invitationDetailsStale = []
        invitationFeedQuery = nil
        invitationFeedOperation = nil
        invitationDetailOperations = [:]
        invitationMutationOperations = [:]
        invitationPendingRequestOperations = [:]
        invitationRevision = UUID()
        invitationUnauthorizedGeneration = nil
        nextStudyByGroupId = [:]
        historyByGroupId = [:]
        groupDaysByGroupId = [:]
        groupChartByGroupId = [:]
        myOrganizations = []
        groupsListLoaded = false
        programsListLoaded = false
        programsListFailed = false
        // ui2-groups-browse T14: org-scoped and never cleared before — fixed here deliberately.
        pendingJoinRequestsByGroupId = [:]
        userOrganizations = []
        mediaLibraryTotal = 0
        mediaLibraryNextCursor = nil
        mediaPhotosLoadedOrgId = nil
        mediaSources = []
        mediaUploads.cancelAll()

        programEnrollmentIndex.clear()
        groupEnrollmentIndex.clear()
        programLessonIndex.clear()
        programProgramEnrollmentIndex.clear()
        groupPostIndex.clear()
        groupMemberIndex.clear()

        homeHeatmapData = []
        homeWeeklyActivity = []
        homeTotalMembers = 0
        homeTotalGroups = 0
        homeStatsLoaded = false
        programAnalyticsById = [:]

        // Org-scoped reference lists — every collection added above must be
        // cleared here, or the previous user's values populate the next user's
        // filter dropdowns after sign-out.
        allProgramTags = []
        allMediaTags = []
        tagCategories = []
        groupLeaders = []
        groupPostsNextCursor = [:]
        // ui2-enrollment-create D13: drafts are memory-only and die with the session.
        enrollmentDrafts = [:]
        biblePickFlows = [:]
        // ui2-enrollments-browse: memory-only stores, org-scoped — die with the session.
        enrollmentDraftsByGroupId = [:]
        enrollmentFeed = [:]
        enrollmentHomes = [:]
        enrollmentDraftBaselines = [:]
        calendarEvents = [:]
        calendarEventsLoaded = false

        searchRecents = []
        searchRecentsFilters = SearchFilters()
        searchResults = []
        searchNextCursor = nil
        searchAnsweredQuery = nil
        searchResultsGeneration = 0
        searchFilterOptions = nil
        searchPendingRemovals = []
        bibleSearchResult = nil
        bibleSearchToken = UUID()
        bibleRecents = []
        bibleChapters = [:]
        searchRequestToken = UUID()
        searchRecentsToken = UUID()
        searchNextPageToken = nil

        loadingStates.clearAll()
        errors = []
    }

    // MARK: - Initial Data Loading

    /// The one initial load per session. A second caller awaits the in-flight load instead of
    /// returning early (SPEC D24: Home's first query waits for `organizationId`).
    @ObservationIgnored let initialLoad = SharedOnceTask()

    /// Load all initial data from API. Called once when user is authenticated.
    /// Uses cache-first pattern: shows cached data immediately, refreshes in background.
    /// Every caller returns only once that load has finished.
    func loadInitialData() async {
        await initialLoad.run { [weak self] generation in await self?.performInitialLoad(generation: generation) }
    }

    private func performInitialLoad(generation: Int) async {
        NSLog("📦 AppState: Loading initial data...")

        // Load all data concurrently
        async let programsTask: () = loadPrograms()
        async let templatesTask: () = loadTemplates()
        async let notificationsTask: () = loadUnreadNotificationCount()
        async let orgTask: () = loadOrganization(generation: generation)
        async let translationsTask: () = BibleActions(state: self).loadTranslations()

        _ = await (programsTask, templatesTask, notificationsTask, orgTask, translationsTask)

        NSLog("📦 AppState: Initial data load complete")
    }

    private func loadPrograms() async {
        do {
            try await ProgramActions().loadPrograms(forceRefresh: false)
        } catch {
            recordError(error, context: "AppState.loadPrograms")
        }
    }

    private func loadTemplates() async {
        do {
            try await ProgramActions().loadTemplates(forceRefresh: false)
        } catch {
            recordError(error, context: "AppState.loadTemplates")
        }
    }

    private func loadUnreadNotificationCount() async {
        do {
            try await NotificationActions().loadUnreadCount()
        } catch {
            recordError(error, context: "AppState.loadUnreadNotificationCount")
        }
    }

    /// The org the shell scopes to. An owner gets the org they own; anyone else — an Admin or a
    /// Group Leader, whom `/my/organization` answers 404 (organization.ts:73) — gets the first
    /// org they hold a role in (ui2-members-browse D18).
    func loadOrganization(api: APIClientProtocol = APIClient.shared, generation: Int) async {
        do {
            let response: OrganizationResponse = try await api.get(
                "/api/organizations/my/organization",
                responseType: OrganizationResponse.self
            )
            if let owned = response.data {
                adoptOrganization(owned, generation: generation)
                return
            }
        } catch {
            // D18: routed deliberately — for a non-owner this 404 is the expected signal to use
            // the fallback below, which records its own failure; a 401 is AuthManager's.
            Log.state.info("no owned organization (\(error.localizedDescription, privacy: .public)) — trying role-held orgs")
        }
        do {
            let response = try await api.get(
                "/api/organizations/my/organizations",
                responseType: MyOrganizationsResponse.self
            )
            adoptOrganizations(response.data, generation: generation)
        } catch {
            recordError(error, context: "AppState.loadOrganization.myOrganizations")
        }
    }

    /// The initial load's organization result. Ignored when the load that fetched it was
    /// retired by a sign-out or environment switch while in flight (SPEC D26: a stale org
    /// must not scope the next user's Home).
    func adoptOrganization(_ org: OrganizationData?, generation: Int) {
        guard initialLoad.isCurrent(generation) else { return }
        if let org {
            organizationId = org.id
            userOrganizations = [org]
            Log.state.info("loaded organization \(org.id, privacy: .public)")
        } else {
            userOrganizations = []
        }
    }

    /// D18: the role-held orgs, owned first (server order); the first scopes the shell. Ignored
    /// when its load was retired by a sign-out or environment switch (T16, as above).
    func adoptOrganizations(_ orgs: [OrganizationData], generation: Int) {
        guard initialLoad.isCurrent(generation) else { return }
        organizationId = orgs.first?.id
        userOrganizations = orgs
        if let id = orgs.first?.id { Log.state.info("adopted role-held organization \(id, privacy: .public)") }
    }

    // MARK: - Update Helpers

    /// Update enrollment count for a program in-place
    /// Call this after creating/deleting enrollments to keep counts accurate
    func updateProgramEnrollmentCount(programId: String, delta: Int) {
        guard var program = programs[programId] else { return }

        let currentCount = program._count?.enrollments ?? 0
        let newCount = max(0, currentCount + delta)

        // Create new _count with updated enrollment count
        program._count = ProgramCount(lessons: program._count?.lessons, enrollments: newCount)
        programs.upsert(program)

        NSLog("📦 AppState: Updated program '\(program.name)' enrollment count: \(currentCount) → \(newCount)")
    }
}
