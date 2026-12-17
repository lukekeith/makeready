import XCTest
import SwiftUI
import UIKit
@testable import MakeReady

final class UI2ShellModelTests: XCTestCase {
    /// master-search R1: the Search tab renders the ranked search screen; calendar-home D1: Calendar the calendar.
    func testSearchTabRendersSearchAndCalendarRendersTheCalendar() {
        XCTAssertEqual(UI2Shell.rootPage(for: .search), .search)
        XCTAssertEqual(UI2Shell.rootPage(for: .calendar), .calendar)
    }
    /// calendar-home D7: the Calendar root draws its own tab bar, so the shell's is gone there only.
    func testTheCalendarRootHidesTheShellTabBarAndEveryOtherRootShowsIt() {
        var m = UI2ShellModel()
        for tab in [TabBar.Tab.home, .search, .profile] {
            m.apply(.tab(tab)); XCTAssertTrue(m.showsTabBar, "\(tab)")
        }
        m.apply(.tab(.calendar)); XCTAssertFalse(m.showsTabBar)
        m.apply(.tab(.home)); XCTAssertTrue(m.showsTabBar)
    }
    /// calendar-home D18: the Calendar root's page padding leaves its own bar the bottom edge.
    func testOnlyTheCalendarRootIsFullScreen() {
        XCTAssertTrue(UI2Shell.rootFullScreen(for: .calendar))
        for tab in [TabBar.Tab.home, .search, .profile] { XCTAssertFalse(UI2Shell.rootFullScreen(for: tab)) }
    }

    /// calendar-home D18 (final review): the shell bar changes without animation whenever the Calendar root
    /// enters or leaves view — a push or pop on the Calendar stack, or a tab switch — so two bars never slide.
    func testTheBarChangeIsInstantWhenTheCalendarRootEntersOrLeavesView() {
        let invite = UI2Destination.inviteSelectGroup(returnDepth: 0)
        // Push and pop on the Calendar stack (Invite a member from the Calendar root).
        XCTAssertTrue(UI2ShellModel.barChangeIsInstant(tab: .calendar, from: [], to: [invite]))
        XCTAssertTrue(UI2ShellModel.barChangeIsInstant(tab: .calendar, from: [invite], to: []))
        // A tab switch.
        XCTAssertTrue(UI2ShellModel.barChangeIsInstant(fromTab: .home, to: .calendar))
        XCTAssertTrue(UI2ShellModel.barChangeIsInstant(fromTab: .calendar, to: .search))
        // A full-screen page on Home keeps Motion.standard, in and out.
        XCTAssertFalse(UI2ShellModel.barChangeIsInstant(tab: .home, from: [], to: [.newNote(flowId: UUID())]))
        XCTAssertFalse(UI2ShellModel.barChangeIsInstant(tab: .home, from: [.newNote(flowId: UUID())], to: []))
        // A push deeper on the Calendar stack does not touch the Calendar root.
        XCTAssertFalse(UI2ShellModel.barChangeIsInstant(tab: .calendar, from: [invite], to: [invite, .mediaHome]))
    }
    /// The model records it on every path write, so the shell's bar animation reads it with the change.
    func testThePathWriteRecordsWhetherTheBarChangeIsInstant() {
        var m = UI2ShellModel()
        m.apply(.tab(.calendar))
        m.push(.inviteSelectGroup(returnDepth: 0), on: .calendar)
        XCTAssertTrue(m.barChangeIsInstant); XCTAssertTrue(m.showsTabBar)
        m.pop(on: .calendar); XCTAssertTrue(m.barChangeIsInstant); XCTAssertFalse(m.showsTabBar)
        m.apply(.tab(.home))
        m.push(.newNote(flowId: UUID()), on: .home)
        XCTAssertFalse(m.barChangeIsInstant); XCTAssertFalse(m.showsTabBar)
    }

