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

    /// cover-designs D6a: the two bar states without the ✓ (the ✓ "done" stays in the bar by design).
    func testCoverBarToolIdsForDesigns() {
        let idle = CoverToolStripFixture.toolIds().filter { $0 != "done" }
        let editing = CoverToolStripFixture.toolIds(editing: true).filter { $0 != "done" }
        XCTAssertEqual(idle, ["design", "background", "elements", "reset"])
        XCTAssertEqual(editing, ["font", "colour"])
    }

    /// cover-designs D17, D11, D5: every design has a recipe; starters are the server's five stock ids.
    func testEveryDesignHasARecipe() {
        XCTAssertEqual(CoverTheme.allCases.count, 18)
        let starters = Set(CoverTheme.allCases.compactMap { CoverDesign.of($0).starterStockId })
        XCTAssertTrue(starters.isSubset(of: ["ridge", "river", "lake", "lake-wide", "milkyway"]))
        XCTAssertNil(CoverDesign.of(.frame).starterStockId)
        XCTAssertEqual(CoverDesign.of(.tint).wash?.opacity, 0.80)
        XCTAssertEqual(CoverDesign.of(.halo).wash?.opacity, 0.82)
    }
}
