//
//  LessonPreviewActions.swift
//  member-preview D15, D16, D33 — mints the preview token the web-view host loads.
//

import Foundation

/// Actions for lesson preview (`POST …/preview-token`). The token is returned to the host and never
/// written to `AppState` (D33).
struct LessonPreviewActions {

    private let api: APIClientProtocol
    private let stateOverride: AppState?
    private let onUnauthorized: @MainActor () async -> Void

    /// Injected state when testing, else the shared singleton.
    @MainActor private var state: AppState { stateOverride ?? AppState.shared }

    /// - Parameters:
    ///   - api: client for network calls; stub in tests
    ///   - state: AppState that records errors; nil means AppState.shared
    ///   - onUnauthorized: runs on a 401 (the app's sign-out)
    init(api: APIClientProtocol = APIClient.shared, state: AppState? = nil,
         onUnauthorized: @escaping @MainActor () async -> Void = {}) {
        self.api = api
        self.stateOverride = state
        self.onUnauthorized = onUnauthorized
    }

    /// C1 or C2. A 401 signs out and answers `.unavailable`; 403/404/503 are `.unavailable`; anything else
    /// is `.network`. Failures are recorded console-only: the host shows the message itself (D33).
    @MainActor
    func mintToken(for source: LessonPreviewSource) async -> Result<LessonPreviewToken, LessonPreviewFailure> {
        do {
            let token: LessonPreviewToken = try await api.post(source.endpoint, responseType: LessonPreviewToken.self)
            return .success(token)
        } catch {
            if AuthStatusPolicy.shouldSignOut(after: error) || (error as? APIHTTPError)?.status == 401 {
                await onUnauthorized()
                return .failure(.unavailable)
            }
            state.recordError(error, context: "LessonPreviewActions.mintToken", surface: false)
            if let http = error as? APIHTTPError, [403, 404, 503].contains(http.status) {
                return .failure(.unavailable)
            }
            return .failure(.network)
        }
    }

    /// C15. Returns the desktop link; it is not written to `AppState` (D10). A 401 signs out and throws
    /// `CancellationError` so the caller shows no banner; any other error is rethrown for the caller to record.
    @MainActor
    func desktopLink(for source: LessonPreviewSource) async throws -> URL {
        do {
            let link: LessonDesktopLink = try await api.get(source.desktopLinkEndpoint, responseType: LessonDesktopLink.self)
            return link.url
        } catch {
            if AuthStatusPolicy.shouldSignOut(after: error) || (error as? APIHTTPError)?.status == 401 {
                await onUnauthorized()
                throw CancellationError()
            }
            throw error
        }
    }
}
