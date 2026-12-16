//
//  DesignCatalogue.swift
//  member-preview D10, D11, D19, D36 — the served design catalogue (C5): every text theme, Bible theme and
//  cover design the renderers need, as `GET /api/design-catalogue` sends it.
//
//  Values the server may add that this build cannot draw (a decoration kind, verse style, cite placement,
//  background kind or line-art key it doesn't know) still decode: each entry reports `drawable == false`
//  and the pickers leave it out (D11). `DesignCatalogue.builtIn` is the same shape built from today's Swift
//  catalogues — the first-launch and offline fallback.
//

import CoreGraphics
import Foundation

struct DesignCatalogue: Codable, Equatable {
    /// C5's `version`: the sha256 of the served file, which is also its ETag. `builtIn` carries `builtInVersion`.
    var version: String
    var textThemes: [TextThemeEntry]
    var bibleThemes: [BibleThemeEntry]
    var coverDesigns: [CoverDesignEntry]

    /// The version of `builtIn`; never a served ETag, so a conditional request is never sent for it.
    static let builtInVersion = "built-in"

    /// The entries this build can draw, in served order — what a picker lists (D11).
    var drawableTextThemes: [TextThemeEntry] { textThemes.filter(\.drawable) }
    var drawableBibleThemes: [BibleThemeEntry] { bibleThemes.filter(\.drawable) }
    var drawableCoverDesigns: [CoverDesignEntry] { coverDesigns.filter(\.drawable) }
}

// MARK: - What this build can draw

extension DesignCatalogue {
    /// The values this build draws; an entry naming anything outside them is not drawable (D11).
    enum Known {
        static let textDecorations: Set<String> = [
            "rule", "side", "frame", "quote", "ring", "dots", "ruled", "corners", "cross", "tab", "arch", "panel", "split"
        ]
        static let textBackgrounds: Set<String> = ["solid", "photo", "tint", "gradient", "window"]
        static let bibleBackgrounds: Set<String> = ["solid", "photo", "tint", "gradient"]
        static let bibleDecorations: Set<String> = Set(BibleThemeCatalog.all.flatMap(\.decorations))
        static let verseStyles: Set<String> = Set(FlowThemeStyle.VerseStyle.allCases.map(\.rawValue))
        static let citePlacements: Set<String> = Set(FlowThemeStyle.CitePlacement.allCases.map(\.rawValue))
        static let coverFamilies: Set<String> = ["fullPhoto", "photoShape", "colourised", "solid", "lineArt"]

        /// A drawing is drawable when the app's bundled library has its key; none is drawable too.
        static func drawable(_ drawing: Drawing?) -> Bool {
            guard let drawing else { return true }
            return LineArtLibrary.drawings[drawing.artKey] != nil
        }
    }
}

// MARK: - Entries

extension DesignCatalogue {
    /// A theme's or design's default drawing, embedded in full; `x` and `y` are the box centre in wu (D19).
    struct Drawing: Codable, Equatable {
        var artKey: String
        var kind: String
        var w: Double
        var h: Double
        var strokes: [LineArtStroke]
        var color: String
        var tones: [String]
        var x: Double
        var y: Double
        var width: Double
        var rotation: Double
    }

    struct Zone: Codable, Equatable {
        var x: Double
        var y: Double
        var width: Double
        var height: Double
    }

    struct GradientBlob: Codable, Equatable {
        var x: Double
        var y: Double
        var r: Double
        var color: String
    }

    /// One decoration of a text theme; `panel` and `split` carry their parameters.
    struct Decoration: Codable, Equatable {
        var kind: String
        var color: String?
        var opacity: Double?
        var topBorder: Bool?
    }

    /// A text theme's page background. `wash` is a number on a `photo` (the black overlay's opacity, nil for the
    /// default) and a hex on a `tint`, so it decodes by shape.
    struct TextBackground: Codable, Equatable {
        var kind: String
        var color: String?
        var stockId: String?
        var washOpacity: Double?
        var washColor: String?
        var base: String?
        var blobs: [GradientBlob]?

