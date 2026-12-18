//
//  LineArtDocument.swift
//  line-art-editing D3, D6, D7, D9, D11, D12, D14, D23, D24 — pure operations over a page's `content.lineArt`.
//
//  Every function takes a document and returns one; none reads state, so the editor and the cover model share them.
//

import CoreGraphics
import Foundation

enum LineArtDocument {
    /// D12: a page holds at most this many drawings.
    static let maxEntries = 12
    /// D6: a drawing's width in wu stays within this range.
    static let widthRange: ClosedRange<Double> = 40...880
    private static let objectWidth = 200.0
    private static let edgeWidth = 440.0

    /// D24: false once the page holds 12 drawings.
    static func canAdd(to document: ActivityDocument) -> Bool {
        (document.lineArt?.count ?? 0) < maxEntries
    }

    /// D3, D7, D12: appends a copy of `drawing` centred at `center` (wu), `object` 200 wu wide, `edge` 440. Nil at 12 entries.
    static func placing(_ drawing: LineArtDrawing, in document: ActivityDocument, center: CGPoint,
                        color: String) -> (document: ActivityDocument, id: String)? {
        var entries = document.lineArt ?? []
        guard entries.count < maxEntries else { return nil }
        let taken = Set(entries.map(\.id))
        var id = newID()
        while taken.contains(id) { id = newID() }
        entries.append(LineArtPlacement(id: id, artKey: drawing.key, name: drawing.name, kind: drawing.kind, w: drawing.w, h: drawing.h,
                                        strokes: drawing.strokes, color: color, tones: nil, x: Double(center.x), y: Double(center.y),
                                        width: drawing.kind == "edge" ? edgeWidth : objectWidth, rotation: 0))
        var next = document
        next.lineArt = entries
        return (next, id)
    }

    /// D11: replaces the drawing's copy, keeping the entry's `id`, box, colour and place.
    static func swapping(id: String, with drawing: LineArtDrawing, in document: ActivityDocument) -> ActivityDocument {
        editing(id: id, in: document) { entry in
            entry.artKey = drawing.key
            entry.name = drawing.name
            entry.kind = drawing.kind
            entry.w = drawing.w
            entry.h = drawing.h
            entry.strokes = drawing.strokes
        }
    }

    /// D6, D23: writes only the given values; `width` is clamped to 40...880.
    static func transforming(id: String, x: Double?, y: Double?, width: Double?, rotation: Double?,
                             in document: ActivityDocument) -> ActivityDocument {
        editing(id: id, in: document) { entry in
            if let x { entry.x = x }
            if let y { entry.y = y }
            if let width { entry.width = min(max(width, widthRange.lowerBound), widthRange.upperBound) }
            if let rotation { entry.rotation = rotation }
        }
    }

    /// D9: takes only `#RRGGBB`, stored uppercased; anything else leaves the document unchanged.
    static func recoloring(id: String, hex: String, in document: ActivityDocument) -> ActivityDocument {
        guard isHexColor(hex) else { return document }
        return editing(id: id, in: document) { $0.color = hex.uppercased() }
    }

    /// D14: removing the last entry leaves `[]`, not an absent key.
    static func removing(id: String, from document: ActivityDocument) -> ActivityDocument {
        guard let entries = document.lineArt, entries.contains(where: { $0.id == id }) else { return document }
        var next = document
        next.lineArt = entries.filter { $0.id != id }
        return next
    }

    /// theme-artwork D5, D11, D12: the document ready for a line-art write, on any page kind: the reading rule written in
    /// (`normalized`), then the page's implicit default written out (`materialized(_:default:themeId:)`) — marked, under
    /// a new id — so an edit, or a drawing placed beside it, has an entry to act on. A page with no default and no stale
    /// entry comes back as it was.
    static func prepared(_ document: ActivityDocument, in catalogue: DesignCatalogue) -> ActivityDocument {
        let themeId = themeId(of: document)
        let placement = LineArtMapper.defaultPlacement(for: document, in: catalogue)
        return materialized(normalized(document, themeId: themeId, default: placement), default: placement,
                            more: LineArtMapper.secondPlacements(for: document, in: catalogue), themeId: themeId)
    }

    /// `prepared(_:)` for a write to the entry `id`, and the id that entry has in the prepared document: the implicit
    /// default (`design`, never stored) lands under the new id it was written out with; any other id is its own.
    static func prepared(_ document: ActivityDocument, editing id: String,
                         in catalogue: DesignCatalogue) -> (document: ActivityDocument, id: String) {
        let ready = prepared(document, in: catalogue)
        let before = Set((document.lineArt ?? []).map(\.id))
        guard id == LineArtMapper.defaultID, !before.contains(id),
              let written = ready.lineArt?.first(where: { !before.contains($0.id) && $0.fromTheme != nil }) else {
            return (ready, id)
        }
        return (ready, written.id)
    }

