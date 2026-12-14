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
}
