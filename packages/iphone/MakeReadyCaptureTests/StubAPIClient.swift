//
//  StubAPIClient.swift
//  MakeReadyCaptureTests
//
//  APIClientProtocol stub for Action tests (Phase 2.7). Canned JSON
//  responses keyed by "METHOD endpoint"; records every call for
//  assertions. Decodes with JSONDecoder.apiDecoder, same as APIClient.
//

import Foundation
import UIKit
@testable import MakeReady

final class StubAPIClient: APIClientProtocol {

    struct RecordedCall {
        let method: String
        let endpoint: String
        let body: [String: Any]?
    }

    /// Canned responses keyed by "METHOD endpoint" (e.g. "GET /api/groups").
    var responses: [String: Data] = [:]

    /// Statuses of 400 and up set by `stub(_:_:status:json:)`, keyed like `responses`.
    private var statuses: [String: Int] = [:]

    /// When set, every call throws this instead of returning a response.
    var errorToThrow: Error?

    /// Per-call failure hook: return an error to throw for that call (checked after `errorToThrow`).
    var errorFor: ((_ endpoint: String, _ body: [String: Any]?) -> Error?)?

    /// Runs on the main actor before each call returns (e.g. to land a sign-out mid-Action).
    var beforeReturn: (@MainActor (_ endpoint: String, _ body: [String: Any]?) -> Void)?

    /// Seconds each call waits before returning (to prove calls overlap or that a slow one is not waited on).
    var delayFor: ((_ endpoint: String) -> TimeInterval)?

    /// Optional deterministic response barrier; unlike delayFor it can release after cancellation.
    var responseFor: (@MainActor (_ method: String, _ endpoint: String) async throws -> Data)?
    private var recordedStatusEndpoints: [String] = []
    var statusEndpoints: [String] { callsLock.withLock { recordedStatusEndpoints } }
    private var recordedStatusCallList: [RecordedCall] = []
    /// Every `requestWithStatus` call (method, endpoint, body), in order — how a test sees a 204 DELETE.
    var recordedStatusCalls: [RecordedCall] { callsLock.withLock { recordedStatusCallList } }

    /// Every call made through the stub, in order.
    /// Recorded under a lock: `DashboardActions.refresh()` calls the stub from several tasks at
    /// once, and an unguarded append raced and crashed the test host.
    private let callsLock = NSLock()
    private var recordedCalls: [RecordedCall] = []
    var calls: [RecordedCall] { callsLock.withLock { recordedCalls } }

    /// The last `uploadWithStatus` call — its body is multipart `Data`, which `RecordedCall.body` cannot hold.
    private var recordedUpload: (endpoint: String, boundary: String, body: Data, timeout: TimeInterval)?
    var lastUpload: (endpoint: String, boundary: String, body: Data, timeout: TimeInterval)? { callsLock.withLock { recordedUpload } }

    func stub(_ method: String, _ endpoint: String, json: String) {
        responses["\(method) \(endpoint)"] = Data(json.utf8)
    }

    /// A canned answer with an HTTP status: 400 and up throws `APIHTTPError` (as `APIClient` does), the body as its message.
    func stub(_ method: String, _ endpoint: String, status: Int, json: String) {
        responses["\(method) \(endpoint)"] = Data(json.utf8)
        if status >= 400 || status == 304 { statuses["\(method) \(endpoint)"] = status }
    }

    /// A bodyless answer for `requestWithStatus` (a 204 DELETE): `requestWithStatus` returns data only.
    func stubStatus(_ method: String, _ endpoint: String, status: Int) {
        responses["\(method) \(endpoint)"] = Data()
    }

    /// Every call made with `method`, in order.
    func recordedCalls(method: String) -> [RecordedCall] {
        calls.filter { $0.method == method }
    }

    func callCount(_ method: String, _ endpoint: String) -> Int {
        calls.filter { $0.method == method && $0.endpoint == endpoint }.count
    }

    // MARK: - APIClientProtocol

