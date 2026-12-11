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

    /// lesson-polish D3: full at the centre, 40% one page step away and beyond, the same both ways.
    func testPagesFadeWithTheirDistanceFromTheCentre() {
        func opacity(_ offset: CGFloat) -> Double { Double(LessonPreviewScreen.pageOpacity(offset: offset)) }
        XCTAssertEqual(opacity(0), 1, accuracy: 0.001)
        XCTAssertEqual(opacity(112), 0.7, accuracy: 0.001)
        XCTAssertEqual(opacity(-112), 0.7, accuracy: 0.001)
        XCTAssertEqual(opacity(224), 0.4, accuracy: 0.001)
        XCTAssertEqual(opacity(-900), 0.4, accuracy: 0.001)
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
