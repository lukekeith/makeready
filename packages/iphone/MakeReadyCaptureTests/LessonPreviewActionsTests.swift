import XCTest
@testable import MakeReady

/// member-preview D8, D15, D16, D32, D33: C1/C2 mint a preview token, 401 signs out, nothing reaches AppState,
/// and one static flag per environment picks the web viewer.
@MainActor
final class LessonPreviewActionsTests: XCTestCase {
    private let tokenJSON = #"{"token":"abc","url":"http://127.0.0.1:5180/preview/abc","expiresAt":"2026-12-16T10:15:00.123Z","lessonVersionId":"V1"}"#

    func testMintForLessonPostsC1() async throws {
        let api = StubAPIClient()
        api.stub("POST", "/api/lessons/L1/preview-token", json: tokenJSON)
        let result = await LessonPreviewActions(api: api, state: AppState()).mintToken(for: .lesson(id: "L1"))
        let token = try result.get()
        XCTAssertEqual(token.url.absoluteString, "http://127.0.0.1:5180/preview/abc")
        XCTAssertEqual(token.lessonVersionId, "V1")
        XCTAssertEqual(api.calls.map(\.endpoint), ["/api/lessons/L1/preview-token"])
    }

    func testMintForScheduledLessonPostsC2() async throws {
        let api = StubAPIClient()
        api.stub("POST", "/api/scheduled-lessons/S1/preview-token", json: tokenJSON)
        let result = await LessonPreviewActions(api: api, state: AppState()).mintToken(for: .scheduledLesson(id: "S1"))
        XCTAssertEqual(try result.get().token, "abc")
        XCTAssertEqual(api.calls.map(\.endpoint), ["/api/scheduled-lessons/S1/preview-token"])
    }

    func test404And403And503AreUnavailable() async {
        for status in [403, 404, 503] {
            let api = StubAPIClient()
            api.stub("POST", "/api/lessons/L1/preview-token", status: status, json: #"{"success":false,"error":"x","code":"NOT_FOUND"}"#)
            let result = await LessonPreviewActions(api: api, state: AppState()).mintToken(for: .lesson(id: "L1"))
            XCTAssertEqual(result.failureValue, .unavailable, "status \(status)")
        }
    }

    func testNetworkErrorIsNetworkFailure() async {
        let api = StubAPIClient()
        api.errorToThrow = URLError(.notConnectedToInternet)
        let result = await LessonPreviewActions(api: api, state: AppState()).mintToken(for: .lesson(id: "L1"))
        XCTAssertEqual(result.failureValue, .network)
    }

    func test401SignsOutOnceAndIsUnavailable() async {
        let api = StubAPIClient()
        api.errorToThrow = APIError.unauthorized
        var signedOut = 0
        let actions = LessonPreviewActions(api: api, state: AppState(), onUnauthorized: { signedOut += 1 })
        let result = await actions.mintToken(for: .lesson(id: "L1"))
        XCTAssertEqual(result.failureValue, .unavailable)
        XCTAssertEqual(signedOut, 1)
    }

    func testFlagByEnvironment() {
        XCTAssertTrue(AppConfiguration.webLessonPreview(for: .local))
        XCTAssertFalse(AppConfiguration.webLessonPreview(for: .staging))
        XCTAssertFalse(AppConfiguration.webLessonPreview(for: .production))
    }
}

private extension Result {
    var failureValue: Failure? {
        if case .failure(let error) = self { return error }
        return nil
    }
}
