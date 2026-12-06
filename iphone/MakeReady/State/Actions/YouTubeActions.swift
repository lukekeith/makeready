//
//  YouTubeActions.swift
//  MakeReady
//
//  youtube-activity D2, D4, D16: the editor's video lookup (`POST /api/youtube/lookup`). The
//  outcome is editor-local (D8) — nothing here writes AppState — and every failure is console-only
//  because the editor shows it inline (D4).
//

import Foundation

/// What a lookup told the editor.
enum YouTubeLookupOutcome: Equatable {
    /// An acceptable video; `startSeconds` is the link's start time, when it carried one.
    case found(videoId: String, startSeconds: Double?, summary: YouTubeSummary)
    /// The server found no video ID in the text (400).
    case invalidLink
    /// The video exists but cannot be used (422); `reason` is the server's (`private`, `not_embeddable`, …).
    case unavailable(reason: String)
    /// Anything else — network, 429, 5xx, a body that does not decode.
    case failed
}

struct YouTubeActions {

    private let api: APIClientProtocol

    /// - Parameter api: client for network calls; stub in tests
    init(api: APIClientProtocol = APIClient.shared) {
        self.api = api
    }

    private struct LookupResponse: Decodable {
        let videoId: String
        let startSeconds: Double?
        let youtube: YouTubeSummary
    }

    /// Looks `url` up for the YouTube activity `activityId`. Throws only `CancellationError`:
    /// a superseded lookup must show nothing (D4).
    @MainActor
    func lookup(url: String, activityId: String) async throws -> YouTubeLookupOutcome {
        let outcome: YouTubeLookupOutcome
        var failure: Error?
        do {
            let data = try await api.requestWithStatus(
                endpoint: "/api/youtube/lookup", method: "POST", body: ["url": url, "activityId": activityId])
            let response = try JSONDecoder.apiDecoder.decode(LookupResponse.self, from: data)
            outcome = .found(videoId: response.videoId, startSeconds: response.startSeconds, summary: response.youtube)
        } catch {
            if Self.isCancellation(error) { throw CancellationError() }
            outcome = Self.outcome(for: error)
            failure = error
        }
        if Task.isCancelled { throw CancellationError() }
        if outcome == .failed, let failure {
            // Lookup failures are shown inline by the editor, so the channel stays console-only (D4).
            AppState.shared.recordError(failure, context: "YouTubeActions.lookup", surface: false)
        }
        return outcome
    }

    private static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let url = error as? URLError { return url.code == .cancelled }
        if case APIError.networkError(let inner) = error { return isCancellation(inner) }
        return false
    }

    private static func outcome(for error: Error) -> YouTubeLookupOutcome {
        guard let http = error as? APIHTTPError else { return .failed }
        switch http.status {
        case 400: return .invalidLink
        case 422: return .unavailable(reason: http.details["reason"] ?? "not_found")
        default: return .failed
        }
    }
}
