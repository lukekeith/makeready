//
//  YoutubeScreensContractTests.swift
//  MakeReadyCaptureTests
//
//  The YouTube screens' contract with their containers (youtube-activity D4, D7, D17): the lesson
//  editor hosts a `youtubePage`, and the YouTube editor's State carries the start-time line and
//  the notice copy.
//

import XCTest
import SwiftUI
@testable import MakeReadyUI

@MainActor
final class YoutubeScreensContractTests: XCTestCase {
    func testEditorHostsAYoutubePage() {
        var state = ActivitiesEditorScreen.State.idlePopulated
        state.canvasContent = "youtube"
        let view = ActivitiesEditorScreen(state: state, youtubePage: { Text("yt") })
        XCTAssertNotNil(view.body)
    }

    /// §39.3 (final review): the editor's C-040 header (Back, Done) and the YouTube page both draw
    /// while `canvasContent == "youtube"`, as over the poll and write pages.
    func testEditorHeaderStaysOverAYoutubePage() throws {
        var state = ActivitiesEditorScreen.State.idlePopulated
        state.canvasContent = "youtube"
        let map = UI2ElementMap()
        let root = ActivitiesEditorScreen(state: state, youtubePage: { Text("yt") })
            .ui2ElementMap(map)
        let host = UIHostingController(rootView: AnyView(root))
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map(UIWindow.init(windowScene:)) ?? UIWindow()
        window.frame = CGRect(x: 0, y: 0, width: 440, height: 956)
        window.rootViewController = host
        window.makeKeyAndVisible()
        addTeardownBlock { window.isHidden = true }
        host.view.frame = window.bounds
        for _ in 0..<5 {
            host.view.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        }
        let names = map.elements.map(\.name)
        XCTAssertTrue(names.contains("C-040 PageHeader"), "no header over the YouTube page: \(names)")
        XCTAssertTrue(names.contains("YouTube page"), "no YouTube page: \(names)")
    }

    func testEditorStateCarriesStartsAtAndNotice() {
        let state = YoutubeEditorScreen.State(status: .found, link: "https://youtu.be/GQI72THyO5I?t=90", title: "Genesis",
                                              channel: "BibleProject", duration: "7:43", coverURL: "", startsAt: "Starts at 1:30")
        XCTAssertEqual(state.startsAt, "Starts at 1:30")
        XCTAssertEqual(state.noticeTitle, "We couldn’t find that video")
        XCTAssertTrue(state.noticeMessage.hasPrefix("Check the link is complete."))
    }

    func testStartsAtAndNoticeDefaultForExistingCallSites() {
        XCTAssertNil(YoutubeEditorScreen.State.ready.startsAt)
        XCTAssertEqual(YoutubeEditorScreen.State.cantUse.noticeTitle, "We couldn’t find that video")
    }
}
