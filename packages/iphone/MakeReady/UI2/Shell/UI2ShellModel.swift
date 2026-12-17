import CoreGraphics
import UIKit

/// SPEC D12/D13: the 8 TopNav sections, in C-019's closed order.
enum UI2Section: String, CaseIterable {
    case home = "Home", library = "Library", groups = "Groups", members = "Members"
    case enrollments = "Enrollments", invites = "Invites", programs = "Programs", media = "Media"
}

/// Release 1 routes: only the two navigation levels (SPEC §iphone Phase 3).
enum UI2Route: Equatable {
    case tab(TabBar.Tab)
    case section(UI2Section)
}

/// ui2-members-browse D1: a page pushed onto a tab's NavigationStack. `name` is the list-known
/// title the pushed page's C-040 header shows while it loads (members-profile §3 `loading`).
/// ui2-members-edit D2: `editMemberField` — one member field's edit page, above the member page.
enum UI2Destination: Hashable {
    case inviteDetail(id: String)
    case requestDetail(id: String)
    case memberDetail(id: String, name: String)
    case editMemberField(memberId: String, field: MemberField)
    /// invite-member D2/D3: the group pick before the invite (2+ groups). `returnDepth` = the
    /// stack depth when "+" was tapped (D11).
    case inviteSelectGroup(returnDepth: Int)
    /// invite-member D1/D2: the invite page for one group.
    case inviteMember(groupId: String, returnDepth: Int)
    /// ui2-groups-browse D1: one group's page. `name` is the list-known title C-040 shows while
    /// the group loads (D4).
    case groupDetail(id: String, name: String)
    /// ui2-groups-edit D1/D2: one group setting's edit page, above the group page.
    case editGroupField(groupId: String, field: GroupField)
    /// ui2-groups-browse D1/D8: the create form, pushed on the Home stack by the Groups `+`;
    /// success replaces it with the new group's `.groupDetail`.
    case createGroup
    /// group-cover-image D6/D7: the Edit cover page, above the group page — a new pick, or the
    /// stored original at its framing.
    case editGroupCover(groupId: String, source: ImageEditSource)
    /// image-framing-editor D4/D5: the Edit photo page, above the member page — a new pick, or the
    /// stored original (else the avatar itself) at its framing.
    case editMemberAvatar(memberId: String, source: ImageEditSource)
    /// ui2-programs D1: one program's page. `name` is the list-known title while it loads.
    case studyProgramHome(id: String, name: String)
    /// ui2-programs D1/D8: the create form, pushed on the Home stack by the Programs `+`;
    /// success replaces it with the new program's `.studyProgramHome`.
    case createStudyProgram
    /// ui2-programs D10: one program setting's edit page, above the program page.
    case editProgramField(programId: String, field: ProgramField)
    /// ui2-programs D11: the Edit cover page, above the program page (the group cover flow).
    case editProgramCover(programId: String, source: ImageEditSource)
    /// ui2-enrollments-browse D7/D28: one enrollment's page. `name` is the list-known program name
    /// the page shows while the home read loads.
    case enrollmentHome(id: String, name: String)
    /// ui2-enrollment-create D2/D9: the "New enrollment" checklist; `flowId` keys its draft in
    /// `AppState.enrollmentDrafts`. Pushed on the stack it was opened from.
    case enrollChecklist(flowId: UUID)
    /// ui2-enrollment-create: the six pickers, each above its checklist; Select/Save writes the draft and pops.
    case enrollSelectGroup(flowId: UUID)
    case enrollSelectProgram(flowId: UUID)
    case enrollSelectSchedule(flowId: UUID)
    case enrollSelectInviteTime(flowId: UUID)
    case enrollSelectSync(flowId: UUID)
    case enrollSelectAccess(flowId: UUID)
    /// media-library D9: the Media grid in pick mode, above a group's or program's page; a pick
    /// replaces it with that owner's Edit cover page.
    /// theme-backgrounds D24: `source` is the library the pick browses — the Backgrounds menu row opens `.backgrounds`.
    case chooseCoverFromLibrary(owner: CoverOwner, source: CoverLibrarySource = .all)
    /// master-search D9: the Media page, pushed by a tapped video; the TabBar stays.
    case mediaHome
    /// master-search D27: the Programs list, pushed by a tapped template; the TabBar stays.
    case programsHome
    /// program-lesson-add-activity D2/D4: the activity-type picker for one lesson, pushed from the program
    /// page's "+" card or lesson menu. Reached only from there — no deep link or notification target.
    case activityNew(programId: String, lessonId: String)
    /// activity-sort D14: the Sort activities page, over one lesson. Reached only from the program page's
    /// lesson sort icon — no deep link or notification target.
    case activitySort(programId: String, lessonId: String)
    /// lesson-polish D7: the Edit lesson page, over one lesson. Pushed from the program page's lesson menu and a
    /// tap on a lesson's title — no deep link or notification target. Not full screen: the TabBar stays (D12).
    case editLessonTitle(programId: String, lessonId: String)
    /// lesson-sort D15: Sort lessons, pushed from study-program-home only; its preview overlay is not a destination.
    case lessonSort(programId: String)
    /// text-activity D39: the Text editor, over one activity. Reached from the Text tile (swapped in place)
    /// and from a canvas or video slide tap; the Background and Actions sheets are drawn in-screen.
    /// calendar-lesson-edit D16: `pinnedVersionId` pins the editor to one version (the calendar's, a group's own
    /// lesson); nil is every program entry. Reached only by pushing — no deep link or notification target.
    /// cover-designs D18: `scheduledDate` is the calendar's date for the lesson — its covers' date line; nil is today.
    case activitiesEditor(activityId: String, pinnedVersionId: String? = nil, scheduledDate: Date? = nil)
    /// video-recorder D18: the editor, opened on the inline recorder for a lesson's new video activity (the
    /// activity does not exist until the upload attaches it). Reached only from the Video tile.
    case lessonVideo(lessonId: String, versionId: String)
    /// member-preview D44: the web viewer on a lesson's draft (or latest published version) or a scheduled lesson,
    /// behind a preview token. Reached only by pushing — no deep link or notification target.
    case lessonPreview(source: LessonPreviewSource)
    /// text-activity D40: the Media grid in pick mode, above the editor; a pick goes back to it by
    /// `ActivityBackgroundPick` and the page pops.
    case chooseActivityBackground(activityId: String)
    /// bible-verse-picker D1/D2: the picker's four pages, each above the last; `flowId` keys the caller,
    /// return depth and used passages in `AppState.biblePickFlows`. `book` is the book number (1-66).
    /// Reached only by pushing — no deep link or notification target (D24).
    case bibleBooks(flowId: UUID)
    case bibleChapters(book: Int, flowId: UUID)
    case bibleVerses(book: Int, chapter: Int, flowId: UUID)
    case bibleReader(book: Int, chapter: Int, verse: Int, flowId: UUID)
    /// notes D17: the note editor on a fresh note; `flowId` is new per open, so two new notes are never
    /// the same destination. Reached only by pushing — no deep link.
    case newNote(flowId: UUID)
    /// notes D17: the note editor on an existing note.
    case noteEditor(noteId: String)
    /// memo-screens D4/D17: one voice memo. `memoId` is the server id, or `local:<localId>` for a memo still
    /// in the upload queue. The TabBar stays, like the notes list.
    case memoDetail(memoId: String)
    /// video-recorder D15, D16: one stored Library video (a queued `local:` row does not open). The TabBar
    /// stays, like the memo page.
    case videoDetail(id: String)
    /// poll-activity D7: the poll editor, over one poll activity. Reached from the poll page's tap in the
    /// lesson editor — pushed, never an overlay; no deep link or notification target.
    case pollEditor(activityId: String)
    /// write-activity D23: the write editor, over one write activity. Reached from the write page's tap in the
    /// lesson editor — pushed, never an overlay; no deep link or notification target.
    case writeEditor(activityId: String)
    /// youtube-activity D17: the YouTube editor, over one youtube activity. Reached from the YouTube page's tap in the
    /// lesson editor — pushed, never an overlay; no deep link or notification target.
    case youtubeEditor(activityId: String)
}

