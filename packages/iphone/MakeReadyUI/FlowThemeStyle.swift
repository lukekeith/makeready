//
//  FlowThemeStyle.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-177-flow-theme-style in d2m (§2 geometry, §3 states, §4 props) — first landed
//  from activities-editor §60.6 (bible-themes SPEC D2–D4, design-proof.html §Bible themes). Bible themes are
//  read from a passed-in `DesignCatalogue` (member-preview D11).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// FlowThemeStyle — the render-only half of a Bible theme (activities-editor §60.6). The app
/// resolves a theme into stored block styles itself; this value carries only what storage cannot
/// hold: how verse numbers draw, where and how the citation draws, the quotation marks, the drop
/// cap, the italic, the decorations and the panel / split / band shapes. A data type: it draws
/// nothing. C-092 draws the verse styles; activities-editor and activities-player draw the rest.
///
/// Every hex here is theme data (bible-themes D1: "every value as drawn"), not a token.
struct FlowThemeStyle: Equatable, Sendable {
    /// bible-themes D2 — how a scripture block's verse numbers draw. `plain` is Blank slate:
    /// today's drawing, unchanged.
    enum VerseStyle: String, Sendable, CaseIterable {
        case superscript, lines, margin, pill, none, plain
    }

    /// bible-themes D4 — where the citation sits. Which side is the stored `blocks[]` order;
    /// `band` draws the first citation inside the band instead.
    enum CitePlacement: String, Sendable, CaseIterable {
        case top, bottom, badge, band
    }

    var verseStyle: VerseStyle
    var citePlacement: CitePlacement
    /// The text hex (the pill number's ink).
    var ink: String
    /// The decoration, verse-number and citation hex.
    var accent: String
    /// The `.badge` citation's text hex.
    var badgeInk: String
    /// The citation's C-092 font key (`sans` · `mono` · `serif` · `display` · `classic`).
    var citeFont: String
    /// The citation drawn uppercase with 0.14 em tracking; false = as typed, 0.02 em.
    var citeSmallCaps: Bool
    /// Every glyph of a scripture block in the face's italic.
    var italic: Bool
    /// A run-on passage wrapped in curly quotes (the single-verse tier).
    var quoteMarks: Bool
    /// The passage's first letter as a drop cap.
    var dropCap: Bool
    /// The panel's 6 × k `accent` top border.
    var panelTop: Bool
    /// The passage tier (9+ verses): the page scrolls only when the content overflows.
    var scrolls: Bool
    /// C-176 decoration names, in drawing order (`rule` · `side` · `frame` · `quote` · `ring` ·
    /// `dots` · `ruled` · `corners` · `cross` · `numeral` · `tab`).
    var decorations: [String]
    /// The panel fill hex (`#RRGGBB` or `#RRGGBBAA`); nil = no panel.
    var panel: String?
    /// The split fill hex, from 42% down; nil = no split.
    var split: String?
    /// The band fill hex, 190 × k across the top; nil = no band.
    var band: String?
    /// activities-editor §61.3 (bible-themes D1): the proof's content zone, insets in page units
    /// (440 wide); nil = today's layout.
    var zone: Zone?

    /// §61.3: the content zone's insets from the first 956-unit band's edges, page units.
    struct Zone: Equatable, Sendable {
        var top: CGFloat
        var bottom: CGFloat
        var left: CGFloat
        var right: CGFloat
    }

    init(
        verseStyle: VerseStyle = .plain,
        citePlacement: CitePlacement = .bottom,
        ink: String = "#111111",
        accent: String = "#111111",
        badgeInk: String = "#111111",
        citeFont: String = "sans",
        citeSmallCaps: Bool = true,
        italic: Bool = false,
        quoteMarks: Bool = false,
        dropCap: Bool = false,
        panelTop: Bool = false,
        scrolls: Bool = false,
        decorations: [String] = [],
        panel: String? = nil,
        split: String? = nil,
        band: String? = nil,
        zone: Zone? = nil
    ) {
        self.verseStyle = verseStyle
        self.citePlacement = citePlacement
        self.ink = ink
        self.accent = accent
        self.badgeInk = badgeInk
        self.citeFont = citeFont
        self.citeSmallCaps = citeSmallCaps
        self.italic = italic
        self.quoteMarks = quoteMarks
        self.dropCap = dropCap
        self.panelTop = panelTop
        self.scrolls = scrolls
        self.decorations = decorations
        self.panel = panel
        self.split = split
        self.band = band
        self.zone = zone
    }

