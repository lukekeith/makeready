import SwiftUI
import XCTest
@testable import MakeReady

/// lesson-theme-picker D3, D13, D29: the Lesson theme sheet's state and None row, and the lesson
/// card's theme label defaulting to none.
final class LessonThemeSheetScreenTests: XCTestCase {
    func testTheSheetStateAndTheNoneRow() {
        XCTAssertEqual(LessonThemeSheetScreen<EmptyView>.noneID, "lesson-theme-none")
        let state = LessonThemeSheetScreen<EmptyView>.State(
            query: "", groupLabel: nil, lookLabel: "Dark", tagsLabel: "advent +1",
            rows: [.init(id: "evergreen", title: "Evergreen", subtitle: "Church year · Advent")],
            markedID: "evergreen", scrollTo: "evergreen", loadFailed: false, emptyMessage: nil)
        XCTAssertEqual([state.rows[0].id, state.markedID], ["evergreen", "evergreen"])
    }

    func testTheLessonCardShowsNoThemeLabelByDefault() {
        let card = LessonCard(header: .numbered(lessonNumber: 1), title: "Title", metaLabel: "10 min",
                              progress: nil, slides: [])
        XCTAssertNil(card.themeName)
        XCTAssertNil(card.themeColor)
    }

    func testTheProgramHomeStateCarriesNoThemeLabelsByDefault() {
        let state = StudyProgramHomeScreen.State(
            coverURL: "", createdLabel: "", authorName: "", leaderName: "", lessonCount: 0,
            programName: "", programDescription: "", visibility: "", ageRange: "",
            maximumMembers: "", memberDirectoryAccess: "", enrollmentNames: [],
            enrollmentPhotoURLs: [], enrollmentLeaders: [], enrollmentMemberCounts: [],
            dayCount: 0, activeDay: 0, lessonNumbers: [], lessonTitles: [], lessonDurations: [],
            lessonSlideImages: [], lessonSlideLabels: [])
        XCTAssertEqual(state.lessonThemeNames, [])
        XCTAssertEqual(state.lessonThemeColors, [])
    }
}
