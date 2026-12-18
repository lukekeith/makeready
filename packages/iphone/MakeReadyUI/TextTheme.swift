//
//  TextTheme.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-175-texttheme in d2m (§2 recipe, §2a–2b catalogue, §4 interface; §4 `TextTheme: Decodable`,
//  member-preview D11 — a theme is data, read from a `DesignCatalogue` entry).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// C-175 TextTheme — one canvas text-page theme's recipe (text-themes D1, D10), public and
/// read-only. A data type: it draws nothing. C-176 TextThemeDecorations draws from it; the app's
/// containers read it to apply a theme, choose the tier and write resolved styles (D5, D9, D17).
///
/// Every value in `catalogue` is a FLAGGED LITERAL — C-175 §2: read from the lesson-themes design
/// proof (`textThemes` :942-970) × k = 440/393, no token (R-10 carve-out; the catalogue is the
/// source and D10 makes it open-ended).
struct TextTheme: Equatable, Identifiable, Decodable {
    /// §4 `Tier` — chosen by the app from the page's characters (D4, D17).
    enum Tier: String, CaseIterable {
        case short, medium, long
    }

    /// §4 `TextCase` — per-tier data (member-preview D11; D13), never stored on a page. Raw values are the wire's.
    enum TextCase: String, Equatable {
        case none, upper, lower
    }

    /// §4 `GradientBlob` — x, y and r in page widths (D15).
    struct GradientBlob: Equatable {
        let x: Double
        let y: Double
        let r: Double
        let color: String
    }

    /// §4 `Background` (D14–D16). Stock ids are cover-designs' starters.
    enum Background: Equatable {
        case solid(String)
        case photo(stockID: String, washOpacity: Double?)
        case tint(stockID: String, washColor: String)
        case gradient(base: String, blobs: [GradientBlob])
        case window(color: String, stockID: String)
    }

    /// §4 `Decoration` — drawn by C-176, in order. `topBorder` draws the accent edge (Index card).
    enum Decoration: Equatable {
        case rule, side, frame, quote, ring, dots, ruled, corners, cross, tab, arch
        case panel(color: String, opacity: Double, topBorder: Bool)
        case split(color: String)
    }

    /// §4 `id` — the wire id (`theme.id`).
    let id: String
    /// §4 `name` — the card label.
    let name: String
    /// §4 `font` — one of C-092's font keys (`display` · `sans` · `serif` · `mono` · `classic`).
    let font: String
    /// §4 `weight` — ∈ {400, 500, 700}; the proof's 600 and 800 are stored as 700 (§1 deviation 1, D9).
    let weight: Int
    /// §4 `italic` — Sage, Stillwater and Wine, every tier (D13).
    let italic: Bool
    /// §4 `ink` — the text hex.
    let ink: String
    /// §4 `accent` — the decoration hex.
    let accent: String
    /// §4 `zone` — the layout zone, 440 × 956 units (D5).
    let zone: CGRect
    /// §4 `panelInset` — wu(22) for the panel themes, 0 otherwise.
    let panelInset: CGFloat
    /// §4 `background`.
    let background: Background
    /// §4 `decorations` — in drawing order.
    let decorations: [Decoration]
    /// §4 `placeholder` — the demo line an empty box shows while it is open (text-edit-in-place D5, D6); never written.
    let placeholder: String

    /// Proof sizes [short, medium, long], already in 440 units.
    private let sizes: [CGFloat]
    /// Proof `align` [short, medium, long] as wire values.
    private let alignments: [String]
    /// §4 `textCase` per tier [short, medium, long] (member-preview D11).
    private let textCases: [TextCase]
    /// §4 `lineHeight` per tier [short, medium, long] (member-preview D11).
    private let lineHeights: [CGFloat]
    /// §4 `lineArt` as the entry's data (member-preview D11; theme-artwork D4, D5, D7): the default drawing, or nil.
    let defaultDrawing: DesignCatalogue.Drawing?

    /// §4 `size(_:)` — the tier's size, 440 units.
    func size(_ tier: Tier) -> CGFloat {
        sizes[Self.index(tier)]
    }

    /// §4 `alignment(_:)` — `"center"` or `"left"` (wire value).
    func alignment(_ tier: Tier) -> String {
        alignments[Self.index(tier)]
    }