        private enum CodingKeys: String, CodingKey {
            case kind, color, stockId, wash, base, blobs
        }

        init(kind: String, color: String? = nil, stockId: String? = nil, washOpacity: Double? = nil,
             washColor: String? = nil, base: String? = nil, blobs: [GradientBlob]? = nil) {
            self.kind = kind
            self.color = color
            self.stockId = stockId
            self.washOpacity = washOpacity
            self.washColor = washColor
            self.base = base
            self.blobs = blobs
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            kind = try c.decode(String.self, forKey: .kind)
            color = try c.decodeIfPresent(String.self, forKey: .color)
            stockId = try c.decodeIfPresent(String.self, forKey: .stockId)
            base = try c.decodeIfPresent(String.self, forKey: .base)
            blobs = try c.decodeIfPresent([GradientBlob].self, forKey: .blobs)
            washOpacity = try? c.decode(Double.self, forKey: .wash)
            washColor = try? c.decode(String.self, forKey: .wash)
        }

        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(kind, forKey: .kind)
            try c.encodeIfPresent(color, forKey: .color)
            try c.encodeIfPresent(stockId, forKey: .stockId)
            try c.encodeIfPresent(base, forKey: .base)
            try c.encodeIfPresent(blobs, forKey: .blobs)
            if let washOpacity {
                try c.encode(washOpacity, forKey: .wash)
            } else if let washColor {
                try c.encode(washColor, forKey: .wash)
            } else if kind == "photo" {
                try c.encodeNil(forKey: .wash)
            }
        }
    }

    /// A Bible theme's page background: a `photo`'s `wash` is its overlay opacity, a `tint`'s `rgb` is `"r,g,b"`.
    struct BibleBackground: Codable, Equatable {
        var kind: String
        var color: String?
        var stockId: String?
        var wash: Double?
        var rgb: String?
        var css: String?
    }

    struct TextThemeEntry: Codable, Equatable, Identifiable {
        var id: String
        var name: String
        var font: String
        var weight: Int
        var italic: Bool
        var ink: String
        var accent: String
        /// Size at short · medium · long, in 440-wide units.
        var sizes: [Double]
        var alignments: [String]
        var zone: Zone
        var panelInset: Double
        var background: TextBackground
        var decorations: [Decoration]
        /// Per tier: `none`, `upper` or `lower`.
        var textCase: [String]
        var lineHeight: [Double]
        var needsPhoto: Bool
        var lineArt: Drawing?

        /// D11: false when it carries a decoration kind, background kind or line-art key this build can't draw.
        var drawable: Bool {
            Known.textBackgrounds.contains(background.kind)
                && decorations.allSatisfy { Known.textDecorations.contains($0.kind) }
                && Known.drawable(lineArt)
        }
    }

    struct BibleThemeEntry: Codable, Equatable, Identifiable {
        var id: String
        var name: String
        var family: String
        var font: String
        var weight: Int
        var italic: Bool
        var ink: String
        var accent: String
        var sizes: [Double]
        var alignments: [String]
        var verse: String
        var cite: String
        var citeFont: String
        var citeSmallCaps: Bool
        var dropCap: Bool
        var padding: Double
        var lineHeight: Double
        var background: BibleBackground
        var decorations: [String]
        var badgeInk: String?
        var panel: String?
        var split: String?
        var band: String?
        var needsPhoto: Bool
        var lineArt: Drawing?

        /// D11: false when it carries a verse style, cite placement, decoration, background kind or line-art key
        /// this build can't draw.
        var drawable: Bool {
            Known.verseStyles.contains(verse)
                && Known.citePlacements.contains(cite)
                && Known.bibleBackgrounds.contains(background.kind)
                && decorations.allSatisfy { Known.bibleDecorations.contains($0) }
                && Known.drawable(lineArt)
        }
    }

    /// One text slot's default look on a cover.
    struct CoverSlot: Codable, Equatable {
        var font: String
        var weight: Int
        var italic: Bool
        var size: Double
        var color: String
        var uppercase: Bool
        var anchor: String
        var lineHeight: Double?
    }

    struct CoverWash: Codable, Equatable {
        var color: String
        var opacity: Double
    }

    struct CoverDesignEntry: Codable, Equatable, Identifiable {
        var id: String
        var family: String
        var solidColor: String?
        var wash: CoverWash?
        var starterStockId: String?
        var baseColor: String?
        var eyebrow: CoverSlot
        var title: CoverSlot
        var subtitle: CoverSlot
        var lineArt: Drawing?

        /// D11: false when its family or line-art key is one this build can't draw. (An unknown cover id is not
        /// this: a page naming it draws as `middle`.)
        var drawable: Bool {
            Known.coverFamilies.contains(family) && Known.drawable(lineArt)
        }
    }
}

