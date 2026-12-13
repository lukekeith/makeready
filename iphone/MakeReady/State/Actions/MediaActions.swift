//
//  MediaActions.swift
//  MakeReady
//
//  Actions for media library operations.
//  Handles loading, filtering, and deleting media items.
//

import Foundation
import UIKit
import ImageIO
import MobileCoreServices

/// media-page D2: how a whole-library load ended.
enum PhotoLoadOutcome: Equatable {
    /// Every page landed.
    case completed
    /// Cancelled, signed out, or the org changed: nothing more was written.
    case stopped
    /// A page failed; the pages before it stay, and `mediaLibraryNextCursor` resumes it.
    case failed
}

/// Actions for media library CRUD operations.
struct MediaActions {

private let api: APIClientProtocol
    private let stateOverride: AppState?
    private let onUnauthorized: @MainActor () async -> Void

    /// Injected state when testing, else the shared singleton.
    @MainActor private var state: AppState { stateOverride ?? AppState.shared }

    /// - Parameters:
    ///   - api: client for network calls; stub in tests
    ///   - state: AppState to read/mutate; nil means AppState.shared (an
    ///     Optional because Swift 5 mode can't evaluate a @MainActor default
    ///     argument like `= .shared` from a nonisolated init)
    ///   - onUnauthorized: runs when a load is rejected with a 401 (the container signs out)
    init(api: APIClientProtocol = APIClient.shared, state: AppState? = nil,
         onUnauthorized: @escaping @MainActor () async -> Void = {}) {
        self.api = api
        self.stateOverride = state
        self.onUnauthorized = onUnauthorized
    }

    // MARK: - Load Media Library

    /// Load media library items, using cache if available
    /// - Parameters:
    ///   - type: Optional media type filter ("video", "photo", "audio")
    ///   - forceRefresh: If true, always fetch from API
    ///   - tags: Tags to filter by (multi-select OR semantics on the server)
    ///   - leaders: Group-leader user IDs to filter by (multi-select OR)
    @MainActor
    func loadLibrary(
        type: String? = nil,
        tags: [String]? = nil,
        leaders: [String]? = nil,
        forceRefresh: Bool = false
    ) async throws {
        let hasFilters = type != nil || (tags?.isEmpty == false) || (leaders?.isEmpty == false)

        // If we have cached data, no filters, and not forcing refresh, show
        // cached and refresh in the background.
        if state.hasCachedMedia && !forceRefresh && !hasFilters {
            state.loadingStates.startLoading(.media, hasCachedData: true)
            Task {
                do {
                    try await fetchLibrary(type: type, tags: tags, leaders: leaders)
                } catch {
                    state.recordError(error, context: "MediaActions.loadLibrary (background refresh)")
                }
            }
            return
        }

        state.loadingStates.startLoading(.media, hasCachedData: state.hasCachedMedia)
        try await fetchLibrary(type: type, tags: tags, leaders: leaders)
    }

    /// Server page size for the media library.
    static let libraryPageSize = 100

    /// Load the next page of the library and append it (Phase 4.1 — the
    /// library used to be silently capped at the first 100 items).
    /// No-ops when everything is already loaded or a page is in flight.
    /// Pass the same filters as the current loadLibrary call.
    @MainActor
    func loadMoreLibrary(
        type: String? = nil,
        tags: [String]? = nil,
        leaders: [String]? = nil
    ) async throws {
        guard state.mediaLibrary.count < state.mediaLibraryTotal else { return }
        guard !state.loadingStates.isLoading(context: "media-page"),
              !state.loadingStates.isLoading(.media) else { return }

        state.loadingStates.startLoading(context: "media-page", hasCachedData: true)
        defer { state.loadingStates.finishLoading(context: "media-page") }

        if let cursor = state.mediaLibraryNextCursor {
            // Keyset paging (M1.5): flat at any depth; the server's hasMore
            // is exact, so nextCursor goes nil precisely at the end.
            try await fetchLibrary(type: type, tags: tags, leaders: leaders, cursor: cursor)
        } else {
            // Fallback for servers without cursor support (deploy-order
            // safety). Re-fetching a partially-loaded page is harmless:
            // appends upsert.
            let nextPage = state.mediaLibrary.count / Self.libraryPageSize + 1
            try await fetchLibrary(type: type, tags: tags, leaders: leaders, page: nextPage)
        }
    }

