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

    /// cover-designs D1, D21, D22: 24 designs; an id the build doesn't know draws as Middle and keeps its id.
    func testTheCatalogueHasTwentyFourDesignsAndUnknownIdsDrawAsMiddle() {
        XCTAssertEqual(CoverTheme.catalogue.count, 24)
        XCTAssertEqual(CoverTheme.catalogue.suffix(6).map(\.rawValue), ["summit", "stillwaters", "pathway", "doorway", "vine", "northstar"])
        let unknown = CoverTheme(rawValue: "lighthouse")
        XCTAssertEqual(unknown.rawValue, "lighthouse")
        XCTAssertEqual(CoverDesign.of(unknown).family, CoverDesign.of(.middle).family)
        XCTAssertEqual(CoverDesign.of(.vine).family, .lineArt)
        XCTAssertNil(CoverDesign.of(.pathway).starterStockId)
    }

    /// cover-designs D17, D11, D5: every design has a recipe; starters are the server's five stock ids.
    func testEveryDesignHasARecipe() {
        XCTAssertEqual(CoverTheme.catalogue.count, 24)
        let starters = Set(CoverTheme.catalogue.compactMap { CoverDesign.of($0).starterStockId })
        XCTAssertTrue(starters.isSubset(of: ["ridge", "river", "lake", "lake-wide", "milkyway"]))
        XCTAssertNil(CoverDesign.of(.frame).starterStockId)
        XCTAssertEqual(CoverDesign.of(.tint).wash?.opacity, 0.80)
        XCTAssertEqual(CoverDesign.of(.halo).wash?.opacity, 0.82)
    }

    /// A line-art design whose text block sits in the lower half anchors every slot `.bottom`, so the
    /// editor's keyboard lift (which reads the recipe anchor) clears it; upper-half designs stay `.top`.
    func testLowTextLineArtDesignsAnchorBottomAndHighOnesTop() {
        for theme in [CoverTheme.summit, .doorway, .northstar, .pathway] {
            let d = CoverDesign.of(theme)
            XCTAssertEqual(d.slot(.eyebrow).anchor, .bottom, theme.rawValue)
            XCTAssertEqual(d.slot(.title).anchor, .bottom, theme.rawValue)
            XCTAssertEqual(d.slot(.subtitle).anchor, .bottom, theme.rawValue)
        }
        for theme in [CoverTheme.vine, .stillwaters] {
            XCTAssertEqual(CoverDesign.of(theme).slot(.title).anchor, .top, theme.rawValue)
        }
    }
}