// MARK: - The built-in catalogue

extension DesignCatalogue {
    /// D11: today's Swift catalogues in C5's shape — what a first launch and an offline launch read.
    static let builtIn = DesignCatalogue(
        version: builtInVersion,
        textThemes: TextTheme.catalogue.map(TextThemeEntry.init(builtIn:)),
        bibleThemes: BibleThemeCatalog.all.map(BibleThemeEntry.init(builtIn:)),
        coverDesigns: CoverTheme.catalogue.map(CoverDesignEntry.init(builtIn:)))
}

private extension DesignCatalogue.Drawing {
    /// A default drawing as the Swift catalogues keep it: the library copy `item`, placed by its box centre.
    init(artKey: String, item: LineArtLayer.Item) {
        self.init(
            artKey: artKey, kind: LineArtMapper.kind(ofArtKey: artKey), w: item.w, h: item.h,
            strokes: item.strokes.map { LineArtStroke(d: $0.d, tone: $0.tone, opacity: $0.opacity, dash: $0.dash, fill: $0.fill) },
            color: item.color, tones: item.tones, x: Double(item.center.x), y: Double(item.center.y),
            width: Double(item.width), rotation: item.rotation)
    }

    init?(_ art: (artKey: String, item: LineArtLayer.Item)?) {
        guard let art else { return nil }
        self.init(artKey: art.artKey, item: art.item)
    }
}

private extension DesignCatalogue.TextThemeEntry {
    init(builtIn theme: TextTheme) {
        let tiers = TextTheme.Tier.allCases
        let background: DesignCatalogue.TextBackground
        switch theme.background {
        case .solid(let color):
            background = .init(kind: "solid", color: color)
        case .photo(let stockID, let wash):
            background = .init(kind: "photo", stockId: stockID, washOpacity: wash)
        case .tint(let stockID, let washColor):
            background = .init(kind: "tint", stockId: stockID, washColor: washColor)
        case .gradient(let base, let blobs):
            background = .init(kind: "gradient", base: base,
                               blobs: blobs.map { .init(x: $0.x, y: $0.y, r: $0.r, color: $0.color) })
        case .window(let color, let stockID):
            background = .init(kind: "window", color: color, stockId: stockID)
        }
        self.init(
            id: theme.id, name: theme.name, font: theme.font, weight: theme.weight, italic: theme.italic,
            ink: theme.ink, accent: theme.accent, sizes: tiers.map { Double(theme.size($0)) },
            alignments: tiers.map { theme.alignment($0) },
            zone: .init(x: Double(theme.zone.minX), y: Double(theme.zone.minY),
                        width: Double(theme.zone.width), height: Double(theme.zone.height)),
            panelInset: Double(theme.panelInset), background: background,
            decorations: theme.decorations.map(Self.decoration),
            textCase: tiers.map { Self.caseName(theme.textCase($0)) },
            lineHeight: tiers.map { Double(theme.lineHeight($0)) },
            needsPhoto: background.stockId != nil, lineArt: .init(theme.lineArt))
    }