    func testEntryPoint() {
        let m = UI2ShellModel()
        XCTAssertEqual(m.tab, .home); XCTAssertEqual(m.section, .home); XCTAssertTrue(m.showsTopNav)
    }
    /// video-recorder D25: + → Record a video presents the hosted overlay.
    func testPlusMenuRecordsVideo() {
        var shell = UI2ShellModel()
        shell.onSelect(.recordVideo)
        XCTAssertEqual(shell.hostedOverlay?.id, "video-recorder")
    }
    /// video-recorder D9: Save from the + menu lands on the Library, whatever was open.
    func testASavedVideoLandsOnTheLibrary() {
        var shell = UI2ShellModel()
        shell.push(.createGroup, on: .home)
        shell.tab = .profile
        shell.showLibrary()
        XCTAssertEqual(shell.tab, .home)
        XCTAssertEqual(shell.section, .library)
        XCTAssertTrue(shell.path(for: .home).isEmpty)
    }
    func testPlusMenuRecordVideoRowIsInTheMenu() {
        XCTAssertTrue(UI2Shell.addMenuActions.map(\.label).contains(VideoRecorderEntry.rowLabel))
    }
    /// Owner 2026-11-29: the Library section's TopNav + shows only the rows that make a Library item.
    func testLibraryAddMenuShowsOnlyTheLibraryRows() {
        XCTAssertEqual(UI2Shell.libraryAddMenuActions.map(\.label),
                       [VideoRecorderEntry.rowLabel, MemoEntry.rowLabel, NoteEntry.rowLabel])
        var shell = UI2ShellModel()
        shell.libraryAddRequest += 1
        XCTAssertEqual(shell.libraryAddRequest, 1)
    }
    func testSectionsMatchTopNavContract() {
        XCTAssertEqual(UI2Section.allCases.map(\.rawValue), TopNav.designedTabs)
    }
    /// image-framing-editor (owner walk 2026-10-27): the image editors are full-screen — no TabBar
    /// while one is the selected tab's top page; every other page keeps it.
    func testTabBarHidesUnderTheImageEditors() {
        var m = UI2ShellModel()
        XCTAssertTrue(m.showsTabBar)
        m.push(.createGroup, on: .home)
        XCTAssertTrue(m.showsTabBar)
        m.push(.editGroupCover(groupId: "g", source: .stored), on: .home)
        XCTAssertFalse(m.showsTabBar)
        m.pop(on: .home)
        XCTAssertTrue(m.showsTabBar)
        m.push(.editMemberAvatar(memberId: "m", source: .stored), on: .home)
        XCTAssertFalse(m.showsTabBar)
        m.apply(.tab(.search))
        XCTAssertTrue(m.showsTabBar)
    }
    /// Owner 2026-10-29: every enrollment page is full-screen; the Enrollments list (a Home section) is not.
    func testTabBarHidesOnEveryEnrollmentPage() {
        let id = UUID()
        let pages: [UI2Destination] = [.enrollmentHome(id: "e", name: "Acts"), .enrollChecklist(flowId: id),
                                       .enrollSelectGroup(flowId: id), .enrollSelectProgram(flowId: id),
                                       .enrollSelectSchedule(flowId: id), .enrollSelectInviteTime(flowId: id),
                                       .enrollSelectSync(flowId: id), .enrollSelectAccess(flowId: id)]
        for page in pages {
            var m = UI2ShellModel()
            m.push(page, on: .home)
            XCTAssertFalse(m.showsTabBar, "\(page)")
        }
        XCTAssertTrue(UI2ShellModel().showsTabBar)
    }
    /// Owner walk 2026-10-27: a page's bottom edge is fixed by what the page is, never by the
    /// TabBar's presence — so the bar sliding away under an editor moves nothing on it.
    func testPageBottomPaddingIgnoresTheTabBarsPresence() {
        // The stack already insets 34 (measured on device): a page ends at the bar's top (956 − 84),
        // a full-screen page at the home-indicator clearance (956 − 34).
        XCTAssertEqual(UI2Shell.pageBottomPadding(fullScreen: false, tabBarHeight: 84, safeBottom: 34) + 34, 84)
        XCTAssertEqual(UI2Shell.pageBottomPadding(fullScreen: true, tabBarHeight: 84, safeBottom: 34) + 34, 34)
        XCTAssertTrue(UI2Destination.editGroupCover(groupId: "g", source: .stored).isFullScreen)
        XCTAssertFalse(UI2Destination.createGroup.isFullScreen)
    }
    /// write-activity D23: the write editor takes the whole screen, so no TabBar sits under it.
    func testWriteEditorIsFullScreen() { XCTAssertTrue(UI2Destination.writeEditor(activityId: "w").isFullScreen) }
    /// Agent walk round 3 (X1): over a keyboard the stack insets by the keyboard's height (measured:
    /// a 344 keyboard ended the page 395 above the screen's bottom), and the bar is covered, so a page
    /// reserves nothing and ends at the keyboard. Below the bar's height the bar's top still decides.
    func testPageBottomPaddingReservesNothingOverAKeyboardThatCoversTheBar() {
        func padding(_ keyboard: CGFloat, fullScreen: Bool = false) -> CGFloat {
            UI2Shell.pageBottomPadding(fullScreen: fullScreen, tabBarHeight: 84, safeBottom: 34, keyboardHeight: keyboard)
        }
        XCTAssertEqual(padding(344), 0)
        XCTAssertEqual(padding(84), 0)
        XCTAssertEqual(padding(50) + 50, 84)
        XCTAssertEqual(padding(0) + 34, 84)
        XCTAssertEqual(padding(344, fullScreen: true), 0)
    }
    /// master-search §iphone Pushed pages: the exits to Media and Programs keep the TabBar.
    func testExitDestinationsKeepTheTabBar() {
        XCTAssertFalse(UI2Destination.mediaHome.isFullScreen)
        XCTAssertFalse(UI2Destination.programsHome.isFullScreen)
    }
    func testTopNavOnlyOnHome() {
        var m = UI2ShellModel()
        for tab in [TabBar.Tab.calendar, .search, .profile] { m.apply(.tab(tab)); XCTAssertFalse(m.showsTopNav) }
    }
    func testSectionSurvivesTabRoundTrip() {
        var m = UI2ShellModel()
        m.apply(.section(.groups)); m.scrollOffset = 120
        m.apply(.tab(.search)); m.apply(.tab(.home))
        XCTAssertEqual(m.section, .groups); XCTAssertEqual(m.scrollOffset, 120)
    }
    func testRetapHomeReturnsToHomeSection() {
        var m = UI2ShellModel()
        m.apply(.section(.members)); m.apply(.tab(.home))
        XCTAssertEqual(m.section, .home)
    }
    /// SPEC D14 (revised 2026-10-25): selecting a tab leaves the row as it is — an expanded
    /// row stays expanded (analysis §5.4).
    func testSelectingSectionKeepsExpansion() {
        var m = UI2ShellModel(); m.expansion = 1
        m.apply(.section(.invites))
        XCTAssertEqual(m.section, .invites); XCTAssertEqual(m.expansion, 1)
        m.expansion = 0
        m.apply(.section(.home))
        XCTAssertEqual(m.expansion, 0)
    }

