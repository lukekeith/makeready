import SwiftUI
import XCTest
@testable import MakeReady

/// lesson-theme-picker D27: the example pages the Lesson theme sheet draws for a row.
@MainActor
final class LessonThemeSheetContainerTests: XCTestCase {
    func testTheCardLabelsAndTheExamplePages() throws {
        let cat = try DesignCatalogueTests.servedCatalogue(); let theme = try XCTUnwrap(cat.lessonTheme("evergreen"))
        let page = { (kind: String) in LessonThemeSheetContainer.examplePage(theme: theme, kind: kind, stock: [], catalogue: cat) }
        XCTAssertEqual([page("poll").background.color, page("write").background.color], ["#2D5A50", "#1A2E25"])
        XCTAssertEqual(page("poll").raw[path: ["content", "prompt", "text"]], .string("Where did you notice God this week?"))
        XCTAssertEqual(page("write").raw[path: ["content", "prompt", "text"]], .string("What is one step you can take this week?"))
        XCTAssertEqual(page("write").raw[path: ["content", "description", "text"]], .string("Write a sentence or two."))
        XCTAssertEqual(page("cover").lessonTheme, "evergreen"); XCTAssertEqual(page("text").themeId, theme.text)
        XCTAssertEqual(page("bible").themeId, theme.bible)
    }
}