    /// A theme hex (`#RRGGBB`, or `#RRGGBBAA` for a panel's opacity) as a colour; theme data, not
    /// a token. An unreadable value draws nothing.
    static func color(_ hex: String) -> Color {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6 || digits.count == 8, let value = UInt64(digits, radix: 16) else { return .clear }
        let rgb = digits.count == 8 ? value >> 8 : value
        let alpha = digits.count == 8 ? Double(value & 0xff) / 255 : 1
        return Color(
            red: Double((rgb >> 16) & 0xff) / 255,
            green: Double((rgb >> 8) & 0xff) / 255,
            blue: Double(rgb & 0xff) / 255
        ).opacity(alpha)
    }
}

// MARK: - Bible themes from the design catalogue (member-preview D11)

extension BibleTheme {
    /// member-preview D11: the Bible theme `id` in a served (or the built-in) catalogue, the value the app resolves
    /// into stored styles and a `FlowThemeStyle`; nil for an id the catalogue does not hold. Blank slate is not a
    /// served theme (D5): `blank` is always the built-in one. A verse style, cite placement, decoration or
    /// background this build cannot draw is left out, so the page draws its stored styles without it.
    /// lesson-theme-picker D17: its own list first, then the lesson-only Bible list (never the text one — text and
    /// Bible share `lt-` ids).
    static func named(_ id: String, in catalogue: DesignCatalogue) -> BibleTheme? {
        if id == "blank" { return BibleThemeCatalog.theme(id: id) }
        return (catalogue.bibleThemes.first { $0.id == id } ?? catalogue.lessonBibleThemes.first { $0.id == id })
            .map(BibleTheme.init(entry:))
    }

    /// The entry's default drawing (theme-artwork D4, D5, D7) as data; nil when it has none or its key is one this
    /// build cannot draw. Its own list first, then the lesson-only Bible list — the order `named(_:in:)` reads.
    static func lineArt(_ id: String, in catalogue: DesignCatalogue) -> (artKey: String, item: LineArtLayer.Item)? {
        let entry = catalogue.bibleThemes.first { $0.id == id } ?? catalogue.lessonBibleThemes.first { $0.id == id }
        guard let drawing = entry?.lineArt,
              DesignCatalogue.Known.drawable(drawing) else { return nil }
        return (drawing.artKey, drawing.item)
    }

    init(entry: DesignCatalogue.BibleThemeEntry) {
        let plain = Background.solid(entry.background.color ?? "#FFFFFF")
        let background: Background
        switch entry.background.kind {
        case "solid":
            background = plain
        case "photo":
            background = entry.background.stockId.map { .photo(stock: $0, wash: entry.background.wash ?? 0) } ?? plain
        case "tint":
            if let stock = entry.background.stockId, let rgb = entry.background.rgb {
                background = .tint(stock: stock, rgb: rgb)
            } else {
                background = plain
            }
        case "gradient":
            background = entry.background.css.map(Background.gradient) ?? plain
        default:
            background = plain
        }
        self.init(
            id: entry.id, name: entry.name, family: entry.family, background: background, ink: entry.ink,
            accent: entry.accent, font: entry.font, weight: entry.weight, sizes: entry.sizes, align: entry.alignments,
            verse: FlowThemeStyle.VerseStyle(rawValue: entry.verse) ?? .none,
            cite: FlowThemeStyle.CitePlacement(rawValue: entry.cite) ?? .bottom,
            citeFont: entry.citeFont, citeSmallCaps: entry.citeSmallCaps, italic: entry.italic, dropCap: entry.dropCap,
            decorations: entry.decorations.filter { DesignCatalogue.Known.bibleDecorations.contains($0) },
            badgeInk: entry.badgeInk, panel: entry.panel, split: entry.split, band: entry.band, pad: entry.padding,
            lineHeight: entry.lineHeight)
    }
}

