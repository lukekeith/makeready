//
//  DesignCatalogue.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-175-texttheme in d2m (§4 `TextTheme: Decodable`; member-preview D11, OQ-C-175-1, OQ-C-175-2): the
//  app's `MakeReady/State/Models/DesignCatalogue.swift` (builder/member-preview fbb30d2f) copied with its shape
//  unchanged and made `public`, so a view takes a catalogue as a parameter and the app's decoding, cache and AppState
//  code compile against it as they are. One change: a default drawing's `kind` comes from `builtInKinds`, a flagged
//  copy of `LineArtMapper.defaultKinds`, because MakeReadyUI builds on its own and cannot see the app.
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//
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

public struct DesignCatalogue: Codable, Equatable {
    /// C5's `version`: the sha256 of the served file, which is also its ETag. `builtIn` carries `builtInVersion`.
    public var version: String
    public var textThemes: [TextThemeEntry]
    public var bibleThemes: [BibleThemeEntry]
    public var coverDesigns: [CoverDesignEntry]

    public init(version: String, textThemes: [TextThemeEntry], bibleThemes: [BibleThemeEntry],
                coverDesigns: [CoverDesignEntry]) {
        self.version = version
        self.textThemes = textThemes
        self.bibleThemes = bibleThemes
        self.coverDesigns = coverDesigns
    }

    /// The version of `builtIn`; never a served ETag, so a conditional request is never sent for it.
    public static let builtInVersion = "built-in"

    /// The entries this build can draw, in served order — what a picker lists (D11).
    public var drawableTextThemes: [TextThemeEntry] { textThemes.filter(\.drawable) }
    public var drawableBibleThemes: [BibleThemeEntry] { bibleThemes.filter(\.drawable) }
    public var drawableCoverDesigns: [CoverDesignEntry] { coverDesigns.filter(\.drawable) }
}

// MARK: - What this build can draw

extension DesignCatalogue {
    /// The values this build draws; an entry naming anything outside them is not drawable (D11).
    public enum Known {
        public static let textDecorations: Set<String> = [
            "rule", "side", "frame", "quote", "ring", "dots", "ruled", "corners", "cross", "tab", "arch", "panel", "split"
        ]
        public static let textBackgrounds: Set<String> = ["solid", "photo", "tint", "gradient", "window"]
        public static let bibleBackgrounds: Set<String> = ["solid", "photo", "tint", "gradient"]
        public static let bibleDecorations: Set<String> = Set(BibleThemeCatalog.all.flatMap(\.decorations))
        public static let verseStyles: Set<String> = Set(FlowThemeStyle.VerseStyle.allCases.map(\.rawValue))
        public static let citePlacements: Set<String> = Set(FlowThemeStyle.CitePlacement.allCases.map(\.rawValue))
        public static let coverFamilies: Set<String> = ["fullPhoto", "photoShape", "colourised", "solid", "lineArt"]

        /// A drawing is drawable when the app's bundled library has its key; none is drawable too.
        public static func drawable(_ drawing: Drawing?) -> Bool {
            guard let drawing else { return true }
            return LineArtLibrary.drawings[drawing.artKey] != nil
        }
    }

    /// FLAGGED LITERAL — a copy of the app's `LineArtMapper.defaultKinds` (line-art-editing D3: the library's `kind`
    /// for the bundled default drawings, `server/data/line-art.json`), which MakeReadyUI cannot see (OQ-C-175-2).
    static let builtInKinds: [String: String] = [
        "mountain": "object", "doorway": "object", "star": "object",
        "waves": "edge", "trail": "edge", "vine": "edge",
        "ring": "object", "rings": "object", "horizon": "object", "quote": "object", "plaincross": "object"
    ]
}

// MARK: - Entries

extension DesignCatalogue {
    /// A theme's or design's default drawing, embedded in full; `x` and `y` are the box centre in wu (D19).
    public struct Drawing: Codable, Equatable {
        public var artKey: String
        public var kind: String
        public var w: Double
        public var h: Double
        public var strokes: [LineArtStroke]
        public var color: String
        public var tones: [String]
        public var x: Double
        public var y: Double
        public var width: Double
        public var rotation: Double

