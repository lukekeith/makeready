import SwiftUI
import UIKit
import XCTest
@testable import MakeReady

/// ui2-programs D5/D7/D10: the program page's pure decisions.
@MainActor
final class StudyProgramHomeContainerTests: XCTestCase {
    /// D1, D4, D47: Cancel creates nothing; Select closes at once and creates once with the marked theme; Retry re-posts it.
    func testSelectCreatesOnceWithTheMarkedThemeAndRetryRepostsIt() async {
        struct Boom: Error {}
        var posted: [String?] = []; var fail = false; var retry: (() -> Void)?
        let flow = StudyProgramHomeContainer.ThemeSheetFlow(
            add: { theme in posted.append(theme); try await Task.sleep(nanoseconds: 20_000_000); if fail { throw Boom() } },
            onFailure: { _, again in retry = again })
        flow.open(); flow.cancel()
        XCTAssertFalse(flow.isOpen); XCTAssertTrue(posted.isEmpty)
        flow.open()
        async let first: Void = flow.confirm(theme: "evergreen")
        async let second: Void = flow.confirm(theme: "evergreen")
        _ = await (first, second)
        XCTAssertEqual(posted, ["evergreen"]); XCTAssertFalse(flow.isOpen)
        await flow.confirm(theme: nil)
        fail = true
        await flow.confirm(theme: "garden")
        fail = false; retry?()
        try? await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertEqual(posted, ["evergreen", nil, "garden", "garden"]); XCTAssertFalse(flow.isOpen)
    }

    func testLoadFailureClassification() {
        XCTAssertEqual(StudyProgramHomeContainer.loadFailure(for: APIHTTPError(status: 404, message: nil)), .gone)
        XCTAssertEqual(StudyProgramHomeContainer.loadFailure(for: APIError.unauthorized), .signOut)
        XCTAssertEqual(StudyProgramHomeContainer.loadFailure(for: CancellationError()), .cancelled)
        XCTAssertEqual(StudyProgramHomeContainer.loadFailure(for: APIHTTPError(status: 500, message: nil)), .failed)
    }

    /// program-lesson-add-activity D10/D17: the picker's strip — activities by position, then the placeholder, active.
    func testActivityNewStripListsActivitiesThenThePlaceholder() {
        func summary(_ id: String, _ position: Int, _ title: String) -> ActivitySummary {
            let json = #"{"id":"\#(id)","activityKey":"k","position":\#(position),"kind":"text","title":"\#(title)","document":{"schemaVersion":1,"kind":"text"}}"#
            return try! JSONDecoder.apiDecoder.decode(ActivitySummary.self, from: Data(json.utf8))
        }
        let lesson = Lesson(id: "l1", position: 1, title: "A",
                            activities: [summary("a2", 1, "Second"), summary("a1", 0, "First")])
        let s = ActivityNewMapper.state(lesson: lesson, catalogue: .builtIn)
        XCTAssertEqual(s.slideIDs, ["a1", "a2", "placeholder"])
        XCTAssertEqual(s.slideLabels, ["First", "Second", "New activity"])
        // The existing chips carry their screenshots (the program-home rail's rule); the placeholder has none.
        XCTAssertEqual(s.slideImages, [ActivityThumbnail.key(in: .builtIn, for: lesson.activities[1]),
                                       ActivityThumbnail.key(in: .builtIn, for: lesson.activities[0]), ""])
        XCTAssertEqual(s.activeID, "placeholder")
        XCTAssertEqual(s.pendingType, "")
        XCTAssertFalse(s.createFailed)
    }

    /// D17: a lesson missing from AppState shows the placeholder alone.
    func testActivityNewWithoutTheLessonShowsThePlaceholderAlone() {
        let s = ActivityNewMapper.state(lesson: nil, catalogue: .builtIn)
        XCTAssertEqual(s.slideIDs, ["placeholder"])
        XCTAssertEqual(s.slideLabels, ["New activity"])
    }

    func testSettingsRowsOpenTheirEditPageOnceLoaded() {
        let program = StudyProgram(id: "p1", name: "Walk")
        XCTAssertEqual(StudyProgramHomeContainer.editDestination(programId: "p1", label: "Age", program: program),
                       .editProgramField(programId: "p1", field: .ageRange))
        XCTAssertNil(StudyProgramHomeContainer.editDestination(programId: "p1", label: "Lessons", program: program))
        XCTAssertNil(StudyProgramHomeContainer.editDestination(programId: "p1", label: "Age", program: nil))
    }

