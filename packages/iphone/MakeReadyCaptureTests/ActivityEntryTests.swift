import XCTest
@testable import MakeReady

/// text-activity Task 24 (D14, D39): the one rule for "open this activity", and the two new destinations.
@MainActor
final class ActivityEntryTests: XCTestCase {
    func testCanvasKindsOpenTheEditorOthersCannotEdit() {
        XCTAssertEqual(ActivityEntry.destination(for: "bible", activityId: "a"), .open(.activitiesEditor(activityId: "a")))
        XCTAssertEqual(ActivityEntry.destination(for: "poll", activityId: "a"), .open(.activitiesEditor(activityId: "a")))
    }

    /// video-recorder D18: a video opens the editor too, for its Replace video menu.
    func testVideoOpensTheEditor() {
        XCTAssertEqual(ActivityEntry.destination(for: "video", activityId: "v"), .open(.activitiesEditor(activityId: "v")))
    }

    func testTextOpensTheEditorAndEveryOtherKindCannotEdit() {
        XCTAssertEqual(ActivityEntry.canvasKinds, ["text", "bible"])
        XCTAssertEqual(ActivityEntry.destination(for: "text", activityId: "t"), .open(.activitiesEditor(activityId: "t")))
        XCTAssertEqual(ActivityEntry.destination(for: "someFutureKind", activityId: "a"), .cannotEdit(message: ActivityEntry.cannotEditMessage))
    }

    /// write-activity D3: a write opens the editor on its write page.
    func testWriteIsOpenable() {
        XCTAssertTrue(ActivityEntry.isOpenable("write"))
        XCTAssertEqual(ActivityEntry.destination(for: "write", activityId: "w"), .open(.activitiesEditor(activityId: "w")))
    }

    /// youtube-activity D10, F18: a YouTube activity opens the editor on its YouTube page.
    func testYoutubeIsOpenable() { XCTAssertTrue(ActivityEntry.isOpenable("youtube")) }

    func testViewerIsFullScreen() {
        XCTAssertTrue(UI2Destination.activityViewer(lessonVersionId: "v", activityId: "a").isFullScreen)
        // Owner 2026-11-08 (device walk): the editor is full screen too — no TabBar under its own bars.
        XCTAssertTrue(UI2Destination.activitiesEditor(activityId: "a").isFullScreen)
    }

    /// calendar-lesson-edit D16: the pin is part of the destination, so a pinned editor is a different page.
    func testThePinIsPartOfTheEditorsDestination() {
        let pinned = UI2Destination.activitiesEditor(activityId: "a", pinnedVersionId: "v")
        XCTAssertTrue(pinned.isFullScreen)
        XCTAssertNotEqual(pinned, .activitiesEditor(activityId: "a"))
        XCTAssertEqual(UI2Destination.activitiesEditor(activityId: "a"), .activitiesEditor(activityId: "a", pinnedVersionId: nil))
    }

    /// D39: a tap that cannot edit pushes nothing and reports the message through the banner channel.
    func testOpenPushesTheEditorOrSurfacesTheMessage() {
        var pushed: [UI2Destination] = []
        var reported: [String] = []
        ActivityEntry.open(kind: "text", activityId: "a", push: { pushed.append($0) }, report: { reported.append($0) })
        ActivityEntry.open(kind: "someFutureKind", activityId: "b", push: { pushed.append($0) }, report: { reported.append($0) })
        XCTAssertEqual(pushed, [.activitiesEditor(activityId: "a")])
        XCTAssertEqual(reported, ["This activity can't be edited yet."])
    }

    /// activity-slide-type-icon (owner 2026-11-09): a slide shows its kind's C-086 glyph, and only a
    /// kind the editor opens is tappable.
    func testSlideGlyphIsTheTypeGridGlyphAndOnlyKindsTheEditorOpensAreOpenable() {
        XCTAssertEqual(ActivityEntry.slideGlyph(for: "text"), "text-content")
        XCTAssertEqual(ActivityEntry.slideGlyph(for: "bible"), "cross")
        XCTAssertEqual(ActivityEntry.slideGlyph(for: "video"), "video-record")
        XCTAssertEqual(ActivityEntry.slideGlyph(for: "youtube"), "youtube")
        XCTAssertEqual(ActivityEntry.slideGlyph(for: "write"), "write")
        XCTAssertEqual(ActivityEntry.slideGlyph(for: "poll"), "poll")
        XCTAssertEqual(ActivityEntry.slideGlyph(for: "someFutureKind"), "")
        XCTAssertTrue(ActivityEntry.isOpenable("text"))
        XCTAssertTrue(ActivityEntry.isOpenable("bible"))
        XCTAssertTrue(ActivityEntry.isOpenable("video"))
        XCTAssertTrue(ActivityEntry.isOpenable("poll"))
        XCTAssertTrue(ActivityEntry.isOpenable("write"))
        XCTAssertTrue(ActivityEntry.isOpenable("youtube"))
        XCTAssertFalse(ActivityEntry.isOpenable("someFutureKind"))
    }
}
