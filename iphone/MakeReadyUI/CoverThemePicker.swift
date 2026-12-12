//
//  CoverThemePicker.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-172-coverthemepicker in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

// `CoverTheme` moved to CoverPage.swift (C-173, cover-designs D17). The picker keeps drawing its
// four thumbnails; `top` and `bottom` are now `numeral` and `band` (cover-designs D1).

/// C-172 CoverThemePicker — a row of four cover-theme thumbnails, one selected.
///
/// Width-driven (R-16): the row is leading-aligned in the width it is given and 95 tall; it
/// paints no background and adds no outer padding. It holds no selection of its own (R-01): the
/// outline sits on whichever thumbnail `selected` names and moves only when the caller passes a
/// new value.
struct CoverThemePicker: View {

    /// C-172 §4 `selected` — the theme whose thumbnail carries the outline. Required.
    let selected: CoverTheme
    /// C-172 §4 `enabled` — false: no thumbnail is tappable and `onSelect` never fires; the row
    /// dims (OQ-C-172-002). Defaults to true (§4).
    var enabled: Bool = true
    /// C-172 §4 `onSelect` — called with the tapped thumbnail's theme, the selected one
    /// included (R-03, R-33). No render effect; defaulted to a no-op.
    var onSelect: (CoverTheme) -> Void = { _ in }

    /// C-172 §2's literal geometry.
    private enum Geometry {
        /// GAP — C-172 §2: thumbnail 60 × 95, no size token.
        static let thumbnail = CGSize(width: 60, height: 95)
        /// GAP — C-172 §2: title bar 34 × 15, no size token.
        static let titleBar = CGSize(width: 34, height: 15)
        /// GAP — C-172 §2: subtitle bar 19 × 5, no size token.
        static let subtitleBar = CGSize(width: 19, height: 5)
        /// GAP — C-172 §2: small-line bar 35 × 2, no size token.
        static let smallLineBar = CGSize(width: 35, height: 2)
        /// FLAGGED LITERAL — C-172 §2: every bar has a 1pt corner, no radius token is 1.
        static let barCorner: CGFloat = 1
        /// FLAGGED LITERAL — C-172 §2: the selected outline is a 1pt stroke, as drawn on 4938:45172.
        static let outline: CGFloat = 1
        /// GAP — OQ-C-172-002 ruling: the whole row at 50% opacity while disabled, no opacity token.
        static let disabledOpacity: Double = 0.5
    }

    /// Where a theme's three bars sit, as x, y from the thumbnail's top-left corner.
    private struct BarLayout {
        let smallLine: CGPoint
        let title: CGPoint
        let subtitle: CGPoint
    }

    /// The four thumbnails, in picker order (the old middle · top · center · bottom).
    static let themes: [CoverTheme] = [.middle, .numeral, .center, .band]

    /// GAP — C-172 §2 "Bar positions per theme": measured positions, no spacing token.
    private func layout(of theme: CoverTheme) -> BarLayout {
        switch theme {
        case .middle:
            return BarLayout(smallLine: CGPoint(x: 7, y: 32), title: CGPoint(x: 7, y: 37),
                             subtitle: CGPoint(x: 7, y: 55))
        case .numeral:
            return BarLayout(smallLine: CGPoint(x: 7, y: 87), title: CGPoint(x: 7, y: 8),
                             subtitle: CGPoint(x: 7, y: 26))
        case .center:
            return BarLayout(smallLine: CGPoint(x: 13, y: 88), title: CGPoint(x: 13, y: 36),
                             subtitle: CGPoint(x: 21, y: 54))
        case .band:
            return BarLayout(smallLine: CGPoint(x: 7, y: 7), title: CGPoint(x: 7, y: 65),
                             subtitle: CGPoint(x: 7, y: 83))
        default:
            return layout(of: .middle)
        }
    }

    /// §2 Accessibility (R-17): the contract's own wording.
    private func label(of theme: CoverTheme) -> String {
        switch theme {
        case .middle: return "Middle theme"
        case .numeral: return "Top theme"
        case .center: return "Center theme"
        case .band: return "Bottom theme"
        default: return "\(theme.rawValue.capitalized) theme"
        }
    }

    private var thumbnailShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Token.Radius.cardSm)       // §2 Thumbnail: `radius-card-sm`
    }

    var body: some View {
        // §2 Row: fixed order middle, top, center, bottom. OQ-C-172-001 ruling: the gap is
        // `space-step-12`, not the 11 drawn.
        HStack(spacing: Token.Space.step12) {
            ForEach(Array(Self.themes.enumerated()), id: \.element) { index, theme in
                thumbnail(theme)
                    .ui2Element("Thumbnail \(index + 1)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // OQ-C-172-002 ruling: disabled dims the whole row; the outline stays.
        .opacity(enabled ? 1 : Geometry.disabledOpacity)
        .ui2Element("CoverThemePicker")
    }

    /// §2 Thumbnail — one tap target, 60 × 95.
    private func thumbnail(_ theme: CoverTheme) -> some View {
        let bars = layout(of: theme)
        let isSelected = theme == selected
        // `SwiftUI.Button`: MakeReadyUI declares its own `Button`.
        return SwiftUI.Button {
            onSelect(theme)
        } label: {
            ZStack(alignment: .topLeading) {
                thumbnailShape.fill(Token.white10)
                bar("Small-line bar", Geometry.smallLineBar, at: bars.smallLine)
                bar("Title bar", Geometry.titleBar, at: bars.title)
                bar("Subtitle bar", Geometry.subtitleBar, at: bars.subtitle)
            }
            .frame(width: Geometry.thumbnail.width, height: Geometry.thumbnail.height, alignment: .topLeading)
            .clipShape(thumbnailShape)                            // §2: content clipped
            .overlay {
                // strokeBorder keeps the stroke inside the 60 × 95 bounds (§2); the bars do not
                // move when a thumbnail becomes selected.
                if isSelected {
                    thumbnailShape
                        .strokeBorder(Token.white100, lineWidth: Geometry.outline)
                        .ui2Element("Selected outline")
                }
            }
            .contentShape(thumbnailShape)
        }
        // OQ-C-172-003 ruling: no pressed look; the outline moving is the feedback.
        .buttonStyle(NoPressedLook())
        // §2: while `enabled` is false nothing is tappable and each is marked not enabled.
        .disabled(!enabled)
        .accessibilityLabel(label(of: theme))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// One bar: `color-white-20`, 1pt corner, placed from the thumbnail's top-left corner.
    /// Placed by leading and top padding, not `offset`, so the element map reports the bar where
    /// it is drawn.
    private func bar(_ name: String, _ size: CGSize, at origin: CGPoint) -> some View {
        RoundedRectangle(cornerRadius: Geometry.barCorner)
            .fill(Token.white20)
            .frame(width: size.width, height: size.height)
            .ui2Element(name)
            .padding(.leading, origin.x)
            .padding(.top, origin.y)
    }

    /// Draws the label as it is, pressed or not, enabled or not (OQ-C-172-003; the disabled
    /// dim belongs to the row).
    private struct NoPressedLook: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
        }
    }
}