    private static func caseName(_ textCase: TextTheme.TextCase) -> String {
        switch textCase {
        case .none: return "none"
        case .upper: return "upper"
        case .lower: return "lower"
        }
    }

    private static func decoration(_ decoration: TextTheme.Decoration) -> DesignCatalogue.Decoration {
        switch decoration {
        case .rule: return .init(kind: "rule")
        case .side: return .init(kind: "side")
        case .frame: return .init(kind: "frame")
        case .quote: return .init(kind: "quote")
        case .ring: return .init(kind: "ring")
        case .dots: return .init(kind: "dots")
        case .ruled: return .init(kind: "ruled")
        case .corners: return .init(kind: "corners")
        case .cross: return .init(kind: "cross")
        case .tab: return .init(kind: "tab")
        case .arch: return .init(kind: "arch")
        case .panel(let color, let opacity, let topBorder):
            return .init(kind: "panel", color: color, opacity: opacity, topBorder: topBorder)
        case .split(let color):
            return .init(kind: "split", color: color)
        }
    }
}

private extension DesignCatalogue.BibleThemeEntry {
    init(builtIn theme: BibleTheme) {
        let background: DesignCatalogue.BibleBackground
        switch theme.background {
        case .solid(let color):
            background = .init(kind: "solid", color: color)
        case .photo(let stock, let wash):
            background = .init(kind: "photo", stockId: stock, wash: wash)
        case .tint(let stock, let rgb):
            background = .init(kind: "tint", stockId: stock, rgb: rgb)
        case .gradient(let css):
            background = .init(kind: "gradient", css: css)
        }
        self.init(
            id: theme.id, name: theme.name, family: theme.family, font: theme.font, weight: theme.weight,
            italic: theme.italic, ink: theme.ink, accent: theme.accent, sizes: theme.sizes, alignments: theme.align,
            verse: theme.verse.rawValue, cite: theme.cite.rawValue, citeFont: theme.citeFont,
            citeSmallCaps: theme.citeSmallCaps, dropCap: theme.dropCap, padding: theme.pad ?? 28,
            lineHeight: theme.lineHeight, background: background, decorations: theme.decorations,
            badgeInk: theme.badgeInk, panel: theme.panel, split: theme.split, band: theme.band,
            needsPhoto: background.stockId != nil, lineArt: .init(theme.lineArt))
    }
}

private extension DesignCatalogue.CoverDesignEntry {
    init(builtIn theme: CoverTheme) {
        let design = CoverDesign.of(theme)
        self.init(
            id: theme.rawValue, family: Self.familyName(design.family), solidColor: design.solidColor,
            wash: design.wash.map { .init(color: $0.color, opacity: $0.opacity) },
            starterStockId: design.starterStockId, baseColor: design.baseColor,
            eyebrow: Self.slot(design.slot(.eyebrow)), title: Self.slot(design.slot(.title)),
            subtitle: Self.slot(design.slot(.subtitle)), lineArt: .init(design.lineArt))
    }

    private static func familyName(_ family: CoverDesign.Family) -> String {
        switch family {
        case .fullPhoto: return "fullPhoto"
        case .photoShape: return "photoShape"
        case .colourised: return "colourised"
        case .solid: return "solid"
        case .lineArt: return "lineArt"
        }
    }

    private static func slot(_ style: CoverDesign.SlotStyle) -> DesignCatalogue.CoverSlot {
        let weight: Int
        switch style.weight {
        case .regular: weight = 400
        case .medium: weight = 500
        case .bold: weight = 700
        }
        let anchor: String
        switch style.anchor {
        case .top: anchor = "top"
        case .centre: anchor = "centre"
        case .bottom: anchor = "bottom"
        }
        return .init(font: style.font, weight: weight, italic: style.italic, size: Double(style.size),
                     color: style.color, uppercase: style.uppercase, anchor: anchor,
                     lineHeight: style.lineHeight.map(Double.init))
    }
}