    /// Fetch one page of the media library and update state.
    /// Page 1 replaces the store (refresh semantics); later pages append.
    @MainActor
    private func fetchLibrary(
        type: String? = nil,
        tags: [String]? = nil,
        leaders: [String]? = nil,
        page: Int = 1,
        cursor: String? = nil
    ) async throws {
        defer {
            state.loadingStates.finishLoading(.media)
        }

        guard let orgId = state.organizationId else {
            NSLog("⚠️ MediaActions: No organization ID available")
            return
        }

        var endpoint = "/api/organizations/\(orgId)/media/library?limit=\(Self.libraryPageSize)"
        if let cursor {
            let encoded = cursor.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? cursor
            endpoint += "&cursor=\(encoded)"
        } else {
            endpoint += "&page=\(page)"
        }
        if let type = type {
            endpoint += "&type=\(type)"
        }
        if let tags, !tags.isEmpty {
            let joined = tags.joined(separator: ",")
            let encoded = joined.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? joined
            endpoint += "&tags=\(encoded)"
        }
        if let leaders, !leaders.isEmpty {
            let joined = leaders.joined(separator: ",")
            let encoded = joined.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? joined
            endpoint += "&leaders=\(encoded)"
        }

        let response: MediaLibraryResponse = try await api.get(endpoint, responseType: MediaLibraryResponse.self)

        guard let items = response.data else {
            throw APIError.serverError(response.error ?? "Failed to load media library")
        }

        if cursor == nil && page <= 1 {
            state.mediaLibrary.replaceAll(items)
        } else {
            state.mediaLibrary.upsertMany(items)
        }

        // Cursor-mode responses omit total by design (the exact total comes
        // from the initial page-1 response) — keep the one we have unless
        // the server says we've reached the end.
        if let total = response.total {
            state.mediaLibraryTotal = total
        } else if response.hasMore == false {
            state.mediaLibraryTotal = state.mediaLibrary.count
        }

        // nil on old servers → loadMoreLibrary falls back to page paging.
        state.mediaLibraryNextCursor = response.nextCursor

        state.persist()
        NSLog("📸 MediaActions: Loaded \(cursor != nil ? "cursor page" : "page \(page)") (\(items.count) items, \(state.mediaLibrary.count)/\(state.mediaLibraryTotal), cursor: \(response.nextCursor != nil ? "yes" : "no"))")
    }

    /// media-page D2 / media-library D4: the whole library — MakeReady's plus every org the leader belongs
    /// to (`GET /api/media/browse`) — one page after another until the server says there is no more.
    /// Every type is requested; the Media mapper shows photos only until viewer-paging-video (D21). Page 1 replaces the store and later pages append, each written as it lands, so the grid
    /// fills while it loads. Before each write: not cancelled, same session generation, same org (F6).
    /// A failure is console-only (D13: background load) and keeps what loaded. Page 1 forgets the
    /// session's completed load (`mediaPhotosLoadedOrgId`), so a refresh that fails or is cancelled
    /// after it leaves the next open to load again; completion records it.
    @MainActor
    func loadAllMedia(pageSize: Int = 200, resumeCursor: String? = nil) async -> PhotoLoadOutcome {
        guard let orgId = state.organizationId else { return .stopped }
        let generation = state.initialLoad.generation
        var cursor = resumeCursor
        var replaces = resumeCursor == nil
        // A refresh over a library already on screen collects every page and swaps once at the end:
        // writing page 1 first emptied the grid down to the newest 200 rows (MakeReady's freshly
        // imported covers) and threw the scroll position. A failure or cancel keeps the old library.
        let swapsAtEnd = replaces && !state.mediaLibrary.all.isEmpty
        var collected: [MediaLibraryItem] = []
        while true {
            var endpoint = "/api/media/browse?limit=\(pageSize)"
            if let cursor { endpoint += "&cursor=\(DashboardActions.queryValue(cursor))" }
            let response: MediaLibraryResponse
            do {
                response = try await api.get(endpoint, responseType: MediaLibraryResponse.self)
            } catch {
                if Task.isCancelled || UI2ImageLoader.isCancellation(error) { return .stopped }
                if AuthStatusPolicy.shouldSignOut(after: error) {
                    await onUnauthorized()
                    return .stopped
                }
                state.recordError(error, context: "MediaActions.loadAllMedia", surface: false)
                return .failed
            }
            guard !Task.isCancelled, state.initialLoad.isCurrent(generation), state.organizationId == orgId else { return .stopped }
            guard let items = response.data else {
                state.recordError(APIError.serverError(response.error ?? "Failed to load media library"),
                                  context: "MediaActions.loadAllMedia", surface: false)
                return .failed
            }
            if swapsAtEnd {
                collected.append(contentsOf: items)
            } else if replaces {
                state.mediaLibrary.replaceAll(items)
                // The completed library is gone; only completion below records one again (D17).
                state.mediaPhotosLoadedOrgId = nil
                replaces = false
            } else {
                state.mediaLibrary.upsertMany(items)
            }
            if !swapsAtEnd {
                if let total = response.total { state.mediaLibraryTotal = total }
                state.mediaLibraryNextCursor = response.nextCursor
            }
            guard response.hasMore == true, let next = response.nextCursor else { break }
            cursor = next
        }
        if swapsAtEnd {
            state.mediaLibrary.replaceAll(collected)
            state.mediaLibraryNextCursor = nil
        }
        state.mediaLibraryTotal = state.mediaLibrary.count
        state.mediaPhotosLoadedOrgId = orgId
        state.persist()
        return .completed
    }