    /// §4 `lineHeight(_:)` — per-tier data (member-preview D11); the built-in themes hold 1.18 / 1.35 / 1.35 (D13).
    func lineHeight(_ tier: Tier) -> CGFloat {
        lineHeights[Self.index(tier)]
    }

    /// §4 `textCase(_:)` — per-tier data (member-preview D11); built-in, Sunday caps and Citrus lowercase on the
    /// short tier only (D13).
    func textCase(_ tier: Tier) -> TextCase {
        textCases[Self.index(tier)]
    }

    /// §4 `tintWashOpacity` — the colourised themes' wash (D14).
    static let tintWashOpacity: Double = 0.80

    /// §2 Units: a proof value (393 wide) in canvas units (440 wide).
    static func wu(_ proof: CGFloat) -> CGFloat { proof * 440 / 393 }

    /// §4 `named(_:)` — nil for an id outside `catalogue`, `blank` included (D1, D6, D10).
    static func named(_ id: String) -> TextTheme? {
        catalogue.first { $0.id == id }
    }

    /// member-preview D11: the theme `id` in a served (or the built-in) catalogue; nil for an id it does not hold,
    /// `blank` included. An entry carrying a value this build cannot draw still answers — without that element.
    /// lesson-theme-picker D17: its own list first, then the lesson-only text list (never the Bible one — text and
    /// Bible share `lt-` ids).
    static func named(_ id: String, in designs: DesignCatalogue) -> TextTheme? {
        (designs.textThemes.first { $0.id == id } ?? designs.lessonTextThemes.first { $0.id == id })
            .map(TextTheme.init(entry:))
    }

    private static func index(_ tier: Tier) -> Int {
        switch tier {
        case .short: return 0
        case .medium: return 1
        case .long: return 2
        }
    }
}

// MARK: - §2 recipe

extension TextTheme {
    /// One catalogue row in proof units (§2a–2b): sizes S/M/L, align as "CLL" / "LLL", `pad` the
    /// proof's left padding where it sets one.
    private init(
        _ id: String, _ name: String, font: String, weight: Int, italic: Bool = false,
        ink: String, accent: String, sizes: [CGFloat], align: String, pad: CGFloat? = nil,
        background: Background, decorations: [Decoration] = [], textCase: [TextCase] = [.none, .none, .none],
        art: String? = nil
    ) {
        self.id = id
        self.name = name
        self.font = font
        // §1 deviation 1 (D9): 600 and 800 are stored as 700.
        self.weight = weight == 600 || weight == 800 ? 700 : weight
        self.italic = italic
        self.ink = ink
        self.accent = accent
        self.sizes = sizes.map(Self.wu)
        self.alignments = align.map { $0 == "C" ? "center" : "left" }
        self.background = background
        self.decorations = decorations
        // text-edit-in-place D6: the design proof's short-tier demo line, shared by every theme.
        self.placeholder = Self.demoLine
        self.zone = Self.zone(pad: pad, decorations: decorations)
        // §2 panelInset: wu(22) for Slate, Index card and Glass card — the themes with a panel.
        let hasPanel = decorations.contains { if case .panel = $0 { return true } else { return false } }
        self.panelInset = hasPanel ? Self.wu(22) : 0
        // §2 (D13) as data (member-preview D11): no built-in theme overrides the line height.
        self.textCases = textCase
        self.lineHeights = Self.builtInLineHeights
        self.defaultDrawing = art.flatMap { Self.builtInArt($0, accent: accent) }
    }

    /// FLAGGED LITERAL — C-175 §2 (D13): 1.18 for `.short`, 1.35 for `.medium` and `.long`; also the decoder's
    /// fallback for a missing or unreadable per-tier value (member-preview D11).
    private static let builtInLineHeights: [CGFloat] = [1.18, 1.35, 1.35]

    /// FLAGGED LITERAL — the design proof's short-tier demo line (text-edit-in-place D6), no token.
    private static let demoLine = "Are you walking with God, or just walking near Him?"

