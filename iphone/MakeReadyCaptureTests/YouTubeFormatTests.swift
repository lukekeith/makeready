import XCTest
@testable import MakeReady

/// youtube-activity D7, D24: the duration, start-time and link strings.
final class YouTubeFormatTests: XCTestCase {
    func testFormatting() {
        XCTAssertEqual(YouTubeFormat.duration(463), "7:43")
        XCTAssertEqual(YouTubeFormat.duration(3723), "1:02:03")
        XCTAssertEqual(YouTubeFormat.duration(nil), "")
        XCTAssertEqual(YouTubeFormat.startsAt(90), "Starts at 1:30")
        XCTAssertEqual(YouTubeFormat.startsAt(3723), "Starts at 1:02:03")
        XCTAssertNil(YouTubeFormat.startsAt(nil))
        XCTAssertNil(YouTubeFormat.startsAt(0))
        XCTAssertEqual(YouTubeFormat.link(videoId: "GQI72THyO5I", startSeconds: 90), "https://youtu.be/GQI72THyO5I?t=90")
        XCTAssertEqual(YouTubeFormat.link(videoId: "GQI72THyO5I", startSeconds: nil), "https://youtu.be/GQI72THyO5I")
        XCTAssertEqual(YouTubeFormat.link(videoId: "GQI72THyO5I", startSeconds: 0), "https://youtu.be/GQI72THyO5I")
    }
}
