//
//  FlowThemeStyle.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from activities-editor §60.6 in d2m (bible-themes SPEC D2–D4, design-proof.html
//  §Bible themes). PREVIEW ONLY: referenced by no screen, route, tab or flag.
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
        band: String? = nil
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

    /// The first citation / scripture pair of `kinds` (block kinds in page order, `scripture` or
    /// anything else): for each scripture, its citation is the text block just above it, else the
    /// one just below. Answers each citation's index, the band's own (the first) first.
    static func citationIndexes(kinds: [String]) -> [Int] {
        var result: [Int] = []
        for (index, kind) in kinds.enumerated() where kind == "scripture" {
            if index > 0, kinds[index - 1] != "scripture", kinds[index - 1] != "spacer", !result.contains(index - 1) {
                result.append(index - 1)
            } else if index + 1 < kinds.count, kinds[index + 1] != "scripture", kinds[index + 1] != "spacer" {
                result.append(index + 1)
            }
        }
        return result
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
                decoration(name)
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
        case "quote":
            SwiftUI.Text(verbatim: "\u{201C}")
                .font(CanvasTextObject.Font.classic.face(weight: .bold, size: wu(200)))
                .foregroundStyle(accent.opacity(0.22))
                .fixedSize()
                .offset(x: wu(18), y: wu(70)).ui2Element("Quote")
        case "ring":
            Circle().strokeBorder(accent.opacity(0.6), lineWidth: wu(2))
                .frame(width: wu(300), height: wu(300))
                .offset(x: wu(393 - 300 + 140), y: wu(60)).ui2Element("Ring")
        case "cross":
            ZStack(alignment: .topLeading) {
                accent.frame(width: wu(2), height: wu(42)).offset(x: wu(13))
                accent.frame(width: wu(28), height: wu(2)).offset(y: wu(42) * 0.3)
            }
            .frame(width: wu(28), height: wu(42), alignment: .topLeading)
            .offset(x: (Self.width - wu(28)) / 2, y: wu(104)).ui2Element("Cross")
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

/// §60.1 citation styling: `.top` / `.bottom` 13 × k, 700, 0.14 em tracking, uppercase when
/// `citeSmallCaps` (else as typed, 0.02 em), `accent`, `citeFont`; `.badge` an accent capsule,
/// padding 5 / 12 × k, `badgeInk` text, 0.08 em; in the band `#F4EFE3`, 14 × k, 0.3 em, centred.
struct FlowThemeCitation: View {
    let text: String
    let style: FlowThemeStyle
    var inBand: Bool = false
    /// The block's own alignment, `left` · `center` · `right` (not in the band).
    var alignment: String = "left"

    private func wu(_ value: CGFloat) -> CGFloat { FlowThemeStyle.wu(value) }

    private var font: CanvasTextObject.Font {
        switch style.citeFont {
        case "mono": return .mono
        case "serif": return .serif
        case "display": return .display
        case "classic": return .classic
        default: return .sans
        }
    }

    var body: some View {
        if inBand {
            // FLAGGED LITERAL — design-proof.html `bandCite`: #F4EFE3, 700, 14 × k, 0.3 em.
            label(size: wu(14), tracking: 0.3, upper: true, font: .sans)
                .foregroundStyle(FlowThemeStyle.color("#F4EFE3"))
                .frame(maxWidth: .infinity)
                .ui2Element("Band citation")
        } else if style.citePlacement == .badge {
            label(size: wu(13), tracking: 0.08, upper: style.citeSmallCaps, font: font)
                .foregroundStyle(FlowThemeStyle.color(style.badgeInk))
                .padding(.vertical, wu(5))
                .padding(.horizontal, wu(12))
                .background(Capsule().fill(FlowThemeStyle.color(style.accent)))
                .frame(maxWidth: .infinity, alignment: frameAlignment)
                .ui2Element("Citation badge")
        } else {
            label(size: wu(13), tracking: style.citeSmallCaps ? 0.14 : 0.02, upper: style.citeSmallCaps, font: font)
                .foregroundStyle(FlowThemeStyle.color(style.accent))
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
