//
//  EditLessonContractTests.swift
//  MakeReadyCaptureTests
//
//  The Edit lesson screen's pure surface (lesson-cover D1, D5, D13).
//

import XCTest
@testable import MakeReadyUI

@MainActor
final class EditLessonContractTests: XCTestCase {
    func testCoverThemesAreTheFourWireValuesInOrder() {
        XCTAssertEqual(CoverTheme.allCases.map(\.rawValue), ["middle", "top", "center", "bottom"])
    }

    func testTheEditLessonStateDefaultsToNoCoverAndMiddle() {
        let s = EditLessonFixture.state()
        XCTAssertFalse(s.coverOn)
        XCTAssertEqual(s.coverTheme, .middle)
    }
}