// MARK: - Passed down to C-092

private struct FlowThemeStyleKey: EnvironmentKey {
    static let defaultValue: FlowThemeStyle? = nil
}

extension EnvironmentValues {
    /// The Bible theme a themed flow page hands every C-092 scripture block in it; nil (the
    /// default) draws every block as it is.
    var flowThemeStyle: FlowThemeStyle? {
        get { self[FlowThemeStyleKey.self] }
        set { self[FlowThemeStyleKey.self] = newValue }
    }
}

// MARK: - The page's own layers (activities-editor §60.1 · activities-player)

extension FlowThemeStyle {
    /// §60.1 × k: a proof value (393 wide) in canvas units (440 wide).
    static func wu(_ proof: CGFloat) -> CGFloat { proof * 440 / 393 }

    /// §61.1 (D9): the citation of each citation / scripture pair. `blocks` are the page's blocks in
    /// order, spacers included: a citation is a `text` block whose `role` is `citation`; for each
    /// scripture block, its citation is the unclaimed citation directly before it, else directly
    /// after it (the app writer's `BibleTheming.ordered`). Body text is never a citation. Answers
    /// each citation's index, the band's own (the first pair's) first.
    static func citationIndexes(blocks: [(kind: String, role: String?)]) -> [Int] {
        var result: [Int] = []
        for (index, block) in blocks.enumerated() where block.kind == "scripture" {
            let found = [index - 1, index + 1].first { neighbour in
                blocks.indices.contains(neighbour) && !result.contains(neighbour)
                    && blocks[neighbour].kind == "text" && blocks[neighbour].role == "citation"
            }
            if let found { result.append(found) }
        }
        return result
    }

    /// §61.3: a themed page's stack laid out inside `zone` in the first 956-unit band — each frame
    /// across the zone's width at its own height, the gaps between them kept; `centred` (short and
    /// medium) centres the stack in the zone, else (long and passage) it starts at the zone's top.
    /// A stack taller than the zone starts at its top and runs on down the page.
    static func zoned(_ frames: [CGRect], heights: [CGFloat], zone: Zone, centred: Bool) -> [CGRect] {
        guard !frames.isEmpty else { return [] }
        let gaps = frames.indices.map { index in index == 0 ? 0 : max(frames[index].minY - frames[index - 1].maxY, 0) }
        let total = zip(gaps, heights).reduce(0) { $0 + $1.0 + $1.1 }
        let room = 956 - zone.top - zone.bottom
        var top = zone.top + (centred ? max((room - total) / 2, 0) : 0)
        return frames.indices.map { index in
            top += gaps[index]
            let frame = CGRect(x: zone.left, y: top, width: 440 - zone.left - zone.right, height: heights[index])
            top = frame.maxY
            return frame
        }
    }
}

/// §60.1: what a themed Bible flow page draws under its blocks, in page units (440 wide): the
/// split, the band, the decorations, the panel round the content and the band's citation. The
/// first 956-unit band only, except the split, which runs to the page's bottom. Decorative: no
/// hit-testing, hidden from accessibility.
///
/// FLAGGED LITERAL — every geometry number is a design-proof.html value (`.d-*`, `themePhone()`)
/// × k (bible-themes D1: "every value as drawn"); theme artwork, no token.
struct FlowThemeLayers: View {
    let style: FlowThemeStyle
    /// The page's height in units (≥ 956).
    let pageHeight: CGFloat
    /// The content the panel wraps, page units; nil = no panel drawn.
    let content: CGRect?
    /// The band's citation (the first pair's); nil = none.
    let bandCitation: String?