    /// theme-backgrounds D24: the endpoint for one Backgrounds page (200 at a time, then by cursor).
    static func backgroundsEndpoint(cursor: String?) -> String {
        var endpoint = "/api/media/browse?collection=backgrounds&limit=200"
        if let cursor { endpoint += "&cursor=\(DashboardActions.queryValue(cursor))" }
        return endpoint
    }

    /// theme-backgrounds D24: loads MakeReady's Backgrounds into `AppState.backgrounds` + `backgroundIds`
    /// (server order). Collects every page, then swaps once, so a failure or cancel keeps what was
    /// there. Same generation and org guards as `loadAllMedia`; an error is console-only.
    @MainActor
    func loadBackgrounds() async -> PhotoLoadOutcome {
        guard let orgId = state.organizationId else { return .stopped }
        let generation = state.initialLoad.generation
        var cursor: String?
        var collected: [MediaLibraryItem] = []
        while true {
            let response: MediaLibraryResponse
            do {
                response = try await api.get(Self.backgroundsEndpoint(cursor: cursor), responseType: MediaLibraryResponse.self)
            } catch {
                if Task.isCancelled || UI2ImageLoader.isCancellation(error) { return .stopped }
                if AuthStatusPolicy.shouldSignOut(after: error) {
                    await onUnauthorized()
                    return .stopped
                }
                state.recordError(error, context: "MediaActions.loadBackgrounds", surface: false)
                return .failed
            }
            guard !Task.isCancelled, state.initialLoad.isCurrent(generation), state.organizationId == orgId else { return .stopped }
            guard let items = response.data else {
                state.recordError(APIError.serverError(response.error ?? "Failed to load backgrounds"),
                                  context: "MediaActions.loadBackgrounds", surface: false)
                return .failed
            }
            collected.append(contentsOf: items)
            guard response.hasMore == true, let next = response.nextCursor else { break }
            cursor = next
        }
        state.backgrounds.replaceAll(collected)
        state.backgroundIds = collected.map(\.id)
        return .completed
    }

    /// media-library D4/D8: the sources the Media page filters by and uploads into. A failure keeps the
    /// last list (console-only: the grid still loads; upload falls back to the primary org).
    @MainActor
    func loadSources() async {
        do {
            let response: MediaSourcesResponse = try await api.get("/api/media/sources", responseType: MediaSourcesResponse.self)
            guard let sources = response.data else {
                throw APIError.serverError(response.error ?? "Failed to load media sources")
            }
            state.mediaSources = sources
        } catch {
            if Task.isCancelled || UI2ImageLoader.isCancellation(error) { return }
            if AuthStatusPolicy.shouldSignOut(after: error) {
                await onUnauthorized()
                return
            }
            state.recordError(error, context: "MediaActions.loadSources", surface: false)
        }
    }

