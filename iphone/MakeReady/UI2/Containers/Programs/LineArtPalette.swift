//
//  LineArtPalette.swift
//  line-art-editing D10, D12 — the first swatch page: a design's or theme's own colours, and a new drawing's first colour.
//

import Foundation

enum LineArtPalette {
    /// D10: a page holds up to this many swatches.
    private static let pageSize = 9

    /// D10: a cover design's colours — line colour, title, subtitle, date line, solid or base colour, wash.
    static func coverPage(_ theme: CoverTheme) -> [String] {
        let design = CoverDesign.of(theme)
        let colors: [String?] = [design.lineColor, design.slot(.title).color, design.slot(.subtitle).color,
                                 design.slot(.eyebrow).color, design.solidColor ?? design.baseColor, design.wash?.color]
        return page(colors.compactMap { $0 })
    }

    /// D10: a text theme's colours — ink, accent, each decoration's colour, the background's; nil when unthemed or unknown.
    static func textPage(themeId: String?) -> [String]? {
        guard let themeId, let theme = TextTheme.named(themeId) else { return nil }
        var colors = [theme.ink, theme.accent]
        for decoration in theme.decorations {
            switch decoration {
            case .panel(let color, _, _), .split(let color): colors.append(color)
            default: break   // the other decorations carry no colour of their own (they draw in the accent, already listed)
            }
        }
        switch theme.background {
        case .solid(let color): colors.append(color)
        case .photo: break
        case .tint(_, let washColor): colors.append(washColor)
        case .gradient(let base, let blobs): colors.append(base); colors += blobs.map(\.color)
        case .window(let color, _): colors.append(color)
        }
        return page(colors)
    }

    /// D12: the first colour of the document's own swatch page, else white.
    static func defaultColor(for document: ActivityDocument) -> String {
        let first: String?
        switch document.renderable {
        case .cover(let content): first = coverPage(content.theme).first
        default: first = textPage(themeId: document.themeId)?.first
        }
        return first ?? "#FFFFFF"
    }

    /// D10: uppercased, de-duplicated in order, cut to 9, then white and black while there is room.
    static func page(_ colors: [String]) -> [String] {
        var page: [String] = []
        for color in colors.map({ $0.uppercased() }) where !page.contains(color) { page.append(color) }
        page = Array(page.prefix(pageSize))
        for filler in ["#FFFFFF", "#000000"] where page.count < pageSize && !page.contains(filler) { page.append(filler) }
        return page
    }
}
