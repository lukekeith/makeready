//
//  LessonCardContractTests.swift
//  MakeReadyCaptureTests
//
//  The lesson card's pure surface (lesson-polish D4, D5, D9).
//

import XCTest
import SwiftUI
@testable import MakeReadyUI

@MainActor
final class LessonCardContractTests: XCTestCase {
    /// D9: a title that repeats its own day is hidden.
    func testATitleThatRepeatsItsDayIsHidden() {
        func hides(_ title: String, _ n: Int) -> Bool { LessonCard.hidesTitle(title, header: .numbered(lessonNumber: n)) }
        XCTAssertEqual([hides("Day 3", 3), hides(" day 3 ", 3), hides("", 3), hides("  ", 3)], [true, true, true, true])
        XCTAssertEqual([hides("Day 3", 4), hides("Day 31", 3), hides("Day 3: Grace", 3)], [false, false, false])
    }

    /// D9: a linked header has no number, so the rule never applies.
    func testALinkedCardNeverHidesItsTitle() {
        XCTAssertFalse(LessonCard.hidesTitle("Day 3", header: .linked(label: "Walk")))
        XCTAssertFalse(LessonCard.hidesTitle("", header: .linked(label: "Walk")))
    }

    /// D4, D5: hosts that pass nothing new are unchanged.
    func testDefaultsLeaveOtherHostsUnchanged() {
        let card = LessonCard(header: .linked(label: "Walk"), title: "T", metaLabel: "3", progress: nil, slides: [])
        XCTAssertNil(card.onSort)
        XCTAssertTrue(card.sortEnabled)
        guard case let .meta(_, _, _, _, _, enabled) = SectionHeader.Accessory.meta(value: "1", label: "days", glyph: .add)
        else { return XCTFail("expected meta") }
        XCTAssertTrue(enabled)
        XCTAssertTrue(StudyProgramHomeScreen.State.populated.lessonSortEnabled.isEmpty)
    }
}
