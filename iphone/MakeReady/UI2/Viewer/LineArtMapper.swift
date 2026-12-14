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

    /// D3: the library's `kind` for the six bundled default drawings (`server/data/line-art.json`); the layer's items carry none.
    static let defaultKinds: [String: String] = [
        "mountain": "object", "doorway": "object", "star": "object",
        "waves": "edge", "trail": "edge", "vine": "edge",
    ]

    static func kind(ofArtKey artKey: String) -> String { defaultKinds[artKey] ?? "object" }

    /// D14: a line-art design's default drawing as a placement with id `design`; nil for any other design.
    static func placement(defaultOf theme: CoverTheme) -> LineArtPlacement? {
        guard let art = CoverDesign.of(theme).lineArt else { return nil }
        let item = art.item
        return LineArtPlacement(
            id: "design", artKey: art.artKey, name: item.name, kind: kind(ofArtKey: art.artKey), w: item.w, h: item.h,
            strokes: item.strokes.map { LineArtStroke(d: $0.d, tone: $0.tone, opacity: $0.opacity, dash: $0.dash, fill: $0.fill) },
            color: item.color, tones: item.tones.isEmpty ? nil : item.tones,
            x: Double(item.center.x), y: Double(item.center.y), width: Double(item.width), rotation: item.rotation)
    }

    /// D14, D7: a cover's drawings — absent draws the design's default, `[]` none, entries as stored (no default added).
    static func items(for content: CoverContent) -> [LineArtLayer.Item] {
        if let stored = content.lineArt { return stored.map(item) }
        return placement(defaultOf: content.theme).map { [item($0)] } ?? []
    }

    /// The items a page draws: a cover's (D14), a text canvas page's own entries (absent = none), nothing on any other
    /// kind even with the field present (D28).
    static func items(for document: ActivityDocument) -> [LineArtLayer.Item] {
        switch document.renderable {
        case .cover(let content):
            return items(for: content)
        case .canvas:
            guard case .string("text")? = document.raw[path: ["kind"]] else { return [] }
            return (document.lineArt ?? []).map(item)
        default:
            return []
        }
    }
}
