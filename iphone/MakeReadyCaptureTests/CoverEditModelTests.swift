import XCTest
@testable import MakeReady

/// lesson-cover D6-D9: what each cover tool writes to the working copy.
@MainActor
final class CoverEditModelTests: XCTestCase {
    func testThemeSwitchKeepsEverythingElse() {
        let m = CoverEditModel(document: .cover(theme: .middle), lessonTitle: "G")
        m.setSubtitle("Grace"); m.setColor("#FF0000", slot: .subtitle); m.setTheme(.bottom)
        XCTAssertEqual(m.document.raw[path: ["content", "theme"]], .string("bottom"))
        XCTAssertEqual(m.document.raw[path: ["content", "subtitle", "text"]], .string("Grace"))
        XCTAssertEqual(m.document.raw[path: ["content", "subtitle", "color"]], .string("#FF0000"))
    }

    func testClearingTheEyebrowMakesItAutomaticAgain() {
        let m = CoverEditModel(document: .cover(theme: .middle), lessonTitle: "G")
        m.setEyebrow("WEEK ONE"); XCTAssertEqual(m.document.raw[path: ["content", "eyebrow", "text"]], .string("WEEK ONE"))
        m.setEyebrow("  "); XCTAssertEqual(m.document.raw[path: ["content", "eyebrow", "text"]], .null)
    }

    func testTheTitleIsALessonRenameNotADocumentEdit() {
        let m = CoverEditModel(document: .cover(theme: .middle), lessonTitle: "Old")
        let before = m.document
        m.setTitle("New")
        XCTAssertEqual(m.titleChange, "New"); XCTAssertEqual(m.document, before)
    }
}