        public init(artKey: String, kind: String, w: Double, h: Double, strokes: [LineArtStroke], color: String,
                    tones: [String], x: Double, y: Double, width: Double, rotation: Double) {
            self.artKey = artKey
            self.kind = kind
            self.w = w
            self.h = h
            self.strokes = strokes
            self.color = color
            self.tones = tones
            self.x = x
            self.y = y
            self.width = width
            self.rotation = rotation
        }
    }

    public struct Zone: Codable, Equatable {
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double

        public init(x: Double, y: Double, width: Double, height: Double) {
            self.x = x
            self.y = y
            self.width = width
            self.height = height
        }
    }

    public struct GradientBlob: Codable, Equatable {
        public var x: Double
        public var y: Double
        public var r: Double
        public var color: String

        public init(x: Double, y: Double, r: Double, color: String) {
            self.x = x
            self.y = y
            self.r = r
            self.color = color
        }
    }

    /// One decoration of a text theme; `panel` and `split` carry their parameters.
    public struct Decoration: Codable, Equatable {
        public var kind: String
        public var color: String?
        public var opacity: Double?
        public var topBorder: Bool?

        public init(kind: String, color: String? = nil, opacity: Double? = nil, topBorder: Bool? = nil) {
            self.kind = kind
            self.color = color
            self.opacity = opacity
            self.topBorder = topBorder
        }
    }

    /// A text theme's page background. `wash` is a number on a `photo` (the black overlay's opacity, nil for the
    /// default) and a hex on a `tint`, so it decodes by shape.
    public struct TextBackground: Codable, Equatable {
        public var kind: String
        public var color: String?
        public var stockId: String?
        public var washOpacity: Double?
        public var washColor: String?
        public var base: String?
        public var blobs: [GradientBlob]?

        private enum CodingKeys: String, CodingKey {
            case kind, color, stockId, wash, base, blobs
        }

        public init(kind: String, color: String? = nil, stockId: String? = nil, washOpacity: Double? = nil,
                    washColor: String? = nil, base: String? = nil, blobs: [GradientBlob]? = nil) {
            self.kind = kind
            self.color = color
            self.stockId = stockId
            self.washOpacity = washOpacity
            self.washColor = washColor
            self.base = base
            self.blobs = blobs
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            kind = try c.decode(String.self, forKey: .kind)
            color = try c.decodeIfPresent(String.self, forKey: .color)
            stockId = try c.decodeIfPresent(String.self, forKey: .stockId)
            base = try c.decodeIfPresent(String.self, forKey: .base)
            blobs = try c.decodeIfPresent([GradientBlob].self, forKey: .blobs)
            washOpacity = try? c.decode(Double.self, forKey: .wash)
            washColor = try? c.decode(String.self, forKey: .wash)
        }

        public func encode(to encoder: Encoder) throws {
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
    public struct BibleBackground: Codable, Equatable {
        public var kind: String
        public var color: String?
        public var stockId: String?
        public var wash: Double?
        public var rgb: String?
        public var css: String?

        public init(kind: String, color: String? = nil, stockId: String? = nil, wash: Double? = nil, rgb: String? = nil,
                    css: String? = nil) {
            self.kind = kind
            self.color = color
            self.stockId = stockId
            self.wash = wash
            self.rgb = rgb
            self.css = css
        }
    }

    public struct TextThemeEntry: Codable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var font: String
        public var weight: Int
        public var italic: Bool
        public var ink: String
        public var accent: String
        /// Size at short · medium · long, in 440-wide units.
        public var sizes: [Double]
        public var alignments: [String]
        public var zone: Zone
        public var panelInset: Double
        public var background: TextBackground
        public var decorations: [Decoration]
        /// Per tier: `none`, `upper` or `lower`.
        public var textCase: [String]
        public var lineHeight: [Double]
        public var needsPhoto: Bool
        public var lineArt: Drawing?

        public init(id: String, name: String, font: String, weight: Int, italic: Bool, ink: String, accent: String,
                    sizes: [Double], alignments: [String], zone: Zone, panelInset: Double, background: TextBackground,
                    decorations: [Decoration], textCase: [String], lineHeight: [Double], needsPhoto: Bool,
                    lineArt: Drawing?) {
            self.id = id
            self.name = name
            self.font = font
            self.weight = weight
            self.italic = italic
            self.ink = ink
            self.accent = accent
            self.sizes = sizes
            self.alignments = alignments
            self.zone = zone
            self.panelInset = panelInset
            self.background = background
            self.decorations = decorations
            self.textCase = textCase
            self.lineHeight = lineHeight
            self.needsPhoto = needsPhoto
            self.lineArt = lineArt
        }

        /// D11: false when it carries a decoration kind, background kind or line-art key this build can't draw.
        public var drawable: Bool {
            Known.textBackgrounds.contains(background.kind)
                && decorations.allSatisfy { Known.textDecorations.contains($0.kind) }
                && Known.drawable(lineArt)
        }
    }