extension UI2Destination {
    static func invitation(_ selection: InvitesHomeMapper.InvitationRowSelection) -> Self {
        switch selection {
        case .invite(let id): return .inviteDetail(id: id)
        case .request(let id): return .requestDetail(id: id)
        }
    }

    /// A page that takes the whole screen, with no TabBar under it.
    var isFullScreen: Bool {
        switch self {
        case .editGroupCover, .editMemberAvatar, .editProgramCover, .chooseCoverFromLibrary: return true
        // program-lesson-add-activity D13: C-081 is pinned to the bottom, so no TabBar sits under it.
        case .activityNew: return true
        // activity-sort D14: C-040's Save is the page's only chrome, so no TabBar.
        case .activitySort: return true
        case .lessonSort: return true
        // text-activity D39: the viewer takes the whole screen, and the background pick is a full-screen
        // picker. Owner 2026-11-08: the editor is full screen too — its own bars are drawn in-screen,
        // so no TabBar sits under it.
        case .activitiesEditor, .lessonVideo, .lessonPreview, .chooseActivityBackground, .pollEditor, .writeEditor, .youtubeEditor: return true
        // bible-verse-picker D2: the picker's pages carry their own header and Select, so no TabBar.
        case .bibleBooks, .bibleChapters, .bibleVerses, .bibleReader: return true
        // notes D17: the editor draws its own chrome, so no TabBar.
        case .newNote, .noteEditor: return true
        // Owner 2026-10-29: no TabBar on any enrollment page — the enrollment's own page, the
        // checklist and its six pickers.
        case .enrollmentHome, .enrollChecklist, .enrollSelectGroup, .enrollSelectProgram, .enrollSelectSchedule,
             .enrollSelectInviteTime, .enrollSelectSync, .enrollSelectAccess: return true
        default: return false
        }
    }
}