    /// §2 Zone (D5), applied in order in proof units, then × k; the bottom edge is
    /// `956 − bottomInset × k` (§1 deviation 4).
    private static func zone(pad: CGFloat?, decorations: [Decoration]) -> CGRect {
        var top: CGFloat = 118
        var bottomInset: CGFloat = 112
        var left: CGFloat = pad ?? 28
        var right: CGFloat = 28
        for decoration in decorations {
            switch decoration {
            case .split: top = 852 * 0.42 + 30
            case .arch: top = 384
            default: break
            }
        }
        for decoration in decorations {
            switch decoration {
            case .rule, .tab:
                top = max(top, 140)
            case .cross:
                top = max(top, 160)
            case .frame, .corners:
                top = max(top, 126)
                bottomInset = 126
                left = max(left, 40)
                right = 40
            default:
                break
            }
        }
        let minY = wu(top)
        let maxY = 956 - wu(bottomInset)
        return CGRect(x: wu(left), y: minY, width: wu(393 - left - right), height: maxY - minY)
    }
}

// MARK: - §2a–2b catalogue

extension TextTheme {
    /// §4 `catalogue` — the 24 themes in the proof's order; Blank slate is not a theme (D6).
    /// FLAGGED LITERAL — C-175 §2a–2b: every value below, no token.
    static let catalogue: [TextTheme] = [
        // §2a Solid (1–12)
        TextTheme("paper", "Paper", font: "serif", weight: 600, ink: "#2A2620", accent: "#B5442C",
                  sizes: [32, 21, 17], align: "CLL", background: .solid("#F4EFE3"), decorations: [.rule]),
        TextTheme("midnight", "Midnight", font: "display", weight: 700, ink: "#E9ECF5", accent: "#7C9CFF",
                  sizes: [34, 22, 17], align: "LLL", background: .solid("#0F1424"), decorations: [.side]),
        TextTheme("sage", "Sage", font: "classic", weight: 600, italic: true, ink: "#1F3326", accent: "#6F8F72",
                  sizes: [36, 23, 17], align: "CLL", background: .solid("#DFE7DC"), decorations: [.frame]),
        TextTheme("citrus", "Citrus", font: "display", weight: 800, ink: "#1A1712", accent: "#1A1712",
                  sizes: [44, 24, 17], align: "LLL", background: .solid("#FFD84D"), decorations: [.dots],
                  textCase: [.lower, .none, .none]),
        TextTheme("coral", "Coral", font: "display", weight: 700, ink: "#FFFFFF", accent: "#FFE3D6",
                  sizes: [36, 22, 17], align: "CLL", background: .solid("#FF7A5C"), decorations: [.ring], art: "ring"),
        TextTheme("notebook", "Notebook", font: "mono", weight: 700, ink: "#1F2A44", accent: "#C0392B",
                  sizes: [28, 19, 16], align: "LLL", pad: 44, background: .solid("#F4EFE3"), decorations: [.ruled]),
        TextTheme("chalkboard", "Chalkboard", font: "mono", weight: 400, ink: "#F1F1E8", accent: "#E8D9A8",
                  sizes: [30, 20, 16], align: "CLL", background: .solid("#23302B"), decorations: [.rule]),
        TextTheme("blush", "Blush", font: "classic", weight: 600, ink: "#5A1A2C", accent: "#5A1A2C",
                  sizes: [34, 22, 17], align: "CLL", background: .solid("#F6DCD6"), decorations: [.quote], art: "quote"),
        TextTheme("slate", "Slate", font: "sans", weight: 600, ink: "#FFFFFF", accent: "#9FB4FF",
                  sizes: [30, 20, 16], align: "LLL", background: .solid("#2B3038"),
                  decorations: [.panel(color: "#363C46", opacity: 1, topBorder: false)]),
        TextTheme("gallery", "Gallery", font: "serif", weight: 400, ink: "#111111", accent: "#111111",
                  sizes: [32, 21, 17], align: "CLL", background: .solid("#FFFFFF"), decorations: [.frame]),
        TextTheme("sunday", "Sunday", font: "display", weight: 800, ink: "#FFFFFF", accent: "#FFD23F",
                  sizes: [34, 21, 16], align: "LLL", background: .solid("#1D2A6B"), decorations: [.tab],
                  textCase: [.upper, .none, .none]),
        TextTheme("indexcard", "Index card", font: "mono", weight: 400, ink: "#1F2A44", accent: "#D64545",
                  sizes: [26, 18, 15], align: "LLL", background: .solid("#D9E2EC"),
                  decorations: [.panel(color: "#FFFFFF", opacity: 1, topBorder: true)]),
        // §2b Photo, shape, colourised, gradient (13–24)
        TextTheme("summit", "Summit", font: "display", weight: 700, ink: "#FFFFFF", accent: "#FFFFFF",
                  sizes: [36, 22, 17], align: "CLL", background: .photo(stockID: "ridge", washOpacity: 0.45)),
        TextTheme("nightwatch", "Night watch", font: "serif", weight: 400, ink: "#FFFFFF", accent: "#FFFFFF",
                  sizes: [32, 21, 17], align: "CLL", background: .photo(stockID: "milkyway", washOpacity: 0.50),
                  decorations: [.corners]),
        TextTheme("stillwater", "Stillwater", font: "classic", weight: 600, italic: true, ink: "#FFFFFF",
                  accent: "#CFE0FF", sizes: [36, 23, 17], align: "CLL",
                  background: .photo(stockID: "lake", washOpacity: 0.55)),
        TextTheme("glass", "Glass card", font: "sans", weight: 600, ink: "#1A1D29", accent: "#3B5BDB",
                  sizes: [28, 19, 15], align: "LLL", background: .photo(stockID: "river", washOpacity: 0.10),
                  decorations: [.panel(color: "#FFFFFF", opacity: 0.88, topBorder: false)]),
        TextTheme("meadow", "Meadow", font: "serif", weight: 600, ink: "#F3EAD6", accent: "#C9A96A",
                  sizes: [28, 19, 15], align: "LLL", background: .photo(stockID: "ridge", washOpacity: nil),
                  decorations: [.split(color: "#13261A")]),
        TextTheme("window", "Window", font: "classic", weight: 600, ink: "#2A2620", accent: "#8A6D3B",
                  sizes: [28, 18, 15], align: "CLL", background: .window(color: "#EFE7DA", stockID: "lake"),
                  decorations: [.arch]),
        TextTheme("violethour", "Violet hour", font: "display", weight: 700, ink: "#FFFFFF", accent: "#D9D2FF",
                  sizes: [36, 22, 17], align: "CLL", background: .tint(stockID: "ridge", washColor: "#34228C"),
                  decorations: [.rule]),
        TextTheme("deepteal", "Deep teal", font: "serif", weight: 600, ink: "#FFFFFF", accent: "#FFCF8B",
                  sizes: [34, 22, 17], align: "CLL", background: .tint(stockID: "lake", washColor: "#0A4654"),
                  decorations: [.ring], art: "ring"),
        TextTheme("wine", "Wine", font: "classic", weight: 600, italic: true, ink: "#FFFFFF", accent: "#D9B26F",
                  sizes: [36, 23, 17], align: "CLL", background: .tint(stockID: "milkyway", washColor: "#5C162C"),
                  decorations: [.quote], art: "quote"),
        TextTheme("forest", "Forest", font: "serif", weight: 600, ink: "#FFFFFF", accent: "#E8D9A8",
                  sizes: [34, 22, 17], align: "CLL", background: .tint(stockID: "river", washColor: "#16402C"),
                  decorations: [.cross], art: "plaincross"),
        TextTheme("dawn", "Dawn", font: "display", weight: 700, ink: "#3A1420", accent: "#3A1420",
                  sizes: [36, 22, 17], align: "CLL",
                  background: .gradient(base: "#FDA4AF", blobs: [
                      GradientBlob(x: 0.35, y: 0.15, r: 1.00, color: "#FFD6A5"),
                      GradientBlob(x: 0.55, y: 1.19, r: 0.90, color: "#FDA4AF"),
                      GradientBlob(x: 0.65, y: 2.17, r: 1.00, color: "#C084FC")
                  ])),
        TextTheme("aurora", "Aurora", font: "sans", weight: 600, ink: "#FFFFFF", accent: "#A7F3D0",
                  sizes: [32, 21, 16], align: "LLL",
                  background: .gradient(base: "#0B1026", blobs: [
                      GradientBlob(x: 0.20, y: 0.43, r: 0.86, color: "#2DD4BF"),
                      GradientBlob(x: 0.85, y: 1.52, r: 0.87, color: "#7C3AED")
                  ]),
                  decorations: [.side])
    ]
}