    public struct BibleThemeEntry: Codable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var family: String
        public var font: String
        public var weight: Int
        public var italic: Bool
        public var ink: String
        public var accent: String
        public var sizes: [Double]
        public var alignments: [String]
        public var verse: String
        public var cite: String
        public var citeFont: String
        public var citeSmallCaps: Bool
        public var dropCap: Bool
        public var padding: Double
        public var lineHeight: Double
        public var background: BibleBackground
        public var decorations: [String]
        public var badgeInk: String?
        public var panel: String?
        public var split: String?
        public var band: String?
        public var needsPhoto: Bool
        public var lineArt: Drawing?

        public init(id: String, name: String, family: String, font: String, weight: Int, italic: Bool, ink: String,
                    accent: String, sizes: [Double], alignments: [String], verse: String, cite: String,
                    citeFont: String, citeSmallCaps: Bool, dropCap: Bool, padding: Double, lineHeight: Double,
                    background: BibleBackground, decorations: [String], badgeInk: String?, panel: String?,
                    split: String?, band: String?, needsPhoto: Bool, lineArt: Drawing?) {
            self.id = id
            self.name = name
            self.family = family
            self.font = font
            self.weight = weight
            self.italic = italic
            self.ink = ink
            self.accent = accent
            self.sizes = sizes
            self.alignments = alignments
            self.verse = verse
            self.cite = cite
            self.citeFont = citeFont
            self.citeSmallCaps = citeSmallCaps
            self.dropCap = dropCap
            self.padding = padding
            self.lineHeight = lineHeight
            self.background = background
            self.decorations = decorations
            self.badgeInk = badgeInk
            self.panel = panel
            self.split = split
            self.band = band
            self.needsPhoto = needsPhoto
            self.lineArt = lineArt
        }

        /// D11: false when it carries a verse style, cite placement, decoration, background kind or line-art key
        /// this build can't draw.
        public var drawable: Bool {
            Known.verseStyles.contains(verse)
                && Known.citePlacements.contains(cite)
                && Known.bibleBackgrounds.contains(background.kind)
                && decorations.allSatisfy { Known.bibleDecorations.contains($0) }
                && Known.drawable(lineArt)
        }
    }

    /// One text slot's default look on a cover.
    public struct CoverSlot: Codable, Equatable {
        public var font: String
        public var weight: Int
        public var italic: Bool
        public var size: Double
        public var color: String
        public var uppercase: Bool
        public var anchor: String
        public var lineHeight: Double?

        public init(font: String, weight: Int, italic: Bool, size: Double, color: String, uppercase: Bool,
                    anchor: String, lineHeight: Double?) {
            self.font = font
            self.weight = weight
            self.italic = italic
            self.size = size
            self.color = color
            self.uppercase = uppercase
            self.anchor = anchor
            self.lineHeight = lineHeight
        }
    }

    public struct CoverWash: Codable, Equatable {
        public var color: String
        public var opacity: Double

        public init(color: String, opacity: Double) {
            self.color = color
            self.opacity = opacity
        }
    }

    public struct CoverDesignEntry: Codable, Equatable, Identifiable {
        public var id: String
        public var family: String
        public var solidColor: String?
        public var wash: CoverWash?
        public var starterStockId: String?
        public var baseColor: String?
        public var eyebrow: CoverSlot
        public var title: CoverSlot
        public var subtitle: CoverSlot
        public var lineArt: Drawing?