    /// tag-categories D14: the MakeReady-defined tag categories into `AppState.tagCategories`. Console-only on
    /// failure — what was there stays, and with none the Tags filter falls back to one A→Z flow (D7).
    @MainActor
    func loadTagCategories() async {
        do {
            let response: TagCategoriesResponse = try await api.get("/api/tags/categories", responseType: TagCategoriesResponse.self)
            guard response.success, let categories = response.categories else {
                throw APIError.serverError(response.error ?? "Failed to load tag categories")
            }
            state.tagCategories = categories
        } catch {
            if Task.isCancelled || UI2ImageLoader.isCancellation(error) { return }
            if AuthStatusPolicy.shouldSignOut(after: error) {
                await onUnauthorized()
                return
            }
            state.recordError(error, context: "MediaActions.loadTagCategories", surface: false)
        }
    }

    // MARK: - Stock Photos

    /// cover-designs D11: the starter photos into `AppState.stockPhotos` (keyed by stock id), each also merged
    /// into `mediaMap` so a cover that names one resolves its url. Throws on failure: the container that
    /// asked decides the surface (D4: `recordError(surface: true)` with Retry).
    @MainActor
    func loadStockPhotos() async throws {
        let response: StockPhotosResponse = try await api.get("/api/media/stock", responseType: StockPhotosResponse.self)
        guard response.success, let stock = response.stock else {
            throw APIError.serverError(response.error ?? "Failed to load stock photos")
        }
        state.stockPhotos = Dictionary(stock.map { ($0.id, $0) }, uniquingKeysWith: { _, new in new })
        state.mergeMedia(Dictionary(stock.map { photo in
            (photo.mediaId, MediaMapEntry(url: photo.url, width: photo.width, height: photo.height, kind: "photo",
                                          playbackUrl: nil, posterUrl: nil, durationSeconds: nil, uploaderName: nil))
        }, uniquingKeysWith: { _, new in new }))
        Log.media.info("loaded \(stock.count, privacy: .public) stock photos")
    }

    // MARK: - Delete Media

    /// Delete a media item
    @MainActor
    func deleteMedia(id: String) async throws {
        let response: APISuccessResponse = try await api.delete(
            "/api/media/\(id)",
            responseType: APISuccessResponse.self
        )

        guard response.success else {
            throw APIError.serverError(response.error ?? "Failed to delete media")
        }

        state.mediaLibrary.remove(id)
        state.dropSearchItems { ($0.type == "PHOTO" || $0.type == "VIDEO") && $0.id == id }
        state.persist()
        NSLog("📸 MediaActions: Deleted media \(id)")
    }

    // MARK: - Media Detail

    /// Fetch full media detail (tags, video info, usage summary)
    func loadDetail(id: String) async throws -> MediaDetailItem {
        let response: MediaDetailResponse = try await api.get(
            "/api/media/\(id)/detail",
            responseType: MediaDetailResponse.self
        )

        guard let item = response.data else {
            throw APIError.serverError(response.error ?? "Failed to load media detail")
        }

        return item
    }

    // MARK: - Media Usages

    /// Fetch where a media item is used
    func loadUsages(id: String) async throws -> [MediaUsage] {
        let response: MediaUsagesResponse = try await api.get(
            "/api/media/\(id)/usages",
            responseType: MediaUsagesResponse.self
        )

        return response.data ?? []
    }

    // MARK: - Update Media

    /// Update media metadata (title, description)
    @MainActor
    func updateMedia(id: String, title: String? = nil, description: String? = nil) async throws {
        var body: [String: Any] = [:]
        if let title = title { body["title"] = title }
        if let description = description { body["description"] = description }

        struct UpdateResponse: Decodable {
            let success: Bool
            let data: MediaLibraryItem?
            let error: String?
        }

        let response: UpdateResponse = try await api.patch(
            "/api/media/\(id)",
            body: body,
            responseType: UpdateResponse.self
        )

        guard response.success else {
            throw APIError.serverError(response.error ?? "Failed to update media")
        }

        // Refresh the item in state if returned
        if let updated = response.data {
            state.mediaLibrary.upsert(updated)
            state.persist()
        }

        NSLog("📸 MediaActions: Updated media \(id)")
    }