    func testInvitesSectionHasNoPlaceholderPush() {
        var model = UI2ShellModel()
        model.apply(.section(.invites))
        XCTAssertEqual(model.section, .invites)
        XCTAssertTrue(model.path(for: .home).isEmpty)
    }

    // MARK: - ui2-members-browse D1/D2/D20: per-tab push paths

    private let tony = UI2Destination.memberDetail(id: "m1", name: "Tony Stark")

    func testEveryTabStartsAtItsRoot() {
        let m = UI2ShellModel()
        XCTAssertEqual(UI2ShellModel.tabs, [.home, .calendar, .search, .profile])
        for tab in UI2ShellModel.tabs { XCTAssertEqual(m.path(for: tab), []) }
    }

    func testPushAndPopActOnTheNamedTabOnly() {
        var m = UI2ShellModel()
        m.push(tony, on: .home)
        XCTAssertEqual(m.path(for: .home), [tony])
        XCTAssertEqual(m.path(for: .profile), [])
        m.pop(on: .profile)                                    // nothing to pop: no-op
        XCTAssertEqual(m.path(for: .home), [tony])
        m.pop(on: .home)
        XCTAssertEqual(m.path(for: .home), [])
        m.pop(on: .home)                                       // popping an empty path is safe
        XCTAssertEqual(m.path(for: .home), [])
    }

