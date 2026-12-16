//
//  TextTheme.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-175-texttheme in d2m (§2 recipe, §2a–2b catalogue, §4 interface).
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
struct TextTheme: Equatable, Identifiable {
    /// §4 `Tier` — chosen by the app from the page's characters (D4, D17).
    enum Tier: String, CaseIterable {
        case short, medium, long
    }

    /// §4 `TextCase` — drawn from the id, never stored (D13).
    enum TextCase: Equatable {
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

    /// §4 `size(_:)` — the tier's size, 440 units.
    func size(_ tier: Tier) -> CGFloat {
        sizes[Self.index(tier)]
    }

    /// §4 `alignment(_:)` — `"center"` or `"left"` (wire value).
    func alignment(_ tier: Tier) -> String {
        alignments[Self.index(tier)]
    }

    /// §2: 1.18 for `.short`, 1.35 for `.medium` and `.long`; no theme overrides it (D13).
    func lineHeight(_ tier: Tier) -> CGFloat {
        tier == .short ? 1.18 : 1.35
    }

    /// §2 (D13): Sunday caps and Citrus lowercase on the short tier only.
    func textCase(_ tier: Tier) -> TextCase {
        guard tier == .short else { return .none }
        switch id {
        case "sunday": return .upper
        case "citrus": return .lower
        default: return .none
        }
    }

    /// §4 `tintWashOpacity` — the colourised themes' wash (D14).
    static let tintWashOpacity: Double = 0.80

    /// §2 Units: a proof value (393 wide) in canvas units (440 wide).
    static func wu(_ proof: CGFloat) -> CGFloat { proof * 440 / 393 }

    /// §4 `named(_:)` — nil for an id outside `catalogue`, `blank` included (D1, D6, D10).
    static func named(_ id: String) -> TextTheme? {
        catalogue.first { $0.id == id }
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
        background: Background, decorations: [Decoration] = []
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
    }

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
                  sizes: [44, 24, 17], align: "LLL", background: .solid("#FFD84D"), decorations: [.dots]),
        TextTheme("coral", "Coral", font: "display", weight: 700, ink: "#FFFFFF", accent: "#FFE3D6",
                  sizes: [36, 22, 17], align: "CLL", background: .solid("#FF7A5C"), decorations: [.ring]),
        TextTheme("notebook", "Notebook", font: "mono", weight: 700, ink: "#1F2A44", accent: "#C0392B",
                  sizes: [28, 19, 16], align: "LLL", pad: 44, background: .solid("#F4EFE3"), decorations: [.ruled]),
        TextTheme("chalkboard", "Chalkboard", font: "mono", weight: 400, ink: "#F1F1E8", accent: "#E8D9A8",
                  sizes: [30, 20, 16], align: "CLL", background: .solid("#23302B"), decorations: [.rule]),
        TextTheme("blush", "Blush", font: "classic", weight: 600, ink: "#5A1A2C", accent: "#5A1A2C",
                  sizes: [34, 22, 17], align: "CLL", background: .solid("#F6DCD6"), decorations: [.quote]),
        TextTheme("slate", "Slate", font: "sans", weight: 600, ink: "#FFFFFF", accent: "#9FB4FF",
                  sizes: [30, 20, 16], align: "LLL", background: .solid("#2B3038"),
                  decorations: [.panel(color: "#363C46", opacity: 1, topBorder: false)]),
        TextTheme("gallery", "Gallery", font: "serif", weight: 400, ink: "#111111", accent: "#111111",
                  sizes: [32, 21, 17], align: "CLL", background: .solid("#FFFFFF"), decorations: [.frame]),
        TextTheme("sunday", "Sunday", font: "display", weight: 800, ink: "#FFFFFF", accent: "#FFD23F",
                  sizes: [34, 21, 16], align: "LLL", background: .solid("#1D2A6B"), decorations: [.tab]),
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
                  decorations: [.ring]),
        TextTheme("wine", "Wine", font: "classic", weight: 600, italic: true, ink: "#FFFFFF", accent: "#D9B26F",
                  sizes: [36, 23, 17], align: "CLL", background: .tint(stockID: "milkyway", washColor: "#5C162C"),
                  decorations: [.quote]),
        TextTheme("forest", "Forest", font: "serif", weight: 600, ink: "#FFFFFF", accent: "#E8D9A8",
                  sizes: [34, 22, 17], align: "CLL", background: .tint(stockID: "river", washColor: "#16402C"),
                  decorations: [.cross]),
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

// MARK: - The default drawing (theme-artwork D4, D5, D7)

extension TextTheme {
    /// theme-artwork D4, D5, D7: the line-art drawing this theme draws while a page's `content.lineArt` is
    /// absent — its ring, cross or quote mark, which C-176 no longer paints (the decoration stays in
    /// `decorations`, because it sets the text zone, F8). A `LineArtLibrary` copy in the box that puts its
    /// line where the painted shape's was, in the theme's accent. Nil for every other theme.
    var lineArt: (artKey: String, item: LineArtLayer.Item)? {
        let art: (key: String, centre: CGPoint, width: CGFloat, opacity: Double?)
        switch id {
        case "coral", "deepteal":
            // FLAGGED LITERALS — theme-artwork D7: the ⌀300 ring at left 233, top 60 (proof), stroked inside, at 0.6.
            art = ("ring", CGPoint(x: 428.80, y: 235.11), 353.66, 0.6)
        case "forest":
            // FLAGGED LITERALS — theme-artwork D7, F22: the 28 × 42 cross centred, top 104 (proof), on a square box.
            art = ("plaincross", CGPoint(x: 220.00, y: 139.95), 47.47, nil)
        case "blush", "wine":
            // FLAGGED LITERAL — theme-artwork D7: the quote mark at 0.22, laid over the glyph today's painter set.
            let box = LineArtLibrary.quoteBox(textTop: Self.quoteTextTop)
            art = ("quote", box.centre, box.width, 0.22)
        default:
            return nil
        }
        guard let item = LineArtLibrary.item(key: art.key, centre: art.centre, width: art.width, color: accent,
                                             strokeOpacity: art.opacity) else { return nil }
        return (art.key, item)
    }

    /// The top of the quote mark's text where C-176 painted it before theme-artwork: `wu(70)` plus the inset a
    /// CSS line-height of 1 adds — the glyph's ascent + descent centred in a box `wu(200)` tall (F13).
    private static var quoteTextTop: CGFloat {
        let size = wu(200)
        let metrics = CanvasTextObject.Font.classic.uiFont(weight: .bold, size: size)
        return wu(70) + (size - (metrics.ascender - metrics.descender)) / 2
    }
}
