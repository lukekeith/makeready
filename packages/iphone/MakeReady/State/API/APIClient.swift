//
//  APIClient.swift
//  MakeReady
//
//  Centralized HTTP client for all API requests.
//  Handles authentication, request building, and error parsing.
//

import Foundation
import ImageIO
import UIKit

// MARK: - API Errors

/// Unified error type for all API operations
enum APIError: LocalizedError {
    case notAuthenticated
    /// HTTP 401 — the server says the session is gone (SPEC D27).
    case unauthorized
    case networkError(Error)
    case serverError(String)
    case decodingError(Error)
    case invalidResponse
    case badURL

    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "You must be logged in to perform this action."
        case .unauthorized:
            return "Your session has ended. Sign in again."
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .serverError(let message):
            return message
        case .decodingError(let error):
            return "Failed to parse server response: \(error.localizedDescription)"
        case .invalidResponse:
            return "Invalid response from server."
        case .badURL:
            return "Invalid URL."
        }
    }
}

/// ui2-members-edit T6: a non-2xx response WITH its status, thrown ONLY by
/// `APIClient.requestWithStatus`. Every other call keeps throwing `APIError` exactly as before
/// (`EnrollmentActions` and `UserFacingErrorFormatter` match `.serverError`). A 401 is never this
/// type — it stays `APIError.unauthorized`, so `AuthStatusPolicy.shouldSignOut` still sees it.
struct APIHTTPError: LocalizedError, Equatable {
    let status: Int
    /// The response body's `error` string, when it carried one.
    let message: String?
    /// ui2-enrollments-browse D6: the body's other string fields (a 409 `draft_exists` carries
    /// `draftId`). Not part of equality — two errors are the same status and message.
    var details: [String: String] = [:]

    var errorDescription: String? { message ?? "Server returned status \(status)" }

    static func == (lhs: APIHTTPError, rhs: APIHTTPError) -> Bool {
        lhs.status == rhs.status && lhs.message == rhs.message
    }
}

// MARK: - API Client

/// Centralized HTTP client for making authenticated API requests.
final class APIClient {

    // MARK: - Singleton

    static let shared = APIClient()

    // MARK: - Configuration

    private let session: URLSession

    /// Base URL is dynamic — resolved from the environment selected on the
    /// Profile screen (and the local IP/port when running against Local dev).
    private var baseURL: String { AppConfiguration.baseURL }

    private init() {
        self.session = URLSession.shared
    }

    // MARK: - Authentication

    /// Get the session cookie from the Keychain
    private func getSessionCookie() -> String? {
        SessionCredentialStore.get()
    }

    /// Raw `connect.sid` cookie value — used by WKWebView consumers that need
    /// to plant the session into their own cookie store before loading an
    /// authenticated URL on the web client.
    var sessionCookieValue: String? { getSessionCookie() }

    /// Check if user is authenticated
    var isAuthenticated: Bool {
        getSessionCookie() != nil
    }

    // MARK: - Request Building

    /// Build an authenticated URLRequest
    private func buildRequest(
        endpoint: String,
        method: String = "GET",
        body: [String: Any]? = nil,
        timeout: TimeInterval = 30
    ) throws -> URLRequest {
        guard getSessionCookie() != nil else {
            throw APIError.notAuthenticated
        }

        guard let url = URL(string: "\(baseURL)\(endpoint)") else {
            throw APIError.badURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = timeout

        if let cookie = getSessionCookie() {
            request.setValue("connect.sid=\(cookie)", forHTTPHeaderField: "Cookie")
        }

        if let body = body {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }

        return request
    }

    // MARK: - Request Execution

    /// Coalesces identical in-flight GETs. Added (Phase 2.8) after a live
    /// incident: normal navigation re-fired the same groups/enrollments
    /// load cycle ~15× in seconds, tripping the server's 200 req/min rate
    /// limit and blanking the app. Concurrent identical GETs now share one
    /// wire call; sequential calls still hit the network every time.
    private let getCoalescer = GETCoalescer()

    /// Execute a request and return raw data.
    /// Body-less GETs are coalesced: if an identical request is already in
    /// flight, its response is shared instead of firing a duplicate. Callers
    /// can't observe the difference (same bytes, same errors) except that a
    /// shared request isn't cancelled when one of its awaiters goes away.
    func request(
        endpoint: String,
        method: String = "GET",
        body: [String: Any]? = nil,
        timeout: TimeInterval = 30
    ) async throws -> Data {
        if method == "GET", body == nil {
            let key = "\(baseURL)\(endpoint)|\(timeout)"
            return try await getCoalescer.data(for: key) { [self] in
                try await performRequest(endpoint: endpoint, method: method, body: body, timeout: timeout)
            }
        }
        return try await performRequest(endpoint: endpoint, method: method, body: body, timeout: timeout)
    }

    /// The uncoalesced request path (network + status handling).
    private func performRequest(
        endpoint: String,
        method: String,
        body: [String: Any]?,
        timeout: TimeInterval
    ) async throws -> Data {
        let request = try buildRequest(endpoint: endpoint, method: method, body: body, timeout: timeout)

        do {
            let (data, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }

            if httpResponse.statusCode == 401 {
                throw APIError.unauthorized
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                // Try to extract error message from response
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    if let errorMessage = json["error"] as? String {
                        throw APIError.serverError(errorMessage)
                    }
                    // Zod errors sometimes come back as an array of objects
                    if let errorArray = json["error"] as? [[String: Any]],
                       let first = errorArray.first {
                        let path = (first["path"] as? [Any])?.map { String(describing: $0) }.joined(separator: ".")
                        let message = first["message"] as? String
                        if let message = message {
                            if let path = path, !path.isEmpty {
                                throw APIError.serverError("\(path): \(message)")
                            }
                            throw APIError.serverError(message)
                        }
                    }
                }
                throw APIError.serverError("Server returned status \(httpResponse.statusCode)")
            }

            return data
        } catch let error as APIError {
            throw error
        } catch {
            throw APIError.networkError(error)
        }
    }