    /// D2: leaving a tab and coming back restores its pushed page.
    func testAPushedPageSurvivesATabRoundTrip() {
        var m = UI2ShellModel()
        m.apply(.section(.members))
        m.push(tony, on: .home)
        m.apply(.tab(.search))
        XCTAssertEqual(m.tab, .search)
        XCTAssertEqual(m.path(for: .search), [])
        m.apply(.tab(.home))
        XCTAssertEqual(m.path(for: .home), [tony])
        XCTAssertEqual(m.section, .members)
    }

    /// D20: re-tapping the selected tab with a page pushed pops to the root and keeps the section.
    func testRetapWithAPushedPagePopsToTheRootOnly() {
        var m = UI2ShellModel()
        m.apply(.section(.members))
        m.push(tony, on: .home)
        m.push(.memberDetail(id: "m2", name: "Clark Kent"), on: .home)
        m.apply(.tab(.home))
        XCTAssertEqual(m.path(for: .home), [])
        XCTAssertEqual(m.section, .members)
        XCTAssertEqual(m.tab, .home)
    }

    /// D20: with an empty path the re-tap keeps today's behaviour (`.home` section).
    func testRetapWithAnEmptyPathResetsTheSectionAsBefore() {
        var m = UI2ShellModel()
        m.apply(.section(.members))
        m.apply(.tab(.home))
        XCTAssertEqual(m.section, .home)
    }

    func testSetPathIsTheStackBinding() {
        var m = UI2ShellModel()
        m.setPath([tony], for: .home)
        XCTAssertEqual(m.path(for: .home), [tony])
        m.setPath([], for: .home)                              // the system edge-swipe pop writes this
        XCTAssertEqual(m.path(for: .home), [])
    }

    func testTopNavStaysARootPageFact() {
        var m = UI2ShellModel()
        m.push(tony, on: .home)
        XCTAssertTrue(m.showsTopNav)                           // D1: no hide logic — the pushed page covers it
    }

    /// F2: the re-armed edge swipe may begin only when there is a page to pop.
    @MainActor
    func testPopGestureBeginsOnlyAboveTheRoot() {
        let nav = UINavigationController(rootViewController: UIViewController())
        let delegate = UI2PopGestureDelegate()
        delegate.navigationController = nav
        let gesture = UIScreenEdgePanGestureRecognizer()
        XCTAssertFalse(delegate.gestureRecognizerShouldBegin(gesture))
        nav.pushViewController(UIViewController(), animated: false)
        XCTAssertTrue(delegate.gestureRecognizerShouldBegin(gesture))
        XCTAssertFalse(UI2PopGestureDelegate().gestureRecognizerShouldBegin(gesture))   // no stack known
    }

    /// group-cover-image D26: a page with unsaved work vetoes the edge swipe and is told about it
    /// (Edit cover then asks to discard); with nothing to lose the swipe pops as before.
    @MainActor
    func testBackSwipeGuardVetoesThePop() {
        let nav = UINavigationController(rootViewController: UIViewController())
        nav.pushViewController(UIViewController(), animated: false)
        let backSwipe = UI2BackSwipeGuard()
        let delegate = UI2PopGestureDelegate()
        delegate.navigationController = nav
        delegate.backSwipe = backSwipe
        let gesture = UIScreenEdgePanGestureRecognizer()
        var blocked = 0
        backSwipe.onBlockedBackSwipe = { blocked += 1 }

        XCTAssertTrue(delegate.gestureRecognizerShouldBegin(gesture))      // nothing to lose → pops
        XCTAssertEqual(blocked, 0)

        backSwipe.blocksBackSwipe = { true }
        XCTAssertFalse(delegate.gestureRecognizerShouldBegin(gesture))     // unsaved work → vetoed
        XCTAssertEqual(blocked, 1)

        nav.popViewController(animated: false)
        XCTAssertFalse(delegate.gestureRecognizerShouldBegin(gesture))     // at the root → no pop, no prompt
        XCTAssertEqual(blocked, 1)
    }

