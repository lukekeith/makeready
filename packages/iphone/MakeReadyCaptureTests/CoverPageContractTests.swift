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
        XCTAssertEqual(CoverToolStripFixture.toolIds(), ["design", "background", "elements", "lineArt", "reset", "done"])
        XCTAssertEqual(CoverToolStripFixture.toolIds(editing: true), ["font", "colour", "done"])
        XCTAssertEqual(CoverToolStripFixture.toolIds(drawingSelected: true), ["colour", "artwork", "done"])
        XCTAssertEqual(CoverEditorScreen.lineArtSelectedTools, [.colour, .artwork])
    }

    /// cover-editor §3 Pure entry points (line-art-editing D6, D8).
    func testLineArtPureEntryPoints() {
        XCTAssertEqual(ActivitiesEditorScreen.lineArtWidth(from: 200, scale: 10), 880)
        XCTAssertEqual(ActivitiesEditorScreen.lineArtWidth(from: 200, scale: 0.01), 40)
        XCTAssertEqual(ActivitiesEditorScreen.lineArtWidth(from: 200, scale: 1.5), 300)
        let size = CGSize(width: 200, height: 100)
        let text = ActivitiesEditorScreen.lineArtSnap(CGPoint(x: 218, y: 476), size: size, rotation: 0, others: [],
                                                      page: .text(height: 956))
        XCTAssertEqual(text.position, CGPoint(x: 220, y: 478))
        let edge = ActivitiesEditorScreen.lineArtSnap(CGPoint(x: 158, y: 300), size: size, rotation: 0,
                                                      others: [CGRect(x: 60, y: 600, width: 120, height: 40)],
                                                      page: .text(height: 956))
        XCTAssertEqual(edge.position.x, 160)
        let cover = ActivitiesEditorScreen.lineArtSnap(CGPoint(x: 300, y: 72), size: size, rotation: 0, others: [],
                                                       page: .cover(height: 900))
        XCTAssertEqual(cover.position.y, 74)
        XCTAssertFalse(cover.guides.isEmpty)
    }

    /// cover-designs D6a: the two bar states without the ✓ (the ✓ "done" stays in the bar by design).
    func testCoverBarToolIdsForDesigns() {
        let idle = CoverToolStripFixture.toolIds().filter { $0 != "done" }
        let editing = CoverToolStripFixture.toolIds(editing: true).filter { $0 != "done" }
        XCTAssertEqual(idle, ["design", "background", "elements", "lineArt", "reset"])
        XCTAssertEqual(editing, ["font", "colour"])
    }

    /// cover-designs D1, D21, D22; lesson-theme-picker D21: 34 designs; an id the build doesn't know draws as
    /// Middle and keeps its id.
    func testTheCatalogueHasThirtyFourDesignsAndUnknownIdsDrawAsMiddle() {
        XCTAssertEqual(CoverTheme.catalogue.count, 34)
        XCTAssertEqual(CoverTheme.catalogue[18..<24].map(\.rawValue), ["summit", "stillwaters", "pathway", "doorway", "vine", "northstar"])
        XCTAssertEqual(CoverTheme.catalogue.suffix(10).map(\.rawValue),
                       ["lighthouse", "cairn", "shepherd", "livingwater", "covenant", "dove", "lamp", "harvest", "cup", "anchor"])
        let unknown = CoverTheme(rawValue: "zz-unknown")
        XCTAssertEqual(unknown.rawValue, "zz-unknown")
        XCTAssertEqual(CoverDesign.of(unknown).family, CoverDesign.of(.middle).family)
        XCTAssertEqual(CoverDesign.of(.vine).family, .lineArt)
        XCTAssertNil(CoverDesign.of(.pathway).starterStockId)
    }

    /// lesson-theme-picker D32: a cover with `block` places its title block from it; the 24 earlier designs
    /// have none and keep the per-id table. D33: `shepherd` draws `crook`, then `hills` after it.
    func testACoverWithABlockCarriesItsPlacementAndTheOldOnesHaveNone() {
        let shepherd = CoverDesign.of(.shepherd)
        XCTAssertEqual(shepherd.block?.top, 400)
        XCTAssertEqual(shepherd.block?.align, .left)
        XCTAssertEqual(shepherd.block?.right, 120)
        XCTAssertEqual(shepherd.lineArt?.artKey, "crook")
        XCTAssertEqual(shepherd.lineArtMore.map(\.artKey), ["hills"])
        XCTAssertNil(CoverDesign.of(.northstar).block)
        XCTAssertTrue(CoverDesign.of(.northstar).lineArtMore.isEmpty)
        for theme in CoverTheme.catalogue.prefix(24) {
            XCTAssertNil(CoverDesign.of(theme).block, theme.rawValue)
        }
        for theme in CoverTheme.catalogue.suffix(10) {
            XCTAssertNotNil(CoverDesign.of(theme).block, theme.rawValue)
        }
    }

    /// cover-designs D17, D11, D5: every design has a recipe; starters are the server's five stock ids.
    func testEveryDesignHasARecipe() {
        XCTAssertEqual(CoverTheme.catalogue.count, 34)
        let starters = Set(CoverTheme.catalogue.compactMap { CoverDesign.of($0).starterStockId })
        XCTAssertTrue(starters.isSubset(of: ["ridge", "river", "lake", "lake-wide", "milkyway",
                                             "beam", "redrock", "meadow", "falls"]))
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
