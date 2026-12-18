//
//  CoverPage.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-173-coverpage in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// C-173 §4 `CoverTheme` — an open design id (cover-designs D21, D22). Declared here, not in
/// C-172's file (D17). The raw value is the wire value of a cover's `content.theme`; any id is
/// accepted and kept as given, and one outside `catalogue` draws as `middle` (D22). `top` and
/// `bottom` are no longer designs — the app maps them to `numeral` and `band` when it decodes.
struct CoverTheme: RawRepresentable, Hashable {
    let rawValue: String

    /// D22: never fails — an unknown id keeps its raw value.
    init(rawValue: String) {
        self.rawValue = rawValue
    }

    // Full photo
    static let middle = CoverTheme(rawValue: "middle")
    static let center = CoverTheme(rawValue: "center")
    static let poster = CoverTheme(rawValue: "poster")
    static let viewfinder = CoverTheme(rawValue: "viewfinder")
    static let whisper = CoverTheme(rawValue: "whisper")
    // Photo with a shape
    static let band = CoverTheme(rawValue: "band")
    static let split = CoverTheme(rawValue: "split")
    static let arch = CoverTheme(rawValue: "arch")
    static let polaroid = CoverTheme(rawValue: "polaroid")
    static let porthole = CoverTheme(rawValue: "porthole")
    // Colourised
    static let tint = CoverTheme(rawValue: "tint")
    static let horizon = CoverTheme(rawValue: "horizon")
    static let halo = CoverTheme(rawValue: "halo")
    static let evergreen = CoverTheme(rawValue: "evergreen")
    // Solid
    static let frame = CoverTheme(rawValue: "frame")
    static let numeral = CoverTheme(rawValue: "numeral")
    static let stack = CoverTheme(rawValue: "stack")
    static let notebook = CoverTheme(rawValue: "notebook")
    // Line art
    static let summit = CoverTheme(rawValue: "summit")
    static let stillwaters = CoverTheme(rawValue: "stillwaters")
    static let pathway = CoverTheme(rawValue: "pathway")
    static let doorway = CoverTheme(rawValue: "doorway")
    static let vine = CoverTheme(rawValue: "vine")
    static let northstar = CoverTheme(rawValue: "northstar")
    // Line art, added by lesson-theme-picker (D21)
    static let lighthouse = CoverTheme(rawValue: "lighthouse")
    static let cairn = CoverTheme(rawValue: "cairn")
    static let shepherd = CoverTheme(rawValue: "shepherd")
    static let livingwater = CoverTheme(rawValue: "livingwater")
    static let covenant = CoverTheme(rawValue: "covenant")
    static let dove = CoverTheme(rawValue: "dove")
    static let lamp = CoverTheme(rawValue: "lamp")
    static let harvest = CoverTheme(rawValue: "harvest")
    static let cup = CoverTheme(rawValue: "cup")
    static let anchor = CoverTheme(rawValue: "anchor")

    /// §4 (D21; lesson-theme-picker D21): the 34 designs in order — the proof's family order, then
    /// the ten added line-art covers — every list of designs reads this.
    static let catalogue: [CoverTheme] = [
        .middle, .center, .poster, .viewfinder, .whisper,
        .band, .split, .arch, .polaroid, .porthole,
        .tint, .horizon, .halo, .evergreen,
        .frame, .numeral, .stack, .notebook,
        .summit, .stillwaters, .pathway, .doorway, .vine, .northstar,
        .lighthouse, .cairn, .shepherd, .livingwater, .covenant, .dove, .lamp, .harvest, .cup, .anchor
    ]
}

/// C-173 §4 `CoverDesign` — one design's recipe (cover-designs D17), public and read-only. The
/// page draws from it; the container reads it to apply a design, to reset to it, to size its tool
/// panels and to lift the page over the keyboard.
///
/// Units (D14): every size is in wu (440 wide). The 16 new designs are the design proof's values
/// (`docs/features/lesson-themes/design-proof.html` §Covers, 393 wide) × 440/393; `middle` and
/// `center` keep today's wu values.
struct CoverDesign {
    /// §2 — the five families. Raw values are the served catalogue's (member-preview D11).
    enum Family: String {
        case fullPhoto, photoShape, colourised, solid, lineArt
    }

    /// §4 — where a slot sits on the page. Raw values are the served catalogue's (member-preview D11).
    enum Anchor: String {
        case top, centre, bottom
    }

    /// §4 — how a design's own title block (`block`) is aligned. Raw values are the served catalogue's.
    enum Align: String {
        case left, center
    }

    /// §4 `SlotStyle` — one text's default look. `font` is one of C-092's five keys (D13); the
    /// weight and italic are the ones the design fixes.
    struct SlotStyle {
        var font: String
        var weight: CanvasTextObject.Weight
        var italic: Bool
        var size: CGFloat
        var color: String
        var uppercase: Bool
        var anchor: Anchor
        /// The proof's line height as C-092's ratio (1.0–2.0); nil = the face's natural leading.
        var lineHeight: CGFloat?
    }

    let family: Family
    private let eyebrow: SlotStyle
    private let title: SlotStyle
    private let subtitle: SlotStyle
    /// D5: the colourised designs' wash; nil where the design has none.
    let wash: (color: String, opacity: Double)?
    /// The starter photo (`ridge` · `river` · `lake` · `lake-wide` · `milkyway`); nil for solid.
    let starterStockId: String?
    /// The ground of a solid design.
    let solidColor: String?
    /// D20a: the colour under a shaped design's image window.
    let baseColor: String?
    /// §4 (line-art-editing D13, D14; theme-artwork D5): nil except for nineteen designs — the six
    /// line-art designs, `horizon`, `halo`, `evergreen` and the ten added covers — the library drawing the design names
    /// and a copy of it from `LineArtLibrary` in its default box, `rotation` 0, in the design's
    /// line colour. The page draws it only when the caller passes `item` as `lineArt`.
    private(set) var lineArt: (artKey: String, item: LineArtLayer.Item)?
    /// §4 `block` (lesson-theme-picker D32): the design's own title-block placement — its `top`
    /// and optional `right` inset in the proof's 393-wide cover units, and its alignment. Nil for
    /// the 24 earlier designs, which the page places from its per-id table; set for the ten added
    /// covers, whose block the page places from it and never from `anchor` or the `middle` layout.
    private(set) var block: (top: CGFloat, align: Align, right: CGFloat?)?
    /// §4 `lineArtMore` (lesson-theme-picker D33): the design's further drawings, in order, each
    /// like `lineArt`; empty but for `shepherd`. The caller passes them after `lineArt`.
    private(set) var lineArtMore: [(artKey: String, item: LineArtLayer.Item)] = []
    /// §4: the design's line colour as `#RRGGBB`; non-nil for the same nineteen designs, nil elsewhere.
    var lineColor: String? { lineArt?.item.color }

    /// §4: the slot's default look.
    func slot(_ slot: CoverPage.Slot) -> SlotStyle {
        switch slot {
        case .eyebrow: return eyebrow
        case .title: return title
        case .subtitle: return subtitle
        }
    }

    /// D14: a proof value (393 wide) in wu (440 wide).
    static func wu(_ proof: CGFloat) -> CGFloat { proof * 440 / 393 }

    /// §2 `lineArt`: the bundled drawing `key` in its default box. FLAGGED LITERALS — `x`, `y`
    /// (the box's top-left corner) and `w` (its width) are the design proof's `ART` placement on
    /// the 393-wide page, the box that lands where the design's strokes were drawn; the item
    /// carries the box centre and width in wu (line-art-editing D13, D22).
    private static func art(_ key: String, x: CGFloat, y: CGFloat, w: CGFloat,
                            color: String) -> (artKey: String, item: LineArtLayer.Item)? {
        guard let drawing = LineArtLibrary.drawings[key] else { return nil }
        let height = w * CGFloat(drawing.h / drawing.w)
        return art(key, centre: CGPoint(x: wu(x + w / 2), y: wu(y + height / 2)), width: wu(w), color: color)
    }

    /// §2 `lineArt` (theme-artwork D5, D7): the bundled drawing `key` in its default box, given in
    /// wu. FLAGGED LITERALS — `centre` and `width` are §2's defaults table for `horizon`, `halo`
    /// and `evergreen`, the box that puts the drawing's line where the painted shape's line was.
    private static func art(_ key: String, centre: CGPoint, width: CGFloat, color: String,
                            tones: [String] = []) -> (artKey: String, item: LineArtLayer.Item)? {
        guard let item = LineArtLibrary.item(key: key, centre: centre, width: width, color: color, tones: tones) else {
            return nil
        }
        return (key, item)
    }

