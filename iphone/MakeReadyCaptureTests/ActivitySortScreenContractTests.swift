//
//  ActivitySortScreenContractTests.swift
//  MakeReadyCaptureTests
//
//  The Sort activities screen's pure surface (activity-sort D5, D7, D8, D15).
//

import XCTest
import SwiftUI
@testable import MakeReadyUI

@MainActor
final class ActivitySortScreenContractTests: XCTestCase {
    /// D5: as many previews per row as fit between the page margins.
    func testColumnsFitTheWidth() {
        XCTAssertEqual([440, 390, 375, 100].map { ActivitySortScreen.columns(width: $0) }, [3, 3, 2, 1])
    }

    /// D7: rows wrap, and points outside clamp.
    func testSlotIsTheCellUnderTheFinger() {
        func slot(_ x: CGFloat, _ y: CGFloat) -> Int { ActivitySortScreen.slot(at: CGPoint(x: x, y: y), count: 8, columns: 3) }
        XCTAssertEqual([slot(10, 10), slot(130, 10), slot(10, 260), slot(250, 260)], [0, 1, 3, 5])
        XCTAssertEqual([slot(-40, -40), slot(900, 10), slot(300, 600), slot(10, 5000)], [0, 2, 7, 7])
    }

    /// D8: nothing in the middle, full speed at the edge.
    func testAutoScrollRampsToTheEdge() {
        func speed(_ y: CGFloat) -> CGFloat { ActivitySortScreen.autoScrollSpeed(fingerY: y, height: 800) }
        XCTAssertEqual([speed(400), speed(64), speed(736)], [0, 0, 0])
        XCTAssertEqual([speed(32), speed(0), speed(-20)], [-300, -600, -600])
        XCTAssertEqual([speed(768), speed(800), speed(900)], [300, 600, 600])
    }

    /// D15: the flags' defaults.
    func testDefaultsAreARestingGrid() {
        let s = ActivitySortScreen.State(itemIDs: ["a"], itemImages: [""], itemGlyphs: [""], itemLabels: ["A"])
        XCTAssertEqual([s.saving, s.saveEnabled, s.dragEnabled], [false, false, true])
        XCTAssertEqual(s.title, "Sort activities")
        XCTAssertEqual([s.itemCaptions, s.slotCaptions], [[], []])
        XCTAssertNil(ActivitySortScreen(state: s).onTap)
        XCTAssertFalse(StudyProgramHomeScreen.State.populated.showsSortLessons)
    }

    /// D16: the drag's slot maths follows the taller cells.
    func testCaptionsMakeTheRowsTaller() {
        let plain = ActivitySortScreen.rowPitch(hasCaptions: false), tall = ActivitySortScreen.rowPitch(hasCaptions: true)
        XCTAssertGreaterThan(ActivitySortScreen.captionHeight, 0)
        XCTAssertEqual(tall, plain + ActivitySortScreen.captionHeight, accuracy: 0.01)
        func slot(_ y: CGFloat, _ captions: Bool) -> Int {
            ActivitySortScreen.slot(at: CGPoint(x: 10, y: y), count: 8, columns: 3, hasCaptions: captions)
        }
        XCTAssertEqual([slot(tall - 1, true), slot(tall + 1, true)], [0, 3])
        XCTAssertEqual(slot(tall - 1, false), 3)
    }

    /// D20: the image cache forgets an image.
    func testTheImageCacheForgetsAnImage() {
        let url = URL(string: "test://\(UUID().uuidString)")!
        Ui2ImageCache.shared.seed(UIImage(), for: url)
        Ui2ImageCache.shared.remove(for: url)
        XCTAssertNil(Ui2ImageCache.shared.image(for: url))
    }
}
