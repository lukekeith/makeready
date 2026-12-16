//
//  LineArtActions.swift
//  line-art-editing D18, D27 — loads the line-art library into `AppState.lineArt`.
//

import Foundation

/// Actions for the line-art library (`GET /api/line-art`).
struct LineArtActions {

    private let api: APIClientProtocol
    private let stateOverride: AppState?
    private let onUnauthorized: @MainActor () async -> Void

    /// Injected state when testing, else the shared singleton.
    @MainActor private var state: AppState { stateOverride ?? AppState.shared }

    /// - Parameters:
    ///   - api: client for network calls; stub in tests
    ///   - state: AppState to read/mutate; nil means AppState.shared
    ///   - onUnauthorized: runs when the load is rejected with a 401 (the container signs out)
    init(api: APIClientProtocol = APIClient.shared, state: AppState? = nil,
         onUnauthorized: @escaping @MainActor () async -> Void = {}) {
        self.api = api
        self.stateOverride = state
        self.onUnauthorized = onUnauthorized
    }

    /// D27: the whole library into `AppState.lineArt`, server order, memory only. A library already in memory
    /// is not fetched again; the fetch is a plain GET with no `If-None-Match` (D18). A failure is recorded
    /// without the top banner (the picker shows it) and leaves what was in memory.
    /// - Returns: true when `AppState.lineArt` is non-empty on return.
    @MainActor
    func loadLibrary() async -> Bool {
        if !state.lineArt.isEmpty { return true }
        do {
            let response: LineArtResponse = try await api.get("/api/line-art", responseType: LineArtResponse.self)
            guard response.success, let art = response.art else {
                throw APIError.serverError(response.error ?? "Failed to load line art")
            }
            state.lineArt = art
        } catch {
            if Task.isCancelled || UI2ImageLoader.isCancellation(error) { return !state.lineArt.isEmpty }
            if AuthStatusPolicy.shouldSignOut(after: error) {
                await onUnauthorized()
                return !state.lineArt.isEmpty
            }
            state.recordError(error, context: "LineArtActions.loadLibrary", surface: false)
        }
        return !state.lineArt.isEmpty
    }
}
