//
//  YouTubeActionsTests.swift
//  MakeReadyCaptureTests
//
//  youtube-activity T11: the lookup call's outcome mapping, over a scripted APIClientProtocol.
//

import XCTest
@testable import MakeReady

/// Answers every `requestWithStatus` with one scripted result and records the call.
private final class ScriptedAPI: APIClientProtocol {
    private let stub = StubAPIClient()
    private(set) var lastEndpoint: String?
    private(set) var lastBody: [String: Any]?
    private let data: Data
    private let error: Error?

    init(data: String = "{}") { self.data = Data(data.utf8); self.error = nil }
    init(error: Error) { self.data = Data(); self.error = error }

    func requestWithStatus(endpoint: String, method: String, body: [String: Any]?, timeout: TimeInterval) async throws -> Data {
        lastEndpoint = endpoint
        lastBody = body
        if let error { throw error }
        return data
    }

    func request(endpoint: String, method: String, body: [String: Any]?, timeout: TimeInterval) async throws -> Data {
        try await stub.request(endpoint: endpoint, method: method, body: body, timeout: timeout)
    }
    func request<T: Decodable>(endpoint: String, method: String, body: [String: Any]?, timeout: TimeInterval, responseType: T.Type) async throws -> T {
        try await stub.request(endpoint: endpoint, method: method, body: body, timeout: timeout, responseType: responseType)
    }
    func get<T: Decodable>(_ endpoint: String, responseType: T.Type) async throws -> T {
        try await stub.get(endpoint, responseType: responseType)
    }
    func post<T: Decodable>(_ endpoint: String, body: [String: Any]?, responseType: T.Type) async throws -> T {
        try await stub.post(endpoint, body: body, responseType: responseType)
    }
    func patch<T: Decodable>(_ endpoint: String, body: [String: Any], responseType: T.Type) async throws -> T {
        try await stub.patch(endpoint, body: body, responseType: responseType)
    }
    func delete<T: Decodable>(_ endpoint: String, responseType: T.Type) async throws -> T {
        try await stub.delete(endpoint, responseType: responseType)
    }
    func upload(endpoint: String, boundary: String, body: Data, timeout: TimeInterval) async throws -> Data {
        try await stub.upload(endpoint: endpoint, boundary: boundary, body: body, timeout: timeout)
    }
    func uploadWithStatus(endpoint: String, boundary: String, body: Data, timeout: TimeInterval) async throws -> Data {
        try await stub.uploadWithStatus(endpoint: endpoint, boundary: boundary, body: body, timeout: timeout)
    }
    func uploadImage(endpoint: String, image: UIImage, maxDimension: CGFloat, quality: CGFloat) async throws -> Data {
        try await stub.uploadImage(endpoint: endpoint, image: image, maxDimension: maxDimension, quality: quality)
    }
}

@MainActor
final class YouTubeActionsTests: XCTestCase {

    func testFoundDecodesTheSummary() async throws {
        let api = ScriptedAPI(data: #"{"videoId":"GQI72THyO5I","startSeconds":90,"youtube":{"videoId":"GQI72THyO5I","title":"Genesis","channelTitle":"BibleProject","durationSeconds":463,"coverUrl":null,"embeddable":true,"privacyStatus":"public"}}"#)
        let outcome = try await YouTubeActions(api: api).lookup(url: "https://youtu.be/GQI72THyO5I?t=90", activityId: "a1")
        guard case .found(let id, let start, let summary) = outcome else { return XCTFail("\(outcome)") }
        XCTAssertEqual(id, "GQI72THyO5I"); XCTAssertEqual(start, 90); XCTAssertEqual(summary.title, "Genesis")
        XCTAssertEqual(api.lastEndpoint, "/api/youtube/lookup")
        XCTAssertEqual(api.lastBody?["activityId"] as? String, "a1")
    }

    func testStatusesMapToOutcomes() async throws {
        func outcome(_ error: Error) async throws -> YouTubeLookupOutcome { try await YouTubeActions(api: ScriptedAPI(error: error)).lookup(url: "x", activityId: "a") }
        let invalid = try await outcome(APIHTTPError(status: 400, message: nil, details: ["code": "INVALID_URL"]))
        XCTAssertEqual(invalid, .invalidLink)
        let privateVideo = try await outcome(APIHTTPError(status: 422, message: nil, details: ["reason": "private"]))
        XCTAssertEqual(privateVideo, .unavailable(reason: "private"))
        let unavailable = try await outcome(APIHTTPError(status: 503, message: nil, details: [:]))
        XCTAssertEqual(unavailable, .failed)
        let limited = try await outcome(APIHTTPError(status: 429, message: nil, details: [:]))
        XCTAssertEqual(limited, .failed)
        let offline = try await outcome(APIError.networkError(URLError(.notConnectedToInternet)))
        XCTAssertEqual(offline, .failed)
    }

    func testCancellationThrows() async {
        let task = Task { try await YouTubeActions(api: ScriptedAPI(error: URLError(.cancelled))).lookup(url: "x", activityId: "a") }
        task.cancel()
        do { _ = try await task.value; XCTFail("expected cancellation") } catch { XCTAssertTrue(error is CancellationError) }
    }
}