    // MARK: - ui2-members-edit D2 / D13: the edit page on the member page

    private var editPhone: UI2Destination { .editMemberField(memberId: "m1", field: .phone) }

    /// D2: a field-row tap pushes its edit page above the member page.
    func testEditFieldPushesAboveTheMemberPage() {
        var m = UI2ShellModel()
        m.push(tony, on: .home)
        m.push(editPhone, on: .home)
        XCTAssertEqual(m.path(for: .home), [tony, editPhone])
        XCTAssertNotEqual(editPhone, .editMemberField(memberId: "m1", field: .email))
        XCTAssertNotEqual(editPhone, .editMemberField(memberId: "m2", field: .phone))
    }

    /// D13: the success pop fires only while THIS edit page is still the last entry — a
    /// swipe-back, another page on top or a Home re-tap during the save leaves the stack alone.
    func testPopIfTopPopsOnlyWhenTheEditPageIsStillOnTop() {
        var m = UI2ShellModel()
        m.push(tony, on: .home)
        m.push(editPhone, on: .home)
        m.popIfTop(editPhone, on: .home)
        XCTAssertEqual(m.path(for: .home), [tony])
        m.popIfTop(editPhone, on: .home)                       // already swiped back: no-op
        XCTAssertEqual(m.path(for: .home), [tony])
        m.push(.editMemberField(memberId: "m1", field: .email), on: .home)
        m.popIfTop(editPhone, on: .home)                       // another page on top: no-op
        XCTAssertEqual(m.path(for: .home).count, 2)
        m.push(editPhone, on: .home)
        m.apply(.tab(.home))                                   // D20 re-tap empties the path
        m.popIfTop(editPhone, on: .home)
        XCTAssertEqual(m.path(for: .home), [])
        m.push(editPhone, on: .home)
        m.popIfTop(editPhone, on: .profile)                    // another tab: no-op
        XCTAssertEqual(m.path(for: .home), [editPhone])
    }

    // MARK: - invite-member D11: the whole-flow pop

    func testPopToDepthDropsEveryInvitePageAboveTheEntry() {
        var m = UI2ShellModel()
        m.push(tony, on: .home)                                         // depth 1 when "+" is tapped
        m.push(.inviteSelectGroup(returnDepth: 1), on: .home)
        m.push(.inviteMember(groupId: "g1", returnDepth: 1), on: .home)
        m.popTo(depth: 1, on: .home)
        XCTAssertEqual(m.path(for: .home), [tony])
    }

    func testPopToDepthAtOrAboveTheCountIsANoOp() {
        var m = UI2ShellModel()
        m.push(.inviteMember(groupId: "g1", returnDepth: 0), on: .calendar)
        m.popTo(depth: 3, on: .calendar)
        XCTAssertEqual(m.path(for: .calendar), [.inviteMember(groupId: "g1", returnDepth: 0)])
        m.popTo(depth: 0, on: .calendar)
        XCTAssertEqual(m.path(for: .calendar), [])
        m.popTo(depth: -1, on: .calendar)                               // never negative
        XCTAssertEqual(m.path(for: .calendar), [])
    }


    // MARK: - ui2-groups-browse D8 / T17: the guarded replace

    /// D8: one path write — the top entry becomes the new page; back returns to what was below.
    func testReplaceTopSwapsOnlyTheLastEntry() {
        var m = UI2ShellModel()
        m.push(tony, on: .home)
        m.push(editPhone, on: .home)
        m.replaceTop(editPhone, with: .memberDetail(id: "m2", name: "Clark Kent"), on: .home)
        XCTAssertEqual(m.path(for: .home), [tony, .memberDetail(id: "m2", name: "Clark Kent")])
    }

