//
//  CoverPageContractTests.swift
//  MakeReadyCaptureTests
//
//  The cover page's pure surface (lesson-cover D5, D6, D8).
//

import XCTest
@testable import MakeReadyUI

@MainActor
final class CoverPageContractTests: XCTestCase {
    func testPlaceholdersAreTheSpecsWords() {
        XCTAssertEqual(CoverPage.titlePlaceholder, "Title")
        XCTAssertEqual(CoverPage.subtitlePlaceholder, "Subtitle")
    }

    func testTheToolStripOffersItsTwoStates() {
        XCTAssertEqual(CoverToolStripFixture.toolIds(), ["design", "background", "elements", "reset", "done"])
        XCTAssertEqual(CoverToolStripFixture.toolIds(editing: true), ["font", "colour", "done"])
    }
}
