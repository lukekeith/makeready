//
//  TextThemeDecorations.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-176-textthemedecorations in d2m (§2 geometry, §2b decorations, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// C-176 TextThemeDecorations — a text theme's decoration layer, drawn under the text objects of a
/// themed canvas text page (text-themes D8).
///
/// §2 Frame (R-16): fills the width it is given; `u = width / 440` scales every canvas unit. Its
/// intrinsic height is the first band, `956 × u`; a caller that gives it the whole page (long text
/// grows the page past 956) gets that height: the split panel, the arch fill and the card panel
/// reach below the band (OQ-C-176-4), and the decorations that wrap or run beside the text — frame,
/// corners, side bar, ruled lines, dots — cover the whole page (owner 2026-12-14, superseding
/// OQ-C-176-4 for those five). It clips to its bounds and paints no page background.
///
/// §2 Layer order, bottom → top, as the proof stacks them: the arch fill and the split panel
/// (`background()`), the theme's other decorations in catalogue order (`decorations()`), the card
/// panel (`themePhone()`).
///
/// Pure and decorative (R-02, R-04, R-19): no state, no side effects, no interaction — hit-testing
/// is off so canvas taps reach C-091, and the layer is hidden from accessibility (§2).
///
/// Every geometry number below is a proof value through `TextTheme.wu` (§1 deviation 2) —
/// FLAGGED LITERAL — C-176 §2b: artwork coordinates in canvas units, no spacing/radius token.
/// Colours are the theme's own (C-175 catalogue data); the fixed ones are flagged where they sit.
struct TextThemeDecorations: View {
    /// §4 `theme` — the theme to decorate (C-175).
    let theme: TextTheme
    /// §4 `tier` — places the card panel only: centred in the zone for short/medium, at its top for
    /// long (SPEC D4).
    let tier: TextTheme.Tier
    /// §4 `contentHeight` — the measured height of the stacked text objects, 440 units; sizes the
    /// card panel only (OQ-C-176-2).
    let contentHeight: CGFloat

    /// §2b `B` — the first band's height in canvas units.
    private static let band: CGFloat = 956
    /// §2b — the canvas width in units.
    private static let canvasWidth: CGFloat = 440

    var body: some View {
        TextThemeBandLayout {
            GeometryReader { proxy in
                let u = proxy.size.width / Self.canvasWidth
                ZStack(alignment: .topLeading) {
                    ground(u: u, height: proxy.size.height)
                    shapes(u: u, span: Self.span(height: proxy.size.height, u: u))
                    panel(u: u)
                }
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            }
        }
        .clipped()
        .allowsHitTesting(false)
        .ui2Element("TextThemeDecorations")
        .accessibilityHidden(true)
    }

    // MARK: - Layer 1 — arch fill, split panel (`background()`)

    @ViewBuilder
    private func ground(u: CGFloat, height: CGFloat) -> some View {
        ForEach(Array(theme.decorations.enumerated()), id: \.offset) { _, decoration in
            switch decoration {
            case .arch:
                arch(u: u, height: height)
            case .split(let color):
                split(color: color, u: u, height: height)
            default:
                EmptyView()
            }
        }
    }

    /// §2b split (Meadow): the theme's split fill from 42% of the band to the view's bottom
    /// (OQ-C-176-4).
    private func split(color: String, u: CGFloat, height: CGFloat) -> some View {
        // FLAGGED LITERAL — C-176 §2b: top 42% of the band.
        let top = Self.band * 0.42 * u
        return Self.color(color)
            .frame(width: Self.canvasWidth * u, height: max(height - top, 0))
            .ui2Element("Split panel")
            .offset(y: top)
    }

    /// §2b arch (Window): the `.window` base colour across the view with an arch-shaped hole over
    /// the page's own photo (§1 deviation 3, OQ-C-176-3); the fill runs to the view's bottom
    /// (OQ-C-176-4). A theme with `.arch` but no `.window` background has no base colour to paint.
    @ViewBuilder
    private func arch(u: CGFloat, height: CGFloat) -> some View {
        if case .window(let base, _) = theme.background {
            ArchFill(
                hole: CGRect(
                    x: TextTheme.wu(70) * u,
                    y: TextTheme.wu(110) * u,
                    width: (Self.canvasWidth - 2 * TextTheme.wu(70)) * u,
                    height: TextTheme.wu(250) * u
                ),
                topRadius: TextTheme.wu(120) * u,
                bottomRadius: TextTheme.wu(6) * u
            )
            .fill(Self.color(base), style: FillStyle(eoFill: true))
            .frame(width: Self.canvasWidth * u, height: max(height, Self.band * u))
            .ui2Element("Arch window")
        }
    }