    // swiftlint:disable function_body_length
    /// §4 `CoverDesign.of(theme)` — every value below is a FLAGGED LITERAL read from the design
    /// proof §Covers (D14; the line-art family from v7); `middle` and `center` are today's C-173 §2
    /// values. D22: an id outside the catalogue gets the `middle` recipe.
    static func of(_ theme: CoverTheme) -> CoverDesign {
        func s(_ font: String, _ weight: CanvasTextObject.Weight, _ size: CGFloat, _ color: String,
               _ anchor: Anchor, italic: Bool = false, upper: Bool = false, lh: CGFloat? = nil,
               proof: Bool = true) -> SlotStyle {
            SlotStyle(font: font, weight: weight, italic: italic, size: proof ? wu(size) : size, color: color,
                      uppercase: upper, anchor: anchor, lineHeight: lh)
        }
        let white = "#FFFFFF"
        switch theme {
        case .middle:
            return CoverDesign(
                family: .fullPhoto,
                eyebrow: s("sans", .medium, 13, white, .centre, proof: false),
                title: s("sans", .bold, 40, white, .centre, proof: false),
                subtitle: s("sans", .regular, 18, white, .centre, proof: false),
                wash: nil, starterStockId: "ridge", solidColor: nil, baseColor: nil)
        case .center:
            return CoverDesign(
                family: .fullPhoto,
                eyebrow: s("sans", .medium, 13, white, .bottom, proof: false),
                title: s("sans", .bold, 40, white, .centre, proof: false),
                subtitle: s("sans", .regular, 18, white, .centre, proof: false),
                wash: nil, starterStockId: "lake", solidColor: nil, baseColor: nil)
        case .poster:
            return CoverDesign(
                family: .fullPhoto,
                eyebrow: s("mono", .bold, 12, white, .top),
                title: s("display", .bold, 54, white, .bottom, lh: 1.0),
                subtitle: s("mono", .regular, 14, white, .bottom, lh: 1.4),
                wash: nil, starterStockId: "milkyway", solidColor: nil, baseColor: nil)
        case .viewfinder:
            return CoverDesign(
                family: .fullPhoto,
                eyebrow: s("mono", .bold, 12, white, .top),
                title: s("display", .bold, 38, white, .bottom, lh: 1.02),
                subtitle: s("mono", .regular, 14, white, .bottom),
                wash: nil, starterStockId: "river", solidColor: nil, baseColor: nil)
        case .whisper:
            return CoverDesign(
                family: .fullPhoto,
                eyebrow: s("sans", .medium, 11, white, .top),
                title: s("serif", .regular, 30, white, .top, lh: 1.15),
                subtitle: s("serif", .regular, 15, white, .bottom, italic: true),
                wash: nil, starterStockId: "lake", solidColor: nil, baseColor: nil)
        case .band:
            return CoverDesign(
                family: .photoShape,
                eyebrow: s("sans", .bold, 12, "#10131F", .top),
                title: s("display", .bold, 36, white, .bottom, upper: true, lh: 1.02),
                subtitle: s("sans", .medium, 16, "#C8D0FF", .bottom, lh: 1.35),
                wash: nil, starterStockId: "river", solidColor: nil, baseColor: nil)
        case .split:
            return CoverDesign(
                family: .photoShape,
                eyebrow: s("sans", .bold, 11, white, .centre),
                title: s("serif", .bold, 34, "#1B1A17", .bottom, lh: 1.05),
                subtitle: s("serif", .regular, 16, "#5B554A", .bottom, italic: true, lh: 1.4),
                wash: nil, starterStockId: "lake-wide", solidColor: nil, baseColor: "#F3EEE4")
        case .arch:
            return CoverDesign(
                family: .photoShape,
                eyebrow: s("sans", .bold, 11, "#8A6D3B", .bottom),
                title: s("classic", .medium, 34, "#2A2620", .bottom, lh: 1.05),
                subtitle: s("serif", .regular, 15, "#6B6357", .bottom, italic: true, lh: 1.4),
                wash: nil, starterStockId: "ridge", solidColor: nil, baseColor: "#EFE7DA")
        case .polaroid:
            return CoverDesign(
                family: .photoShape,
                eyebrow: s("classic", .medium, 14, "#6B5F50", .top, italic: true),
                title: s("display", .bold, 32, "#2A2620", .bottom, lh: 1.05),
                subtitle: s("mono", .regular, 15, "#6B6357", .bottom),
                wash: nil, starterStockId: "ridge", solidColor: nil, baseColor: "#EFE7DA")
        case .porthole:
            return CoverDesign(
                family: .photoShape,
                eyebrow: s("sans", .bold, 11, "#C9A96A", .bottom),
                title: s("classic", .medium, 36, "#F3EAD6", .bottom, lh: 1.05),
                subtitle: s("sans", .medium, 14, "#A9BFB2", .bottom),
                wash: nil, starterStockId: "milkyway", solidColor: nil, baseColor: "#163126")
        case .tint:
            return CoverDesign(
                family: .colourised,
                eyebrow: s("sans", .medium, 11, white, .centre),
                title: s("display", .bold, 42, white, .centre, upper: true, lh: 1.0),
                subtitle: s("sans", .medium, 15, "#D9D2FF", .centre),
                wash: ("#34228C", 0.80), starterStockId: "ridge", solidColor: nil, baseColor: nil)
        case .horizon:
            return CoverDesign(
                family: .colourised,
                eyebrow: s("sans", .bold, 12, "#FFCF8B", .top),
                title: s("serif", .bold, 36, white, .bottom, lh: 1.05),
                subtitle: s("serif", .regular, 16, "#CFE7E6", .bottom, italic: true),
                wash: ("#0A4654", 0.80), starterStockId: "lake", solidColor: nil, baseColor: nil,
                lineArt: art("horizon", centre: CGPoint(x: 220.00, y: 397.47), width: 413.00, color: "#FFCF8B"))
        case .halo:
            return CoverDesign(
                family: .colourised,
                eyebrow: s("sans", .bold, 12, "#D9B26F", .centre),
                title: s("classic", .medium, 46, white, .centre, italic: true, lh: 1.0),
                subtitle: s("sans", .medium, 15, "#EFD9DF", .centre, lh: 1.4),
                wash: ("#5C162C", 0.82), starterStockId: "milkyway", solidColor: nil, baseColor: nil,
                lineArt: art("rings", centre: CGPoint(x: 389.62, y: 285.50), width: 391.63, color: "#D9B26F"))
        case .evergreen:
            return CoverDesign(
                family: .colourised,
                eyebrow: s("sans", .bold, 11, "#E8D9A8", .centre),
                title: s("serif", .medium, 44, white, .centre, lh: 1.02),
                subtitle: s("serif", .regular, 16, "#CFE0D4", .centre, italic: true),
                wash: ("#16402C", 0.80), starterStockId: "river", solidColor: nil, baseColor: nil,
                lineArt: art("plaincross", centre: CGPoint(x: 220.00, y: 291.09), width: 68.83, color: "#E8D9A8"))
        case .frame:
            return CoverDesign(
                family: .solid,
                eyebrow: s("sans", .bold, 12, "#C9A96A", .top),
                title: s("classic", .medium, 44, "#F3EAD6", .centre, italic: true, lh: 1.02),
                subtitle: s("sans", .medium, 13, "#F3EAD6", .centre, upper: true, lh: 1.4),
                wash: nil, starterStockId: nil, solidColor: "#1F3B2F", baseColor: nil)
        case .numeral:
            return CoverDesign(
                family: .solid,
                eyebrow: s("display", .bold, 250, "#FF9F7A", .top),
                title: s("display", .bold, 34, white, .bottom, lh: 1.05),
                subtitle: s("mono", .regular, 15, white, .bottom, lh: 1.35),
                wash: nil, starterStockId: nil, solidColor: "#221D4F", baseColor: nil)
        case .stack:
            return CoverDesign(
                family: .solid,
                eyebrow: s("mono", .bold, 13, "#1A1712", .top),
                title: s("display", .bold, 64, "#1A1712", .bottom, lh: 1.0),
                subtitle: s("mono", .regular, 15, "#1A1712", .bottom),
                wash: nil, starterStockId: nil, solidColor: "#E9B949", baseColor: nil)
        case .notebook:
            return CoverDesign(
                family: .solid,
                eyebrow: s("mono", .bold, 14, "#C0392B", .top),
                title: s("mono", .bold, 38, "#1F2A44", .centre, lh: 1.1),
                subtitle: s("mono", .regular, 16, "#4A5878", .centre),
                wash: nil, starterStockId: nil, solidColor: "#F4EFE3", baseColor: nil)
        case .summit:
            return CoverDesign(
                family: .lineArt,
                eyebrow: s("sans", .bold, 12, "#E8D9A8", .bottom),
                title: s("serif", .medium, 40, white, .bottom, lh: 1.05),
                subtitle: s("serif", .regular, 16, "#D7E0EA", .bottom, italic: true),
                wash: ("#1C2A4A", 0.82), starterStockId: "river", solidColor: nil, baseColor: nil,
                lineArt: art("mountain", x: 13.7, y: 239.7, w: 365.7, color: "#E8D9A8"))
        case .stillwaters:
            return CoverDesign(
                family: .lineArt,
                eyebrow: s("sans", .bold, 12, "#BFE6E0", .top),
                title: s("classic", .medium, 44, white, .top, italic: true, lh: 1.02),
                subtitle: s("sans", .medium, 15, "#D5ECE9", .top),
                wash: ("#0C424A", 0.82), starterStockId: "lake", solidColor: nil, baseColor: nil,
                lineArt: art("waves", x: -11.8, y: 597.2, w: 416.6, color: "#BFE6E0"))
        case .pathway:
            return CoverDesign(
                family: .lineArt,
                eyebrow: s("sans", .bold, 12, "#B5442C", .bottom),
                title: s("display", .bold, 38, "#3B2F22", .bottom, lh: 1.05),
                subtitle: s("mono", .regular, 15, "#6B5B47", .bottom),
                wash: nil, starterStockId: nil, solidColor: "#EFE4D0", baseColor: nil,
                lineArt: art("trail", x: 188.0, y: 251.9, w: 179.1, color: "#B5442C"))
        case .doorway:
            return CoverDesign(
                family: .lineArt,
                eyebrow: s("sans", .bold, 12, "#F2C48D", .bottom),
                title: s("classic", .medium, 34, white, .bottom, lh: 1.05),
                subtitle: s("sans", .medium, 14, "#EBD9E6", .bottom),
                wash: ("#3A163E", 0.84), starterStockId: "milkyway", solidColor: nil, baseColor: nil,
                lineArt: art("doorway", x: 85.5, y: 213.5, w: 221.0, color: "#F2C48D"))
        case .vine:
            return CoverDesign(
                family: .lineArt,
                eyebrow: s("sans", .bold, 12, "#A8C79A", .top),
                title: s("serif", .medium, 38, "#F1F5EC", .top, lh: 1.05),
                subtitle: s("serif", .regular, 15, "#C9D8C2", .top, italic: true),
                wash: nil, starterStockId: nil, solidColor: "#16302A", baseColor: nil,
                lineArt: art("vine", x: 9.4, y: 191.1, w: 127.8, color: "#A8C79A"))
        case .northstar:
            return CoverDesign(
                family: .lineArt,
                eyebrow: s("sans", .bold, 12, "#FFD98A", .bottom),
                title: s("display", .bold, 36, white, .bottom, lh: 1.05),
                subtitle: s("sans", .medium, 14, "#D9DCF2", .bottom),
                wash: ("#0E122C", 0.86), starterStockId: "milkyway", solidColor: nil, baseColor: nil,
                lineArt: art("star", x: 51.5, y: 111.5, w: 299.1, color: "#FFD98A"))
        // The ten added line-art covers (lesson-theme-picker D21, D32, D33). FLAGGED LITERALS — every
        // value is the served entry's (`coverDesigns[24…33]` of `GET /api/design-catalogue`): sizes
        // and `block` in the proof's units, each drawing's box centre and width in wu.
        case .lighthouse:
            return CoverDesign(
                family: .lineArt,
                eyebrow: s("sans", .bold, 12, "#F6D9A6", .bottom),
                title: s("serif", .medium, 38, white, .bottom, lh: 1.05),
                subtitle: s("sans", .medium, 14, "#E4D8F0", .bottom),
                wash: ("#221442", 0.84), starterStockId: "beam", solidColor: nil, baseColor: nil,
                lineArt: art("lighthouse", centre: CGPoint(x: 220.06, y: 419.87), width: 414.81, color: "#F6D9A6"),
                block: (590, Align.center, nil))
        case .cairn:
            return CoverDesign(
                family: .lineArt,
                eyebrow: s("sans", .bold, 12, "#F3DDBF", .bottom),
                title: s("display", .bold, 36, white, .bottom, lh: 1.05),
                subtitle: s("mono", .regular, 15, "#F0D2BC", .bottom),
                wash: ("#5C2616", 0.82), starterStockId: "redrock", solidColor: nil, baseColor: nil,
                lineArt: art("cairn", centre: CGPoint(x: 220.00, y: 484.75), width: 300.27, color: "#F3DDBF"),
                block: (566, Align.center, nil))
        case .shepherd:
            return CoverDesign(
                family: .lineArt,
                eyebrow: s("sans", .bold, 12, "#E9E2C8", .bottom),
                title: s("serif", .medium, 38, white, .bottom, lh: 1.05),
                subtitle: s("serif", .regular, 15, "#D6DEC9", .bottom, italic: true),
                wash: ("#1E3028", 0.82), starterStockId: "meadow", solidColor: nil, baseColor: nil,
                lineArt: art("crook", centre: CGPoint(x: 305.65, y: 545.44), width: 114.65, color: "#E9E2C8"),
                block: (400, Align.left, 120),
                lineArtMore: [art("hills", centre: CGPoint(x: 220.00, y: 807.25), width: 466.42, color: "#E9E2C8")]
                    .compactMap { $0 })
        case .livingwater:
            return CoverDesign(
                family: .lineArt,
                eyebrow: s("sans", .bold, 12, "#BDEBDD", .bottom),
                title: s("classic", .medium, 40, white, .bottom, italic: true, lh: 1.02),
                subtitle: s("sans", .medium, 13, "#D3EEE7", .bottom),
                wash: ("#08383A", 0.84), starterStockId: "falls", solidColor: nil, baseColor: nil,
                lineArt: art("spring", centre: CGPoint(x: 219.38, y: 403.56), width: 299.04, color: "#BDEBDD"),
                block: (520, Align.center, nil))
        case .covenant:
            return CoverDesign(
                family: .lineArt,
                eyebrow: s("sans", .bold, 12, "#F4DC9A", .bottom),
                title: s("display", .bold, 36, white, .bottom, lh: 1.05),
                subtitle: s("sans", .medium, 14, "#DCD8F2", .bottom),
                wash: ("#282260", 0.82), starterStockId: "ridge", solidColor: nil, baseColor: nil,
                lineArt: art("rainbow", centre: CGPoint(x: 220.06, y: 442.23), width: 409.44, color: "#F2B8A0",
                             tones: ["#F4DC9A", "#A9D6C8"]),
                block: (520, Align.center, nil))
        case .dove:
            return CoverDesign(
                family: .lineArt,
                eyebrow: s("sans", .bold, 12, "#3D5A80", .bottom),
                title: s("classic", .medium, 38, "#22324A", .bottom, lh: 1.05),
                subtitle: s("sans", .medium, 14, "#4F6482", .bottom),
                wash: nil, starterStockId: nil, solidColor: "#E6EDF3", baseColor: nil,
                lineArt: art("dove", centre: CGPoint(x: 218.15, y: 280.99), width: 267.92, color: "#3D5A80"),
                block: (480, Align.center, nil))
        case .lamp:
            return CoverDesign(
                family: .lineArt,
                eyebrow: s("sans", .bold, 12, "#F2B65A", .bottom),
                title: s("serif", .medium, 40, "#F5EEDF", .bottom, lh: 1.05),
                subtitle: s("serif", .regular, 15, "#D9CBB0", .bottom, italic: true),
                wash: nil, starterStockId: nil, solidColor: "#1B1830", baseColor: nil,
                lineArt: art("oillamp", centre: CGPoint(x: 263.44, y: 415.40), width: 329.38, color: "#F2B65A"),
                block: (500, Align.center, nil))
        case .harvest:
            return CoverDesign(
                family: .lineArt,
                eyebrow: s("sans", .bold, 12, "#9A6B2E", .bottom),
                title: s("display", .bold, 38, "#3A2A14", .bottom, lh: 1.05),
                subtitle: s("serif", .regular, 15, "#6B5532", .bottom, italic: true),
                wash: nil, starterStockId: nil, solidColor: "#F1E6CC", baseColor: nil,
                lineArt: art("wheat", centre: CGPoint(x: 274.47, y: 602.49), width: 228.06, color: "#9A6B2E"),
                block: (130, Align.left, nil))
        case .cup:
            return CoverDesign(
                family: .lineArt,
                eyebrow: s("sans", .bold, 12, "#E2B66E", .bottom),
                title: s("classic", .medium, 40, "#F6E9D6", .bottom, italic: true, lh: 1.02),
                subtitle: s("sans", .medium, 14, "#E3C9C3", .bottom),
                wash: nil, starterStockId: nil, solidColor: "#3A1220", baseColor: nil,
                lineArt: art("chalice", centre: CGPoint(x: 219.44, y: 442.20), width: 139.50, color: "#E2B66E"),
                block: (550, Align.center, nil))
        case .anchor:
            return CoverDesign(
                family: .lineArt,
                eyebrow: s("sans", .bold, 12, "#9FD8D0", .bottom),
                title: s("serif", .medium, 38, "#EAF6F3", .bottom, lh: 1.05),
                subtitle: s("sans", .medium, 14, "#BFDDD8", .bottom),
                wash: nil, starterStockId: nil, solidColor: "#0F2A3A", baseColor: nil,
                lineArt: art("anchor", centre: CGPoint(x: 219.38, y: 415.25), width: 226.27, color: "#9FD8D0"),
                block: (580, Align.center, nil))
        default:
            // D22: an id this build does not know draws exactly as `middle`.
            return of(.middle)
        }
    }
    // swiftlint:enable function_body_length
}