    /// D8: swiped back mid-create (the form is no longer on top) → nothing is written.
    func testReplaceTopIsANoOpWhenTheExpectedPageIsNotOnTop() {
        var m = UI2ShellModel()
        m.push(tony, on: .home)
        m.push(editPhone, on: .home)
        m.setPath([tony], for: .home)                                    // the system edge-swipe pop
        m.replaceTop(editPhone, with: .memberDetail(id: "m2", name: "Clark Kent"), on: .home)
        XCTAssertEqual(m.path(for: .home), [tony])
        m.replaceTop(editPhone, with: tony, on: .profile)                // empty tab: no-op
        XCTAssertEqual(m.path(for: .profile), [])
    }

    // ui2-enrollments-browse R2/D7/D28: one enrollment's page, pushed on the stack it was tapped on.
    /// Owner 2026-10-29: the enrollment page is full-screen (no TabBar), like the rest of the flow.
    func testEnrollmentHomePushesFullScreenAndPopsOnlyWhenOnTop() {
        var m = UI2ShellModel()
        let page = UI2Destination.enrollmentHome(id: "e1", name: "Romans")
        m.push(page, on: .home)
        XCTAssertEqual(m.path(for: .home), [page])
        XCTAssertFalse(m.showsTabBar)
        XCTAssertTrue(page.isFullScreen)
        XCTAssertTrue(m.enrollmentFlowIds.isEmpty)                  // not a checklist: prune ignores it
        m.popIfTop(.enrollmentHome(id: "e2", name: "Romans"), on: .home)
        XCTAssertEqual(m.path(for: .home), [page])
        m.popIfTop(page, on: .home)
        XCTAssertTrue(m.path(for: .home).isEmpty)
    }

    func testEnrollmentHomeIsKeyedByItsId() {
        XCTAssertNotEqual(UI2Destination.enrollmentHome(id: "e1", name: "A"), .enrollmentHome(id: "e2", name: "A"))
        XCTAssertNotEqual(UI2Destination.enrollmentHome(id: "e1", name: "A"), .studyProgramHome(id: "e1", name: "A"))
    }

    // MARK: - ui2-groups-browse D1/D3/D7/D8: the group routes

    private let walkGroup = UI2Destination.groupDetail(id: "g9", name: "Walk Test Group")

    /// D1: the group page is keyed by id and name, and pushes on the Home stack like any page.
    func testGroupDetailPushesOnTheHomeStack() {
        var m = UI2ShellModel()
        m.apply(.section(.groups))
        m.push(walkGroup, on: .home)
        XCTAssertEqual(m.path(for: .home), [walkGroup])
        XCTAssertNotEqual(walkGroup, .groupDetail(id: "g8", name: "Walk Test Group"))
        m.push(.memberDetail(id: "m1", name: "Tony Stark"), on: .home)   // D7: member row
        XCTAssertEqual(m.path(for: .home).count, 2)
    }

    /// D8: TopNav `+` pushes the form; success replaces it with the new group's page; back → Groups.
    func testCreateGroupIsReplacedByTheNewGroupsPage() {
        var m = UI2ShellModel()
        m.apply(.section(.groups))
        m.push(.createGroup, on: .home)
        m.replaceTop(.createGroup, with: walkGroup, on: .home)
        XCTAssertEqual(m.path(for: .home), [walkGroup])
        m.pop(on: .home)
        XCTAssertEqual(m.path(for: .home), [])
        XCTAssertEqual(m.section, .groups)
    }

    /// D8: swiped back mid-create → the success writes nothing.
    func testCreateSwipedBackMidCreateWritesNothing() {
        var m = UI2ShellModel()
        m.push(.createGroup, on: .home)
        m.setPath([], for: .home)
        m.replaceTop(.createGroup, with: walkGroup, on: .home)
        XCTAssertEqual(m.path(for: .home), [])
    }

    /// ui2-programs D11: the program cover editor is full-screen; the program pages are not.
    func testProgramCoverEditorIsFullScreen() {
        XCTAssertTrue(UI2Destination.editProgramCover(programId: "p1", source: .stored).isFullScreen)
        XCTAssertFalse(UI2Destination.studyProgramHome(id: "p1", name: "Walk").isFullScreen)
        XCTAssertFalse(UI2Destination.createStudyProgram.isFullScreen)
        XCTAssertFalse(UI2Destination.editProgramField(programId: "p1", field: .name).isFullScreen)
    }