    /// ui2-members-edit T6: an uncoalesced request whose non-2xx failure keeps its HTTP status
    /// (`APIHTTPError`). Opt-in: `MemberActions.updateMember`, `GroupActions.saveCover`.
    /// group-cover-image D13: `timeout` (30 by default) — the cover upload needs 120.
    func requestWithStatus(endpoint: String, method: String, body: [String: Any]?, timeout: TimeInterval) async throws -> Data {
        let request = try buildRequest(endpoint: endpoint, method: method, body: body, timeout: timeout)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIError.networkError(error)
        }
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        if let error = Self.statusError(status: http.statusCode, data: data) { throw error }
        return data
    }

    /// T6: nil for a 2xx; `APIError.unauthorized` for a 401 (sign-out policy unchanged);
    /// otherwise the status with the body's `error` string.
    static func statusError(status: Int, data: Data) -> Error? {
        if (200...299).contains(status) { return nil }
        if status == 401 { return APIError.unauthorized }
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let details = (json ?? [:]).compactMapValues { $0 as? String }.filter { $0.key != "error" }
        return APIHTTPError(status: status, message: json?["error"] as? String, details: details)
    }

    /// member-preview D11, D36: a conditional GET of a PUBLIC endpoint (C5) — `If-None-Match` set when the caller holds
    /// a copy, the local URL cache bypassed so a 304 reaches the caller, the session cookie sent only when there is one.
    func requestConditional(endpoint: String, ifNoneMatch: String?) async throws -> ConditionalResponse {
        guard let url = URL(string: "\(baseURL)\(endpoint)") else { throw APIError.badURL }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        if let ifNoneMatch { request.setValue(ifNoneMatch, forHTTPHeaderField: "If-None-Match") }
        if let cookie = getSessionCookie() { request.setValue("connect.sid=\(cookie)", forHTTPHeaderField: "Cookie") }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIError.networkError(error)
        }
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        if http.statusCode == 304 { return .notModified }
        if let error = Self.statusError(status: http.statusCode, data: data) { throw error }
        return .modified(data)
    }

    /// Execute a request and decode the response
    func request<T: Decodable>(
        endpoint: String,
        method: String = "GET",
        body: [String: Any]? = nil,
        timeout: TimeInterval = 30,
        responseType: T.Type
    ) async throws -> T {
        let data = try await request(endpoint: endpoint, method: method, body: body, timeout: timeout)

        do {
            return try JSONDecoder.apiDecoder.decode(T.self, from: data)
        } catch {
            NSLog("❌ APIClient: Decoding error for \(endpoint): \(error)")
            throw APIError.decodingError(error)
        }
    }

    // MARK: - Convenience Methods

    /// GET request with decoded response
    func get<T: Decodable>(_ endpoint: String, responseType: T.Type) async throws -> T {
        try await request(endpoint: endpoint, method: "GET", responseType: responseType)
    }

    /// POST request with decoded response
    func post<T: Decodable>(_ endpoint: String, body: [String: Any]? = nil, responseType: T.Type) async throws -> T {
        try await request(endpoint: endpoint, method: "POST", body: body, responseType: responseType)
    }

    /// PATCH request with decoded response
    func patch<T: Decodable>(_ endpoint: String, body: [String: Any], responseType: T.Type) async throws -> T {
        try await request(endpoint: endpoint, method: "PATCH", body: body, responseType: responseType)
    }

    /// DELETE request with decoded response
    func delete<T: Decodable>(_ endpoint: String, responseType: T.Type) async throws -> T {
        try await request(endpoint: endpoint, method: "DELETE", responseType: responseType)
    }

    // MARK: - File Upload (Multipart)

    /// Upload file data as multipart/form-data
    func upload(
        endpoint: String,
        boundary: String,
        body: Data,
        timeout: TimeInterval = 60
    ) async throws -> Data {
        guard getSessionCookie() != nil else {
            throw APIError.notAuthenticated
        }

        guard let url = URL(string: "\(baseURL)\(endpoint)") else {
            throw APIError.badURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = timeout

        if let cookie = getSessionCookie() {
            request.setValue("connect.sid=\(cookie)", forHTTPHeaderField: "Cookie")
        }

        request.httpBody = body

        do {
            let (data, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let errorMessage = json["error"] as? String {
                    throw APIError.serverError(errorMessage)
                }
                throw APIError.serverError("Server returned status \(httpResponse.statusCode)")
            }

            return data
        } catch let error as APIError {
            throw error
        } catch {
            throw APIError.networkError(error)
        }
    }

    /// image-framing-editor §iphone State: a multipart POST whose non-2xx failure keeps its HTTP
    /// status (`statusError` — 401 → `.unauthorized`, else `APIHTTPError`); `upload` above folds every
    /// status into a `serverError`. Opt-in: `MemberActions.saveAvatar` (D8, 120s).
    func uploadWithStatus(endpoint: String, boundary: String, body: Data, timeout: TimeInterval) async throws -> Data {
        guard getSessionCookie() != nil else { throw APIError.notAuthenticated }
        guard let url = URL(string: "\(baseURL)\(endpoint)") else { throw APIError.badURL }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = timeout
        if let cookie = getSessionCookie() {
            request.setValue("connect.sid=\(cookie)", forHTTPHeaderField: "Cookie")
        }
        request.httpBody = body
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIError.networkError(error)
        }
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        if let error = Self.statusError(status: http.statusCode, data: data) { throw error }
        return data
    }

    // MARK: - Image Upload

    /// Upload an image with base64 encoding
    /// Uses ImageIO to strip EXIF metadata (GPS, camera info) for privacy and smaller payloads
    func uploadImage(
        endpoint: String,
        image: UIImage,
        maxDimension: CGFloat = 1200,
        quality: CGFloat = 0.6
    ) async throws -> Data {
        let resizedImage = resizeImageIfNeeded(image, maxDimension: maxDimension)

        guard let cgImage = resizedImage.cgImage else {
            throw APIError.serverError("Failed to process image")
        }

        // Use ImageIO to write JPEG without EXIF metadata
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data as CFMutableData,
            "public.jpeg" as CFString,
            1,
            nil
        ) else {
            throw APIError.serverError("Failed to create image destination")
        }

        let options: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: quality
        ]
        CGImageDestinationAddImage(destination, cgImage, options as CFDictionary)

        guard CGImageDestinationFinalize(destination) else {
            throw APIError.serverError("Failed to convert image to JPEG")
        }

        let base64String = (data as Data).base64EncodedString()

        let body: [String: Any] = [
            "imageData": base64String,
            "contentType": "image/jpeg"
        ]

        return try await request(endpoint: endpoint, method: "POST", body: body, timeout: 120)
    }

    /// Resize image using ImageIO downsampling for memory efficiency.
    /// Downsamples during decode rather than loading the full bitmap into memory.
    private func resizeImageIfNeeded(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let width = image.size.width
        let height = image.size.height

        if width <= maxDimension && height <= maxDimension {
            return image
        }

        // Use ImageIO for memory-efficient downsampling
        guard let imageData = image.jpegData(compressionQuality: 1.0),
              let imageSource = CGImageSourceCreateWithData(imageData as CFData, nil) else {
            return resizeWithRenderer(image, maxDimension: maxDimension)
        }

        let downsampleOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxDimension
        ]

        guard let downsampledImage = CGImageSourceCreateThumbnailAtIndex(
            imageSource, 0, downsampleOptions as CFDictionary
        ) else {
            return resizeWithRenderer(image, maxDimension: maxDimension)
        }

        return UIImage(cgImage: downsampledImage)
    }

    /// Fallback resize using UIGraphicsImageRenderer
    private func resizeWithRenderer(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let scale: CGFloat = if image.size.width > image.size.height {
            maxDimension / image.size.width
        } else {
            maxDimension / image.size.height
        }
        let newSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}