// MARK: - Data (member-preview D11)

extension CoverDesign {
    /// member-preview D11: the design `id` in a served (or the built-in) catalogue. An id the catalogue does not
    /// hold, or a family this build cannot draw, gets `middle` (D22) — the catalogue's, else the built-in one. A line
    /// art this build cannot draw is only dropped from the design (`init(entry:)`), never the whole design.
    static func resolve(id: String, in designs: DesignCatalogue) -> CoverDesign {
        if let entry = designs.coverDesigns.first(where: { $0.id == id }),
           let design = CoverDesign(entry: entry) {
            return design
        }
        if let middle = designs.coverDesigns.first(where: { $0.id == CoverTheme.middle.rawValue }),
           let design = CoverDesign(entry: middle) {
            return design
        }
        return of(.middle)
    }

    /// A catalogue entry as a design; nil for a family this build cannot draw (D11).
    init?(entry: DesignCatalogue.CoverDesignEntry) {
        guard let family = Family(rawValue: entry.family) else { return nil }
        func slot(_ slot: DesignCatalogue.CoverSlot) -> SlotStyle {
            SlotStyle(font: slot.font, weight: Self.weight(wire: slot.weight), italic: slot.italic,
                      size: CGFloat(slot.size), color: slot.color, uppercase: slot.uppercase,
                      anchor: Anchor(rawValue: slot.anchor) ?? .centre, lineHeight: slot.lineHeight.map { CGFloat($0) })
        }
        self.init(
            family: family, eyebrow: slot(entry.eyebrow), title: slot(entry.title), subtitle: slot(entry.subtitle),
            wash: entry.wash.map { ($0.color, $0.opacity) }, starterStockId: entry.starterStockId,
            solidColor: entry.solidColor, baseColor: entry.baseColor,
            lineArt: entry.lineArt.flatMap { DesignCatalogue.Known.drawable($0) ? ($0.artKey, $0.item) : nil },
            block: entry.block.map { (CGFloat($0.top), Align(rawValue: $0.align) ?? .center, $0.right.map { CGFloat($0) }) },
            lineArtMore: (entry.lineArtMore ?? []).compactMap {
                DesignCatalogue.Known.drawable($0) ? ($0.artKey, $0.item) : nil
            })
    }

