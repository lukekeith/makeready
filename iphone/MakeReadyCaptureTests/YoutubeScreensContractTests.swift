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
