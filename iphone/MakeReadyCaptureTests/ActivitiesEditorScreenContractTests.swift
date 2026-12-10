//
//  ActivitiesEditorScreenContractTests.swift
//  MakeReadyCaptureTests
//
//  The editor screen's contract with its container (SPEC D33): it reports object edits, carries
//  colours as hex, gates the Idle header's Done on `canSave` and has a load-failed state.
//

import XCTest
import SwiftUI
@testable import MakeReadyUI

@MainActor
final class ActivitiesEditorScreenContractTests: XCTestCase {
    func testEditorExposesObjectEdit() {
        var edits: [ActivitiesEditorScreen.ObjectEdit] = []
        let screen = ActivitiesEditorScreen(
            state: .idlePopulated,
            onEditObject: { edits.append($0) }
        )
        screen.onEditObject(.init(index: 0, color: "#509CEF"))
        XCTAssertEqual(edits.count, 1)
        XCTAssertEqual(edits.first?.index, 0)
        XCTAssertEqual(edits.first?.color, "#509CEF")
    }

    /// §9.3 (owner ruling 2026-11-08): `canSave` defaults to false; the Idle samples show both.
    func testCanSaveDefaultsOffAndIdleSamplesShowBoth() {
        XCTAssertFalse(ActivitiesEditorScreen.State.idleEmpty.canSave)
        XCTAssertTrue(ActivitiesEditorScreen.State.idlePopulated.canSave)
    }

    func testColorsAreHex() {
        let colors = ActivitiesEditorScreen.State.idlePopulated.objectColors.filter { !$0.isEmpty }
        XCTAssertFalse(colors.isEmpty)
        XCTAssertTrue(colors.allSatisfy { $0.hasPrefix("#") })
    }

    func testLoadFailedReportsThroughItsClosure() {
        var message: String?
        let screen = ActivitiesEditorScreen(state: .idlePopulated, onLoadFailed: { message = $0 })
        screen.onLoadFailed("Couldn't load this activity.")
        XCTAssertEqual(message, "Couldn't load this activity.")
    }

    // MARK: - D25: grabbing a text layer (owner walk round 3)

    private typealias Area = ActivitiesEditorScreen.GrabArea

    /// The grab area is the box padded 24 pt each side, so a touch just outside the text still grabs it.
    func testATouchJustOutsideTheTextGrabsIt() {
        let text = Area(center: CGPoint(x: 200, y: 400), size: CGSize(width: 200, height: 60))
        XCTAssertEqual(ActivitiesEditorScreen.grabTarget(at: CGPoint(x: 200 + 100 + 20, y: 400), objects: [text], editedIndex: nil), 0)
        XCTAssertEqual(ActivitiesEditorScreen.grabTarget(at: CGPoint(x: 200, y: 400 + 30 + 20), objects: [text], editedIndex: nil), 0)
        XCTAssertNil(ActivitiesEditorScreen.grabTarget(at: CGPoint(x: 200 + 100 + 30, y: 400), objects: [text], editedIndex: nil))
    }

    /// A tiny object still offers at least 88 × 88 pt.
    func testASmallObjectHasAnEightyEightPointMinimum() {
        let tiny = Area(center: CGPoint(x: 100, y: 100), size: CGSize(width: 10, height: 10))
        XCTAssertEqual(ActivitiesEditorScreen.grabTarget(at: CGPoint(x: 100 + 43, y: 100 - 43), objects: [tiny], editedIndex: nil), 0)
        XCTAssertNil(ActivitiesEditorScreen.grabTarget(at: CGPoint(x: 100 + 46, y: 100), objects: [tiny], editedIndex: nil))
    }