    /// The served weight (400 · 500 · 700) of a slot weight, and back; any other number reads as the nearest.
    static func wireWeight(_ weight: CanvasTextObject.Weight) -> Int {
        switch weight {
        case .regular: return 400
        case .medium: return 500
        case .bold: return 700
        }
    }

    static func weight(wire: Int) -> CanvasTextObject.Weight {
        switch wire {
        case ..<450: return .regular
        case ..<600: return .medium
        default: return .bold
        }
    }
}

/// C-173 CoverPage — the lesson cover page, drawn by one of the 34 catalogue `CoverDesign`s (any
/// other id as `middle`, D22).
///
/// §2 Units: a page of the activity pager, so it composes in C-091's 440-wide reference space of
/// width units (wu); every length below is in wu and C-091 scales the page by `width / 440`.
/// `thumbnail` mode is therefore the same drawing at a smaller width.
///
/// §2 Layers: the ground is C-091 ActivityCanvas's, from `background` (this view draws none of its
/// own); the eyebrow, the title and the subtitle are each a C-092 CanvasTextObject placed by this
/// page (`pageLaidOut`, locked); a design's shapes sit between (cover-designs D20), and over them,
/// still under every text, the caller's placed drawings — `lineArt`, drawn by C-179 LineArtLayer
/// (line-art-editing D7). The design's
/// recipe sets each text's face, size, colour, case, weight and place; a `TextStyle` overrides the
/// face and the colour, and for the title and subtitle the size (D13).
///
/// Disclosed R-16 exception (§1 deviation 3, the one C-091 carries): it paints its own ground and
/// fills the height it is given — the page is exactly the viewport, never scrolls, never grows.
///
/// Controlled and stateless (R-01, R-02, R-04): the caller resolves every string (the date line
/// included) and the background; a tap on the title or subtitle in `editor` leaves through
/// `onTapText`. The date line is never a tap target (D7).
///
/// §2 Editing in place (owner ruling 2026-12-12; `editor` only): the text `editingSlot` names is
/// drawn in C-092's editing state, in the place its design draws it, and each edit leaves through
/// `onChangeText`; the caller stores the string and passes it back as the text prop.
///
/// OQ-C-173-004 (owner, 2026-12-11) overrides R-05 for this row: the §4 values arrive in one
/// `State` struct, with `onChangeText` and `onTapText` beside it.
struct CoverPage: View {
    /// §4 `mode` (R-06, nested per R-36).
    enum Mode {
        /// No placeholders, no taps.
        case player
        /// Placeholders for an empty title and subtitle; the title and subtitle tap.
        case editor
        /// A placeholder for an empty title only; no taps.
        case thumbnail
    }

    /// §4 `Slot` — which text.
    enum Slot {
        case eyebrow, title, subtitle
    }

    /// §4 `TextStyle` — overrides of the design's face, colour and (title and subtitle only)
    /// point size for one text; absent, the recipe draws (D13). The weight is never a prop.
    struct TextStyle {
        /// A font key from C-092's set; nil draws the recipe's face, an unknown key `sans`.
        var font: String?
        /// A `#RRGGBB` hex string; nil (or an unreadable one) draws the recipe's colour.
        var color: String?
        /// A point size in wu for the title and subtitle; nil draws the recipe's. Drawn exactly as
        /// given — never clamped. Ignored for the eyebrow.
        var size: CGFloat?

        init(font: String? = nil, color: String? = nil, size: CGFloat? = nil) {
            self.font = font
            self.color = color
            self.size = size
        }
    }

    /// §4's values, in the contract's order (OQ-C-173-004).
    struct State {
        /// §4 `theme` — which design to draw; an id outside the catalogue draws as `middle` (D22).
        var theme: CoverTheme
        /// §4 `eyebrow` — the date line, already resolved by the caller (SPEC D7).
        var eyebrow: String
        /// §4 `eyebrowVisible` — false hides the date line everywhere (D7).
        var eyebrowVisible = true
        /// §4 `day` — the lesson's day; feeds numeral's number and split's seal (D20c).
        var day: Int?
        /// §4 `eyebrowIsDay` — true when `eyebrow` is the day format (recorded, D20c: explicit, so
        /// the view never parses copy).
        var eyebrowIsDay = false
        /// §4 `title` — the lesson title; empty when the lesson has none (SPEC D8).
        var title: String
        /// §4 `subtitle` — may be empty.
        var subtitle: String
        /// §4 `subtitleVisible` — false hides the subtitle everywhere (D7).
        var subtitleVisible = true
        /// §4 — overrides of the recipe per text (R-07).
        var eyebrowStyle = TextStyle()
        var titleStyle = TextStyle()
        var subtitleStyle = TextStyle()
        /// §4 `background` — the ground, C-091's type.
        var background: ActivityCanvas<AnyView>.Background
        /// §4 `lineArt` — the drawings placed on the cover, drawn by C-179 in array order (later on
        /// top). Empty draws none, on a line-art design too (line-art-editing D7, D14).
        var lineArt: [LineArtLayer.Item] = []
        /// §4 `mode`.
        var mode: Mode
        /// §4 `editingSlot` — controlled: the one text being edited in place, or nil for none.
        /// Only honoured in `editor` (R-01, R-02).
        var editingSlot: Slot?
    }

    /// §4 `TextFrames` — where the texts are drawn, each in wu from the page's top-left corner
    /// (the space the drawings are placed in); nil for a text that is hidden or draws nothing.
    struct TextFrames: Equatable {
        /// The title's frame — the head of the title block.
        var titleBlock: CGRect?
        /// The subtitle's own frame, below the title.
        var subtitle: CGRect?
        var dateLine: CGRect?
    }

    /// §4 Statics.
    static let titlePlaceholder = "Title"
    static let subtitlePlaceholder = "Subtitle"

    /// OQ-C-173-004: the §4 values.
    let state: State
    /// §4 `onChangeText` — the slot being edited and its new full string, on every edit (R-03,
    /// R-33). Never fires outside `editor`. No render effect; defaulted to a no-op.
    var onChangeText: (Slot, String) -> Void = { _, _ in }
    /// §4 `onTapText` — a tap on the title or subtitle in `editor` (R-03, R-33). Never fires for
    /// the eyebrow, nor in `player` or `thumbnail`.
    var onTapText: (Slot) -> Void = { _ in }
    /// §4 `onTapPage` — a tap on the page that is not on a text, in `editor` only (R-03, R-33).
    var onTapPage: () -> Void = {}
    /// §4 `onTextFrames` — in `editor` only (R-03, R-33): the frames of the title block, the
    /// subtitle and the date line, whenever any of them changes (line-art-editing D8). No render
    /// effect; defaulted to a no-op.
    var onTextFrames: (TextFrames) -> Void = { _ in }

    /// §4 `design` (member-preview D11): the recipe this page draws — the caller's, resolved from the catalogue it
    /// reads; defaults to `state.theme` in `DesignCatalogue.builtIn`.
    let design: CoverDesign

    /// Which of §2's layers this copy of the page draws: all of them, or — around placed line art
    /// on a design with shapes — the shapes pass under the drawings and the texts pass over them.
    private var layer: CoverLayer = .all

    init(state: State,
         design: CoverDesign? = nil,
         onChangeText: @escaping (Slot, String) -> Void = { _, _ in },
         onTapText: @escaping (Slot) -> Void = { _ in },
         onTapPage: @escaping () -> Void = {},
         onTextFrames: @escaping (TextFrames) -> Void = { _ in }) {
        self.state = state
        self.design = design ?? CoverDesign.resolve(id: state.theme.rawValue, in: .builtIn)
        self.onChangeText = onChangeText
        self.onTapText = onTapText
        self.onTapPage = onTapPage
        self.onTextFrames = onTextFrames
    }

    /// C-173 §2's geometry for `middle` and `center`, in wu (OQ-C-173-002, ratified 2026-12-11).
    private enum Geometry {
        /// FLAGGED LITERAL — C-173 §2: side inset 24 each side (C-091's edit-slot inset), text width 392.
        static let sideInset: CGFloat = 24
        /// FLAGGED LITERAL — C-173 §2: a bottom-placed text ends 85 above the page bottom (C-091's `B`).
        static let bottomAnchor: CGFloat = 85
        /// FLAGGED LITERAL — C-173 §2: the eyebrow is one line; title and subtitle at most 4.
        static let eyebrowLines = 1
        static let titleLines = 4
        static let subtitleLines = 4
        /// FLAGGED LITERAL — C-173 §2 Interaction: a text's hit area is at least 44 wu tall.
        static let minimumHit: CGFloat = 44
        /// FLAGGED LITERAL — OQ-C-173-003 ruling: a placeholder is its text's colour at 50% opacity.
        static let placeholderOpacity: Double = 0.5
        /// FLAGGED LITERAL — D20c: a numeral or seal date line that is not the day fits on two lines.
        static let markLines = 2
    }

    /// What one slot draws: its text, or the placeholder standing for it.
    private struct Drawn {
        let text: String
        let isPlaceholder: Bool
    }

    /// D14 shorthand: a proof value in wu.
    private func u(_ proof: CGFloat) -> CGFloat { CoverDesign.wu(proof) }

