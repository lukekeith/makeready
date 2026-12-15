import XCTest
@testable import MakeReady

/// line-art-editing D4, D6, D8: the pure entry points of the two editor screens — rotation snap,
/// the width clamp, the selected drawing's tools and the snap targets on a text page and a cover.
final class LineArtScreenTests: XCTestCase {
    func testRotationSnapWidthClampAndTheSelectedTools() {
        XCTAssertEqual(ActivitiesEditorScreen.snapRotation(43, engaged: false), 45)
        XCTAssertEqual(ActivitiesEditorScreen.snapRotation(40, engaged: false), 40)
        XCTAssertEqual(ActivitiesEditorScreen.snapRotation(50, engaged: true), 45)
        XCTAssertEqual(ActivitiesEditorScreen.snapRotation(52, engaged: true), 52)
        XCTAssertEqual(ActivitiesEditorScreen.lineArtWidth(from: 200, scale: 10), 880)
        XCTAssertEqual(ActivitiesEditorScreen.lineArtWidth(from: 200, scale: 0.01), 40)
        XCTAssertEqual(ActivitiesEditorScreen.lineArtWidth(from: 200, scale: 1.5), 300)
        XCTAssertEqual(ActivitiesEditorScreen.lineArtSelectedTools, [.color, .artwork])   // D4
        XCTAssertEqual(CoverEditorScreen.lineArtSelectedTools, [.colour, .artwork])
    }

    func testADrawingSnapsToThePageCentresAndToOtherBoxes() {
        let size = CGSize(width: 200, height: 100)
        let snap = { (p: CGPoint, others: [CGRect], page: LineArtPage) in
            ActivitiesEditorScreen.lineArtSnap(p, size: size, rotation: 0, others: others, page: page)
        }
        XCTAssertEqual(snap(CGPoint(x: 218, y: 476), [], .text(height: 956)).position, CGPoint(x: 220, y: 478))
        let other = CGRect(x: 60, y: 600, width: 120, height: 80)
        XCTAssertEqual(snap(CGPoint(x: 158, y: 300), [other], .text(height: 956)).position.x, 160)   // left edges meet at 60
        let cover = snap(CGPoint(x: 300, y: 72), [], .cover(height: 900))
        XCTAssertEqual(cover.position.y, 74)                                                          // top edge on the 24 wu margin
        XCTAssertFalse(cover.guides.isEmpty)
    }

    // MARK: theme-artwork — a Bible page's line art (D2, D8, D9, D21)

    private static let ringPath = "M206,106 A100,100 0 1 0 6,106 A100,100 0 1 0 206,106 Z"

    private func ring(_ id: String, fill: Bool? = nil) -> LineArtLayer.Item {
        // Radius 100 about (220, 300): the 212 box is 212 wu wide, so one library unit is one wu.
        LineArtLayer.Item(id: id, name: "Ring", w: 212, h: 212, strokes: [.init(d: Self.ringPath, fill: fill)],
                          color: "#FFFFFF", tones: [], center: CGPoint(x: 220, y: 300), width: 212, rotation: 0)
    }

    /// D21: a drawing's own line wins a tap over a block; elsewhere the block does; with no block under the
    /// finger the drawing's box does; a filled shape is hit inside.
    func testATapOnADrawingsLineWinsOverABlockAndTheBlockWinsElsewhere() {
        let ring = ring("r")
        XCTAssertTrue(LineArtEditing.strokeHit(CGPoint(x: 320, y: 300), item: ring, tolerance: 16))
        XCTAssertTrue(LineArtEditing.strokeHit(CGPoint(x: 334, y: 300), item: ring, tolerance: 16))
        XCTAssertFalse(LineArtEditing.strokeHit(CGPoint(x: 340, y: 300), item: ring, tolerance: 16))
        XCTAssertFalse(LineArtEditing.strokeHit(CGPoint(x: 220, y: 300), item: ring, tolerance: 16))
        let block = CGRect(x: 32, y: 200, width: 376, height: 300)
        XCTAssertEqual(ActivitiesEditorScreen.bibleTap(at: CGPoint(x: 320, y: 300), lineArt: [ring], blockFrames: [block]), .drawing("r"))
        XCTAssertEqual(ActivitiesEditorScreen.bibleTap(at: CGPoint(x: 220, y: 300), lineArt: [ring], blockFrames: [block]), .block(0))
        XCTAssertEqual(ActivitiesEditorScreen.bibleTap(at: CGPoint(x: 220, y: 300), lineArt: [ring], blockFrames: []), .drawing("r"))
        XCTAssertEqual(ActivitiesEditorScreen.bibleTap(at: CGPoint(x: 220, y: 150), lineArt: [ring], blockFrames: [block]), .empty)
        let dot = self.ring("d", fill: true)
        XCTAssertTrue(LineArtEditing.strokeHit(CGPoint(x: 220, y: 300), item: dot, tolerance: 16))
        // A filled shape's outline is a stroke too (the quote mark is all filled shapes): 14 wu out hits, 20 doesn't.
        XCTAssertTrue(LineArtEditing.strokeHit(CGPoint(x: 334, y: 300), item: dot, tolerance: 16))
        XCTAssertFalse(LineArtEditing.strokeHit(CGPoint(x: 340, y: 300), item: dot, tolerance: 16))
        XCTAssertEqual(ActivitiesEditorScreen.bibleTap(at: CGPoint(x: 320, y: 300), lineArt: [ring, dot], blockFrames: [block]), .drawing("d"))
    }

    /// D1, D2, D8, D9: Line art follows Background on the Bible bar; the swap tool reads "Change artwork" on both
    /// editors; a Bible page snaps to its centre line and side margins, never to a horizontal centre.
    func testTheBibleBarTheLabelAndTheSnapTargets() {
        let state = ActivitiesEditorScreen.State.biblePageFixture()
        XCTAssertEqual(Array(state.bibleTools.prefix(3)), [.theme, .background, .lineArt])
        XCTAssertEqual(ActivitiesEditorScreen.toolLabel(.artwork), "Change artwork")
        XCTAssertEqual(CoverEditorScreen.toolLabel(.artwork), "Change artwork")
        let page = LineArtPage.bible(height: 2000, padding: 32)
        let size = CGSize(width: 100, height: 100)
        let snapped = ActivitiesEditorScreen.lineArtSnap(CGPoint(x: 222, y: 998), size: size, rotation: 0, others: [], page: page)
        XCTAssertEqual(snapped.position.x, 220)
        XCTAssertEqual(snapped.position.y, 998)
        let atMargin = ActivitiesEditorScreen.lineArtSnap(CGPoint(x: 83, y: 400), size: size, rotation: 0, others: [], page: page)
        XCTAssertEqual(atMargin.position.x, 82)      // the box's left edge on the 32 margin
    }
}