    func request(endpoint: String, method: String, body: [String: Any]?, timeout: TimeInterval) async throws -> Data {
        callsLock.withLock { recordedCalls.append(RecordedCall(method: method, endpoint: endpoint, body: body)) }
        if let responseFor { return try await responseFor(method, endpoint) }
        if let beforeReturn {
            await beforeReturn(endpoint, body)
        }
        if let delay = delayFor?(endpoint), delay > 0 {
            try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        }
        if let errorToThrow {
            throw errorToThrow
        }
        if let error = errorFor?(endpoint, body) {
            throw error
        }
        if let status = statuses["\(method) \(endpoint)"] {
            throw APIHTTPError(status: status, message: String(decoding: responses["\(method) \(endpoint)"] ?? Data(), as: UTF8.self), details: [:])
        }
        guard let data = responses["\(method) \(endpoint)"] else {
            throw APIError.serverError("StubAPIClient: no canned response for \(method) \(endpoint)")
        }
        return data
    }

    /// Recorded and answered like any call; a test returns an `APIHTTPError` from `errorFor`
    /// to play a status.
    func requestWithStatus(endpoint: String, method: String, body: [String: Any]?, timeout: TimeInterval) async throws -> Data {
        callsLock.withLock {
            recordedStatusEndpoints.append(endpoint)
            recordedStatusCallList.append(RecordedCall(method: method, endpoint: endpoint, body: body))
        }
        return try await request(endpoint: endpoint, method: method, body: body, timeout: timeout)
    }

    func request<T: Decodable>(endpoint: String, method: String, body: [String: Any]?, timeout: TimeInterval, responseType: T.Type) async throws -> T {
        let data = try await request(endpoint: endpoint, method: method, body: body, timeout: timeout)
        return try JSONDecoder.apiDecoder.decode(T.self, from: data)
    }

    func get<T: Decodable>(_ endpoint: String, responseType: T.Type) async throws -> T {
        try await request(endpoint: endpoint, method: "GET", body: nil, timeout: 30, responseType: responseType)
    }

    func post<T: Decodable>(_ endpoint: String, body: [String: Any]?, responseType: T.Type) async throws -> T {
        try await request(endpoint: endpoint, method: "POST", body: body, timeout: 30, responseType: responseType)
    }

    func patch<T: Decodable>(_ endpoint: String, body: [String: Any], responseType: T.Type) async throws -> T {
        try await request(endpoint: endpoint, method: "PATCH", body: body, timeout: 30, responseType: responseType)
    }

    func delete<T: Decodable>(_ endpoint: String, responseType: T.Type) async throws -> T {
        try await request(endpoint: endpoint, method: "DELETE", body: nil, timeout: 30, responseType: responseType)
    }

    func upload(endpoint: String, boundary: String, body: Data, timeout: TimeInterval) async throws -> Data {
        try await request(endpoint: endpoint, method: "UPLOAD", body: nil, timeout: timeout)
    }

    /// Recorded (`lastUpload`) and answered like a POST: `stub("POST", endpoint, json:)`, or an
    /// `APIHTTPError` from `errorFor` to play a status.
    func uploadWithStatus(endpoint: String, boundary: String, body: Data, timeout: TimeInterval) async throws -> Data {
        callsLock.withLock { recordedUpload = (endpoint, boundary, body, timeout) }
        return try await request(endpoint: endpoint, method: "POST", body: nil, timeout: timeout)
    }

    /// member-preview D36: every conditional GET's `If-None-Match`, in order (nil = the caller held no copy).
    private var recordedIfNoneMatch: [String?] = []
    var ifNoneMatchSent: [String?] { callsLock.withLock { recordedIfNoneMatch } }

    /// Recorded; a 304 stub (`stub(_:_:status: 304, json:)`) answers `.notModified`, anything else as a GET.
    func requestConditional(endpoint: String, ifNoneMatch: String?) async throws -> ConditionalResponse {
        callsLock.withLock { recordedIfNoneMatch.append(ifNoneMatch) }
        if statuses["GET \(endpoint)"] == 304 {
            callsLock.withLock { recordedCalls.append(RecordedCall(method: "GET", endpoint: endpoint, body: nil)) }
            return .notModified
        }
        return .modified(try await request(endpoint: endpoint, method: "GET", body: nil, timeout: 30))
    }

    func uploadImage(endpoint: String, image: UIImage, maxDimension: CGFloat, quality: CGFloat) async throws -> Data {
        try await request(endpoint: endpoint, method: "UPLOAD-IMAGE", body: nil, timeout: 60)
    }
}
