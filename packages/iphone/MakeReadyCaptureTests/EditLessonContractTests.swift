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
    func testCoverThemesAreTheCatalogueWireValuesInOrder() {
        XCTAssertEqual(CoverTheme.catalogue.map(\.rawValue), [
            "middle", "center", "poster", "viewfinder", "whisper", "band", "split", "arch", "polaroid", "porthole",
            "tint", "horizon", "halo", "evergreen", "frame", "numeral", "stack", "notebook",
            "summit", "stillwaters", "pathway", "doorway", "vine", "northstar",
            "lighthouse", "cairn", "shepherd", "livingwater", "covenant", "dove", "lamp", "harvest", "cup", "anchor"
        ])
    }

    func testTheEditLessonStateDefaultsToNoCover() {
        let s = EditLessonFixture.state()
        XCTAssertFalse(s.coverOn)
    }
}
