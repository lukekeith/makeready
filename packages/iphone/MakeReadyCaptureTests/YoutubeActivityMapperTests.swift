import XCTest
@testable import MakeReady

/// youtube-activity D10, F6: a YouTube activity as the lesson page's `YoutubeActivityScreen` state.
final class YoutubeActivityMapperTests: XCTestCase {

    func testMappingZeroFilledAndLegacy() {
        XCTAssertEqual(YoutubeActivityMapper.state(videoId: "", summary: nil, activityTitle: "YouTube").title, "")
        let filled = YoutubeActivityMapper.state(videoId: "GQI72THyO5I", summary: .genesis(cover: "https://cdn/c.jpg"), activityTitle: "Genesis")
        XCTAssertEqual([filled.title, filled.channel, filled.duration, filled.coverURL], ["Genesis", "BibleProject", "7:43", "https://cdn/c.jpg"])
        let legacy = YoutubeActivityMapper.state(videoId: "G-2e9mMf7E8", summary: nil, activityTitle: "YouTube")
        XCTAssertEqual(legacy.title, "YouTube video")
        XCTAssertEqual(legacy.coverURL, "https://img.youtube.com/vi/G-2e9mMf7E8/hqdefault.jpg")
    }

    /// lesson-theme-picker D44: the stored ground reaches the page's state in all three branches (zero, summary, legacy).
    func testEveryBranchCarriesTheGround() {
        XCTAssertEqual(YoutubeActivityMapper.state(videoId: "", summary: nil, activityTitle: "YouTube", ground: "#1F3B2F").ground, "#1F3B2F")
        XCTAssertEqual(YoutubeActivityMapper.state(videoId: "GQI72THyO5I", summary: .genesis(cover: nil), activityTitle: "G", ground: "#1F3B2F").ground, "#1F3B2F")
        XCTAssertEqual(YoutubeActivityMapper.state(videoId: "abc", summary: nil, activityTitle: "", ground: "#1F3B2F").ground, "#1F3B2F")
        XCTAssertNil(YoutubeActivityMapper.state(videoId: "abc", summary: nil, activityTitle: "").ground)
    }

    /// D19: a summary with no stored cover falls back to hqdefault; a legacy row keeps its own title.
    func testCoverFallsBackToHqdefaultAndLegacyKeepsItsTitle() {
        XCTAssertEqual(YoutubeActivityMapper.coverURL(videoId: "abc", summary: .genesis(cover: nil)),
                       "https://img.youtube.com/vi/abc/hqdefault.jpg")
        XCTAssertEqual(YoutubeActivityMapper.state(videoId: "abc", summary: nil, activityTitle: "My clip").title, "My clip")
        XCTAssertEqual(YoutubeActivityMapper.state(videoId: "abc", summary: nil, activityTitle: "").title, "YouTube video")
    }
}

extension YouTubeSummary {
    /// The Genesis fixture: 463 seconds is "7:43".
    static func genesis(cover: String?) -> YouTubeSummary {
        YouTubeSummary(videoId: "GQI72THyO5I", title: "Genesis", channelTitle: "BibleProject", durationSeconds: 463,
                       coverUrl: cover, embeddable: true, privacyStatus: "public")
    }
}