    // MARK: - Layer 2 — decorations in catalogue order (`decorations()`)

    @ViewBuilder
    private func shapes(u: CGFloat, span: CGFloat) -> some View {
        let accent = Self.color(theme.accent)
        ForEach(Array(theme.decorations.enumerated()), id: \.offset) { _, decoration in
            switch decoration {
            case .rule: rule(accent, u: u)
            case .side: side(accent, u: u, span: span)
            case .frame: frame(accent, u: u, span: span)
            case .quote: quote(accent, u: u)
            case .ring: ring(accent, u: u)
            case .dots: dots(u: u, span: span)
            case .ruled: ruled(u: u, span: span)
            case .corners: corners(accent, u: u, span: span)
            case .cross: cross(accent, u: u)
            case .tab: tab(accent, u: u)
            case .arch, .split, .panel: EmptyView()
            }
        }
    }

    /// §2b rule: 40 × 4, centred on x, top 120.
    private func rule(_ accent: Color, u: CGFloat) -> some View {
        let width = TextTheme.wu(40)
        return accent
            .frame(width: width * u, height: TextTheme.wu(4) * u)
            .ui2Element("Rule")
            .offset(x: (Self.canvasWidth - width) / 2 * u, y: TextTheme.wu(120) * u)
    }

    /// §2b side: w 4, left 16, top 130, bottom 130 — of the page (`span`), so it runs beside long text.
    private func side(_ accent: Color, u: CGFloat, span: CGFloat) -> some View {
        let top = TextTheme.wu(130)
        return accent
            .frame(width: TextTheme.wu(4) * u, height: (span - 2 * top) * u)
            .ui2Element("Side bar")
            .offset(x: TextTheme.wu(16) * u, y: top * u)
    }

    /// §2b frame: a 1.5 line inside the inset 100 / 16 / 100 / 16 rect, accent @ 0.75.
    private func frame(_ accent: Color, u: CGFloat, span: CGFloat) -> some View {
        let rect = Self.frameRect(span: span)
        return Rectangle()
            .strokeBorder(accent, lineWidth: TextTheme.wu(1.5) * u)
            // FLAGGED LITERAL — C-176 §2: frame opacity 0.75, no token.
            .opacity(0.75)
            .frame(width: rect.width * u, height: rect.height * u)
            .ui2Element("Frame")
            .offset(x: rect.minX * u, y: rect.minY * u)
    }

    /// §2b quote: "“" in the `classic` face at Bold (§1 deviation 1), 200 size, line-height 1,
    /// left 18, top 70 (the top of the line box), accent @ 0.22.
    private func quote(_ accent: Color, u: CGFloat) -> some View {
        let size = TextTheme.wu(200) * u
        let metrics = CanvasTextObject.Font.classic.uiFont(weight: .bold, size: size)
        // CSS line-height 1: the glyph's ascent + descent sits centred in a box `size` tall, so the
        // text's own top lands half the difference above the line box's top.
        let lineBoxInset = (size - (metrics.ascender - metrics.descender)) / 2
        return Text("\u{201C}")
            .font(CanvasTextObject.Font.classic.face(weight: .bold, size: size))
            .foregroundStyle(accent)
            // FLAGGED LITERAL — C-176 §2: quote opacity 0.22, no token.
            .opacity(0.22)
            .fixedSize()
            .ui2Element("Quote mark")
            .offset(x: TextTheme.wu(18) * u, y: TextTheme.wu(70) * u + lineBoxInset)
    }

    /// §2b ring: ⌀300 with a 2 line, right −140, top 60, accent @ 0.6; clipped at the right edge.
    private func ring(_ accent: Color, u: CGFloat) -> some View {
        let diameter = TextTheme.wu(300)
        return Circle()
            .strokeBorder(accent, lineWidth: TextTheme.wu(2) * u)
            // FLAGGED LITERAL — C-176 §2: ring opacity 0.6, no token.
            .opacity(0.6)
            .frame(width: diameter * u, height: diameter * u)
            .ui2Element("Ring")
            .offset(x: (Self.canvasWidth + TextTheme.wu(140) - diameter) * u, y: TextTheme.wu(60) * u)
    }

