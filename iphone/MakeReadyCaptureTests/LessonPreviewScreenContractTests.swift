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

    /// lesson-polish D2 (agent walk round 1): one drag moves one thing. The scroll view has its own pan, so it
    /// has to be held, with its page centred, for as long as a drag moves the lesson.
    func testAVerticalDragHoldsThePagesCentred() throws {
        var reported: [Int] = []
        func screen(_ posed: LessonPreviewScreen.Pose?) -> LessonPreviewScreen {
            LessonPreviewScreen(state: .withoutPictures, onPage: { reported.append($0) }, posed: posed)
        }
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map(UIWindow.init(windowScene:)) ?? UIWindow()
        window.frame = CGRect(x: 0, y: 0, width: 440, height: 956)
        let host = UIHostingController(rootView: screen(nil))
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        settle(window)

        let scroll = try XCTUnwrap(scrollView(in: host.view))
        let centred = scroll.contentOffset.x
        XCTAssertTrue(scroll.isScrollEnabled)

        // The few points the scroll view's pan can travel before the drag has an axis.
        scroll.contentOffset.x = centred - 14
        host.rootView = screen(.init(axis: .vertical, translation: 40))
        settle(window)
        XCTAssertFalse(scroll.isScrollEnabled, "the pages still follow a drag that moves the lesson")
        XCTAssertEqual(scroll.contentOffset.x, centred, accuracy: 1)

        host.rootView = screen(nil)
        settle(window)
        XCTAssertTrue(scroll.isScrollEnabled, "the pages stayed held after the drag")

        host.rootView = screen(.init(axis: .horizontal, translation: -40))
        settle(window)
        XCTAssertTrue(scroll.isScrollEnabled, "a sideways drag belongs to the scroll view")
        XCTAssertEqual(reported, [])
    }

    private func settle(_ window: UIWindow) {
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        window.layoutIfNeeded()
    }

    private func scrollView(in view: UIView) -> UIScrollView? {
        if let scroll = view as? UIScrollView { return scroll }
        return view.subviews.lazy.compactMap { self.scrollView(in: $0) }.first
    }

    /// D9, D16: every added input defaults to the plain look.
    func testDefaults() {
        let s = LessonPreviewScreen.State(title: "T", dayLabel: "DAY 1", pageImages: [], pageGlyphs: [], pageLabels: [])
        XCTAssertEqual(s.pageIndex, 0)
        XCTAssertEqual([s.hasPrevious, s.hasNext], [false, false])
        XCTAssertEqual(LessonPreviewScreen.emptyLabel, "No activities yet")
    }
}