        public init(id: String, family: String, solidColor: String?, wash: CoverWash?, starterStockId: String?,
                    baseColor: String?, eyebrow: CoverSlot, title: CoverSlot, subtitle: CoverSlot, lineArt: Drawing?) {
            self.id = id
            self.family = family
            self.solidColor = solidColor
            self.wash = wash
            self.starterStockId = starterStockId
            self.baseColor = baseColor
            self.eyebrow = eyebrow
            self.title = title
            self.subtitle = subtitle
            self.lineArt = lineArt
        }

        /// D11: false when its family or line-art key is one this build can't draw. (An unknown cover id is not
        /// this: a page naming it draws as `middle`.)
        public var drawable: Bool {
            Known.coverFamilies.contains(family) && Known.drawable(lineArt)
        }
    }
}

// MARK: - The built-in catalogue

extension DesignCatalogue {
    /// D11: today's Swift catalogues in C5's shape — what a first launch and an offline launch read.
    public static let builtIn = DesignCatalogue(
        version: builtInVersion,
        textThemes: TextTheme.catalogue.map(TextThemeEntry.init(builtIn:)),
        bibleThemes: BibleThemeCatalog.all.map(BibleThemeEntry.init(builtIn:)),
        coverDesigns: CoverTheme.catalogue.map(CoverDesignEntry.init(builtIn:)))
}

// MARK: - Drawings ↔ the layer's items

extension DesignCatalogue.Drawing {
    /// A default drawing as the Swift catalogues keep it: the library copy `item`, placed by its box centre.
    init(artKey: String, item: LineArtLayer.Item) {
        self.init(
            artKey: artKey, kind: DesignCatalogue.builtInKinds[artKey] ?? "object", w: item.w, h: item.h,
            strokes: item.strokes.map { LineArtStroke(d: $0.d, tone: $0.tone, opacity: $0.opacity, dash: $0.dash, fill: $0.fill) },
            color: item.color, tones: item.tones, x: Double(item.center.x), y: Double(item.center.y),
            width: Double(item.width), rotation: item.rotation)
    }

    init?(_ art: (artKey: String, item: LineArtLayer.Item)?) {
        guard let art else { return nil }
        self.init(artKey: art.artKey, item: art.item)
    }

    /// The drawing as C-179 draws it: id the art key, name the library's (theme-artwork D6) — what
    /// `LineArtLibrary.item(key:centre:width:color:strokeOpacity:)` answers for the same box.
    var item: LineArtLayer.Item {
        LineArtLayer.Item(
            id: artKey, name: LineArtLibrary.drawings[artKey]?.name ?? artKey, w: w, h: h,
            strokes: strokes.map { LineArtLayer.Stroke(d: $0.d, tone: $0.tone, opacity: $0.opacity, dash: $0.dash, fill: $0.fill) },
            color: color, tones: tones, center: CGPoint(x: x, y: y), width: CGFloat(width), rotation: rotation)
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
            textCase: tiers.map { theme.textCase($0).rawValue },
            lineHeight: tiers.map { Double(theme.lineHeight($0)) },
            needsPhoto: background.stockId != nil, lineArt: .init(theme.lineArt))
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
            id: theme.rawValue, family: design.family.rawValue, solidColor: design.solidColor,
            wash: design.wash.map { .init(color: $0.color, opacity: $0.opacity) },
            starterStockId: design.starterStockId, baseColor: design.baseColor,
            eyebrow: Self.slot(design.slot(.eyebrow)), title: Self.slot(design.slot(.title)),
            subtitle: Self.slot(design.slot(.subtitle)), lineArt: .init(design.lineArt))
    }

    private static func slot(_ style: CoverDesign.SlotStyle) -> DesignCatalogue.CoverSlot {
        .init(font: style.font, weight: CoverDesign.wireWeight(style.weight), italic: style.italic, size: Double(style.size),
              color: style.color, uppercase: style.uppercase, anchor: style.anchor.rawValue,
              lineHeight: style.lineHeight.map(Double.init))
    }
}