    /// §2b dots: a dot grid over the first band — r 1.4 softening to 1.6, tile 22, each dot at its
    /// tile's centre — in ink @ 0.18.
    private func dots(u: CGFloat, span: CGFloat) -> some View {
        let ink = Self.color(theme.ink)
        let tile = TextTheme.wu(22) * u
        let solid = TextTheme.wu(1.4) * u
        let edge = TextTheme.wu(1.6) * u
        return Canvas { context, size in
            let shading = GraphicsContext.Shading.radialGradient(
                Gradient(stops: [
                    .init(color: ink, location: 0),
                    .init(color: ink, location: solid / edge),
                    .init(color: ink.opacity(0), location: 1)
                ]),
                center: .zero,
                startRadius: 0,
                endRadius: edge
            )
            var y = tile / 2
            while y < size.height + edge {
                var x = tile / 2
                while x < size.width + edge {
                    var dot = context
                    dot.translateBy(x: x, y: y)
                    dot.fill(Path(ellipseIn: CGRect(x: -edge, y: -edge, width: edge * 2, height: edge * 2)), with: shading)
                    x += tile
                }
                y += tile
            }
        }
        // FLAGGED LITERAL — C-176 §2: dots opacity 0.18, no token.
        .opacity(0.18)
        .frame(width: Self.canvasWidth * u, height: span * u)
        .ui2Element("Dots")
    }

    /// §2b ruled + margin: a 1-tall line at 29–30 of every 30 over the first band, and the margin
    /// line at left 20, w 1.5, the full band.
    private func ruled(u: CGFloat, span: CGFloat) -> some View {
        let pitch = TextTheme.wu(30) * u
        let line = TextTheme.wu(1) * u
        return ZStack(alignment: .topLeading) {
            Canvas { context, size in
                var path = Path()
                var top = pitch - line
                while top < size.height {
                    path.addRect(CGRect(x: 0, y: top, width: size.width, height: min(line, size.height - top)))
                    top += pitch
                }
                context.fill(path, with: .color(Self.ruledLine))
            }
            .frame(width: Self.canvasWidth * u, height: span * u)
            .ui2Element("Ruled lines")

            Self.margin
                .frame(width: TextTheme.wu(1.5) * u, height: span * u)
                .ui2Element("Margin")
                .offset(x: TextTheme.wu(20) * u)
        }
    }

    /// §2b corners: four 24 × 24 L brackets with a 2 line, at the corners of the frame's rect.
    private func corners(_ accent: Color, u: CGFloat, span: CGFloat) -> some View {
        let rect = Self.frameRect(span: span)
        let arm = TextTheme.wu(24)
        let points = [
            CGPoint(x: rect.minX, y: rect.minY),
            CGPoint(x: rect.maxX - arm, y: rect.minY),
            CGPoint(x: rect.minX, y: rect.maxY - arm),
            CGPoint(x: rect.maxX - arm, y: rect.maxY - arm)
        ]
        return ZStack(alignment: .topLeading) {
            ForEach(points.indices, id: \.self) { index in
                CornerBracket(corner: index, line: TextTheme.wu(2) * u)
                    .fill(accent)
                    .frame(width: arm * u, height: arm * u)
                    .ui2Element("Corner \(index + 1)")
                    .offset(x: points[index].x * u, y: points[index].y * u)
            }
        }
    }

    /// §2b cross: a 28 × 42 box centred on x, top 104; a full-height bar 2 wide down its middle and
    /// a crossbar 2 tall at 30% of its height.
    private func cross(_ accent: Color, u: CGFloat) -> some View {
        let width = TextTheme.wu(28)
        let height = TextTheme.wu(42)
        let line = TextTheme.wu(2)
        return ZStack(alignment: .topLeading) {
            accent
                .frame(width: line * u, height: height * u)
                .offset(x: (width - line) / 2 * u)
            accent
                .frame(width: width * u, height: line * u)
                // FLAGGED LITERAL — C-176 §2b: crossbar at 30% of the box.
                .offset(y: height * 0.3 * u)
        }
        .frame(width: width * u, height: height * u, alignment: .topLeading)
        .ui2Element("Cross")
        .offset(x: (Self.canvasWidth - width) / 2 * u, y: TextTheme.wu(104) * u)
    }

    /// §2b tab: 56 × 6, left 28, top 120.
    private func tab(_ accent: Color, u: CGFloat) -> some View {
        accent
            .frame(width: TextTheme.wu(56) * u, height: TextTheme.wu(6) * u)
            .ui2Element("Tab")
            .offset(x: TextTheme.wu(28) * u, y: TextTheme.wu(120) * u)
    }

    // MARK: - Layer 3 — the card panel (`themePhone()`)