    /// Add tags to a media item, then refresh the org-wide media tag list.
    @MainActor
    func addTags(mediaId: String, tags: [String]) async throws {
        try await postTags(mediaId: mediaId, tags: tags)
        await refreshAllMediaTags()
    }

    /// Remove tags from a media item, then refresh the org-wide media tag list.
    @MainActor
    func removeTags(mediaId: String, tags: [String]) async throws {
        try await deleteTags(mediaId: mediaId, tags: tags)
        await refreshAllMediaTags()
    }

    /// Sync tags (diff old vs new, add/remove as needed). Uses the
    /// non-refreshing primitives so the derived list is refetched once.
    @MainActor
    func syncTags(mediaId: String, oldTags: [String], newTags: [String]) async throws {
        let toAdd = newTags.filter { !oldTags.contains($0) }
        let toRemove = oldTags.filter { !newTags.contains($0) }
        guard !toAdd.isEmpty || !toRemove.isEmpty else { return }

        if !toAdd.isEmpty {
            try await postTags(mediaId: mediaId, tags: toAdd)
        }
        if !toRemove.isEmpty {
            try await deleteTags(mediaId: mediaId, tags: toRemove)
        }
        await refreshAllMediaTags()
    }

    /// The media-side invalidation edge — the exact twin of
    /// `ProgramActions.refreshAllTags()`. Media tags mutate through the same
    /// add/remove/sync trio, so without this the Library Media tab's filter
    /// reproduces sub-issue J on its own tab.
    ///
    /// Non-throwing for the same reason: the tag mutation already succeeded.
    @MainActor
    private func refreshAllMediaTags() async {
        do {
            try await loadAllMediaTags()
        } catch {
            state.recordError(error, context: "MediaActions.refreshAllMediaTags")
        }
    }

    /// POST the tag additions. No refresh — callers own that.
    @MainActor
    private func postTags(mediaId: String, tags: [String]) async throws {
        let body: [String: Any] = ["tags": tags]
        let response: APISuccessResponse = try await api.post(
            "/api/media/\(mediaId)/tags",
            body: body,
            responseType: APISuccessResponse.self
        )
        guard response.success else {
            throw APIError.serverError(response.error ?? "Failed to add tags")
        }
    }

    /// DELETE the tag removals. No refresh — callers own that.
    @MainActor
    private func deleteTags(mediaId: String, tags: [String]) async throws {
        let body: [String: Any] = ["tags": tags]
        let response: APISuccessResponse = try await api.request(
            endpoint: "/api/media/\(mediaId)/tags",
            method: "DELETE",
            body: body,
            responseType: APISuccessResponse.self
        )
        guard response.success else {
            throw APIError.serverError(response.error ?? "Failed to remove tags")
        }
    }

    // MARK: - Upload Photo

    /// Lightweight shape of the `/media/upload` response — the server returns
    /// a raw Prisma Media row (no `tags[]`/`usageCount`), so we avoid forcing
    /// the full `MediaLibraryItem` decode here.
    struct UploadedPhoto: Decodable {
        let id: String
        let url: String
        let thumbnailUrl: String?
    }

    /// Upload a UIImage to the user's organization media library. The server
    /// stores it on R2 + automatically tags it via Claude Vision (fire-and-forget).
    /// Returns an UploadedPhoto; use `.url` as the background image URL.
    @MainActor
    func uploadPhoto(image: UIImage, title: String = "Photo", sourceData: Data? = nil, orgId: String? = nil) async throws -> UploadedPhoto {
        // media-library D8: the Media page names the org; every other caller uploads to the primary org.
        guard let orgId = orgId ?? state.organizationId else {
            throw APIError.serverError("No organization context — cannot upload photo")
        }

        // Encode JPEG without EXIF metadata via ImageIO.
        let resized = Self.resizeIfNeeded(image, maxDimension: 2000)
        guard let cgImage = resized.cgImage else {
            throw APIError.serverError("Failed to read image data")
        }
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data as CFMutableData, "public.jpeg" as CFString, 1, nil) else {
            throw APIError.serverError("Failed to create JPEG destination")
        }
        CGImageDestinationAddImage(dest, cgImage, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else {
            throw APIError.serverError("Failed to encode JPEG")
        }
        let base64 = (data as Data).base64EncodedString()

        var body: [String: Any] = [
            "type":      "photo",
            "title":     title,
            "imageData": base64,
        ]
        // media-page D3: the capture date is read from the source bytes (the upload above is re-encoded without EXIF).
        if let takenAt = sourceData.flatMap({ CaptureDate.read(from: $0) }) { body["takenAt"] = takenAt }

        struct UploadResponse: Decodable {
            let success: Bool
            let data: UploadedPhoto?
            let error: String?
        }

        let response: UploadResponse = try await api.post(
            "/api/organizations/\(orgId)/media/upload",
            body: body,
            responseType: UploadResponse.self
        )

        guard response.success, let item = response.data else {
            throw APIError.serverError(response.error ?? "Failed to upload photo")
        }

        NSLog("📸 MediaActions: Uploaded photo \(item.id) → \(item.url)")
        return item
    }