    /// The area turns with the object: a point along a 90°-rotated box's long axis grabs it, one off it doesn't.
    func testTheAreaFollowsRotationAndScale() {
        let rotated = Area(center: CGPoint(x: 200, y: 400), size: CGSize(width: 300, height: 40), rotation: .degrees(90))
        XCTAssertEqual(ActivitiesEditorScreen.grabTarget(at: CGPoint(x: 200, y: 400 + 160), objects: [rotated], editedIndex: nil), 0)
        XCTAssertNil(ActivitiesEditorScreen.grabTarget(at: CGPoint(x: 200 + 160, y: 400), objects: [rotated], editedIndex: nil))
        let scaled = Area(center: CGPoint(x: 200, y: 400), size: CGSize(width: 100, height: 40), scale: 2)
        XCTAssertEqual(ActivitiesEditorScreen.grabTarget(at: CGPoint(x: 200 + 110, y: 400), objects: [scaled], editedIndex: nil), 0)
    }

    /// The edited object wins; otherwise the topmost (last drawn) one does.
    func testTheEditedObjectWinsThenTheTopmost() {
        let a = Area(center: CGPoint(x: 200, y: 400), size: CGSize(width: 200, height: 60))
        let b = Area(center: CGPoint(x: 210, y: 410), size: CGSize(width: 200, height: 60))
        let point = CGPoint(x: 205, y: 405)
        XCTAssertEqual(ActivitiesEditorScreen.grabTarget(at: point, objects: [a, b], editedIndex: nil), 1)
        XCTAssertEqual(ActivitiesEditorScreen.grabTarget(at: point, objects: [a, b], editedIndex: 0), 0)
    }

    // MARK: - D32: snapping (owner 2026-11-09)

    /// Rotation snaps to every 45° within 4° and lets go past the release window.
    func testRotationSnapsToEveryFortyFiveDegrees() {
        XCTAssertEqual(ActivitiesEditorScreen.snapRotation(43, engaged: nil).angle, 45)
        XCTAssertEqual(ActivitiesEditorScreen.snapRotation(-88, engaged: nil).angle, -90)
        XCTAssertEqual(ActivitiesEditorScreen.snapRotation(2.5, engaged: nil).angle, 0)
        XCTAssertEqual(ActivitiesEditorScreen.snapRotation(20, engaged: nil).angle, 20)          // outside every window
        XCTAssertNil(ActivitiesEditorScreen.snapRotation(20, engaged: nil).engaged)
        XCTAssertEqual(ActivitiesEditorScreen.snapRotation(49, engaged: 45).angle, 45)           // held inside release
    }

    /// A layer dragged near the page centre snaps onto it and shows a guide; far off, nothing snaps.
    func testAMoveNearThePageCentreSnapsAndShowsAGuide() {
        let size = CGSize(width: 200, height: 60)
        let near = ActivitiesEditorScreen.snapPosition(CGPoint(x: 223, y: 500), size: size, rotation: .zero, others: [],
                                                       viewport: 956, pinnedAction: false, unit: 1, engaged: .init())
        XCTAssertEqual(near.position.x, 220, accuracy: 0.01)
        XCTAssertFalse(near.guides.isEmpty)
        let far = ActivitiesEditorScreen.snapPosition(CGPoint(x: 260, y: 500), size: CGSize(width: 100, height: 60),
                                                      rotation: .zero, others: [], viewport: 956, pinnedAction: false,
                                                      unit: 1, engaged: .init())
        XCTAssertEqual(far.position.x, 260, accuracy: 0.01)
    }

    /// The standard 24 wu gap: a layer dragged to just under another snaps to sit 24 wu below it.
    func testTheStandardGapSnaps() {
        let above = CGRect(x: 120, y: 300, width: 200, height: 60)               // bottom edge at 360
        let size = CGSize(width: 200, height: 60)
        // Centre y for a 24 wu gap = 360 + 24 + 30 = 414; start 3 wu off.
        let result = ActivitiesEditorScreen.snapPosition(CGPoint(x: 260, y: 417), size: size, rotation: .zero,
                                                         others: [above], viewport: 956, pinnedAction: false,
                                                         unit: 1, engaged: .init())
        XCTAssertEqual(result.position.y, 414, accuracy: 0.01)
    }