    var body: some View {
        // §5: C-091 as a fixed page that takes no gesture of its own in any mode. D20a: a shaped
        // design's ground is its base colour; the image is clipped to the design's window.
        ActivityCanvas<AnyView>(
            background: ground,
            mode: .viewer,
            content: { AnyView(page) },
            verticalAnchor: .top
        )
        .ui2Element("CoverPage")
    }

    /// §2 layer 1: the caller's background, or the base colour under a shaped design's window.
    private var ground: ActivityCanvas<AnyView>.Background {
        if design.baseColor != nil, let base = design.baseColor.flatMap(Self.hex) {
            return ActivityCanvas<AnyView>.Background(color: base, gradient: nil, image: nil, wash: nil)
        }
        return state.background
    }

    /// C-091's slot is the page: 440 wu wide, the viewport tall.
    private var page: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                // §4 `onTapPage`: in `editor`, a tap target behind everything takes what the texts don't.
                if state.mode == .editor {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture(perform: onTapPage)
                        .accessibilityHidden(true)
                }
                layers(height: proxy.size.height)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            // §2 Text frames: measured from the page's top-left corner, in wu.
            .coordinateSpace(name: Self.pageSpace)
            .backgroundPreferenceValue(TextFramesKey.self) { frames in
                if state.mode == .editor {
                    Color.clear
                        .onChange(of: frames, initial: true) { _, frames in onTextFrames(frames) }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        }
        // §2 Interaction: nothing is tappable in `player` and `thumbnail`.
        .allowsHitTesting(state.mode == .editor)
    }

    // MARK: - §2 Layers

    /// §2 layers 2–4: the design's shapes, the placed line art (C-179, array order), the texts.
    /// With no line art — and on a line-art design, which has no shapes — the design draws in one
    /// pass, as it always has. Otherwise it draws twice around the drawings: its shapes under
    /// them (the texts laid out but unseen), then its texts over them.
    @ViewBuilder
    private func layers(height: CGFloat) -> some View {
        if state.lineArt.isEmpty {
            designLayout(height: height)
        } else if design.family == .lineArt {
            LineArtLayer(items: state.lineArt)
            designLayout(height: height)
        } else {
            drawing(.shapes).designLayout(height: height)
                .environment(\.coverLayer, .shapes)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            LineArtLayer(items: state.lineArt)
            drawing(.texts).designLayout(height: height)
                .environment(\.coverLayer, .texts)
        }
    }

    /// This page drawing only `layer`.
    private func drawing(_ layer: CoverLayer) -> CoverPage {
        var copy = self
        copy.layer = layer
        return copy
    }

    private var showsShapes: Bool { layer != .texts }
    private var showsTexts: Bool { layer != .shapes }

    private static let pageSpace = "CoverPage.page"

    /// §2 Text frames (line-art-editing D8): publishes the frame of the text it sits behind, in
    /// `editor` only.
    @ViewBuilder
    private func frameReader(_ slot: Slot) -> some View {
        if state.mode == .editor && showsTexts {
            GeometryReader { proxy in
                Color.clear.preference(key: TextFramesKey.self,
                                       value: TextFrames(slot, proxy.frame(in: .named(Self.pageSpace))))
            }
        }
    }

    // MARK: - §2 Designs

    /// Type-erased: `layers(height:)` draws this up to three times, and with the 24-design switch
    /// inlined each time the Release compiler aborts on `page` ("Possible non-terminating type
    /// substitution detected", Swift 6.3.3). The AnyView keeps `page`'s type small; nothing drawn changes.
    private func designLayout(height: CGFloat) -> AnyView {
        AnyView(designSwitch(height: height))
    }

    /// §2 `block` (lesson-theme-picker D32): a design that carries its own title block is placed
    /// from it — never from the per-id table, the `middle` layout or `anchor`.
    @ViewBuilder
    private func designSwitch(height: CGFloat) -> some View {
        if let block = design.block {
            blockLayout(block)
        } else {
            tableSwitch(height: height)
        }
    }

    @ViewBuilder
    private func tableSwitch(height: CGFloat) -> some View {
        switch state.theme {
        case .middle: middleLayout
        case .center: centerLayout
        case .poster: posterLayout
        case .viewfinder: viewfinderLayout
        case .whisper: whisperLayout(height: height)
        case .band: bandLayout
        case .split: splitLayout(height: height)
        case .arch: archLayout
        case .polaroid: polaroidLayout
        case .porthole: portholeLayout
        case .tint: tintLayout
        case .horizon: horizonLayout
        case .halo: haloLayout
        case .evergreen: evergreenLayout
        case .frame: frameLayout(height: height)
        case .numeral: numeralLayout
        case .stack: stackLayout
        case .notebook: notebookLayout(height: height)
        case .summit, .stillwaters, .pathway, .doorway, .vine, .northstar: lineArtLayout
        default: middleLayout   // D22: an unknown id draws exactly as `middle`
        }
    }

    /// `middle` (kept): one block, vertically centred, the eyebrow directly above the title.
    private var middleLayout: some View {
        VStack(alignment: .leading, spacing: Token.Space.elementGap) {
            eyebrowText(.left)
            titleBlock(.left, gap: Token.Space.elementGap)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.horizontal, Geometry.sideInset)
    }