    /// media-library D13: a video from the Media page — `/media/upload` (type video) creates the pending
    /// library row in `orgId` and hands back Cloudflare's direct-upload URL; the bytes go there. The row
    /// turns ready when Cloudflare finishes, so nothing is inserted locally (it shows on the next load).
    @MainActor
    func uploadVideo(fileURL: URL, title: String, orgId: String) async throws {
        struct VideoStart: Decodable { let uploadUrl: String? }
        struct VideoStartResponse: Decodable {
            let success: Bool
            let data: VideoStart?
            let error: String?
        }
        let response: VideoStartResponse = try await api.post(
            "/api/organizations/\(orgId)/media/upload",
            body: ["type": "video", "title": title],
            responseType: VideoStartResponse.self
        )
        guard response.success, let uploadUrl = response.data?.uploadUrl else {
            throw APIError.serverError(response.error ?? "Failed to start video upload")
        }
        try await VideoActions(api: api, state: state).uploadVideo(from: fileURL, to: uploadUrl)
    }

    /// Downscale to keep upload sizes sane.
    private static func resizeIfNeeded(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let w = image.size.width, h = image.size.height
        if max(w, h) <= maxDimension { return image }
        let scale = maxDimension / max(w, h)
        let target = CGSize(width: w * scale, height: h * scale)
        let renderer = UIGraphicsImageRenderer(size: target)
        return renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: target)) }
    }

    // MARK: - Search Media

    /// Search media library by text query (server searches title, description, and tags)
    @MainActor
    func searchLibrary(
        query: String,
        type: String? = nil,
        tags: [String]? = nil,
        leaders: [String]? = nil
    ) async throws {
        guard let orgId = state.organizationId else { return }

        let encodedQuery = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        var endpoint = "/api/organizations/\(orgId)/media/library?limit=100&q=\(encodedQuery)"
        if let type = type {
            endpoint += "&type=\(type)"
        }
        if let tags, !tags.isEmpty {
            let joined = tags.joined(separator: ",")
            let encoded = joined.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? joined
            endpoint += "&tags=\(encoded)"
        }
        if let leaders, !leaders.isEmpty {
            let joined = leaders.joined(separator: ",")
            let encoded = joined.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? joined
            endpoint += "&leaders=\(encoded)"
        }

        let response: MediaLibraryResponse = try await api.get(endpoint, responseType: MediaLibraryResponse.self)

        guard let items = response.data else {
            throw APIError.serverError(response.error ?? "Failed to search media library")
        }

        state.mediaLibrary.replaceAll(items)
        state.mediaLibraryTotal = response.total ?? items.count
        // Search replaces the result set — restart keyset paging from the
        // search response's own cursor (nil on old servers → page fallback).
        state.mediaLibraryNextCursor = response.nextCursor
    }

    // MARK: - Tags

    /// Load every distinct media tag in the org (with usage counts) into
    /// `AppState.allMediaTags`. Writes rather than returns — the Library Media
    /// tab's tags filter reads it from state, so no page holds a copy.
    @MainActor
    func loadAllMediaTags() async throws {
        let response: TagsResponse = try await api.get(
            "/api/media/tags",
            responseType: TagsResponse.self
        )
        guard response.success, let tags = response.tags else {
            throw APIError.serverError(response.error ?? "Failed to load media tags")
        }
        state.allMediaTags = tags.map { $0.tag }
    }
}
