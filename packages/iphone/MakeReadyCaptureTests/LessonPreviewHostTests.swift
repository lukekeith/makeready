import XCTest
@testable import MakeReady

/// member-preview D5, D23, D33, D34, D35: the host mints, loads, and answers the page's `close` and `expired`.
@MainActor
final class LessonPreviewHostTests: XCTestCase {
    private func token(_ n: Int) -> LessonPreviewToken {
        LessonPreviewToken(token: "t\(n)", url: URL(string: "http://127.0.0.1:5180/preview/t\(n)")!,
                           expiresAt: Date(timeIntervalSince1970: 0), lessonVersionId: "V1")
    }

    /// Answers the queued results in order; the last one repeats.
    @MainActor
    final class Mint {
        var results: [Result<LessonPreviewToken, LessonPreviewFailure>]
        var sources: [LessonPreviewSource] = []
        var count: Int { sources.count }
        init(_ results: [Result<LessonPreviewToken, LessonPreviewFailure>]) { self.results = results }
        func mint(_ source: LessonPreviewSource) async -> Result<LessonPreviewToken, LessonPreviewFailure> {
            sources.append(source)
            return results.count > 1 ? results.removeFirst() : results[0]
        }
    }

    private var popped = 0

    private func model(_ mint: Mint, source: LessonPreviewSource = .lesson(id: "L1")) -> LessonPreviewHostModel {
        LessonPreviewHostModel(source: source, mint: { await mint.mint($0) }, close: { [unowned self] in popped += 1 })
    }

    func testHTTPErrorPageResponsesAreLoadFailures() {
        let url = URL(string: "http://lukes-macbook-pro:5180/preview/t1")!
        func response(_ status: Int) -> URLResponse {
            HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
        }
        for status in [400, 403, 404, 500, 502] {
            XCTAssertTrue(LessonPreviewHostModel.isFailedPageResponse(response(status)), "\(status)")
        }
        for status in [200, 204, 304, 399] {
            XCTAssertFalse(LessonPreviewHostModel.isFailedPageResponse(response(status)), "\(status)")
        }
        XCTAssertFalse(LessonPreviewHostModel.isFailedPageResponse(URLResponse(url: url, mimeType: nil, expectedContentLength: 0, textEncodingName: nil)))
    }

    func testPageLoadFailedShowsTheFailureState() async {
        let m = model(Mint([.success(token(1))]))
        await m.start()
        m.pageLoadFailed()
        XCTAssertEqual(m.state, .failed)
    }

    func testCloseMessagePops() {
        let m = model(Mint([.success(token(1))]))
        m.handle(message: ["type": "close"])
        XCTAssertEqual(popped, 1)
    }

    func testStartsLoadingThenLoadsTheMintedURL() async {
        let mint = Mint([.success(token(1))])
        let m = model(mint, source: .scheduledLesson(id: "S1"))
        XCTAssertEqual(m.state, .loading)
        await m.start()
        XCTAssertEqual(m.state, .loaded(token(1).url))
        XCTAssertEqual(mint.sources, [.scheduledLesson(id: "S1")])
    }

    func testExpiredRemints() async {
        let mint = Mint([.success(token(1)), .success(token(2))])
        let m = model(mint)
        await m.start()
        m.handle(message: ["type": "expired"])
        await m.reloadTask?.value
        XCTAssertEqual(mint.count, 2)
        XCTAssertEqual(m.state, .loaded(token(2).url))
        XCTAssertEqual(mint.sources, [.lesson(id: "L1"), .lesson(id: "L1")])
    }

    func testProcessTerminationRemints() async {
        let mint = Mint([.success(token(1)), .success(token(2))])
        let m = model(mint)
        await m.start()
        m.webContentProcessTerminated()
        await m.reloadTask?.value
        XCTAssertEqual(m.state, .loaded(token(2).url))
    }

    func testMintFailureShowsRetry() async {
        let mint = Mint([.failure(.unavailable), .success(token(1))])
        let m = model(mint)
        await m.start()
        XCTAssertEqual(m.state, .failed)
        await m.retry()
        XCTAssertEqual(m.state, .loaded(token(1).url))
    }

    func testNetworkFailureShowsTheSameState() async {
        let m = model(Mint([.failure(.network)]))
        await m.start()
        XCTAssertEqual(m.state, .failed)
    }

    func testPageLoadFailureShowsRetry() async {
        let m = model(Mint([.success(token(1))]))
        await m.start()
        m.pageLoadFailed()
        XCTAssertEqual(m.state, .failed)
    }

    func testUnknownAndMalformedMessagesDoNothing() async {
        let m = model(Mint([.success(token(1))]))
        await m.start()
        m.handle(message: ["type": "share"])
        m.handle(message: [:])
        XCTAssertEqual(popped, 0)
        XCTAssertEqual(m.state, .loaded(token(1).url))
        XCTAssertNil(m.reloadTask)
    }

    func testMutedAppendsQuery() async {
        UserDefaults.standard.set(true, forKey: "previewMuted")
        defer { UserDefaults.standard.removeObject(forKey: "previewMuted") }
        let m = model(Mint([.success(token(1))]))
        await m.start()
        XCTAssertEqual(m.state, .loaded(URL(string: token(1).url.absoluteString + "?muted=1")!))
    }

    func testNotMutedLeavesTheURLAlone() async {
        UserDefaults.standard.removeObject(forKey: "previewMuted")
        let m = model(Mint([.success(token(1))]))
        await m.start()
        XCTAssertEqual(m.state, .loaded(token(1).url))
    }
}
