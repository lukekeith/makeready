//
//  LessonPreviewScreenContractTests.swift
//  MakeReadyCaptureTests
//
//  The lesson preview overlay's pure surface (lesson-sort D8, D9, D16).
//

import XCTest
import SwiftUI
@testable import MakeReadyUI

@MainActor
final class LessonPreviewScreenContractTests: XCTestCase {
    /// D8: a drag has no direction until it has travelled, then keeps its starting one.
    func testADragLocksToItsStartingDirection() {
        func axis(_ w: CGFloat, _ h: CGFloat) -> LessonPreviewScreen.Axis? { LessonPreviewScreen.axis(for: CGSize(width: w, height: h)) }
        XCTAssertNil(axis(4, -5))
        XCTAssertEqual([axis(-20, 8), axis(20, 8)], [.horizontal, .horizontal])
        XCTAssertEqual([axis(8, -20), axis(8, 20)], [.vertical, .vertical])
    }

    /// D8: one page at most, and none past the first or last.
    func testASidewaysSwipeMovesOnePageAndStopsAtTheEnds() {
        func page(_ from: Int, _ t: CGFloat, _ p: CGFloat) -> Int {
            LessonPreviewScreen.page(from: from, translation: t, predicted: p, count: 3)
        }
        XCTAssertEqual([page(1, -120, -130), page(1, 120, 130), page(1, -60, -70)], [2, 0, 1])
        XCTAssertEqual([page(0, -60, -900), page(0, 300, 900), page(2, -300, -900)], [1, 0, 2])
        XCTAssertEqual(LessonPreviewScreen.page(from: 0, translation: -300, predicted: -900, count: 0), 0)
    }

    /// D8: up is the next lesson, down the previous, none past the ends.
    func testAVerticalSwipeStepsALesson() {
        func step(_ t: CGFloat, _ p: CGFloat, _ prev: Bool = true, _ next: Bool = true) -> Int {
            LessonPreviewScreen.lessonStep(translation: t, predicted: p, hasPrevious: prev, hasNext: next)
        }
        XCTAssertEqual([step(-90, -90), step(90, 90), step(-40, -200), step(-40, -60)], [1, -1, 1, 0])
        XCTAssertEqual([step(-200, -400, true, false), step(200, 400, false, true)], [0, 0])
    }

    /// D9, D16: every added input defaults to the plain look.
    func testDefaults() {
        let s = LessonPreviewScreen.State(title: "T", dayLabel: "DAY 1", pageImages: [], pageGlyphs: [], pageLabels: [])
        XCTAssertEqual(s.pageIndex, 0)
        XCTAssertEqual([s.hasPrevious, s.hasNext], [false, false])
        XCTAssertEqual(LessonPreviewScreen.emptyLabel, "No activities yet")
    }
}
