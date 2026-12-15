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

    /// D14: a line-art cover whose `lineArt` is absent gets its design's default drawing written out, under a fresh id, so an
    /// edit (or leaving the design) has an entry to act on. Any other document comes back as it was.
    static func materialized(_ document: ActivityDocument) -> ActivityDocument {
        guard case .cover(let content) = document.renderable else { return document }
        return materialized(document, default: LineArtMapper.placement(defaultOf: content.theme), themeId: content.theme.rawValue)
    }

    /// theme-artwork D5, D11: a page whose `lineArt` is absent gets `placement` — its theme's default — written out as
    /// the one entry, under a new id and marked `fromTheme: themeId`, so an edit has an entry to act on (the edit then
    /// clears the mark). `[]`, entries, or no default leave the document as it was.
    static func materialized(_ document: ActivityDocument, default placement: LineArtPlacement?, themeId: String?) -> ActivityDocument {
        guard document.lineArt == nil, var placement else { return document }
        placement.id = newID()
        placement.fromTheme = themeId
        var next = document
        next.lineArt = [placement]
        return next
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

    private static func isHexColor(_ value: String) -> Bool {
        value.count == 7 && value.hasPrefix("#") && value.dropFirst().allSatisfy(\.isHexDigit)
    }

    /// `"a"` + 8 lowercase hex.
    private static func newID() -> String {
        "a" + String(format: "%08x", UInt32.random(in: .min ... .max))
    }
}