    /// theme-artwork D5, D11: a page whose `lineArt` is absent gets `placement` — its theme's default — written out as
    /// the one entry, under a new id and marked `fromTheme: themeId`, so an edit has an entry to act on (the edit then
    /// clears the mark). `[]`, entries, or no default leave the document as it was.
    ///
    /// lesson-theme-picker D33: a design's `more` drawings (its `lineArtMore`) are written right after the default, each
    /// under its own new id and the same mark, so the reading rule treats them alike and they are ordinary, editable
    /// entries — the hills of `shepherd` survive an edit of its crook.
    static func materialized(_ document: ActivityDocument, default placement: LineArtPlacement?,
                             more: [LineArtPlacement] = [], themeId: String?) -> ActivityDocument {
        guard document.lineArt == nil, let placement else { return document }
        var entries: [LineArtPlacement] = []
        for var entry in [placement] + more where entries.count < maxEntries {
            entry.id = newID(avoiding: Set(entries.map(\.id)))
            entry.fromTheme = themeId
            entries.append(entry)
        }
        var next = document
        next.lineArt = entries
        return next
    }

    // MARK: - theme-artwork D11, D12, D20: themes and their untouched defaults
    //
    // These touch only `content.lineArt` and never read state. `placement` is the theme's default as the resolver hands
    // it over (id `design`, unmarked); written into the array it always gets a new id and the theme's mark.

    /// D11: the id a page stores for its design or theme — a cover's `content.theme` after the legacy mapping
    /// (`top` → `numeral`, `bottom` → `band`), any other page's `theme.id`; nil when there is none.
    static func themeId(of document: ActivityDocument) -> String? {
        guard case .string("cover")? = document.raw[path: ["kind"]] else { return document.themeId }
        guard case .string(let stored)? = document.raw[path: ["content", "theme"]] else { return nil }
        return CoverContent.theme(forStoredId: stored).rawValue
    }

    /// D12: picking another design or theme. Every marked entry goes, every other stays as it is; none left → absent,
    /// so the new theme's default shows; otherwise the new default joins them, marked, below 12.
    static func switchingTheme(_ document: ActivityDocument, toThemeId themeId: String?,
                               default placement: LineArtPlacement?) -> ActivityDocument {
        guard let entries = document.lineArt else { return document }
        let kept = entries.filter { $0.fromTheme == nil }
        // Nothing marked and nothing to add: the array is left exactly as stored (F3).
        if !kept.isEmpty, kept.count == entries.count, placement == nil || kept.count >= maxEntries { return document }
        return writing(kept, appending: placement, markedBy: themeId, to: document)
    }

    /// D12 at an apply path (cover design, text theme, text Blank slate, Bible theme and its Blank slate): `after`, the page
    /// with its new design or theme, with the switch rule run on its line art — only when the id really changed;
    /// re-applying the page's own theme leaves its line art alone (Select on the same theme is D20's `restoringTheme`).
    static func switched(_ after: ActivityDocument, from before: ActivityDocument,
                         in catalogue: DesignCatalogue) -> ActivityDocument {
        let newID = themeId(of: after)
        guard themeId(of: before) != newID else { return after }
        return switchingTheme(after, toThemeId: newID, default: LineArtMapper.defaultPlacement(for: after, in: catalogue))
    }

    /// D20: Select with the page's own theme still marked. Nothing changes while its untouched default is there;
    /// otherwise marked entries go and the default comes back — unless a kept entry already is that drawing (a shape
    /// the leader moved), or the page holds 12.
    static func restoringTheme(_ document: ActivityDocument, themeId: String?,
                               default placement: LineArtPlacement?) -> ActivityDocument {
        guard let entries = document.lineArt, !entries.contains(where: { $0.fromTheme != nil && $0.fromTheme == themeId }) else {
            return document
        }
        let kept = entries.filter { $0.fromTheme == nil }
        let missing = placement.map { shape in !kept.contains { $0.artKey == shape.artKey } } ?? false
        if !kept.isEmpty, kept.count == entries.count, !missing { return document }
        return writing(kept, appending: missing ? placement : nil, markedBy: themeId, to: document)
    }