// MARK: - GET Coalescer

/// Tracks in-flight GET requests by key so identical concurrent calls share
/// one network task. An actor: APIClient is called from arbitrary contexts,
/// so the in-flight table needs its own isolation.
private actor GETCoalescer {

    private var inFlight: [String: Task<Data, Error>] = [:]

    /// Returns the in-flight task's result for `key` if one exists, else
    /// fires `fire` and shares its result with any callers that arrive
    /// before it completes. Errors propagate to every awaiter — identical
    /// to each having fired its own failing request.
    func data(for key: String, fire: @escaping @Sendable () async throws -> Data) async throws -> Data {
        if let existing = inFlight[key] {
            return try await existing.value
        }

        let task = Task { try await fire() }
        inFlight[key] = task
        defer { inFlight[key] = nil }
        return try await task.value
    }
}

// MARK: - APIClientProtocol (DI seam for Actions)

/// Abstraction over APIClient so Actions can be constructed with a stubbed
/// client in tests. `APIClient.shared` remains the production default —
/// see the `init(api:state:)` on each Actions struct.
protocol APIClientProtocol {
    func request(endpoint: String, method: String, body: [String: Any]?, timeout: TimeInterval) async throws -> Data
    /// ui2-members-edit T6: as `request`, but a non-2xx throws `APIHTTPError` with its status.
    func requestWithStatus(endpoint: String, method: String, body: [String: Any]?, timeout: TimeInterval) async throws -> Data
    func request<T: Decodable>(endpoint: String, method: String, body: [String: Any]?, timeout: TimeInterval, responseType: T.Type) async throws -> T
    func get<T: Decodable>(_ endpoint: String, responseType: T.Type) async throws -> T
    func post<T: Decodable>(_ endpoint: String, body: [String: Any]?, responseType: T.Type) async throws -> T
    func patch<T: Decodable>(_ endpoint: String, body: [String: Any], responseType: T.Type) async throws -> T
    func delete<T: Decodable>(_ endpoint: String, responseType: T.Type) async throws -> T
    func upload(endpoint: String, boundary: String, body: Data, timeout: TimeInterval) async throws -> Data
    /// member-preview D36: a conditional GET (`If-None-Match`) of a public endpoint; 304 is `.notModified`.
    func requestConditional(endpoint: String, ifNoneMatch: String?) async throws -> ConditionalResponse
    /// image-framing-editor: as `upload`, but a non-2xx throws `statusError` (the status survives).
    func uploadWithStatus(endpoint: String, boundary: String, body: Data, timeout: TimeInterval) async throws -> Data
    func uploadImage(endpoint: String, image: UIImage, maxDimension: CGFloat, quality: CGFloat) async throws -> Data
}