/// desktop-preview D21: the confirmation on screen. A fresh `id` per show, so an identical repeat
/// within the 2 s still restarts the timer.
struct UI2Toast: Equatable {
    let id: UUID
    let message: String
}

/// Ephemeral shell state (SPEC D19) — held as @State by UI2Shell, never persisted.
struct UI2ShellModel {
    /// The four root tabs in TabBar order — one NavigationStack each (ui2-members-browse D1).
    static let tabs: [TabBar.Tab] = [.home, .calendar, .search, .profile]

    var tab: TabBar.Tab = .home {
        didSet { if tab != oldValue { WatchLog.note("nav: tab \(tab)") } }
    }
    var section: UI2Section = .home {
        didSet { if section != oldValue { WatchLog.note("nav: section \(section.rawValue)") } }
    }
    /// dashboard-chart-intros D6/D15: Home is the selected tab. A push or a Home re-tap keeps it
    /// true; selecting another tab makes it false, which resets the dashboard's chart intros.
    var homeActive: Bool { tab == .home }
    var expansion: Double = 0
    /// desktop-preview D21: the "Link copied" confirmation; `UI2ToastHost` draws it and clears it after 2 s.
    var toast: UI2Toast?
    mutating func showToast(_ message: String) {
        toast = UI2Toast(id: UUID(), message: message)
    }
    /// C-019 `pin`: the tab TopNav holds still while `expansion` changes — the selected tab for a
    /// morph with no finger on the row, the finger's tab during a row drag (owner 2026-10-29).
    /// Set and cleared by `TopNavHost` only.
    var topNavPin: TopNav.Pin?
    var scrollOffset: CGFloat = 0
    /// media-library D13: bumped by the Media section's TopNav `add`; MediaHomeContainer starts an upload.
    var mediaAddRequest = 0
    /// Bumped by the Library section's TopNav `add`; UI2Shell opens the Add menu with only the rows
    /// that make Library items (owner 2026-11-29).
    var libraryAddRequest = 0
    /// D1/D2: each tab's push path; a tab missing from the map is at its root.
    var paths: [TabBar.Tab: [UI2Destination]] = [:] {
        didSet {
            guard WatchLog.isOn else { return }
            for (tab, path) in paths where path != oldValue[tab] ?? [] {
                WatchLog.note("nav: \(tab) → \(Self.trail(path))")
            }
        }
    }

    /// Watch mode: a path as its destinations' case names only ("root › groupDetail › editGroupField") — no ids or
    /// names, so the log line carries no user data.
    private static func trail(_ path: [UI2Destination]) -> String {
        let names = path.map { String(String(describing: $0).prefix { $0 != "(" }) }
        return (["root"] + names).joined(separator: " › ")
    }
    /// Changes synchronously with each path mutation, even coalesced pop/push of equal routes.
    private var pathRevisions: [TabBar.Tab: UUID] = [:]
    /// video-recorder D25: the recorder is up, over the whole shell.
    var hostedOverlay: HostedOverlay? {
        didSet { if hostedOverlay != oldValue { WatchLog.note("nav: overlay \(hostedOverlay?.rawValue ?? "none")") } }
    }

    enum HostedOverlay: String, Identifiable {
        case videoRecorder = "video-recorder"

        var id: String { rawValue }
    }

    /// The Add menu's rows whose destination this model presents.
    enum AddMenuChoice {
        case recordVideo
    }

    mutating func onSelect(_ choice: AddMenuChoice) {
        switch choice {
        case .recordVideo: hostedOverlay = .videoRecorder
        }
    }

    /// video-recorder D9: a video saved from the + menu lands here.
    mutating func showLibrary() {
        setPath([], for: .home)
        tab = .home
        section = .library
    }

    func navigationOwnership(for tab: TabBar.Tab) -> UUID? { pathRevisions[tab] }

    /// D1: TopNav is part of the Home stack's ROOT page, so a pushed page covers it — no hide logic.
    var showsTopNav: Bool { tab == .home }

    /// image-framing-editor (owner walk 2026-10-27): the image editors are full-screen — the TabBar
    /// is gone while one is the selected tab's top page.
    /// calendar-home D7: and while the Calendar root shows — its screen draws its own bar.
    var showsTabBar: Bool {
        !(path(for: tab).last?.isFullScreen ?? false) && !(tab == .calendar && path(for: .calendar).isEmpty)
    }

