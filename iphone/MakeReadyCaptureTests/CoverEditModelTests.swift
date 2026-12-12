import SwiftUI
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

    // MARK: cover-editor-polish

    func testSetSizeClampsAndWritesByPath() {
        let m = CoverEditModel(document: .cover(theme: .middle), lessonTitle: "G")
        m.setSize(80, slot: .title); XCTAssertEqual(m.document.raw[path: ["content", "title", "size"]], .number(56))
        m.setSize(5, slot: .subtitle); XCTAssertEqual(m.document.raw[path: ["content", "subtitle", "size"]], .number(12))
        m.setSize(20, slot: .eyebrow); XCTAssertNil(m.document.raw[path: ["content", "eyebrow", "size"]])
    }

    func testResetLookKeepsWordsAndTheme() {
        let m = CoverEditModel(document: .cover(theme: .bottom), lessonTitle: "G")
        m.setSubtitle("Grace"); m.setEyebrow("WEEK ONE"); m.setFont("serif", slot: .title)
        m.setColor("#FF0000", slot: .subtitle); m.setSize(50, slot: .title)
        var raw = m.document.raw
        raw[path: ["background"]] = .object(["color": .string("#FFFFFF"), "wash": .object([:])])
        raw[path: ["content", "subtitle", "glow"]] = .bool(true)
        m.replaceDocument(ActivityDocument(raw: raw))
        m.resetLook()
        XCTAssertEqual(m.document.raw[path: ["background"]], .object(["color": .string("#1C1C1E")]))
        XCTAssertNil(m.document.raw[path: ["content", "title", "font"]])
        XCTAssertNil(m.document.raw[path: ["content", "title", "size"]])
        XCTAssertNil(m.document.raw[path: ["content", "subtitle", "color"]])
        XCTAssertEqual(m.document.raw[path: ["content", "subtitle", "text"]], .string("Grace"))
        XCTAssertEqual(m.document.raw[path: ["content", "subtitle", "glow"]], .bool(true))
        XCTAssertEqual(m.document.raw[path: ["content", "eyebrow", "text"]], .string("WEEK ONE"))
        XCTAssertEqual(m.document.raw[path: ["content", "theme"]], .string("bottom"))
    }

    func testCoverContentDecodesSize() {
        let m = CoverEditModel(document: .cover(theme: .middle), lessonTitle: "G")
        m.setSize(48, slot: .title)
        guard case .cover(let c) = m.document.renderable else { return XCTFail("not a cover") }
        XCTAssertEqual(c.titleStyle.size, 48); XCTAssertNil(c.subtitleStyle.size); XCTAssertNil(c.eyebrowStyle.size)
        let page = ActivityViewerMapper.coverState(c, lessonTitle: "G", day: 1, mode: .player)
        XCTAssertEqual(page.titleStyle.size, 48); XCTAssertNil(page.subtitleStyle.size)
    }

    // MARK: Agent walk round 1

    /// The cover's colours are one C-094 page, and a picked colour maps back to the hex it was built from.
    func testEachCoverSwatchMapsBackToItsOwnHex() {
        XCTAssertEqual(CoverSwatches.pages.count, 1)
        XCTAssertEqual(CoverSwatches.pages[0].map(\.name), ["White", "Black", "Blue", "Green", "Yellow", "Orange", "Red", "Pink", "Purple"])
        XCTAssertEqual(CoverSwatches.pages[0].map { CoverSwatches.hex(of: $0.color) },
                       ["#FFFFFF", "#000000", "#509CEF", "#76C257", "#F6CB61", "#EF8F3B", "#EA4F5E", "#D43570", "#A92BBD"])
        XCTAssertNil(CoverSwatches.hex(of: Color(red: 0.1, green: 0.2, blue: 0.3)))
        XCTAssertEqual(CoverSwatches.color(hex: "#509cef"), CoverSwatches.pages[0][2].color)
        XCTAssertNil(CoverSwatches.color(hex: nil))
    }

    /// The Text tool's panel stands on the slide strip, which the screen lifts by the keyboard's overlap (agent walk
    /// round 2: stood on the keyboard's top alone, the lifted strip covered it).
    func testTheCoverPanelClearsTheLiftedSlideStrip() {
        let rest = ActivitiesEditorContainer.coverPanelBottomInset
        XCTAssertEqual(ActivitiesEditorContainer.coverPanelBottomPadding(keyboardOverlap: 0), rest)
        // 17 Pro Max: screen 956, keyboard top 655 — the strip rises 301, and so does the panel, a gap above it.
        XCTAssertEqual(ActivitiesEditorContainer.coverPanelBottomPadding(keyboardOverlap: 301), 301 + Token.Space.elementGap)
        // An overlap smaller than the tool strip's own room leaves the panel where it rests.
        XCTAssertEqual(ActivitiesEditorContainer.coverPanelBottomPadding(keyboardOverlap: 20), rest)
        XCTAssertEqual(ActivitiesEditorContainer.coverKeyboardOverlap(screenBottom: 956, keyboardTop: 655), 301)
        XCTAssertEqual(ActivitiesEditorContainer.coverKeyboardOverlap(screenBottom: 956, keyboardTop: 956), 0)
        XCTAssertEqual(ActivitiesEditorContainer.coverKeyboardOverlap(screenBottom: 956, keyboardTop: 1200), 0)
    }
}