    func testImageURLsSkipEmpties() {
        var s = StudyProgramHomeMapper.state(.init(name: "", program: nil, lessons: [], enrollments: [], failed: false, activeDay: 1, catalogue: .builtIn),
                                             timeZone: .current)
        s.coverURL = "https://c"
        s.lessonSlideImages = [["https://s", ""]]
        s.enrollmentPhotoURLs = ["", "https://g"]
        XCTAssertEqual(StudyProgramHomeContainer.imageURLs(s), ["https://c", "https://s"])   // rows load list copies
    }

    /// lesson-sort D5: the sort button shows once the program is loaded and has 2 or more lessons.
    func testSortLessonsNeedsTwoLessons() {
        func decode<T: Decodable>(_ json: String) -> T { try! JSONDecoder.apiDecoder.decode(T.self, from: Data(json.utf8)) }
        func lesson(_ id: String, position: Int) -> Lesson {
            decode(#"{"id":"\#(id)","programId":"p1","position":\#(position),"title":"Day \#(position)","activities":[],"createdAt":"2026-10-28T00:00:00Z","updatedAt":"2026-10-28T00:00:00Z"}"#)
        }
        let program: StudyProgram = decode(#"{"id":"p1","title":"Walk","createdAt":"2026-10-28T00:00:00Z","updatedAt":"2026-10-28T00:00:00Z"}"#)
        func shows(_ program: StudyProgram?, _ lessons: [Lesson]) -> Bool {
            StudyProgramHomeMapper.state(.init(name: "", program: program, lessons: lessons, enrollments: [], failed: false, activeDay: 1, catalogue: .builtIn),
                                         timeZone: .current).showsSortLessons
        }
        let two = [lesson("l1", position: 1), lesson("l2", position: 2)]
        XCTAssertEqual([shows(program, two), shows(program, [two[0]]), shows(program, []), shows(nil, two)], [true, false, false, false])
    }

    /// D12: the closures d2m delivered are the names the container calls.
    func testProgramPageTakesBothLessonClosures() {
        let state = StudyProgramHomeMapper.state(.init(name: "", program: nil, lessons: [], enrollments: [], failed: false, activeDay: 1, catalogue: .builtIn),
                                                 timeZone: .current)
        _ = StudyProgramHomeScreen(state: state, onAddActivity: { _ in }, onOpenLessonMenu: { _ in })
    }

    /// D13/F5: the 775pt minimum is gone, so the picker fits a proposed 700pt.
    func testActivityNewFitsAPhone() {
        let host = UIHostingController(rootView: ActivityNewScreen(state: .populated))
        XCTAssertLessThanOrEqual(host.sizeThatFits(in: CGSize(width: 390, height: 700)).height, 700)
    }

    /// program-lesson-add-activity D4/D16, lesson-polish D6: the chevron menu's rows, in order.
    func testLessonMenuRowsInOrderWithGlyphsAndTones() {
        let rows = StudyProgramHomeContainer.lessonMenuRows(lessonCount: 2)
        XCTAssertEqual(rows.map(\.label), ["Add activity", "Edit lesson", "Delete lesson"])
        XCTAssertEqual(rows.map(\.glyph), ["add-large-carbon", "edit", "trash-2"])
        // A glyph the library lacks draws the dashed error stub, so every row must resolve.
        for row in rows { XCTAssertNotNil(GlyphName(rawValue: row.glyph), row.glyph) }
        XCTAssertEqual(rows.map(\.tone), [.standard, .standard, .destructive])
        XCTAssertEqual(StudyProgramHomeContainer.LessonMenuChoice(rawValue: rows[1].label), .editLesson)
    }

    // MARK: member-preview D2, D8, D33 — the chevron's Preview lesson row

    private func previewLesson(draft: String?, published: String? = nil, activities: Int = 2) -> Lesson {
        let rows = (0..<activities).map { n in
            #"{"id":"a\#(n)","activityKey":"k\#(n)","position":\#(activities - n),"kind":"text","title":"T","document":{"schemaVersion":1,"kind":"text"}}"#
        }
        let acts = rows.map { try! JSONDecoder.apiDecoder.decode(ActivitySummary.self, from: Data($0.utf8)) }
        var lesson = Lesson(id: "L1", position: 1, title: "T", activities: acts)
        lesson.draftVersionId = draft
        lesson.publishedVersionId = published
        return lesson
    }

    func testChevronPreviewIsFirstWithTheEyeGlyph() {
        let rows = StudyProgramHomeContainer.lessonMenuRows(lessonCount: 2, lesson: previewLesson(draft: "D1"))
        XCTAssertEqual(rows.map(\.label), ["Preview lesson", "Copy desktop link", "Add activity", "Edit lesson", "Delete lesson"])
        XCTAssertEqual(rows.first?.glyph, "eye")
        XCTAssertEqual(StudyProgramHomeContainer.LessonMenuChoice(rawValue: rows[0].label), .previewLesson)
    }

    /// desktop-preview D10: Copy desktop link sits right after Preview lesson, with the copy glyph.
    func testCopyDesktopLinkFollowsPreviewLesson() {
        let rows = StudyProgramHomeContainer.lessonMenuRows(lessonCount: 2, lesson: previewLesson(draft: "D1"))
        XCTAssertEqual(rows.map(\.label).prefix(2), ["Preview lesson", "Copy desktop link"])
        XCTAssertEqual(rows[1].glyph, "copy")
        XCTAssertNotNil(GlyphName(rawValue: rows[1].glyph))
    }

    /// desktop-preview D10: no version, no Preview and no link.
    func testCopyDesktopLinkHidesWithPreview() {
        let rows = StudyProgramHomeContainer.lessonMenuRows(lessonCount: 2, lesson: previewLesson(draft: nil))
        XCTAssertFalse(rows.map(\.label).contains("Copy desktop link"))
        XCTAssertEqual(StudyProgramHomeContainer.LessonMenuChoice(rawValue: "Copy desktop link"), .copyDesktopLink)
    }

    func testChevronPreviewShowsForAPublishedOnlyLesson() {
        let rows = StudyProgramHomeContainer.lessonMenuRows(lessonCount: 2, lesson: previewLesson(draft: nil, published: "P1"))
        XCTAssertEqual(rows.first?.label, "Preview lesson")
    }

    func testChevronPreviewHiddenWithNoVersion() {
        let rows = StudyProgramHomeContainer.lessonMenuRows(lessonCount: 2, lesson: previewLesson(draft: nil))
        XCTAssertFalse(rows.contains { $0.label == "Preview lesson" })
    }

    func testChevronPreviewAlwaysOpensTheWebViewer() {
        XCTAssertEqual(StudyProgramHomeContainer.previewDestination(for: previewLesson(draft: "D1", published: "P1")),
                       .lessonPreview(source: .lesson(id: "L1")))
        XCTAssertEqual(StudyProgramHomeContainer.previewDestination(for: previewLesson(draft: nil, published: "P1")),
                       .lessonPreview(source: .lesson(id: "L1")))
        XCTAssertEqual(StudyProgramHomeContainer.previewDestination(for: previewLesson(draft: "D1", activities: 0)),
                       .lessonPreview(source: .lesson(id: "L1")))   // F13
    }

    func testChevronPreviewWithNoVersionHasNoDestination() {
        XCTAssertNil(StudyProgramHomeContainer.previewDestination(for: previewLesson(draft: nil)))
    }

    /// lesson-polish D5: a lesson's sort icon is enabled from 2 activities, per lesson in position order.
    func testALessonSortsFromTwoActivities() {
        func lesson(_ position: Int, _ activities: Int) -> Lesson {
            let rows = (0..<activities).map { n in
                #"{"id":"a\#(position)-\#(n)","activityKey":"k\#(n)","position":\#(n),"kind":"text","title":"T","document":{"schemaVersion":1,"kind":"text"}}"#
            }
            return Lesson(id: "l\(position)", position: position, title: "T", activities: rows.map {
                try! JSONDecoder.apiDecoder.decode(ActivitySummary.self, from: Data($0.utf8))
            })
        }
        let state = StudyProgramHomeMapper.state(.init(name: "", program: StudyProgram(id: "p1", name: "Walk"),
                                                       lessons: [lesson(3, 2), lesson(1, 0), lesson(2, 1), lesson(4, 3)],
                                                       enrollments: [], failed: false, activeDay: 1, catalogue: .builtIn), timeZone: .current)
        XCTAssertEqual(state.lessonSortEnabled, [false, false, true, true])
    }

    /// D5: the only lesson can't be deleted.
    func testLessonMenuTitleNamesTheDayAndTitle() {
        XCTAssertEqual(StudyProgramHomeContainer.lessonMenuTitle(dayNumber: 15, title: "It is evident"), "Day 15 · It is evident")
    }

    func testLessonMenuTitleIsOnlyTheDayWithNoTitle() {
        XCTAssertEqual(StudyProgramHomeContainer.lessonMenuTitle(dayNumber: 15, title: nil), "Day 15")
        XCTAssertEqual(StudyProgramHomeContainer.lessonMenuTitle(dayNumber: 15, title: ""), "Day 15")
        XCTAssertEqual(StudyProgramHomeContainer.lessonMenuTitle(dayNumber: 15, title: "   "), "Day 15")
    }

    func testLessonMenuOmitsDeleteForTheOnlyLesson() {
        XCTAssertEqual(StudyProgramHomeContainer.lessonMenuRows(lessonCount: 1).map(\.label), ["Add activity", "Edit lesson"])
    }

    /// D8/D9: the confirmation copy and the failure banner.
    func testDeleteConfirmationStrings() {
        XCTAssertEqual(StudyProgramHomeContainer.deleteLessonConfirmTitle, "Delete lesson?")
        XCTAssertEqual(StudyProgramHomeContainer.deleteLessonConfirmMessage, "This lesson and its activities will be permanently deleted.")
        XCTAssertEqual(StudyProgramHomeContainer.deleteLessonConfirmAction.label, "Delete lesson")
        XCTAssertEqual(StudyProgramHomeContainer.deleteLessonConfirmAction.tone, .destructive)
        XCTAssertEqual(StudyProgramHomeContainer.deleteLessonFailedMessage, "Couldn't delete the lesson")
    }

    /// D15/D19: cancelled is silent, 401 signs out, everything else (404 included) is the banner.
    func testDeleteFailureRouting() {
        XCTAssertEqual(StudyProgramHomeContainer.deleteFailure(for: CancellationError()), .silent)
        XCTAssertEqual(StudyProgramHomeContainer.deleteFailure(for: APIError.unauthorized), .signOut)
        XCTAssertEqual(StudyProgramHomeContainer.deleteFailure(for: APIHTTPError(status: 404, message: nil)), .banner)
        XCTAssertEqual(StudyProgramHomeContainer.deleteFailure(for: APIError.serverError("nope")), .banner)
    }

    /// D16: the index the screen sends maps to the right lesson by day order.
    func testLessonIDFollowsDayOrder() {
        let lessons = [Lesson(id: "l2", position: 2, title: ""), Lesson(id: "l1", position: 1, title: "")]
        XCTAssertEqual(StudyProgramHomeContainer.lessonID(at: 0, in: lessons), "l1")
        XCTAssertEqual(StudyProgramHomeContainer.lessonID(at: 1, in: lessons), "l2")
        XCTAssertNil(StudyProgramHomeContainer.lessonID(at: 2, in: lessons))
    }
}

/// program-day-rail-sticky: a day chip's scroll must leave the whole lesson visible, its title row below
/// the pinned rail. Measured in the real scroll view, because the landing is SwiftUI's.
@MainActor
extension StudyProgramHomeContainerTests {
    private final class ProxyBox { var proxy: ScrollViewProxy? }

    func testASelectedDayLandsItsTitleRowBelowThePinnedRail() throws {
        var state = StudyProgramHomeScreen.State.populated
        let count = 12
        state.dayCount = count
        state.lessonNumbers = Array(1...count)
        state.lessonTitles = (1...count).map { "Lesson \($0)" }
        state.lessonDurations = Array(repeating: "3 mins", count: count)
        state.lessonSlideImages = Array(repeating: [""], count: count)
        state.lessonSlideLabels = Array(repeating: ["Slide"], count: count)

        let box = ProxyBox()
        let map = UI2ElementMap()
        let root = ScrollViewReader { proxy in
            ScrollView(.vertical) {
                StudyProgramHomeScreen(state: state, showsHeader: false)
                    .ui2ElementMap(map)
            }
            .onAppear { box.proxy = proxy }
        }
        let host = UIHostingController(rootView: AnyView(root))
        host.safeAreaRegions = []
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map(UIWindow.init(windowScene:)) ?? UIWindow()
        window.frame = CGRect(x: 0, y: 0, width: 440, height: 956)
        window.rootViewController = host
        window.makeKeyAndVisible()
        addTeardownBlock { window.isHidden = true }
        host.view.frame = window.bounds
        settle(host)

        let day = 6
        let name = "C-063 LessonCard \(day)"
        let card = try XCTUnwrap(map.elements.first { $0.name.hasPrefix(name) }, "no \(name) in \(map.elements.map(\.name).prefix(40))")
        let scroll = try XCTUnwrap(scrollView(in: host.view))
        XCTAssertEqual(scroll.contentOffset.y, 0, accuracy: 1)

        box.proxy?.scrollTo(StudyProgramHomeScreen.lessonScrollID(day), anchor: .top)
        settle(host)

        // The pinned band is 64 tall (48 chips + 8 either side); the lesson starts 16 below it.
        let titleTop = card.rect.minY - scroll.contentOffset.y
        XCTAssertEqual(titleTop, 80, accuracy: 2, "the lesson's title row sits at y \(titleTop); under 64 it is behind the rail")
    }

    /// The real tap: the selected day changes (the rail centres its chip) and the page scrolls, animated.
    func testTappingADayChipLandsItsTitleRowBelowThePinnedRail() throws {
        let box = SelectBox()
        let map = UI2ElementMap()
        let host = UIHostingController(rootView: AnyView(TapHost(box: box, map: map)))
        host.safeAreaRegions = []
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map(UIWindow.init(windowScene:)) ?? UIWindow()
        window.frame = CGRect(x: 0, y: 0, width: 440, height: 956)
        window.rootViewController = host
        window.makeKeyAndVisible()
        addTeardownBlock { window.isHidden = true }
        host.view.frame = window.bounds
        settle(host)

        let card = try XCTUnwrap(map.elements.first { $0.name.hasPrefix("C-063 LessonCard 15") })
        let scroll = try XCTUnwrap(scrollView(in: host.view))
        // As on the phone: the rail is already pinned when the chip is tapped.
        scroll.contentOffset.y = 1_500
        settle(host)
        box.select?(15)
        RunLoop.main.run(until: Date().addingTimeInterval(1.5))
        settle(host)

        let titleTop = card.rect.minY - scroll.contentOffset.y
        XCTAssertEqual(titleTop, 80, accuracy: 2, "after a real tap the title row sits at y \(titleTop), offset \(scroll.contentOffset.y)")
    }

    private final class SelectBox { var select: ((Int) -> Void)? }

    private struct TapHost: View {
        let box: SelectBox
        let map: UI2ElementMap
        @State private var activeDay = 1

        var body: some View {
            var state = StudyProgramHomeScreen.State.populated
            let count = 20
            state.dayCount = count
            state.activeDay = activeDay
            state.lessonNumbers = Array(1...count)
            state.lessonTitles = (1...count).map { "Lesson \($0)" }
            state.lessonDurations = Array(repeating: "3 mins", count: count)
            state.lessonSlideImages = Array(repeating: [""], count: count)
            state.lessonSlideLabels = Array(repeating: ["Slide"], count: count)
            return ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    StudyProgramHomeScreen(state: state, showsHeader: false, onSelectDay: { day in
                        activeDay = day
                        withAnimation { proxy.scrollTo(StudyProgramHomeScreen.lessonScrollID(day), anchor: .top) }
                    })
                    .ui2ElementMap(map)
                }
                .scrollIndicators(.hidden)
                .pullDownRefresh { }
                .onAppear {
                    box.select = { day in
                        activeDay = day
                        withAnimation { proxy.scrollTo(StudyProgramHomeScreen.lessonScrollID(day), anchor: .top) }
                    }
                }
            }
        }
    }

    private func settle(_ host: UIViewController) {
        for _ in 0..<10 {
            host.view.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
    }

    private func scrollView(in view: UIView) -> UIScrollView? {
        if let scroll = view as? UIScrollView, scroll.bounds.height > 500 { return scroll }
        for child in view.subviews { if let found = scrollView(in: child) { return found } }
        return nil
    }

    /// theme-backgrounds D9/D24: the Backgrounds row pushes the Backgrounds cover pick.
    func testProgramBackgroundsChoicePushesTheBackgroundsPick() {
        XCTAssertEqual(StudyProgramHomeContainer.route(for: .backgrounds, owner: .program("p")),
                       .chooseCoverFromLibrary(owner: .program("p"), source: .backgrounds))
        XCTAssertEqual(StudyProgramHomeContainer.route(for: .library, owner: .program("p")),
                       .chooseCoverFromLibrary(owner: .program("p")))
    }
}