    /// §2b panel: the zone's width, `contentHeight` + 2 × 22 tall (+ 6 for the top band), radius
    /// 14; centred in the zone for short/medium, at the zone's top for long (SPEC D4). Index card
    /// draws its accent band on the top edge, inside the radius.
    @ViewBuilder
    private func panel(u: CGFloat) -> some View {
        ForEach(Array(theme.decorations.enumerated()), id: \.offset) { _, decoration in
            if case let .panel(color, opacity, topBorder) = decoration {
                let zone = theme.zone
                let band = topBorder ? TextTheme.wu(6) : 0
                let height = contentHeight + 2 * TextTheme.wu(22) + band
                let top = tier == .long ? zone.minY : zone.midY - height / 2
                let shape = RoundedRectangle(cornerRadius: TextTheme.wu(14) * u, style: .circular)
                ZStack(alignment: .top) {
                    Self.color(color).opacity(opacity)
                    if topBorder {
                        Self.color(theme.accent)
                            .frame(height: band * u)
                            .ui2Element("Top band")
                    }
                }
                .frame(width: zone.width * u, height: height * u)
                .clipShape(shape)
                .ui2Element("Card panel")
                .offset(x: zone.minX * u, y: top * u)
            }
        }
    }

    // MARK: - Fixed values

    /// §2b frame / corners rect: inset 100 / 16 / 100 / 16 in proof units, in canvas units.
    /// `span` is the page's height in canvas units, so the frame encloses text longer than one band.
    static func frameRect(span: CGFloat) -> CGRect {
        let x = TextTheme.wu(16)
        let y = TextTheme.wu(100)
        return CGRect(x: x, y: y, width: canvasWidth - 2 * x, height: span - 2 * y)
    }

    /// The height the page-long decorations cover, in canvas units: the first band, or the whole
    /// page when long text grows it past the band (owner 2026-12-14 — a decoration that wraps text
    /// grows with the text). Frame, corners, side bar, ruled lines and dots use it; the accents
    /// placed from the top (rule, tab, quote, ring, cross) do not move.
    static func span(height: CGFloat, u: CGFloat) -> CGFloat {
        guard u > 0 else { return band }
        return max(band, height / u)
    }

    // FLAGGED LITERAL — C-176 §2: ruled line rgba(70,110,170,0.25), no token (theme artwork, SPEC D1).
    private static let ruledLine = Color(red: 70 / 255, green: 110 / 255, blue: 170 / 255).opacity(0.25)
    // FLAGGED LITERAL — C-176 §2: margin rgba(210,60,60,0.5), no token (theme artwork, SPEC D1).
    private static let margin = Color(red: 210 / 255, green: 60 / 255, blue: 60 / 255).opacity(0.5)

    /// A C-175 catalogue hex (`#RRGGBB`); catalogue data, not a token (§2). An unreadable value
    /// draws nothing.
    private static func color(_ hex: String) -> Color {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6, let rgb = UInt32(digits, radix: 16) else { return .clear }
        return Color(
            red: Double((rgb >> 16) & 0xff) / 255,
            green: Double((rgb >> 8) & 0xff) / 255,
            blue: Double(rgb & 0xff) / 255
        )
    }
}

// MARK: - Sizing

/// §2 Frame: the width it is given; the height it is given, or the first band (`956 × u`) when the
/// caller leaves the height open.
private struct TextThemeBandLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 440
        return CGSize(width: width, height: proposal.height ?? width * 956 / 440)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}

// MARK: - Shapes

/// §2b arch: the view's rect with an arch-shaped hole (top radii `topRadius`, bottom radii
/// `bottomRadius`), filled even-odd so the hole shows the page's photo.
private struct ArchFill: Shape {
    let hole: CGRect
    let topRadius: CGFloat
    let bottomRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addPath(
            UnevenRoundedRectangle(
                topLeadingRadius: topRadius,
                bottomLeadingRadius: bottomRadius,
                bottomTrailingRadius: bottomRadius,
                topTrailingRadius: topRadius,
                style: .circular
            )
            .path(in: hole)
        )
        return path
    }
}

/// §2b corners: one L bracket filling its square, the line inside the box's edge (the proof's
/// `border-box`). `corner` 0 top-left, 1 top-right, 2 bottom-left, 3 bottom-right.
private struct CornerBracket: Shape {
    let corner: Int
    let line: CGFloat

    func path(in rect: CGRect) -> Path {
        let right = corner == 1 || corner == 3
        let bottom = corner == 2 || corner == 3
        var path = Path()
        path.addRect(CGRect(x: rect.minX, y: bottom ? rect.maxY - line : rect.minY, width: rect.width, height: line))
        path.addRect(CGRect(x: right ? rect.maxX - line : rect.minX, y: rect.minY, width: line, height: rect.height))
        return path
    }
}
