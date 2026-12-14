//
//  LineArtPickerModel.swift
//  line-art-editing D3, D11, D21, D27 — the line-art picker's state: the library, the search, the tag, the marked drawing.
//
//  The sheet (C-180) is pure; this model is what it reads. It never changes a page: the container applies the marked
//  drawing on Select (D21).
//

import Foundation
import Observation

@MainActor
@Observable
final class LineArtPickerModel {
    /// Add places a new drawing (D12); swap replaces the one placed as `id` (D11), its current `artKey` starting marked.
    enum Mode: Equatable {
        case add
        case swap(id: String, artKey: String)
    }

    typealias Phase = LineArtPickerSheet.Phase

    let mode: Mode
    private(set) var search = ""
    private(set) var activeTag: String?
    /// The library key a tap marked. A swap starts on the placement's own, which may no longer be in the library (D3).
    private(set) var markedKey: String?

    private var library: [LineArtDrawing] = []
    private var isLoading = false
    private var isLoaded = false
    private var hasFailed = false

    init(mode: Mode) {
        self.mode = mode
        if case .swap(_, let artKey) = mode { markedKey = artKey }
    }

    /// D11: loading until the library is in, `failed` when a load left nothing, `noMatch` when the filter leaves nothing.
    var phase: Phase {
        if isLoading { return .loading }
        if isLoaded { return results.isEmpty ? .noMatch : .ready }
        return hasFailed ? .failed : .loading
    }

    /// D11: the library's distinct tags, most-used first, then A–Z.
    var tags: [String] { LineArtDocument.tagChips(library) }

    /// D11: the drawings the search and the active tag leave, in library order.
    var results: [LineArtDrawing] { LineArtDocument.filter(library, search: search, tag: activeTag) }

    /// The marked drawing, while the library still holds it (D3: a page's copy outlives its library row).
    var markedDrawing: LineArtDrawing? { markedKey.flatMap { key in library.first { $0.key == key } } }

    /// D21: Select needs a marked drawing the library still has, with the library showing.
    var selectEnabled: Bool { (phase == .ready || phase == .noMatch) && markedDrawing != nil }

    /// D27: ready at once with a library in memory, else loading, then ready or failed. `load` returns true when the
    /// library is in `app.lineArt`; a failure stays in the sheet and never reaches the top banner.
    func open(app: AppState, load: () async -> Bool) async {
        if !app.lineArt.isEmpty {
            adopt(app.lineArt)
            return
        }
        await fetch(app: app, load: load)
    }

    /// D11: Retry in the failed state.
    func retry(app: AppState, load: () async -> Bool) async {
        await fetch(app: app, load: load)
    }

    func setSearch(_ text: String) { search = text }

    /// D11: one chip at a time; the active one again clears it.
    func toggleTag(_ tag: String) { activeTag = activeTag == tag ? nil : tag }

    /// D21: a tap only marks.
    func mark(_ key: String) { markedKey = key }

    // MARK: - Private

    private func fetch(app: AppState, load: () async -> Bool) async {
        isLoading = true
        hasFailed = false
        let loaded = await load()
        isLoading = false
        if loaded, !app.lineArt.isEmpty {
            adopt(app.lineArt)
        } else {
            isLoaded = false
            hasFailed = true
        }
    }

    private func adopt(_ drawings: [LineArtDrawing]) {
        library = drawings
        isLoaded = true
        hasFailed = false
    }
}