    /// `center` (kept): title and subtitle centred on the page; the eyebrow at the foot.
    private var centerLayout: some View {
        ZStack {
            titleBlock(.center, gap: Token.Space.elementGap)
                .frame(maxHeight: .infinity, alignment: .center)
            eyebrowText(.center)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, Geometry.bottomAnchor)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, Geometry.sideInset)
    }

    /// `poster`: a fade to black at the foot, the day and a hairline across the top, a huge title low.
    private var posterLayout: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(stops: [
                .init(color: .black.opacity(0.35), location: 0), .init(color: .clear, location: 0.30),
                .init(color: .clear, location: 0.45), .init(color: .black.opacity(0.8), location: 0.85)
            ], startPoint: .top, endPoint: .bottom)
            .decoration("Fade")
            if showsEyebrow {
                pin(HStack(spacing: u(10)) {
                    eyebrowText(.left).fixedSize()
                    Rectangle().fill(.white.opacity(0.8)).frame(height: u(1)).decoration("Hairline")
                }, left: u(24), right: u(24), top: u(112))
            }
            pin(titleBlock(.left, gap: u(12)), left: u(24), right: u(24), bottom: u(118))
        }
    }

    /// `viewfinder`: camera corner brackets, a red record dot by the day, the title right-aligned low.
    private var viewfinderLayout: some View {
        ZStack(alignment: .topLeading) {
            Color.black.opacity(0.28).decoration("Wash")
            CornerBrackets(length: u(26), line: u(2))
                .stroke(.white, lineWidth: u(2))
                .padding(EdgeInsets(top: u(108), leading: u(22), bottom: u(110), trailing: u(22)))
                .decoration("Corners")
            if showsEyebrow {
                pin(HStack(spacing: u(6)) {
                    Circle().fill(Self.hex("#FF5A4E") ?? .red).frame(width: u(8), height: u(8)).decoration("Record dot")
                    eyebrowText(.right).fixedSize()
                }, left: u(44), right: u(44), top: u(126), align: .trailing)
            }
            pin(titleBlock(.right, gap: u(8)), left: u(44), right: u(44), bottom: u(134), align: .trailing)
        }
    }

    /// `whisper`: a quiet serif title at the top, a single thread down the middle, the subtitle at the foot.
    private func whisperLayout(height: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(stops: [
                .init(color: .black.opacity(0.45), location: 0), .init(color: .clear, location: 0.4),
                .init(color: .black.opacity(0.35), location: 1)
            ], startPoint: .top, endPoint: .bottom)
            .decoration("Fade")
            Rectangle().fill(.white.opacity(0.7))
                .frame(width: u(1), height: max(height - u(290) - u(170), 0))
                .frame(maxWidth: .infinity)
                .padding(.top, u(290))
                .decoration("Thread")
            // §2: title and subtitle stay one stacked block — the block is anchored at the top and
            // the subtitle follows the title.
            pin(VStack(spacing: u(10)) {
                eyebrowText(.center)
                titleBlock(.center, gap: u(10))
            }, left: u(40), right: u(40), top: u(130), align: .center)
        }
    }

    /// `band`: a navy band across the lower third with a yellow tab; the day as a yellow pill up top.
    private var bandLayout: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(stops: [
                .init(color: .clear, location: 0.4), .init(color: .black.opacity(0.25), location: 1)
            ], startPoint: .top, endPoint: .bottom)
            .decoration("Fade")
            if showsEyebrow {
                pin(eyebrowText(.left).fixedSize()
                        .padding(.vertical, u(6)).padding(.horizontal, u(12))
                        .background(Capsule().fill(Self.hex("#FFD23F") ?? .yellow).decoration("Pill")),
                    left: u(24), top: u(110))
            }
            pin(titleBlock(.left, gap: u(10))
                    .padding(EdgeInsets(top: u(24), leading: u(24), bottom: u(26), trailing: u(24)))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(alignment: .topLeading) {
                        ZStack(alignment: .topLeading) {
                            Rectangle().fill(Self.hex("#1D2A6B") ?? .blue)
                            Rectangle().fill(Self.hex("#FFD23F") ?? .yellow)
                                .frame(width: u(48), height: u(5))
                                .offset(x: u(24), y: -u(2.5))
                        }
                        .decoration("Band")
                    },
                bottom: u(120))
        }
    }

    /// `split`: the photo fills the top 56%, a paper panel below with a serif title; a rust seal is the date line.
    private func splitLayout(height: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            window(Rectangle()).frame(height: height * 0.56).decoration("Photo")
            pin(titleBlock(.left, gap: u(10)), left: u(28), right: u(28), top: height * 0.56 + u(30))
            if let mark = dateMark {
                seal(mark)
                    .frame(width: u(64), height: u(64))
                    .background(Circle().fill(Self.hex("#B5442C") ?? .red).opacity(showsTexts ? 1 : 0))
                    .background { frameReader(.eyebrow) }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, u(28))
                    .offset(y: height * 0.56 - u(32))
                    .coverElement("Seal", when: showsTexts)
            }
        }
    }

    /// `arch`: a cream page with the photo seen through an arched window; a classic serif title beneath.
    private var archLayout: some View {
        ZStack(alignment: .topLeading) {
            window(UnevenRoundedRectangle(topLeadingRadius: u(150), bottomLeadingRadius: u(6),
                                          bottomTrailingRadius: u(6), topTrailingRadius: u(150)))
                .frame(height: u(380))
                .padding(.horizontal, u(52))
                .padding(.top, u(120))
                .decoration("Window")
            pin(VStack(spacing: u(8)) {
                eyebrowText(.center)
                titleBlock(.center, gap: u(8))
            }, left: u(30), right: u(30), top: u(522), align: .center)
        }
    }

    /// `polaroid`: the photo as a tilted instant print on a cream page, the day on the print.
    private var polaroidLayout: some View {
        ZStack(alignment: .topLeading) {
            VStack(spacing: 0) {
                window(Rectangle()).frame(height: u(300))
                ZStack {
                    eyebrowText(.center)
                }
                .frame(height: u(46))
            }
            .padding(EdgeInsets(top: u(12), leading: u(12), bottom: 0, trailing: u(12)))
            .background(Rectangle()
                .fill(Color.white.shadow(.drop(color: Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.25),
                                               radius: u(13), y: u(10))))
                .opacity(showsShapes ? 1 : 0))
            .rotationEffect(.degrees(-3))
            .padding(.horizontal, u(46))
            .padding(.top, u(130))
            .coverElement("Print", when: showsShapes)
            pin(titleBlock(.center, gap: u(8)), left: u(30), right: u(30), top: u(560), align: .center)
        }
    }

    /// `porthole`: a deep green page with the photo in a round window ringed in gold.
    private var portholeLayout: some View {
        ZStack(alignment: .topLeading) {
            ZStack {
                Circle().stroke(Self.hex("#C9A96A") ?? .yellow, lineWidth: u(1.5))
                    .frame(width: u(270 + 2 * 8 + 1.5), height: u(270 + 2 * 8 + 1.5))
                window(Circle()).frame(width: u(270), height: u(270))
            }
            .frame(maxWidth: .infinity)
            .padding(.top, u(150) - u(8 + 0.75))
            .decoration("Porthole")
            pin(VStack(spacing: u(10)) {
                eyebrowText(.center)
                titleBlock(.center, gap: u(10))
            }, left: u(30), right: u(30), top: u(470), align: .center)
        }
    }

    /// `tint`: violet over the photo; a big all-caps title between two hairlines, the day in an outlined pill.
    private var tintLayout: some View {
        pin(VStack(spacing: u(16)) {
            if showsEyebrow {
                eyebrowText(.center).fixedSize()
                    .padding(.vertical, u(5)).padding(.horizontal, u(12))
                    .overlay(Capsule().stroke(.white.opacity(0.8), lineWidth: u(1.5)).decoration("Pill"))
            }
            titleBlock(.center, gap: u(16))
        }
        .padding(.vertical, u(26))
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.7)).frame(height: u(1.5)).decoration("Rule") }
        .overlay(alignment: .bottom) { Rectangle().fill(.white.opacity(0.7)).frame(height: u(1.5)).decoration("Rule") },
            left: u(24), right: u(24), align: .center)
    }

    /// `horizon`: deep teal over the photo, a serif title below. Its sun and horizon line are line
    /// art, drawn only when the caller passes them (theme-artwork D4, D5).
    private var horizonLayout: some View {
        ZStack(alignment: .topLeading) {
            pin(eyebrowText(.center), top: u(190), align: .center)
            pin(titleBlock(.center, gap: u(10)), left: u(28), right: u(28), top: u(520), align: .center)
        }
    }

    /// `halo`: wine over the photo, a large italic title. Its double ring is line art, drawn only
    /// when the caller passes it (theme-artwork D4, D5).
    private var haloLayout: some View {
        ZStack(alignment: .topLeading) {
            pin(VStack(alignment: .leading, spacing: u(12)) {
                eyebrowText(.left)
                titleBlock(.left, gap: u(12))
            }, left: u(28), right: u(60), top: u(420))
        }
    }

    /// `evergreen`: forest green over the photo, a large centred serif title. Its cross is line art,
    /// drawn only when the caller passes it (theme-artwork D4, D5).
    private var evergreenLayout: some View {
        ZStack(alignment: .topLeading) {
            pin(VStack(spacing: u(12)) {
                eyebrowText(.center)
                titleBlock(.center, gap: u(12))
            }, left: u(30), right: u(30), top: u(320), align: .center)
        }
    }

    /// `frame`: pine green, a cream hairline frame the date line breaks into, a gold rule between
    /// the classic italic title and the subtitle.
    private func frameLayout(height: CGFloat) -> some View {
        let cream = Self.hex("#E9DCC0") ?? .white
        let gold = Self.hex("#C9A96A") ?? .yellow
        return ZStack(alignment: .topLeading) {
            FrameOutline(gap: showsEyebrow ? u(160) : 0)
                .stroke(cream, lineWidth: u(1.5))
                .padding(EdgeInsets(top: u(110), leading: u(22), bottom: u(110), trailing: u(22)))
                .decoration("Frame")
            VStack(spacing: u(14)) {
                text(.title, .center)
                if drawn(.title) != nil && drawn(.subtitle) != nil {
                    Rectangle().fill(gold).frame(width: u(36), height: u(1.5)).decoration("Rule")
                }
                text(.subtitle, .center)
            }
            .padding(EdgeInsets(top: u(110), leading: u(44), bottom: u(110), trailing: u(44)))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if showsEyebrow {
                HStack(spacing: u(8)) {
                    Rectangle().fill(gold).frame(width: u(18), height: u(1.5)).decoration("Rule")
                    eyebrowText(.center).fixedSize()
                    Rectangle().fill(gold).frame(width: u(18), height: u(1.5)).decoration("Rule")
                }
                .frame(maxWidth: .infinity)
                .frame(height: 0)
                .padding(.top, u(110))
            }
        }
    }

    /// `numeral`: deep indigo, the date line as a giant coral outline, the title low.
    private var numeralLayout: some View {
        let style = design.slot(.eyebrow)
        let coral = color(of: .eyebrow)
        return ZStack(alignment: .topLeading) {
            if let mark = dateMark {
                let fitted = mark.isDay ? style.size : fittedSize(mark.text, width: 440 - u(14) - u(24), base: style.size)
                OutlinedText(make: { markText(mark.text, size: fitted, color: $0, alignment: .left,
                                              lines: Geometry.markLines) },
                             stroke: coral, knockout: state.background.color, width: u(2))
                    .padding(.leading, u(14))
                    .padding(.trailing, u(24))
                    .padding(.top, u(70))
                    .accessibilityLabel(mark.text)
                    .background { frameReader(.eyebrow) }
                    .coverElement("Numeral", when: showsTexts)
                if mark.isDay {
                    // The small vertical date line beside the giant day (proof `.numeral .eb`).
                    markText(state.eyebrow, size: u(12), color: coral, alignment: .left, lines: 1, font: "mono")
                        .fixedSize()
                        .rotationEffect(.degrees(90))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.trailing, u(24))
                        .padding(.top, u(118))
                        .accessibilityHidden(true)
                }
            }
            pin(VStack(alignment: .leading, spacing: u(10)) {
                Rectangle().fill(coral).frame(width: u(40), height: u(4)).decoration("Bar")
                titleBlock(.left, gap: u(10))
            }, left: u(24), right: u(24), bottom: u(120))
        }
    }

    /// `stack`: mustard, huge stacked title words, a black dot by the day, a ruled typewriter subtitle.
    private var stackLayout: some View {
        let ink = color(of: .eyebrow)
        return ZStack(alignment: .topLeading) {
            if showsEyebrow {
                pin(HStack(spacing: u(10)) {
                    Circle().fill(ink).frame(width: u(14), height: u(14)).decoration("Dot")
                    eyebrowText(.left)
                }, left: u(24), right: u(24), top: u(112))
            }
            pin(VStack(alignment: .leading, spacing: u(8)) {
                text(.title, .left)
                if drawn(.subtitle) != nil {
                    VStack(alignment: .leading, spacing: u(8)) {
                        Rectangle().fill(color(of: .subtitle)).frame(height: u(2)).decoration("Rule")
                        text(.subtitle, .left)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                }
            }, left: u(20), right: u(16), bottom: u(118))
        }
    }

    /// `notebook`: a ruled study page with a red margin line, the title typed out.
    private func notebookLayout(height: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            RuledLines(pitch: u(32), line: u(1))
                .fill(Color(red: 70 / 255, green: 110 / 255, blue: 170 / 255).opacity(0.28))
                .decoration("Rules")
            Rectangle().fill(Color(red: 210 / 255, green: 60 / 255, blue: 60 / 255).opacity(0.55))
                .frame(width: u(1.5))
                .padding(.leading, u(56))
                .decoration("Margin")
            pin(eyebrowText(.left), left: u(72), right: u(28), top: u(128))
            pin(titleBlock(.left, gap: u(14)), left: u(72), right: u(28), top: u(320))
        }
    }

    /// The line-art family (cover-designs D1, proof v7): the date line, title and subtitle as one
    /// block with a 12 gap (the proof's `TX`), placed where the design puts it. The drawing itself
    /// is not the design's: it is the caller's `lineArt`, drawn by C-179 under the texts (§2 layer 3).
    private var lineArtLayout: some View {
        let block = LineArtTextBlock.of(state.theme)
        let alignment: CanvasTextObject.Alignment = block.alignsLeft ? .left : .center
        return pin(VStack(alignment: block.alignsLeft ? .leading : .center, spacing: u(12)) {
            eyebrowText(alignment)
            titleBlock(alignment, gap: u(12))
        }, left: u(block.left), right: u(28), top: block.top.map(u), bottom: block.bottom.map(u),
            align: block.alignsLeft ? .leading : .center)
    }

    /// §2 A design's own title block (lesson-theme-picker D32): the date line, title and subtitle
    /// as one block with the line-art family's 12 gap, its top at `block.top`, aligned by
    /// `block.align`, its right inset `block.right` where the design gives one — every value in the
    /// proof's units, scaled as the per-id table scales (× 440/393). FLAGGED LITERAL — 28 is the
    /// proof's `TX` side inset, the one `lineArtLayout` uses.
    private func blockLayout(_ block: (top: CGFloat, align: CoverDesign.Align, right: CGFloat?)) -> some View {
        let alignsLeft = block.align == .left
        let alignment: CanvasTextObject.Alignment = alignsLeft ? .left : .center
        return pin(VStack(alignment: alignsLeft ? .leading : .center, spacing: u(12)) {
            eyebrowText(alignment)
            titleBlock(alignment, gap: u(12))
        }, left: u(28), right: u(block.right ?? 28), top: u(block.top), align: alignsLeft ? .leading : .center)
    }

    // MARK: - §2 placement and shapes

    /// Places a view inside the page: `left`/`right` insets, anchored at `top` or `bottom` (or
    /// centred when neither is given), aligned along `align`.
    private func pin<V: View>(_ view: V, left: CGFloat = 0, right: CGFloat = 0, top: CGFloat? = nil,
                              bottom: CGFloat? = nil, align: HorizontalAlignment = .leading) -> some View {
        let vertical: VerticalAlignment = top != nil ? .top : (bottom != nil ? .bottom : .center)
        return view
            .frame(maxWidth: .infinity, alignment: Alignment(horizontal: align, vertical: .center))
            .padding(.leading, left)
            .padding(.trailing, right)
            .padding(.top, top ?? 0)
            .padding(.bottom, bottom ?? 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Alignment(horizontal: align, vertical: vertical))
    }

    /// D20a: the caller's ground — image, wash and all — drawn by C-091 inside a design's window.
    private func window<S: Shape>(_ shape: S) -> some View {
        ActivityCanvas<AnyView>(
            background: state.background,
            mode: .viewer,
            content: { AnyView(EmptyView()) },
            verticalAnchor: .top
        )
        .clipShape(shape)
        .opacity(showsShapes ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - §2 The date line (D7, D20c)

    private var showsEyebrow: Bool { state.eyebrowVisible && !state.eyebrow.isEmpty }

    /// D20c: what numeral's number and split's seal draw — the day when the date line is the day
    /// format, else the date line's text; nil hides the element.
    private var dateMark: (text: String, isDay: Bool)? {
        guard state.eyebrowVisible else { return nil }
        if state.eyebrowIsDay {
            guard let day = state.day else { return nil }
            return (String(format: "%02d", day), true)
        }
        return state.eyebrow.isEmpty ? nil : (state.eyebrow, false)
    }

    /// D20c: the seal — "DAY" over the number, or the date line fitted on at most two lines.
    @ViewBuilder
    private func seal(_ mark: (text: String, isDay: Bool)) -> some View {
        let fill = color(of: .eyebrow)
        if mark.isDay, let day = state.day {
            VStack(spacing: u(2)) {
                markText("DAY", size: design.slot(.eyebrow).size, color: fill, alignment: .center, lines: 1)
                markText(String(day), size: u(24), color: fill, alignment: .center, lines: 1, font: "serif")
            }
            .fixedSize()
        } else {
            markText(mark.text, size: fittedSize(mark.text, width: u(54), base: u(14)), color: fill,
                     alignment: .center, lines: Geometry.markLines)
                .frame(width: u(54))
        }
    }

    /// D20c: a size at which `text` fits `width` on at most two lines (an estimate from the face's
    /// average advance; never larger than `base`).
    private func fittedSize(_ text: String, width: CGFloat, base: CGFloat) -> CGFloat {
        let perLine = max(CGFloat((text.count + 1) / 2), 1)
        return min(base, width / (perLine * 0.62))
    }

    /// A non-editable C-092 for the date line's numeral and seal.
    private func markText(_ string: String, size: CGFloat, color: Color, alignment: CanvasTextObject.Alignment,
                          lines: Int, font key: String? = nil) -> some View {
        let style = design.slot(.eyebrow)
        return CanvasTextObject(
            text: style.uppercase ? string.uppercased() : string,
            mode: .viewer,
            font: font(key ?? state.eyebrowStyle.font ?? style.font),
            weight: style.weight,
            size: size,
            color: color,
            alignment: alignment,
            pageLaidOut: true,
            editing: false,
            isLocked: true
        )
        .lineLimit(lines)
        .opacity(showsTexts ? 1 : 0)
    }

    /// The date line as drawn in its design's place. Never a tap target (D7, D20c), and never
    /// edited: the date line is not typed.
    @ViewBuilder
    private func eyebrowText(_ alignment: CanvasTextObject.Alignment) -> some View {
        if showsEyebrow {
            let style = design.slot(.eyebrow)
            let shown = style.uppercase ? state.eyebrow.uppercased() : state.eyebrow
            CanvasTextObject(
                text: shown,
                mode: .viewer,
                font: font(state.eyebrowStyle.font ?? style.font),
                weight: style.weight,
                size: style.size,
                lineHeight: style.lineHeight,
                color: color(of: .eyebrow),
                alignment: alignment,
                marks: style.italic ? [CanvasTextObject.Mark(start: 0, end: shown.utf16.count, kind: .italic)] : [],
                pageLaidOut: true,
                editing: false,
                isLocked: true
            )
            .lineLimit(Geometry.eyebrowLines)
            .truncationMode(.tail)
            .opacity(showsTexts ? 1 : 0)
            .background { frameReader(.eyebrow) }
            .allowsHitTesting(false)
            .accessibilitySortPriority(3)
            .coverElement("Eyebrow", when: showsTexts)
        }
    }

    // MARK: - §2 Title and subtitle

    /// §2: title and subtitle stay one stacked block in every design and mode — the subtitle
    /// directly below the title, `gap` apart; the design positions the block as a whole.
    private func titleBlock(_ alignment: CanvasTextObject.Alignment, gap: CGFloat) -> some View {
        VStack(alignment: Self.horizontal(alignment), spacing: gap) {
            text(.title, alignment)
            text(.subtitle, alignment)
        }
    }

    /// §2 Editing in place: whether this slot is the text being edited — `editor` only, title or subtitle.
    private func isEdited(_ slot: Slot) -> Bool {
        slot != .eyebrow && state.mode == .editor && state.editingSlot == slot
    }

    /// §2 Empty texts (SPEC D8, D7): what the title or subtitle draws in this mode; nil = nothing,
    /// and no space. The text being edited always draws, as the caller's own string.
    private func drawn(_ slot: Slot) -> Drawn? {
        switch slot {
        case .eyebrow:
            return showsEyebrow ? Drawn(text: state.eyebrow, isPlaceholder: false) : nil
        case .title:
            if isEdited(.title) || !state.title.isEmpty { return Drawn(text: state.title, isPlaceholder: false) }
            return state.mode == .player ? nil : Drawn(text: Self.titlePlaceholder, isPlaceholder: true)
        case .subtitle:
            guard state.subtitleVisible else { return nil }
            if isEdited(.subtitle) || !state.subtitle.isEmpty { return Drawn(text: state.subtitle, isPlaceholder: false) }
            return state.mode == .editor ? Drawn(text: Self.subtitlePlaceholder, isPlaceholder: true) : nil
        }
    }

    /// One title or subtitle as a C-092, page-laid-out and locked: `viewer` mode in `player` and
    /// `thumbnail`, `editor` mode with `onTap` in `editor` (§5). The text `editingSlot` names is in
    /// C-092's editing state and reports each edit through `onChangeText`.
    @ViewBuilder
    private func text(_ slot: Slot, _ alignment: CanvasTextObject.Alignment) -> some View {
        if slot != .eyebrow, let drawn = drawn(slot) {
            let recipe = design.slot(slot)
            let fill = color(of: slot)
            let isEdited = isEdited(slot)
            // The shapes pass lays a text out but never draws, edits or names it.
            let isLive = showsTexts
            // §4: the recipe's case, never applied to the string being typed.
            let shown = recipe.uppercase && !isEdited ? drawn.text.uppercased() : drawn.text
            CanvasTextObject(
                text: shown,
                onChange: { onChangeText(slot, $0) },
                mode: state.mode == .editor && isLive ? .editor : .viewer,
                font: font(style(of: slot).font ?? recipe.font),
                weight: recipe.weight,
                size: style(of: slot).size ?? recipe.size,
                lineHeight: recipe.lineHeight,
                color: drawn.isPlaceholder ? fill.opacity(Geometry.placeholderOpacity) : fill,
                alignment: alignment,
                marks: recipe.italic ? [CanvasTextObject.Mark(start: 0, end: shown.utf16.count, kind: .italic)] : [],
                pageLaidOut: true,
                editing: isEdited && isLive,
                isLocked: !(isEdited && isLive),
                onTap: { onTapText(slot) }
            )
            .lineLimit(slot == .title ? Geometry.titleLines : Geometry.subtitleLines)
            .truncationMode(.tail)
            .opacity(isLive ? 1 : 0)
            .background { frameReader(slot) }
            // §2 Interaction: the hit area is at least 44 wu tall, hanging behind the text.
            .background {
                if state.mode == .editor && !isEdited && isLive {
                    Color.clear
                        .frame(minHeight: Geometry.minimumHit)
                        .contentShape(Rectangle())
                        .onTapGesture { onTapText(slot) }
                        .accessibilityHidden(true)
                }
            }
            .modifier(SlotAccessibility(
                slot: slot,
                text: drawn.text,
                isEditor: state.mode == .editor,
                isEdited: isEdited,
                onTap: { onTapText(slot) }
            ))
            .coverElement(elementName(of: slot, isPlaceholder: drawn.isPlaceholder), when: isLive)
        }
    }

    /// §2's anatomy names; a placeholder says so.
    private func elementName(of slot: Slot, isPlaceholder: Bool) -> String {
        switch slot {
        case .eyebrow: return "Eyebrow"
        case .title: return isPlaceholder ? "Title placeholder" : "Title"
        case .subtitle: return isPlaceholder ? "Subtitle placeholder" : "Subtitle"
        }
    }

    private func style(of slot: Slot) -> TextStyle {
        switch slot {
        case .eyebrow: return state.eyebrowStyle
        case .title: return state.titleStyle
        case .subtitle: return state.subtitleStyle
        }
    }

    /// §4 `TextStyle.color` wins over the recipe's colour (D13).
    private func color(of slot: Slot) -> Color {
        style(of: slot).color.flatMap(Self.hex) ?? Self.hex(design.slot(slot).color) ?? Token.white100
    }

    /// §4: a font key from C-092's set; an unknown key draws `sans`.
    private func font(_ key: String) -> CanvasTextObject.Font {
        switch key {
        case "display": return .display
        case "serif": return .serif
        case "mono": return .mono
        case "classic": return .classic
        default: return .sans
        }
    }

    private static func horizontal(_ alignment: CanvasTextObject.Alignment) -> HorizontalAlignment {
        switch alignment {
        case .left: return .leading
        case .center: return .center
        case .right: return .trailing
        }
    }

    /// `#RRGGBB` → a colour; nil when unreadable.
    static func hex(_ raw: String) -> Color? {
        let hex = raw.hasPrefix("#") ? String(raw.dropFirst()) : raw
        guard hex.count == 6, let rgb = UInt32(hex, radix: 16) else { return nil }
        return Color(
            red: Double((rgb >> 16) & 0xff) / 255,
            green: Double((rgb >> 8) & 0xff) / 255,
            blue: Double(rgb & 0xff) / 255
        )
    }

    /// §2 Text frames: every drawn text's frame, gathered up the page.
    private struct TextFramesKey: PreferenceKey {
        static let defaultValue = TextFrames()

        static func reduce(value: inout TextFrames, nextValue: () -> TextFrames) {
            let next = nextValue()
            value.titleBlock = next.titleBlock ?? value.titleBlock
            value.subtitle = next.subtitle ?? value.subtitle
            value.dateLine = next.dateLine ?? value.dateLine
        }
    }

    /// §2 Accessibility (R-17). `editor`: the title and subtitle are buttons labelled "Title" and
    /// "Subtitle" with the drawn text as value; the text being edited is C-092's text field with
    /// the same label. Otherwise the title carries the header trait. The texts read date line,
    /// title, subtitle whatever the design.
    private struct SlotAccessibility: ViewModifier {
        let slot: Slot
        let text: String
        let isEditor: Bool
        let isEdited: Bool
        let onTap: () -> Void

        private var label: String {
            switch slot {
            case .eyebrow: return "Date line"
            case .title: return "Title"
            case .subtitle: return "Subtitle"
            }
        }

        private var readingOrder: Double {
            switch slot {
            case .eyebrow: return 3
            case .title: return 2
            case .subtitle: return 1
            }
        }

        func body(content: Content) -> some View {
            if isEdited {
                content
                    .accessibilityLabel(label)
                    .accessibilitySortPriority(readingOrder)
            } else if isEditor {
                content
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(label)
                    .accessibilityValue(text)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction(.default, onTap)
                    .accessibilitySortPriority(readingOrder)
            } else {
                content
                    .accessibilityAddTraits(slot == .title ? .isHeader : [])
                    .accessibilitySortPriority(readingOrder)
            }
        }
    }
}

private extension CoverPage.TextFrames {
    /// One text's frame, in its own field.
    init(_ slot: CoverPage.Slot, _ frame: CGRect) {
        self.init()
        switch slot {
        case .eyebrow: dateLine = frame
        case .title: titleBlock = frame
        case .subtitle: subtitle = frame
        }
    }
}

// MARK: - §2 layer 2: the designs' shapes

/// Which of §2's layers a pass of the page draws (see `CoverPage.layers`).
private enum CoverLayer {
    case all, shapes, texts
}

private struct CoverLayerKey: EnvironmentKey {
    static let defaultValue = CoverLayer.all
}

private extension EnvironmentValues {
    var coverLayer: CoverLayer {
        get { self[CoverLayerKey.self] }
        set { self[CoverLayerKey.self] = newValue }
    }
}

/// A design shape: drawn under the texts, takes no taps, read by no screen reader. The texts pass
/// lays it out but does not draw or name it.
private struct CoverDecoration: ViewModifier {
    let name: String
    @Environment(\.coverLayer) private var layer

    func body(content: Content) -> some View {
        content
            .opacity(layer == .texts ? 0 : 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .coverElement(name, when: layer != .texts)
    }
}

private extension View {
    /// A design shape: drawn under the texts, takes no taps, read by no screen reader.
    func decoration(_ name: String) -> some View {
        modifier(CoverDecoration(name: name))
    }

    /// Names the anatomy in the one pass that draws it.
    @ViewBuilder
    func coverElement(_ name: String, when condition: Bool) -> some View {
        if condition { ui2Element(name) } else { self }
    }
}

/// Where a line-art design sets its text block (cover-designs D1, proof v7). FLAGGED LITERALS —
/// every inset is the proof's, scaled × 440/393 when drawn (D14). The design's drawing is not
/// here: it is `CoverDesign.lineArt`, drawn by C-179 when the caller passes it.
private struct LineArtTextBlock {
    /// The block's top, or its bottom, in proof units; its left inset (the right is always 28).
    var top: CGFloat?
    var bottom: CGFloat?
    var left: CGFloat = 28
    var alignsLeft = false

    static func of(_ theme: CoverTheme) -> LineArtTextBlock {
        switch theme {
        case .summit: return LineArtTextBlock(top: 470)
        case .stillwaters: return LineArtTextBlock(top: 260)
        case .pathway: return LineArtTextBlock(bottom: 128, alignsLeft: true)
        case .doorway: return LineArtTextBlock(top: 600)
        case .vine: return LineArtTextBlock(top: 300, left: 128, alignsLeft: true)
        case .northstar: return LineArtTextBlock(top: 440)
        default: return LineArtTextBlock()
        }
    }
}

/// `viewfinder`'s four corner brackets.
private struct CornerBrackets: Shape {
    let length: CGFloat
    let line: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let inset = line / 2
        let r = rect.insetBy(dx: inset, dy: inset)
        path.move(to: CGPoint(x: r.minX, y: r.minY + length))
        path.addLine(to: CGPoint(x: r.minX, y: r.minY))
        path.addLine(to: CGPoint(x: r.minX + length, y: r.minY))
        path.move(to: CGPoint(x: r.maxX - length, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.minY + length))
        path.move(to: CGPoint(x: r.minX, y: r.maxY - length))
        path.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX + length, y: r.maxY))
        path.move(to: CGPoint(x: r.maxX - length, y: r.maxY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY - length))
        return path
    }
}

