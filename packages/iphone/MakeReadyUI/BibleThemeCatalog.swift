//
//  BibleThemeCatalog.swift
//  bible-themes D1, D2, D4, D5, D7 — the 25 Bible themes, in the proof's order.
//
//  Every value is drawn from design-proof.html §Bible themes (`bibleThemes` / `blankBible`), with the
//  proof's defaults (`T()` / `B()`): weight 500, line height 1.35, align centre · left · left. The app
//  owns this list (D7): the server stores only the id, so adding a theme is app-only.
//

import CoreGraphics
import Foundation

struct BibleTheme: Equatable, Identifiable {
    /// A theme's page background; `stock` names an app photo, `wash` is the black overlay's opacity.
    enum Background: Equatable {
        case solid(String)
        case photo(stock: String, wash: Double)
        /// A photo under a colour wash; `rgb` is the proof's `"r,g,b"` (drawn at 0.8 opacity).
        case tint(stock: String, rgb: String)
        /// A CSS gradient string, as the proof draws it.
        case gradient(String)
    }

    let id: String
    let name: String
    let family: String
    let background: Background
    let ink: String
    let accent: String
    let font: String
    var weight = 500
    /// The scripture size at short · medium · long.
    let sizes: [Double]
    /// The scripture alignment at short · medium · long.
    var align = ["center", "left", "left"]
    let verse: FlowThemeStyle.VerseStyle
    let cite: FlowThemeStyle.CitePlacement
    var citeFont = "sans"
    /// The proof's `citeCase` ≠ `none`: the citation drawn uppercase and tracked.
    var citeSmallCaps = true
    var italic = false
    var dropCap = false
    var decorations: [String] = []
    /// The `.badge` citation's text colour; nil = derived from the background (proof `citeHTML`).
    var badgeInk: String?
    var panel: String?
    var split: String?
    var band: String?
    /// The page's side padding in 440-wide units; nil = 28 (proof `zoneStyle`).
    var pad: Double?
    var lineHeight = 1.35
    var panelTop = false
    /// Blank slate: today's page, no theme drawing (D5).
    var isBlank = false
}

enum BibleThemeCatalog {
    /// Blank slate first, then the 24, in the proof's order (D1).
    static let all: [BibleTheme] = [blank] + themes

    /// nil for an id this build does not know (D7).
    static func theme(id: String) -> BibleTheme? {
        all.first { $0.id == id }
    }

    /// D5: serif 18 `#111111` on white, the reference below in sans 14.
    private static let blank = BibleTheme(
        id: "blank", name: "Blank slate", family: "No styles",
        background: .solid("#FFFFFF"), ink: "#111111", accent: "#111111", font: "serif", weight: 400,
        sizes: [18, 18, 18], align: ["left", "left", "left"], verse: .plain, cite: .bottom,
        citeSmallCaps: false, isBlank: true)