// MARK: - Data (member-preview D11)

extension TextTheme {
    /// member-preview D11: a catalogue entry (served, or `DesignCatalogue.builtIn`) as a theme. A decoration kind,
    /// background kind or line-art key this build cannot draw is left out (the page draws its stored styles
    /// without it); a missing or unknown per-tier value is the built-in default for that tier.
    init(entry: DesignCatalogue.TextThemeEntry) {
        self.init(
            id: entry.id, name: entry.name, font: entry.font, weight: entry.weight, italic: entry.italic,
            ink: entry.ink, accent: entry.accent, sizes: entry.sizes, alignments: entry.alignments, zone: entry.zone,
            panelInset: entry.panelInset, background: entry.background, decorations: entry.decorations,
            textCase: entry.textCase, lineHeight: entry.lineHeight, lineArt: entry.lineArt)
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, font, weight, italic, ink, accent, sizes, alignments, zone, panelInset, background
        case decorations, textCase, lineHeight, lineArt
    }

    /// §4 `TextTheme: Decodable` — a `DesignCatalogue.TextThemeEntry`-shaped object. A per-tier key takes the
    /// three-tier list or one value for every tier; any key may be missing (the entry's `id` may not).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func value<T: Decodable>(_ key: CodingKeys) -> T? { try? c.decode(T.self, forKey: key) }
        func tiers<T: Decodable>(_ key: CodingKeys) -> [T]? {
            if let list = try? c.decode([T].self, forKey: key) { return list }
            return (try? c.decode(T.self, forKey: key)).map { [$0, $0, $0] }
        }
        let id = try c.decode(String.self, forKey: .id)
        self.init(
            id: id, name: value(.name) ?? id, font: value(.font), weight: value(.weight), italic: value(.italic),
            ink: value(.ink), accent: value(.accent), sizes: tiers(.sizes), alignments: tiers(.alignments),
            zone: value(.zone), panelInset: value(.panelInset), background: value(.background),
            decorations: value(.decorations) ?? [], textCase: tiers(.textCase), lineHeight: tiers(.lineHeight),
            lineArt: value(.lineArt))
    }

    /// FLAGGED LITERALS — member-preview D11: a served entry carries every key; for one it leaves out, the decoder
    /// draws Blank slate's look (bible-themes D5: serif 400, 18, `#111111` on white, left).
    private enum Fallback {
        static let font = "serif"
        static let weight = 400
        static let ink = "#111111"
        static let size: Double = 18
        static let alignment = "left"
        static let ground = "#FFFFFF"
    }

    // swiftlint:disable:next function_parameter_count
    private init(
        id: String, name: String, font: String?, weight: Int?, italic: Bool?, ink: String?, accent: String?,
        sizes: [Double]?, alignments: [String]?, zone: DesignCatalogue.Zone?, panelInset: Double?,
        background: DesignCatalogue.TextBackground?, decorations: [DesignCatalogue.Decoration],
        textCase: [String]?, lineHeight: [Double]?, lineArt: DesignCatalogue.Drawing?
    ) {
        func tier<T>(_ list: [T]?, _ index: Int) -> T? {
            guard let list, list.indices.contains(index) else { return nil }
            return list[index]
        }
        let ink = ink ?? Fallback.ink
        let drawn = decorations.compactMap(Self.decoration)
        self.id = id
        self.name = name
        self.font = font ?? Fallback.font
        let weight = weight ?? Fallback.weight
        // §1 deviation 1 (D9): 600 and 800 are stored as 700.
        self.weight = weight == 600 || weight == 800 ? 700 : weight
        self.italic = italic ?? false
        self.ink = ink
        self.accent = accent ?? ink
        self.sizes = (0..<3).map { CGFloat(tier(sizes, $0) ?? Fallback.size) }
        self.alignments = (0..<3).map { tier(alignments, $0) ?? Fallback.alignment }
        self.background = background.map(Self.background) ?? .solid(Fallback.ground)
        self.decorations = drawn
        self.placeholder = Self.demoLine
        self.zone = zone.map { CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height) }
            ?? Self.zone(pad: nil, decorations: drawn)
        let hasPanel = drawn.contains { if case .panel = $0 { return true } else { return false } }
        self.panelInset = panelInset.map { CGFloat($0) } ?? (hasPanel ? Self.wu(22) : 0)
        self.textCases = (0..<3).map { tier(textCase, $0).flatMap(TextCase.init(rawValue:)) ?? .none }
        self.lineHeights = (0..<3).map { index in
            tier(lineHeight, index).map { CGFloat($0) }.flatMap { $0 > 0 ? $0 : nil } ?? Self.builtInLineHeights[index]
        }
        self.defaultDrawing = DesignCatalogue.Known.drawable(lineArt) ? lineArt : nil
    }

    /// An entry's decoration; nil for a kind this build cannot draw (D11).
    private static func decoration(_ entry: DesignCatalogue.Decoration) -> Decoration? {
        switch entry.kind {
        case "rule": return .rule
        case "side": return .side
        case "frame": return .frame
        case "quote": return .quote
        case "ring": return .ring
        case "dots": return .dots
        case "ruled": return .ruled
        case "corners": return .corners
        case "cross": return .cross
        case "tab": return .tab
        case "arch": return .arch
        case "panel":
            guard let color = entry.color else { return nil }
            return .panel(color: color, opacity: entry.opacity ?? 1, topBorder: entry.topBorder ?? false)
        case "split":
            return entry.color.map { .split(color: $0) }
        default: return nil
        }
    }

    /// An entry's background; a kind this build cannot draw, or one missing what it needs, is its colour (else
    /// Blank slate's white) without the element it cannot draw (D11).
    private static func background(_ entry: DesignCatalogue.TextBackground) -> Background {
        let plain = Background.solid(entry.color ?? entry.base ?? Fallback.ground)
        switch entry.kind {
        case "solid":
            return plain
        case "photo":
            return entry.stockId.map { .photo(stockID: $0, washOpacity: entry.washOpacity) } ?? plain
        case "tint":
            guard let stock = entry.stockId, let wash = entry.washColor else { return plain }
            return .tint(stockID: stock, washColor: wash)
        case "gradient":
            guard let base = entry.base else { return plain }
            return .gradient(base: base, blobs: (entry.blobs ?? []).map {
                GradientBlob(x: $0.x, y: $0.y, r: $0.r, color: $0.color)
            })
        case "window":
            guard let color = entry.color, let stock = entry.stockId else { return plain }
            return .window(color: color, stockID: stock)
        default:
            return plain
        }
    }
}

