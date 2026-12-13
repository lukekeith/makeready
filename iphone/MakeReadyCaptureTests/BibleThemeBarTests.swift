import XCTest
@testable import MakeReady

/// bible-themes D10: a themed Bible page hides the tools the theme and tier own.
final class BibleThemeBarTests: XCTestCase {
    func testBibleBarNarrowsWhenThemed() {
        var state = ActivitiesEditorScreen.State.biblePageFixture()
        XCTAssertEqual(state.bibleTools.first, .theme)
        XCTAssertTrue(state.bibleTools.contains(.padding))
        XCTAssertTrue(state.bibleTools.contains(.verticalAlignment))
        state.bibleThemed = true
        for hidden in [ActivitiesEditorScreen.Tool.verseNumbers, .lineHeight, .padding, .verticalAlignment] {
            XCTAssertFalse(state.bibleTools.contains(hidden))
        }
        XCTAssertTrue(state.bibleTools.contains(.theme))
    }
}