/// The answer to a conditional GET.
enum ConditionalResponse: Equatable {
    case notModified
    case modified(Data)
}

/// Mirrors of APIClient's default arguments. Protocol requirements can't
/// carry defaults, so these keep existing call sites compiling unchanged
/// when `api` is typed as the protocol.
extension APIClientProtocol {
    /// Conformers that don't override it (stubs) answer a plain GET, always modified.
    func requestConditional(endpoint: String, ifNoneMatch: String?) async throws -> ConditionalResponse {
        .modified(try await request(endpoint: endpoint, method: "GET", body: nil, timeout: 30))
    }

    func post<T: Decodable>(_ endpoint: String, responseType: T.Type) async throws -> T {
        try await post(endpoint, body: nil, responseType: responseType)
    }

    func request<T: Decodable>(endpoint: String, method: String, body: [String: Any]?, responseType: T.Type) async throws -> T {
        try await request(endpoint: endpoint, method: method, body: body, timeout: 30, responseType: responseType)
    }

    func requestWithStatus(endpoint: String, method: String, body: [String: Any]?) async throws -> Data {
        try await requestWithStatus(endpoint: endpoint, method: method, body: body, timeout: 30)
    }

    func uploadImage(endpoint: String, image: UIImage) async throws -> Data {
        try await uploadImage(endpoint: endpoint, image: image, maxDimension: 1200, quality: 0.6)
    }

    func request(endpoint: String, method: String = "GET", body: [String: Any]? = nil) async throws -> Data {
        try await request(endpoint: endpoint, method: method, body: body, timeout: 30)
    }

    func upload(endpoint: String, boundary: String, body: Data) async throws -> Data {
        try await upload(endpoint: endpoint, boundary: boundary, body: body, timeout: 60)
    }
}

extension APIClient: APIClientProtocol {}

// MARK: - Common Response Types

/// Generic success response (used by many endpoints)
struct APISuccessResponse: Codable {
    let success: Bool
    let error: String?
}