    private static let band: CGFloat = 956
    private static let width: CGFloat = 440
    private func wu(_ value: CGFloat) -> CGFloat { FlowThemeStyle.wu(value) }
    private var accent: Color { FlowThemeStyle.color(style.accent) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let split = style.split {
                FlowThemeStyle.color(split)
                    .frame(width: Self.width, height: max(pageHeight - Self.band * 0.42, 0))
                    .offset(y: Self.band * 0.42)
                    .ui2Element("Split panel")
            }
            if let band = style.band {
                FlowThemeStyle.color(band)
                    .frame(width: Self.width, height: wu(190))
                    .ui2Element("Band")
            }
            ForEach(Array(style.decorations.enumerated()), id: \.offset) { _, name in
                if Self.paints(name) { decoration(name) }
            }
            if let panel = style.panel, let content {
                panelView(panel, around: content)
            }
            if let bandCitation, style.citePlacement == .band {
                FlowThemeCitation(text: bandCitation, style: style, inBand: true)
                    .frame(width: Self.width)
                    .offset(y: wu(110))
            }
        }
        .frame(width: Self.width, height: pageHeight, alignment: .topLeading)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .ui2Element("Flow theme layers")
    }

    /// C-177 §2 (theme-artwork D4, D5): whether this view paints `decoration`. `ring`, `cross` and
    /// `quote` stay in a style's `decorations` — the list also sets the text zone (F8) — but are
    /// drawn as C-179 line art from each Bible theme's default, so they are never painted here.
    /// Every other string answers true (an unknown one draws nothing).
    static func paints(_ decoration: String) -> Bool {
        !["ring", "cross", "quote"].contains(decoration)
    }

    /// §60.1 panel: the content padded 22 × k, 14 × k rounded, a 6 × k accent top border when
    /// `panelTop`.
    private func panelView(_ fill: String, around content: CGRect) -> some View {
        let rect = content.insetBy(dx: -wu(22), dy: -wu(22))
        let shape = RoundedRectangle(cornerRadius: wu(14))
        return shape.fill(FlowThemeStyle.color(fill))
            .overlay(alignment: .top) {
                if style.panelTop { accent.frame(height: wu(6)) }
            }
            .clipShape(shape)
            .frame(width: rect.width, height: rect.height)
            .offset(x: rect.minX, y: rect.minY)
            .ui2Element("Panel")
    }

    @ViewBuilder
    private func decoration(_ name: String) -> some View {
        switch name {
        case "rule":
            accent.frame(width: wu(40), height: wu(4))
                .offset(x: (Self.width - wu(40)) / 2, y: wu(120)).ui2Element("Rule")
        case "tab":
            accent.frame(width: wu(56), height: wu(6))
                .offset(x: wu(28), y: wu(120)).ui2Element("Tab")
        case "side":
            accent.frame(width: wu(4), height: Self.band - wu(260))
                .offset(x: wu(16), y: wu(130)).ui2Element("Side")
        case "frame":
            Rectangle().strokeBorder(accent.opacity(0.75), lineWidth: wu(1.5))
                .frame(width: Self.width - wu(32), height: Self.band - wu(200))
                .offset(x: wu(16), y: wu(100)).ui2Element("Frame")
        case "corners":
            FlowThemeCorners(arm: wu(24))
                .stroke(accent, lineWidth: wu(2))
                .frame(width: Self.width - wu(32), height: Self.band - wu(200))
                .offset(x: wu(16), y: wu(100)).ui2Element("Corners")
        case "numeral":
            // The proof strokes "23" (1.6 × k, accent, 0.35); SwiftUI has no text stroke, so the
            // numeral is filled at a lower opacity.
            SwiftUI.Text(verbatim: "23")
                .font(CanvasTextObject.Font.display.face(weight: .bold, size: wu(220)))
                .foregroundStyle(accent.opacity(0.16))
                .fixedSize()
                .offset(x: wu(10), y: wu(80)).ui2Element("Numeral")
        case "dots":
            Canvas { context, size in
                let pitch = wu(22)
                let radius = wu(1.4)
                var y = pitch / 2
                while y < size.height {
                    var x = pitch / 2
                    while x < size.width {
                        context.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                                     with: .color(FlowThemeStyle.color(style.ink).opacity(0.18)))
                        x += pitch
                    }
                    y += pitch
                }
            }
            .frame(width: Self.width, height: Self.band).ui2Element("Dots")
        case "ruled":
            Canvas { context, size in
                let pitch = wu(30)
                var y = pitch - wu(1)
                while y < size.height {
                    context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: wu(1))),
                                 with: .color(Color(red: 70 / 255, green: 110 / 255, blue: 170 / 255).opacity(0.25)))
                    y += pitch
                }
                context.fill(Path(CGRect(x: wu(20), y: 0, width: wu(1.5), height: size.height)),
                             with: .color(Color(red: 210 / 255, green: 60 / 255, blue: 60 / 255).opacity(0.5)))
            }
            .frame(width: Self.width, height: Self.band).ui2Element("Ruled")
        default:
            EmptyView()
        }
    }
}