    /// calendar-home D18: whether the last bar change must apply without animation. Written with every path
    /// write; the shell's `.animation` reads it in the same render as the `showsTabBar` flip it governs.
    private(set) var barChangeIsInstant = false

    /// calendar-home D18: the Calendar root draws its own bar, so while it enters or leaves view (a push or
    /// pop on the Calendar stack) the shell's bar must not slide in beside it. Full-screen pages on the other
    /// tabs keep `Motion.standard`.
    static func barChangeIsInstant(tab: TabBar.Tab, from old: [UI2Destination], to new: [UI2Destination]) -> Bool {
        tab == .calendar && old.isEmpty != new.isEmpty
    }

    /// C-084: tab switches are instant.
    static func barChangeIsInstant(fromTab old: TabBar.Tab, to new: TabBar.Tab) -> Bool { old != new }

    func path(for tab: TabBar.Tab) -> [UI2Destination] { paths[tab] ?? [] }

    /// ui2-enrollment-create D13: the flows whose checklist is still on some stack — every other
    /// draft is pruned when the paths change.
    var enrollmentFlowIds: Set<UUID> {
        Set(paths.values.flatMap { $0 }.compactMap {
            if case let .enrollChecklist(flowId) = $0 { return flowId } else { return nil }
        })
    }

    /// The stack's `path:` binding writes here — including the system back and edge-swipe pops.
    mutating func setPath(_ path: [UI2Destination], for tab: TabBar.Tab) {
        guard path != self.path(for: tab) else { return }
        barChangeIsInstant = Self.barChangeIsInstant(tab: tab, from: self.path(for: tab), to: path)
        paths[tab] = path
        pathRevisions[tab] = UUID()
    }

    mutating func push(_ destination: UI2Destination, on tab: TabBar.Tab) {
        setPath(path(for: tab) + [destination], for: tab)
    }

    /// bible-verse-picker D12: several pages pushed in order, as ONE path write — Back from the top one
    /// returns to the page below it.
    mutating func push(contentsOf destinations: [UI2Destination], on tab: TabBar.Tab) {
        setPath(path(for: tab) + destinations, for: tab)
    }

    mutating func pop(on tab: TabBar.Tab) {
        guard var path = paths[tab], !path.isEmpty else { return }
        path.removeLast()
        setPath(path, for: tab)
    }

    /// ui2-members-edit D13: the success pop — only while `destination` is still the tab's last
    /// entry, so a swipe-back or a Home re-tap during the save leaves the stack alone.
    mutating func popIfTop(_ destination: UI2Destination, on tab: TabBar.Tab) {
        guard path(for: tab).last == destination else { return }
        pop(on: tab)
    }

    /// ui2-groups-browse D8: the create form's success — `next` replaces `expected` in ONE path
    /// write, only while `expected` is still the tab's last entry (as `popIfTop`), so a swipe-back
    /// or a Home re-tap mid-create writes nothing. Back from `next` returns to what was below.
    mutating func replaceTop(_ expected: UI2Destination, with next: UI2Destination, on tab: TabBar.Tab) {
        guard var path = paths[tab], path.last == expected else { return }
        path[path.count - 1] = next
        setPath(path, for: tab)
    }

    /// invite-member D11: Cancel / Done pop the whole flow back to the page "+" was tapped on.
    mutating func popTo(depth: Int, on tab: TabBar.Tab) {
        let path = path(for: tab)
        guard depth < path.count else { return }
        setPath(Array(path.prefix(max(0, depth))), for: tab)
    }

    /// bible-verse-picker D2/D25: Select — pop to `depth` and optionally push `next`, in ONE path write, so
    /// the whole picker leaves at once and the caller's page is what shows.
    mutating func popToAndPush(depth: Int, push next: UI2Destination?, on tab: TabBar.Tab) {
        var path = Array(path(for: tab).prefix(max(0, depth)))
        if let next { path.append(next) }
        setPath(path, for: tab)
    }

    mutating func apply(_ route: UI2Route) {
        switch route {
        case .tab(let next):
            // ui2-members-browse D20: re-tapping the selected tab with a page pushed pops that
            // tab to its root (the system pop animates it) and changes nothing else.
            if next == tab, !path(for: next).isEmpty {
                setPath([], for: next)
                return
            }
            if next == .home && tab == .home { section = .home }
            if Self.barChangeIsInstant(fromTab: tab, to: next) { barChangeIsInstant = true }
            tab = next
        case .section(let next):
            // SPEC D14(b), revised 2026-10-25: selecting leaves `expansion` as it is.
            section = next
        }
    }
}