    // swiftlint:disable function_body_length
    private static let themes: [BibleTheme] = [
        BibleTheme(
            id: "parchment",
            name: "Parchment",
            family: "Solid",
            background: .solid("#F4EFE3"),
            ink: "#2A2620",
            accent: "#B5442C",
            font: "serif",
            weight: 400,
            sizes: [30, 20, 17],
            verse: .lines,
            cite: .top
        ),
        BibleTheme(
            id: "psalter",
            name: "Psalter",
            family: "Solid",
            background: .solid("#FFFFFF"),
            ink: "#1B1A17",
            accent: "#8A6D3B",
            font: "classic",
            weight: 400,
            sizes: [32, 21, 17],
            verse: .margin,
            cite: .top,
            decorations: ["rule"]
        ),
        BibleTheme(
            id: "redletter",
            name: "Red letter",
            family: "Solid",
            background: .solid("#FBF8F1"),
            ink: "#1B1A17",
            accent: "#B91C1C",
            font: "serif",
            weight: 400,
            sizes: [30, 20, 17],
            verse: .superscript,
            cite: .bottom
        ),
        BibleTheme(
            id: "chapel",
            name: "Chapel",
            family: "Solid",
            background: .solid("#1F3B2F"),
            ink: "#F3EAD6",
            accent: "#C9A96A",
            font: "classic",
            weight: 400,
            sizes: [32, 21, 17],
            verse: .margin,
            cite: .top,
            italic: true,
            decorations: ["frame"]
        ),
        BibleTheme(
            id: "lamp",
            name: "Lamp",
            family: "Solid",
            background: .solid("#0F1424"),
            ink: "#F3E9D2",
            accent: "#E7B75F",
            font: "serif",
            weight: 400,
            sizes: [30, 20, 17],
            verse: .superscript,
            cite: .bottom,
            decorations: ["quote"]
        ),
        BibleTheme(
            id: "stone",
            name: "Stone",
            family: "Solid",
            background: .solid("#E4E2DC"),
            ink: "#2B2B2B",
            accent: "#2B2B2B",
            font: "sans",
            sizes: [28, 19, 16],
            align: ["left", "left", "left"],
            verse: .lines,
            cite: .top,
            decorations: ["side"]
        ),
        BibleTheme(
            id: "indigo",
            name: "Indigo",
            family: "Solid",
            background: .solid("#221D4F"),
            ink: "#FFFFFF",
            accent: "#FF9F7A",
            font: "display",
            weight: 600,
            sizes: [30, 19, 16],
            align: ["left", "left", "left"],
            verse: .lines,
            cite: .top,
            decorations: ["numeral"]
        ),
        BibleTheme(
            id: "monostudy",
            name: "Mono study",
            family: "Solid",
            background: .solid("#F4EFE3"),
            ink: "#1F2A44",
            accent: "#C0392B",
            font: "mono",
            weight: 400,
            sizes: [24, 17, 15],
            align: ["left", "left", "left"],
            verse: .lines,
            cite: .top,
            citeFont: "mono",
            decorations: ["ruled"],
            pad: 44
        ),
        BibleTheme(
            id: "highlighter",
            name: "Highlighter",
            family: "Solid",
            background: .solid("#FFFFFF"),
            ink: "#16181D",
            accent: "#FFE066",
            font: "sans",
            sizes: [28, 19, 16],
            align: ["left", "left", "left"],
            verse: .pill,
            cite: .badge
        ),
        BibleTheme(
            id: "blueprint",
            name: "Blueprint",
            family: "Solid",
            background: .solid("#12355B"),
            ink: "#EAF2FF",
            accent: "#7FB8FF",
            font: "mono",
            weight: 400,
            sizes: [24, 17, 15],
            align: ["left", "left", "left"],
            verse: .lines,
            cite: .top,
            citeFont: "mono",
            decorations: ["dots"]
        ),
        BibleTheme(
            id: "editorial",
            name: "Editorial",
            family: "Solid",
            background: .solid("#FFFFFF"),
            ink: "#111111",
            accent: "#111111",
            font: "classic",
            weight: 400,
            sizes: [30, 20, 17],
            align: ["left", "left", "left"],
            verse: .superscript,
            cite: .top,
            dropCap: true
        ),
        BibleTheme(
            id: "ember",
            name: "Ember",
            family: "Solid",
            background: .solid("#2A1410"),
            ink: "#FFD9B8",
            accent: "#FF8A4C",
            font: "serif",
            weight: 400,
            sizes: [30, 20, 17],
            verse: .lines,
            cite: .top,
            decorations: ["rule"]
        ),
        BibleTheme(
            id: "sky",
            name: "Sky",
            family: "Solid",
            background: .solid("#DCECF7"),
            ink: "#14324A",
            accent: "#14324A",
            font: "sans",
            sizes: [28, 19, 16],
            align: ["left", "left", "left"],
            verse: .superscript,
            cite: .badge,
            badgeInk: "#DCECF7"
        ),
        BibleTheme(
            id: "scroll",
            name: "Scroll",
            family: "Solid",
            background: .solid("#F4EFE3"),
            ink: "#2A2620",
            accent: "#6B2D1F",
            font: "serif",
            weight: 400,
            sizes: [30, 20, 17],
            verse: .superscript,
            cite: .band,
            band: "#6B2D1F"
        ),
        BibleTheme(
            id: "nightpsalm",
            name: "Night psalm",
            family: "Full photo",
            background: .photo(stock: "milkyway", wash: 0.55),
            ink: "#FFFFFF",
            accent: "#FFFFFF",
            font: "serif",
            weight: 400,
            sizes: [30, 20, 17],
            verse: .superscript,
            cite: .badge
        ),
        BibleTheme(
            id: "stillwaters",
            name: "Still waters",
            family: "Full photo",
            background: .photo(stock: "lake", wash: 0.55),
            ink: "#FFFFFF",
            accent: "#CFE0FF",
            font: "classic",
            weight: 400,
            sizes: [32, 21, 17],
            verse: .margin,
            cite: .bottom,
            italic: true
        ),
        BibleTheme(
            id: "hillside",
            name: "Hillside",
            family: "Photo with a shape",
            background: .photo(stock: "ridge", wash: 0.05),
            ink: "#1A1D29",
            accent: "#2F6B3A",
            font: "serif",
            weight: 400,
            sizes: [26, 18, 15],
            align: ["left", "left", "left"],
            verse: .superscript,
            cite: .top,
            panel: "#FFFFFFE6"
        ),
        BibleTheme(
            id: "summitpanel",
            name: "Summit panel",
            family: "Photo with a shape",
            background: .photo(stock: "river", wash: 0),
            ink: "#F3EAD6",
            accent: "#C9A96A",
            font: "serif",
            weight: 400,
            sizes: [26, 18, 15],
            align: ["left", "left", "left"],
            verse: .lines,
            cite: .top,
            split: "#13261A"
        ),
        BibleTheme(
            id: "tintviolet",
            name: "Violet",
            family: "Colourised",
            background: .tint(stock: "ridge", rgb: "52,34,140"),
            ink: "#FFFFFF",
            accent: "#D9D2FF",
            font: "display",
            weight: 600,
            sizes: [30, 19, 16],
            verse: .lines,
            cite: .top
        ),
        BibleTheme(
            id: "tintteal",
            name: "Teal",
            family: "Colourised",
            background: .tint(stock: "lake", rgb: "10,70,84"),
            ink: "#FFFFFF",
            accent: "#FFCF8B",
            font: "serif",
            weight: 400,
            sizes: [30, 20, 17],
            verse: .superscript,
            cite: .top,
            decorations: ["ring"]
        ),
        BibleTheme(
            id: "tintwine",
            name: "Wine",
            family: "Colourised",
            background: .tint(stock: "milkyway", rgb: "92,22,44"),
            ink: "#FFFFFF",
            accent: "#D9B26F",
            font: "classic",
            weight: 400,
            sizes: [32, 21, 17],
            verse: .margin,
            cite: .top,
            italic: true
        ),
        BibleTheme(
            id: "tintforest",
            name: "Forest",
            family: "Colourised",
            background: .tint(stock: "river", rgb: "22,64,44"),
            ink: "#FFFFFF",
            accent: "#E8D9A8",
            font: "serif",
            weight: 400,
            sizes: [30, 20, 17],
            verse: .superscript,
            cite: .bottom,
            decorations: ["cross"]
        ),
        BibleTheme(
            id: "morning",
            name: "Morning",
            family: "Gradient",
            background: .gradient("linear-gradient(170deg,#FFF1D6 0%,#FFD6C2 60%,#F9B4C8 100%)"),
            ink: "#3A1420",
            accent: "#A13A4F",
            font: "serif",
            weight: 400,
            sizes: [30, 20, 17],
            verse: .lines,
            cite: .top
        ),
        BibleTheme(
            id: "minimal",
            name: "Minimal",
            family: "Gradient",
            background: .gradient("linear-gradient(180deg,#FFFFFF,#F1F3F7)"),
            ink: "#1A1D29",
            accent: "#8A90A6",
            font: "sans",
            weight: 400,
            sizes: [28, 19, 16],
            align: ["left", "left", "left"],
            verse: .none,
            cite: .bottom,
            citeSmallCaps: false
        )
    ]
    // swiftlint:enable function_body_length
}

