import XCTest
@testable import MakeReady

/// lesson-theme-picker D7, D39, D42: the lesson's own card leads each page's Theme sheet, and is checked only while
/// the page still has the lesson's piece.
@MainActor
final class LessonThemeCardTests: XCTestCase {
    func testTheLessonsCardLeadsEachSheetOnlyInAThemedLesson() throws {
        let cat = try DesignCatalogueTests.servedCatalogue(); let theme = cat.lessonTheme("evergreen")
        let text = ActivitiesEditorContainer.textThemeSheetItems(cat, lessonTheme: theme)
        XCTAssertEqual(text.prefix(2).map(\.id), ["lesson-theme", ActivitiesEditorContainer.blankSlateItemID]); XCTAssertEqual(text.first?.title, "Evergreen")
        XCTAssertEqual(text.dropFirst().map(\.id), ActivitiesEditorContainer.textThemeSheetItems(cat, lessonTheme: nil).map(\.id))
        let bible = ActivitiesEditorContainer.bibleThemeSheetItems(cat, lessonTheme: theme)
        let cover = ActivitiesEditorContainer.coverDesignSheetItems(cat, lessonTheme: theme)
        XCTAssertEqual([bible.first?.id, cover.first?.id], ["lesson-theme", "lesson-theme"]); XCTAssertEqual(cover.count, 35)
        for ids in [text.map(\.id), bible.map(\.id), cover.map(\.id)] { XCTAssertEqual(Set(ids).count, ids.count) }
    }

    func testTheCardIsCheckedOnlyWhileThePageHasTheLessonsPiece() throws {
        let cat = try DesignCatalogueTests.servedCatalogue(); let theme = try XCTUnwrap(cat.lessonTheme("evergreen"))
        let checked = { (doc: ActivityDocument, kind: String) in ActivitiesEditorContainer.lessonCardIsChecked(document: doc, kind: kind, theme: theme) }
        let text = LessonThemeCreation.themed(ActivityNewContainer.textDocument(title: "T"), kind: "text", theme: theme, stock: [], in: cat)
        let paper = TextThemeDocument.apply(TextTheme.named("paper", in: cat)!, to: text, stock: [], in: cat)
        XCTAssertTrue(checked(text, "text")); XCTAssertFalse(checked(paper, "text")); XCTAssertEqual(paper.lessonTheme, "evergreen")
        let cover = LessonThemeCreation.cover(theme: theme, stock: [], in: cat)
        XCTAssertTrue(checked(cover, "cover"))
        XCTAssertFalse(checked(cover.updating { $0[path: ["content", "theme"]] = .string("middle") }, "cover"))
    }
}
