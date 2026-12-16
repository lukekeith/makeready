//
//  LineArtPalette.swift
//  line-art-editing D10, D12 — the first swatch page: a design's or theme's own colours, and a new drawing's first colour.
//

import Foundation

enum LineArtPalette {
    /// D10: a page holds up to this many swatches.
    private static let pageSize = 9

    /// D10: a cover design's colours — line colour, title, subtitle, date line, solid or base colour, wash.
    static func coverPage(_ theme: CoverTheme, in catalogue: DesignCatalogue = .builtIn) -> [String] {
        let design = CoverDesign.resolve(id: theme.rawValue, in: catalogue)
        let colors: [String?] = [design.lineColor, design.slot(.title).color, design.slot(.subtitle).color,
                                 design.slot(.eyebrow).color, design.solidColor ?? design.baseColor, design.wash?.color]
        return page(colors.compactMap { $0 })
    }

    /// D10: a text theme's colours — ink, accent, each decoration's colour, the background's; nil when unthemed or unknown.
    static func textPage(themeId: String?, in catalogue: DesignCatalogue = .builtIn) -> [String]? {
        guard let themeId, let theme = TextTheme.named(themeId, in: catalogue) else { return nil }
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

    /// theme-artwork D13: a Bible theme's colours — ink, accent, panel, split and band colours, then its background's
    /// (a solid colour, a tint's wash, a gradient's stops); each as `#RRGGBB`, an alpha suffix dropped. Nil when unthemed,
    /// unknown or Blank slate.
    static func biblePage(themeId: String?, in catalogue: DesignCatalogue = .builtIn) -> [String]? {
        guard let themeId, let theme = BibleTheme.named(themeId, in: catalogue), !theme.isBlank else { return nil }
        var colors = [theme.ink, theme.accent] + [theme.panel, theme.split, theme.band].compactMap { $0 }
        switch theme.background {
        case .solid(let color): colors.append(color)
        case .photo: break
        case .tint(_, let rgb): colors += [hex(rgb: rgb)].compactMap { $0 }
        case .gradient(let css): colors += hexStops(in: css)
        }
        return page(colors.compactMap(rgbHex))
    }

    /// D12: the first colour of the document's own swatch page, else white.
    static func defaultColor(for document: ActivityDocument, in catalogue: DesignCatalogue = .builtIn) -> String {
        let first: String?
        switch document.renderable {
        case .cover(let content): first = coverPage(content.theme, in: catalogue).first
        case .flow: first = biblePage(themeId: document.themeId, in: catalogue)?.first
        default: first = textPage(themeId: document.themeId, in: catalogue)?.first
        }
        return first ?? "#FFFFFF"
    }

    /// `#RRGGBB` from `#RRGGBB` or `#RRGGBBAA`; nil for anything else.
    private static func rgbHex(_ value: String) -> String? {
        guard value.hasPrefix("#"), value.count == 7 || value.count == 9, value.dropFirst().allSatisfy(\.isHexDigit) else {
            return nil
        }
        return String(value.prefix(7))
    }

    /// Every `#RRGGBB` in a CSS gradient string, in order.
    private static func hexStops(in css: String) -> [String] {
        let characters = Array(css)
        var stops: [String] = []
        var index = 0
        while index + 6 < characters.count {
            if characters[index] == "#", characters[(index + 1)...(index + 6)].allSatisfy(\.isHexDigit) {
                stops.append(String(characters[index...(index + 6)]))
                index += 7
            } else {
                index += 1
            }
        }
        return stops
    }

    /// `#RRGGBB` from the proof's `"r,g,b"`; nil when it is not three 0–255 numbers.
    private static func hex(rgb: String) -> String? {
        let parts = rgb.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        guard parts.count == 3, parts.allSatisfy({ (0...255).contains($0) }) else { return nil }
        return String(format: "#%02X%02X%02X", parts[0], parts[1], parts[2])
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