// MARK: - The default drawing (theme-artwork D4, D5, D7)

extension TextTheme {
    /// theme-artwork D4, D5, D7: the line-art drawing this theme draws while a page's `content.lineArt` is
    /// absent — its ring, cross or quote mark, which C-176 no longer paints (the decoration stays in
    /// `decorations`, because it sets the text zone, F8). Read from the entry's `lineArt` data (member-preview
    /// D11): nil when the entry has none or its key is one this build cannot draw.
    var lineArt: (artKey: String, item: LineArtLayer.Item)? {
        defaultDrawing.map { ($0.artKey, $0.item) }
    }

    /// The built-in themes' default drawings (theme-artwork D7) as data: a `LineArtLibrary` copy in the box that
    /// puts its line where the painted shape's was, in the theme's accent.
    private static func builtInArt(_ key: String, accent: String) -> DesignCatalogue.Drawing? {
        let art: (centre: CGPoint, width: CGFloat, opacity: Double?)
        switch key {
        case "ring":
            // FLAGGED LITERALS — theme-artwork D7: the ⌀300 ring at left 233, top 60 (proof), stroked inside, at 0.6.
            art = (CGPoint(x: 428.80, y: 235.11), 353.66, 0.6)
        case "plaincross":
            // FLAGGED LITERALS — theme-artwork D7, F22: the 28 × 42 cross centred, top 104 (proof), on a square box.
            art = (CGPoint(x: 220.00, y: 139.95), 47.47, nil)
        case "quote":
            // FLAGGED LITERAL — theme-artwork D7: the quote mark at 0.22, laid over the glyph today's painter set.
            let box = LineArtLibrary.quoteBox(textTop: Self.quoteTextTop)
            art = (box.centre, box.width, 0.22)
        default:
            return nil
        }
        guard let item = LineArtLibrary.item(key: key, centre: art.centre, width: art.width, color: accent,
                                             strokeOpacity: art.opacity) else { return nil }
        return DesignCatalogue.Drawing(artKey: key, item: item)
    }

    /// The top of the quote mark's text where C-176 painted it before theme-artwork: `wu(70)` plus the inset a
    /// CSS line-height of 1 adds — the glyph's ascent + descent centred in a box `wu(200)` tall (F13).
    private static var quoteTextTop: CGFloat {
        let size = wu(200)
        let metrics = CanvasTextObject.Font.classic.uiFont(weight: .bold, size: size)
        return wu(70) + (size - (metrics.ascender - metrics.descender)) / 2
    }
}