    /// lesson-polish D12: Edit lesson keeps the TabBar, as the program's field pages do.
    func testEditLessonTitleKeepsTheTabBar() {
        XCTAssertFalse(UI2Destination.editLessonTitle(programId: "p1", lessonId: "l1").isFullScreen)
    }

    /// program-lesson-add-activity D13: the picker takes the whole screen, so no TabBar sits under C-081.
    func testActivityNewIsFullScreen() {
        XCTAssertTrue(UI2Destination.activityNew(programId: "p1", lessonId: "l1").isFullScreen)
    }

    /// activity-sort D14: the Sort activities page takes the whole screen.
    func testActivitySortIsFullScreen() {
        XCTAssertTrue(UI2Destination.activitySort(programId: "p1", lessonId: "l1").isFullScreen)
    }

    /// lesson-sort D15: the Sort lessons page takes the whole screen.
    func testLessonSortIsFullScreen() { XCTAssertTrue(UI2Destination.lessonSort(programId: "p1").isFullScreen) }

    /// ui2-programs D8: a created program replaces the create form; back returns below it.
    func testCreatedProgramReplacesTheCreateForm() {
        var m = UI2ShellModel()
        m.push(.createStudyProgram, on: .home)
        m.replaceTop(.createStudyProgram, with: .studyProgramHome(id: "p9", name: "Walk"), on: .home)
        XCTAssertEqual(m.path(for: .home), [.studyProgramHome(id: "p9", name: "Walk")])
    }

    /// ui2-programs D10: a settings row label maps to its field; Lessons and Group leader do not.
    func testProgramRowLabelsMapToFields() {
        XCTAssertEqual(ProgramField(label: "Study name"), .name)
        XCTAssertEqual(ProgramField(label: "Member directory access"), .directoryAccess)
        XCTAssertNil(ProgramField(label: "Lessons"))
        XCTAssertNil(ProgramField(label: "Group leader"))
    }

    /// D7: a member page's group row opens that group (rows are `memberGroupsById` in order).
    func testMemberPageGroupRowOpensTheGroup() {
        let groups = [MemberGroupItem(id: "g1", name: "Young professionals"), MemberGroupItem(id: "g2", name: "The kids")]
        XCTAssertEqual(MemberProfileContainer.groupDestination(groups, row: 1), .groupDetail(id: "g2", name: "The kids"))
        XCTAssertNil(MemberProfileContainer.groupDestination(groups, row: 2))
        XCTAssertNil(MemberProfileContainer.groupDestination(nil, row: 0))
    }

    // ui2-enrollment-create D2/D13: the flow's seven pages, and the flow ids still on a stack.
    func testEnrollmentFlowIdsAreTheChecklistsOnAnyPath() {
        var model = UI2ShellModel()
        let a = UUID(), b = UUID()
        model.push(.enrollChecklist(flowId: a), on: .home)
        model.push(.enrollSelectGroup(flowId: a), on: .home)
        model.push(.enrollChecklist(flowId: b), on: .calendar)
        XCTAssertEqual(model.enrollmentFlowIds, [a, b])
        model.pop(on: .home); model.pop(on: .home)
        XCTAssertEqual(model.enrollmentFlowIds, [b])
    }
    func testNavigationOwnershipChangesAcrossCoalescedSameDestinationReplacement() {
        var model = UI2ShellModel()
        let page = UI2Destination.memberDetail(id: "same", name: "Same")
        model.push(page, on: .home)
        let original = model.navigationOwnership(for: .home)
        XCTAssertNotNil(original)
        model.pop(on: .home)
        model.push(page, on: .home)
        XCTAssertEqual(model.path(for: .home).last, page)
        XCTAssertNotEqual(model.navigationOwnership(for: .home), original)
        let replacement = model.navigationOwnership(for: .home)
        model.setPath(model.path(for: .home), for: .home)
        XCTAssertEqual(model.navigationOwnership(for: .home), replacement)
    }