/// `frame`'s hairline frame, its top edge broken by `gap` around the centre for the date line.
private struct FrameOutline: Shape {
    let gap: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let half = min(gap / 2, rect.width / 2)
        path.move(to: CGPoint(x: rect.midX - half, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX + half, y: rect.minY))
        return path
    }
}

/// `notebook`'s ruled lines: one `line`-tall rule at the foot of every `pitch`.
private struct RuledLines: Shape {
    let pitch: CGFloat
    let line: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        var y = rect.minY + pitch - line
        while y < rect.maxY {
            path.addRect(CGRect(x: rect.minX, y: y, width: rect.width, height: line))
            y += pitch
        }
        return path
    }
}

/// `numeral`'s outline: the C-092 text drawn eight ways around its place in the stroke colour, then
/// once more in its place in the ground's colour, so a `width`-wide edge remains. C-092 takes no
/// blend or mask compositing, so the glyphs are knocked out by paint: over an image ground (D20b)
/// their inside shows the ground colour, not the image.
private struct OutlinedText<Content: View>: View {
    let make: (Color) -> Content
    let stroke: Color
    let knockout: Color
    let width: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<8, id: \.self) { index in
                let angle = Double(index) * .pi / 4
                make(stroke)
                    .offset(x: CGFloat(cos(angle)) * width, y: CGFloat(sin(angle)) * width)
                    .accessibilityHidden(true)
            }
            make(knockout).accessibilityHidden(true)
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
    }
}