    /// §29 (D43): the box passed in is the glyph rect — a short word 60 wu wide snaps its first
    /// letter onto the 24 wu left padding guide (centre 54), not its 392 wu layout box.
    func testAGlyphBoxSnapsItsFirstLetterToThePadding() {
        let glyphs = CGSize(width: 60, height: 30)
        let result = ActivitiesEditorScreen.snapPosition(CGPoint(x: 57, y: 500), size: glyphs, rotation: .zero,
                                                         others: [], viewport: 956, pinnedAction: false,
                                                         unit: 1, engaged: .init())
        XCTAssertEqual(result.position.x, 54, accuracy: 0.01)
    }

    /// video-activity-basics (D5, D6, D14): the new inputs are off by default, so every existing
    /// state and menu row is unchanged.
    func testVideoPageDefaultsLeaveExistingStatesAlone() {
        let state = ActivitiesEditorScreen.State.idleEmpty
        XCTAssertFalse(state.deleteEverywhereEnabled || state.reviewSaving)
        XCTAssertEqual(state.deleteEverywhereNote, "")
        let item = ActionMenuOverlay.ActionItem(glyph: "", label: "Delete", tone: .destructive)
        XCTAssertTrue(item.enabled)
        XCTAssertFalse(state.deleteEverywhereOn || state.videoPlaying || state.videoScrubberVisible)
    }

    /// poll-activity (D18): `canvasContent == "poll"` hosts the container's poll page.
    func testEditorAcceptsAPollPage() {
        var state = ActivitiesEditorScreen.State.idleEmpty
        state.canvasContent = "poll"
        let view = ActivitiesEditorScreen(state: state, pollPage: { Text("poll") })
        XCTAssertNotNil(view.body)
    }

    /// write-activity (D15): `canvasContent == "write"` hosts the container's write page
    /// through its own slot, not through `pollPage`.
    func testEditorAcceptsAWritePage() {
        var state = ActivitiesEditorScreen.State.idleEmpty
        state.canvasContent = "write"
        let view = ActivitiesEditorScreen(state: state, writePage: { Text("write") })
        XCTAssertNotNil(view.body)
    }

    private static var baseState: ActivitiesEditorScreen.State { .idleEmpty }

    /// activity-preview-edit (D1): every new input defaults so today's editor draws as before.
    func testTheNewInputsDefaultToTodaysEditor() {
        let s = Self.baseState
        XCTAssertEqual([s.pageMode, s.selectedBlockID, s.typingBlockID, s.pageVerticalAlignment], ["", "", "", "top"])
        XCTAssertTrue(s.blocks.isEmpty)
        XCTAssertNil(s.textContentExtent)
        XCTAssertEqual(s.pagePadding, 32)
        XCTAssertTrue(s.canAddVerse && s.canAddBlock)
    }

    /// activity-preview-edit: the command and block shapes the container codes against.
    func testPageAndBlockCommandsHaveTheirContractShapes() {
        let page: [ActivitiesEditorScreen.PageCommand] = [
            .addVerse, .addText, .addSpacer, .padding(48), .verticalAlignment("center")
        ]
        XCTAssertEqual(page.count, 5)
        let block: [ActivitiesEditorScreen.BlockCommand] = [
            .text("a"), .face("serif"), .weight(700), .size(20), .lineHeight(1.5), .color("#000000"),
            .alignment("right"), .verseNumbers("hidden"), .spacerHeight(48), .moveUp, .moveDown,
            .delete, .highlight, .changePassage, .highlightRange(start: 1, end: 4)
        ]
        XCTAssertEqual(block.count, 15)
        let b = ActivitiesEditorScreen.State.Block(id: "b1", kind: "text", frame: CGRect(x: 0, y: 0, width: 10, height: 5))
        XCTAssertEqual([b.font, b.verseNumbers], ["sans", "gutter"])
        XCTAssertEqual([b.weight, b.startNumber], [400, 1])
        XCTAssertNil(b.lineHeight)
        XCTAssertTrue(b.marks.isEmpty && b.highlights.isEmpty)
    }
}