    /// D12's reading rule, written into the document: an entry marked by another theme is dropped and, once the page
    /// holds no entry marked by its own, that theme's default joins it — as a switch would have left it.
    static func normalized(_ document: ActivityDocument, themeId: String?,
                           default placement: LineArtPlacement?) -> ActivityDocument {
        guard let entries = document.lineArt, entries.contains(where: { isStale($0, themeId: themeId) }) else { return document }
        let kept = entries.filter { !isStale($0, themeId: themeId) }
        let hasOwn = kept.contains { $0.fromTheme != nil }
        return writing(kept, appending: hasOwn ? nil : placement, markedBy: themeId, to: document)
    }

    /// D5, D12: the placements the page draws, in order — `normalized`'s result without writing it. A default that is
    /// not stored is drawn as it was passed, keeping its id.
    static func drawn(_ document: ActivityDocument, themeId: String?, default placement: LineArtPlacement?) -> [LineArtPlacement] {
        drawn(entries: document.lineArt, themeId: themeId, default: placement)
    }

    /// `drawn(_:themeId:default:)` on a page's entries as read (nil = `content.lineArt` absent).
    static func drawn(entries: [LineArtPlacement]?, themeId: String?, default placement: LineArtPlacement?) -> [LineArtPlacement] {
        guard let entries else { return placement.map { [$0] } ?? [] }
        guard entries.contains(where: { isStale($0, themeId: themeId) }) else { return entries }
        let kept = entries.filter { !isStale($0, themeId: themeId) }
        if kept.isEmpty { return placement.map { [$0] } ?? [] }
        guard let placement, kept.count < maxEntries, !kept.contains(where: { $0.fromTheme != nil }) else { return kept }
        return kept + [placement]
    }

    /// D11: drawings whose name or any tag contains the trimmed search (case-insensitive) and, when `tag` is set, carry it. Library order.
    static func filter(_ library: [LineArtDrawing], search: String, tag: String?) -> [LineArtDrawing] {
        let needle = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return library.filter { drawing in
            if let tag, !drawing.tags.contains(tag) { return false }
            guard !needle.isEmpty else { return true }
            return drawing.name.localizedCaseInsensitiveContains(needle)
                || drawing.tags.contains { $0.localizedCaseInsensitiveContains(needle) }
        }
    }

    /// D11: the library's distinct tags, most-used first, ties A–Z.
    static func tagChips(_ library: [LineArtDrawing]) -> [String] {
        var counts: [String: Int] = [:]
        for drawing in library { for tag in Set(drawing.tags) { counts[tag, default: 0] += 1 } }
        return counts.sorted { a, b in
            a.value != b.value ? a.value > b.value : a.key.localizedCaseInsensitiveCompare(b.key) == .orderedAscending
        }.map(\.key)
    }

    // MARK: - Private

    /// D23: the document with `edit` applied to the entry `id`; unchanged when no entry has that id. theme-artwork D11:
    /// any committed edit — also one that ends on the value it started with — takes the entry's `fromTheme` mark off.
    private static func editing(id: String, in document: ActivityDocument, _ edit: (inout LineArtPlacement) -> Void) -> ActivityDocument {
        guard var entries = document.lineArt, let index = entries.firstIndex(where: { $0.id == id }) else { return document }
        edit(&entries[index])
        entries[index].fromTheme = nil
        var next = document
        next.lineArt = entries
        return next
    }

    /// D12: marked, but not by the page's current design or theme.
    private static func isStale(_ entry: LineArtPlacement, themeId: String?) -> Bool {
        entry.fromTheme != nil && entry.fromTheme != themeId
    }

    /// D11, D12: `kept` written as the page's line art — absent when empty — with `placement` appended under a new id
    /// and marked `themeId`, when given and the page has room.
    private static func writing(_ kept: [LineArtPlacement], appending placement: LineArtPlacement?, markedBy themeId: String?,
                                to document: ActivityDocument) -> ActivityDocument {
        var next = document
        guard !kept.isEmpty else {
            next.lineArt = nil
            return next
        }
        var entries = kept
        if var placement, entries.count < maxEntries {
            placement.id = newID(avoiding: Set(entries.map(\.id)))
            placement.fromTheme = themeId
            entries.append(placement)
        }
        next.lineArt = entries
        return next
    }

    private static func isHexColor(_ value: String) -> Bool {
        value.count == 7 && value.hasPrefix("#") && value.dropFirst().allSatisfy(\.isHexDigit)
    }

    /// `"a"` + 8 lowercase hex.
    private static func newID() -> String {
        "a" + String(format: "%08x", UInt32.random(in: .min ... .max))
    }

    /// D11: a new id the array does not hold yet (never `design`).
    private static func newID(avoiding taken: Set<String>) -> String {
        var id = newID()
        while taken.contains(id) { id = newID() }
        return id
    }
}