    func testInvitationSelectionsKeepKindAndUseCompletePushedRoutes() {
        XCTAssertEqual(UI2Destination.invitation(.invite(id: "i1")), .inviteDetail(id: "i1"))
        XCTAssertEqual(UI2Destination.invitation(.request(id: "reviewed")), .requestDetail(id: "reviewed"))
        var model = UI2ShellModel()
        model.push(.requestDetail(id: "reviewed"), on: .home)
        XCTAssertTrue(model.showsTabBar)
        model.popIfTop(.inviteDetail(id: "reviewed"), on: .home)
        XCTAssertEqual(model.path(for: .home), [.requestDetail(id: "reviewed")])
    }

    /// bible-verse-picker D2: every picker page is full-screen (no TabBar under it).
    func testPickerPagesAreFullScreen() {
        let f = UUID()
        for d in [UI2Destination.bibleBooks(flowId: f), .bibleChapters(book: 43, flowId: f),
                  .bibleVerses(book: 43, chapter: 3, flowId: f), .bibleReader(book: 43, chapter: 3, verse: 16, flowId: f)] {
            XCTAssertTrue(d.isFullScreen)
        }
    }

    /// Counts the path writes a navigator makes: the shell model behind a binding that tallies each set.
    private final class PathRecorder {
        var model = UI2ShellModel()
        var writes = 0
        var depth: Int { model.path(for: .home).count }
        lazy var navigator = UI2Navigator.bound(
            to: Binding(get: { self.model }, set: { self.model = $0; self.writes += 1 }), tab: .home)

        init(depth: Int) {
            model.setPath((0..<depth).map { _ in UI2Destination.mediaHome }, for: .home)
        }
    }

    /// D2/D25: Select leaves the whole picker in one write — pop to the caller's depth, push nothing.
    func testPopToAndPushIsOnePathWrite() {
        let path = PathRecorder(depth: 6)
        path.navigator.popToAndPush(2, nil)
        XCTAssertEqual(path.depth, 2); XCTAssertEqual(path.writes, 1)
    }

    func testPopToAndPushPushesTheReplacementInTheSameWrite() {
        let path = PathRecorder(depth: 4)
        path.navigator.popToAndPush(1, .programsHome)
        XCTAssertEqual(path.model.path(for: .home), [.mediaHome, .programsHome]); XCTAssertEqual(path.writes, 1)
    }

    /// bible-verse-picker D12: Change passage pushes Books and the Reader over it in one write.
    func testPushAllIsOnePathWrite() {
        let path = PathRecorder(depth: 1)
        path.navigator.pushAll([.mediaHome, .programsHome])
        XCTAssertEqual(path.model.path(for: .home).suffix(2), [.mediaHome, .programsHome])
        XCTAssertEqual(path.depth, 3); XCTAssertEqual(path.writes, 1)
    }

    /// desktop-preview D21: every show makes a new id, so a repeat restarts the timer; the bound navigator reaches it.
    func testShowToastMakesANewIdEachTime() {
        var model = UI2ShellModel()
        model.showToast("Link copied")
        let first = model.toast
        model.showToast("Link copied")
        XCTAssertEqual(model.toast?.message, "Link copied")
        XCTAssertNotEqual(model.toast?.id, first?.id)
        var bound = UI2ShellModel()
        UI2Navigator.bound(to: Binding(get: { bound }, set: { bound = $0 }), tab: .calendar).showToast("Hi")
        XCTAssertEqual(bound.toast?.message, "Hi")
    }

    /// desktop-preview D11, D21: the toast is on screen 2 s, and an expiry clears only the toast it was started for.
    func testTheToastClearsAfterTwoSecondsOnlyIfStillShown() {
        XCTAssertEqual(UI2ToastHost.duration, .seconds(2))
        let shown = UI2Toast(id: UUID(), message: "Link copied")
        XCTAssertNil(UI2ToastHost.cleared(current: shown, expiredId: shown.id))
        XCTAssertEqual(UI2ToastHost.cleared(current: shown, expiredId: UUID()), shown)
    }
}
