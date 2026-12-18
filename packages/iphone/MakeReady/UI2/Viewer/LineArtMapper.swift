import SwiftUI

/// line-art-editing D3, D7, D14, D20, D28: a document's placed drawings as `LineArtLayer` items — the one mapping every
/// surface (the editor, Preview, the player, the thumbnails) draws from. Items come only from the page's own copy, never
/// from the library (D3).
enum LineArtMapper {

    /// One placement as the layer draws it.
    static func item(_ placement: LineArtPlacement) -> LineArtLayer.Item {
        LineArtLayer.Item(
            id: placement.id, name: placement.name, w: placement.w, h: placement.h,
            strokes: placement.strokes.map { LineArtLayer.Stroke(d: $0.d, tone: $0.tone, opacity: $0.opacity, dash: $0.dash, fill: $0.fill) },
            color: placement.color, tones: placement.tones ?? [],
            center: CGPoint(x: placement.x, y: placement.y), width: CGFloat(placement.width), rotation: placement.rotation)
    }

    /// D3: the library's `kind` for the bundled default drawings (`server/data/line-art.json`); the layer's items carry none.
    static let defaultKinds: [String: String] = [
        "mountain": "object", "doorway": "object", "star": "object",
        "waves": "edge", "trail": "edge", "vine": "edge",
        "ring": "object", "rings": "object", "horizon": "object", "quote": "object", "plaincross": "object",
    ]

    static func kind(ofArtKey artKey: String) -> String { defaultKinds[artKey] ?? "object" }

    /// The implicit default's id: a default drawn while `content.lineArt` is absent is never stored under it (theme-artwork D11).
    static let defaultID = "design"

    /// D14: a cover design's default drawing as a placement with id `design`; nil for a design with none.
    static func placement(defaultOf theme: CoverTheme, in catalogue: DesignCatalogue) -> LineArtPlacement? {
        CoverDesign.resolve(id: theme.rawValue, in: catalogue).lineArt.map { placement(artKey: $0.artKey, item: $0.item) }
    }

    /// A design's or theme's bundled default as a placement with id `design`.
    static func placement(artKey: String, item: LineArtLayer.Item) -> LineArtPlacement {
        LineArtPlacement(
            id: defaultID, artKey: artKey, name: item.name, kind: kind(ofArtKey: artKey), w: item.w, h: item.h,
            strokes: item.strokes.map { LineArtStroke(d: $0.d, tone: $0.tone, opacity: $0.opacity, dash: $0.dash, fill: $0.fill) },
            color: item.color, tones: item.tones.isEmpty ? nil : item.tones,
            x: Double(item.center.x), y: Double(item.center.y), width: Double(item.width), rotation: item.rotation)
    }

    /// theme-artwork D5: the page's design's or theme's default drawing as a placement with id `design` — a cover's design,
    /// a text canvas page's text theme, a Bible flow page's Bible theme. Nil when the page has none, its id is unknown, or
    /// it is none of those three kinds.
    static func defaultPlacement(for document: ActivityDocument, in catalogue: DesignCatalogue) -> LineArtPlacement? {
        switch document.renderable {
        case .cover(let content):
            return placement(defaultOf: content.theme, in: catalogue)
        case .canvas:
            guard isKind(document, "text"), let id = document.themeId,
                  let art = TextTheme.named(id, in: catalogue)?.lineArt else { return nil }
            return placement(artKey: art.artKey, item: art.item)
        case .flow:
            guard isKind(document, "bible"), let id = document.themeId, let art = BibleTheme.lineArt(id, in: catalogue) else {
                return nil
            }
            return placement(artKey: art.artKey, item: art.item)
        default:
            return nil
        }
    }

    /// theme-artwork D5, D12 — the one resolver: the placements a page draws, in order. Absent draws its default, `[]`
    /// none, entries as stored; an entry marked by another design or theme is not drawn, and the page's own default shows
    /// in its place (the reading rule). Only covers, text canvas pages and Bible flow pages draw line art (D8, D28).
    static func placements(for document: ActivityDocument, in catalogue: DesignCatalogue) -> [LineArtPlacement] {
        guard drawsLineArt(document) else { return [] }
        return LineArtDocument.drawn(document, themeId: LineArtDocument.themeId(of: document),
                                     default: defaultPlacement(for: document, in: catalogue))
    }

    /// lesson-theme-picker D33: a cover design's `lineArtMore` as placements (id `design`, unmarked) — what
    /// `LineArtDocument.materialized` writes out after the default. Empty for any page but a cover.
    static func secondPlacements(for document: ActivityDocument, in catalogue: DesignCatalogue) -> [LineArtPlacement] {
        guard case .cover(let content) = document.renderable else { return [] }
        return CoverDesign.resolve(id: content.theme.rawValue, in: catalogue).lineArtMore.map { placement(artKey: $0.artKey, item: $0.item) }
    }

    /// D14, D7: a cover's drawings, by the same rule, from its decoded content.
    static func items(for content: CoverContent, in catalogue: DesignCatalogue) -> [LineArtLayer.Item] {
        let drawn = LineArtDocument.drawn(entries: content.lineArt, themeId: content.theme.rawValue,
                                          default: placement(defaultOf: content.theme, in: catalogue))
        return withSecondDrawings(drawn.map(item), of: content.theme, in: catalogue)
    }

    /// lesson-theme-picker D33: a design's `lineArtMore` drawings follow its default drawing, wherever that is drawn —
    /// the page places only the items it is given.
    private static func withSecondDrawings(_ items: [LineArtLayer.Item], of theme: CoverTheme,
                                           in catalogue: DesignCatalogue) -> [LineArtLayer.Item] {
        guard let first = items.firstIndex(where: { $0.id == defaultID }) else { return items }
        let more = CoverDesign.resolve(id: theme.rawValue, in: catalogue).lineArtMore.map(\.item)
        var result = items
        result.insert(contentsOf: more, at: first + 1)
        return result
    }

    /// The items a page draws — `placements(for:)` as layer items. theme-artwork D10: on a Bible page a drawing whose box
    /// lies wholly at or below the page's bottom (its blocks' height, at least 956) is left out; it stays in the document.
    static func items(for document: ActivityDocument, in catalogue: DesignCatalogue) -> [LineArtLayer.Item] {
        var items = placements(for: document, in: catalogue).map(item)
        if case .cover(let content) = document.renderable { items = withSecondDrawings(items, of: content.theme, in: catalogue) }
        guard document.flow != nil, let stack = BibleScripture.stack(of: document) else { return items }
        let bottom = CGFloat(stack.height)
        return items.filter { $0.lineArtBounds.minY < bottom }
    }

    /// theme-artwork D8: the kinds that draw line art — a cover, a text canvas page, a Bible flow page.
    static func drawsLineArt(_ document: ActivityDocument) -> Bool {
        switch document.renderable {
        case .cover: return true
        case .canvas: return isKind(document, "text")
        case .flow: return isKind(document, "bible")
        default: return false
        }
    }

    private static func isKind(_ document: ActivityDocument, _ kind: String) -> Bool {
        document.raw[path: ["kind"]] == .string(kind)
    }
}