// MARK: - The default drawing (theme-artwork D4, D5, D7)

extension BibleTheme {
    /// theme-artwork D4, D5, D7: the line-art drawing this theme draws while a page's `content.lineArt` is absent — Teal
    /// tint's ring, Forest tint's cross, Lamp's quote mark, which `FlowThemeLayers` no longer paints (the strings stay in
    /// `decorations`: a `cross` still starts the text zone at 160, F8). A `LineArtLibrary` copy in the box that puts its
    /// line where the painted shape's was, in the flow content's space, in the theme's accent. Nil for every other theme.
    var lineArt: (artKey: String, item: LineArtLayer.Item)? {
        let art: (key: String, centre: CGPoint, width: CGFloat, opacity: Double?)
        switch id {
        case "tintteal":
            // theme-artwork D7: the ⌀300 ring at left 233, top 60 (proof), stroked inside, at 0.6 — as on a text page.
            art = ("ring", CGPoint(x: 428.80, y: 235.11), 353.66, 0.6)
        case "tintforest":
            // theme-artwork D7, F22: the 28 × 42 cross centred, top 104 (proof), on a square box.
            art = ("plaincross", CGPoint(x: 220.00, y: 139.95), 47.47, nil)
        case "lamp":
            // theme-artwork D7: the quote mark at 0.22. A Bible page set it at wu(70) with no line-box inset, so it sits
            // higher than a text page's.
            let box = LineArtLibrary.quoteBox(textTop: TextTheme.wu(70))
            art = ("quote", box.centre, box.width, 0.22)
        default:
            return nil
        }
        guard let item = LineArtLibrary.item(key: art.key, centre: art.centre, width: art.width, color: accent,
                                             strokeOpacity: art.opacity) else { return nil }
        return (art.key, item)
    }
}