/// The four L corners of `corners`.
private struct FlowThemeCorners: Shape {
    let arm: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + arm))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + arm, y: rect.minY))
        path.move(to: CGPoint(x: rect.maxX - arm, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + arm))
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY - arm))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + arm, y: rect.maxY))
        path.move(to: CGPoint(x: rect.maxX - arm, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - arm))
        return path
    }
}

/// §60.1 citation styling, amended by §61.2 (D10): the citation draws in the block's STORED font,
/// size and colour (the app writes the theme's values there on apply, so a leader's edit shows),
/// 700; render-only stay the case and tracking (uppercase with 0.14 em when `citeSmallCaps`, else
/// as typed, 0.02 em), the `.badge` capsule (fill `accent`, padding 5 / 12 × k, `badgeInk` text,
/// 0.08 em) and the band (`#F4EFE3`, 14 × k, 0.3 em, centred).
struct FlowThemeCitation: View {
    let text: String
    let style: FlowThemeStyle
    var inBand: Bool = false
    /// The block's own alignment, `left` · `center` · `right` (not in the band).
    var alignment: String = "left"
    /// §61.2: the block's stored font, size and colour.
    var font: CanvasTextObject.Font = .sans
    var size: CGFloat = 13
    var color: Color = .clear

    private func wu(_ value: CGFloat) -> CGFloat { FlowThemeStyle.wu(value) }

    var body: some View {
        if inBand {
            // FLAGGED LITERAL — design-proof.html `bandCite`: #F4EFE3, 700, 14 × k, 0.3 em.
            label(size: wu(14), tracking: 0.3, upper: true, font: .sans)
                .foregroundStyle(FlowThemeStyle.color("#F4EFE3"))
                .frame(maxWidth: .infinity)
                .ui2Element("Band citation")
        } else if style.citePlacement == .badge {
            label(size: size, tracking: 0.08, upper: style.citeSmallCaps, font: font)
                .foregroundStyle(FlowThemeStyle.color(style.badgeInk))
                .padding(.vertical, wu(5))
                .padding(.horizontal, wu(12))
                .background(Capsule().fill(FlowThemeStyle.color(style.accent)))
                .frame(maxWidth: .infinity, alignment: frameAlignment)
                .ui2Element("Citation badge")
        } else {
            label(size: size, tracking: style.citeSmallCaps ? 0.14 : 0.02, upper: style.citeSmallCaps, font: font)
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, alignment: frameAlignment)
                .ui2Element("Citation")
        }
    }

    private var frameAlignment: SwiftUI.Alignment {
        switch alignment {
        case "center": return .center
        case "right": return .trailing
        default: return .leading
        }
    }

    private func label(size: CGFloat, tracking: CGFloat, upper: Bool, font: CanvasTextObject.Font) -> some View {
        SwiftUI.Text(verbatim: upper ? text.uppercased() : text)
            .font(font.face(weight: .bold, size: size))
            .tracking(size * tracking)
            .multilineTextAlignment(alignment == "center" || inBand ? .center : .leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// §60.1 scroll only on overflow: the passage tier's 92% fade, fixed to the viewport while the
/// page scrolls under it (C-091's `ActivityCanvasViewportFixed`). Applied inside C-091's slot.
struct FlowThemeFadeMask: ViewModifier {
    let active: Bool
    /// The viewport's height in page units.
    let viewport: CGFloat

    func body(content: Content) -> some View {
        if active {
            content.mask(alignment: .topLeading) {
                ActivityCanvasViewportFixed {
                    LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.92),
                                           .init(color: .clear, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: viewport)
                }
            }
        } else {
            content
        }
    }
}
