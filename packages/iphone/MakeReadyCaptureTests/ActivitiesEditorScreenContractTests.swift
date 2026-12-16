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

    /// Owner walk 2026-12-13: a tap on a text's own box picks it even when the next text's padding
    /// covers it — the short line above a paragraph 9 wu below it.
    func testATapOnATextsOwnBoxBeatsANeighboursPadding() {
        let line = Area(center: CGPoint(x: 220, y: 570), size: CGSize(width: 377, height: 40))
        let paragraph = Area(center: CGPoint(x: 220, y: 657), size: CGSize(width: 377, height: 117))
        XCTAssertEqual(ActivitiesEditorScreen.grabTarget(at: CGPoint(x: 220, y: 585), objects: [line, paragraph], editedIndex: nil), 0)
        XCTAssertEqual(ActivitiesEditorScreen.grabTarget(at: CGPoint(x: 220, y: 585), objects: [line, paragraph], editedIndex: 1), 0)
        // In the gap the nearer box wins: 593 is 3 from the line, 5.5 from the paragraph.
        XCTAssertEqual(ActivitiesEditorScreen.grabTarget(at: CGPoint(x: 220, y: 593), objects: [line, paragraph], editedIndex: nil), 0)
        XCTAssertEqual(ActivitiesEditorScreen.grabTarget(at: CGPoint(x: 220, y: 597), objects: [line, paragraph], editedIndex: nil), 1)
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

    /// D5, D32: the editor's state names no freeform Bible input; a Bible page is a stack of blocks.
    func testTheEditorHasNoFreeformBibleSurface() {
        let names = Set(Mirror(reflecting: Self.baseState).children.compactMap(\.label))
        // bible-themes D10: `bibleThemed` is a theme flag that hides tools, not a freeform Bible input.
        XCTAssertTrue(names.subtracting(["bibleThemed"]).filter { $0.hasPrefix("bible") }.isEmpty)
        XCTAssertTrue(names.isDisjoint(with: ["isBible", "objectPageLaidOut", "objectLocks"]))
        XCTAssertTrue(names.isSuperset(of: ["pageMode", "blocks", "selectedBlockID", "blockPage"]))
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
        XCTAssertEqual([b.font, b.verseNumbers], ["sans", "inline"])
        XCTAssertEqual([b.weight, b.startNumber], [400, 1])
        XCTAssertNil(b.lineHeight)
        XCTAssertTrue(b.marks.isEmpty && b.highlights.isEmpty)
    }

    // MARK: - activity-preview-edit: the block stack

    /// D11: a tap on an empty page, above the first block, between two blocks and under the last one.
    func testATapTakesTheGapNearestIt() {
        let frames = [CGRect(x: 32, y: 139, width: 376, height: 40), CGRect(x: 32, y: 195, width: 376, height: 60)]
        XCTAssertEqual(ActivitiesEditorScreen.insertionGap(at: 400, frames: []), 0)
        XCTAssertEqual(ActivitiesEditorScreen.insertionGap(at: 120, frames: frames), 0)
        XCTAssertEqual(ActivitiesEditorScreen.insertionGap(at: 187, frames: frames), 1)
        XCTAssertEqual(ActivitiesEditorScreen.insertionGap(at: 700, frames: frames), 2)
    }

    /// D30: the inline action rows follow the last block, a spacer included; a page with nothing drawn has no extent.
    func testTheStackEndsAtItsLastBlockASpacerIncluded() {
        func block(_ id: String, _ kind: String, y: CGFloat, height: CGFloat) -> ActivitiesEditorScreen.State.Block {
            .init(id: id, kind: kind, frame: CGRect(x: 32, y: y, width: 376, height: height))
        }
        let blocks = [block("lead", "spacer", y: 139, height: 48), block("note", "text", y: 203, height: 40),
                      block("tail", "spacer", y: 259, height: 100)]
        XCTAssertEqual(ActivitiesEditorScreen.stackExtent(blocks: blocks, frames: blocks.map(\.frame)), 203...359)
        XCTAssertNil(ActivitiesEditorScreen.stackExtent(blocks: [blocks[0]], frames: [blocks[0].frame]))
    }

    // MARK: - activity-preview-edit: a text page scrolls in Edit (D29)

    /// An open text or a highlighting leaves the page scrolling; a moving object still locks it, and so does today's
    /// editor. With VoiceOver the mode goes through, so the canvas is no "Adds a text object" button mid-edit.
    func testATextPageScrollsWhileATextIsOpen() {
        XCTAssertEqual(ActivitiesEditorScreen.canvasMode(.editing, textPage: true, voiceOver: false), .idle)
        XCTAssertEqual(ActivitiesEditorScreen.canvasMode(.highlighting, textPage: true, voiceOver: false), .idle)
        XCTAssertEqual(ActivitiesEditorScreen.canvasMode(.manipulating, textPage: true, voiceOver: false), .manipulating)
        XCTAssertEqual(ActivitiesEditorScreen.canvasMode(.editing, textPage: true, voiceOver: true), .editing)
        XCTAssertEqual(ActivitiesEditorScreen.canvasMode(.editing, textPage: false, voiceOver: false), .editing)
    }

    // MARK: - activity-preview-edit: captures

    /// D27: a capture can show a block's marks and highlights.
    func testACaptureBlockCarriesItsMarksAndHighlights() throws {
        let json = ##"{"id":"n1","kind":"text","text":"Read it twice","frame":{"x":32,"y":139,"width":376,"height":40},"marks":[{"start":0,"end":4,"kind":"bold"},{"start":5,"end":7,"kind":"link","href":"https://example.com"}],"highlights":[{"start":8,"end":13}]}"##
        let block = try editorBlock(JSONDecoder().decode(CaptureEditorBlock.self, from: Data(json.utf8)))
        XCTAssertEqual(block.marks, [.init(start: 0, end: 4, kind: .bold),
                                     .init(start: 5, end: 7, kind: .link(href: "https://example.com"))])
        XCTAssertEqual(block.highlights, [.init(start: 8, end: 13)])
    }

    // §62.3 (text-edit-in-place D3): `revealOffset` shows the open text's drawn bottom above bar + keyboard.

    func testRevealOffsetNilWhenVisible() {
        XCTAssertNil(ActivitiesEditorScreen.revealOffset(objectBottom: 500, viewport: 956, containerHeight: 120,
                                                         keyboardOverlap: 0, unit: 1, topInset: 0))
    }

    func testRevealOffsetLiftsAboveKeyboard() {
        let offset = ActivitiesEditorScreen.revealOffset(objectBottom: 800, viewport: 956, containerHeight: 60,
                                                         keyboardOverlap: 336, unit: 1, topInset: 0)
        XCTAssertEqual(offset!, 800 - (956 - 60 - 336 - ActivitiesEditorScreen.typingClearance), accuracy: 0.5)
    }
}
