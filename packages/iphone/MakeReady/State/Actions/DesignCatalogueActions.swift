//
//  DesignCatalogueActions.swift
//  member-preview D10, D11, D36 — loads the served design catalogue (C5) into `AppState.designCatalogue`.
//

import Foundation

/// Actions for the design catalogue (`GET /api/design-catalogue`).
struct DesignCatalogueActions {

    private let api: APIClientProtocol
    private let stateOverride: AppState?
    private let cache: DesignCatalogueCache
    private let environment: AppConfiguration.SelectedEnvironment

    /// Injected state when testing, else the shared singleton.
    @MainActor private var state: AppState { stateOverride ?? AppState.shared }

    /// - Parameters:
    ///   - api: client for network calls; stub in tests
    ///   - state: AppState to mutate; nil means AppState.shared
    ///   - cache: the catalogue's own disk file (D36)
    ///   - environment: whose cached copy to use; nil means the environment the app is using now
    init(api: APIClientProtocol = APIClient.shared, state: AppState? = nil,
         cache: DesignCatalogueCache = DesignCatalogueCache(),
         environment: AppConfiguration.SelectedEnvironment? = nil) {
        self.api = api
        self.stateOverride = state
        self.cache = cache
        self.environment = environment ?? AppConfiguration.selectedEnvironment
    }

    /// D11, D36: cache-first. The disk copy goes into `AppState` before the request, the request carries its
    /// `version` as `If-None-Match`, a 200 replaces memory and disk and a 304 keeps both. Offline or any failure
    /// leaves the built-in or cached catalogue, console-only: nobody asked for this, so no banner.
    @MainActor
    func load() async {
        var held: DesignCatalogue?
        do {
            held = try cache.read(environment: environment)
        } catch {
            state.recordError(error, context: "DesignCatalogueActions.load.cache", surface: false)
        }
        if let held { state.designCatalogue = held }
        do {
            let answer = try await api.requestConditional(
                endpoint: "/api/design-catalogue", ifNoneMatch: held.map { "\"\($0.version)\"" })
            guard case .modified(let data) = answer else { return }
            let served = try JSONDecoder().decode(DesignCatalogue.self, from: data)
            state.designCatalogue = served
            do {
                try cache.write(served, environment: environment)
            } catch {
                state.recordError(error, context: "DesignCatalogueActions.load.write", surface: false)
            }
        } catch {
            if Task.isCancelled || UI2ImageLoader.isCancellation(error) { return }
            state.recordError(error, context: "DesignCatalogueActions.load", surface: false)
        }
    }
}
