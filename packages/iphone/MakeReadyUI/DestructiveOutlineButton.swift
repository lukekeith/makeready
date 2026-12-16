//
//  DestructiveOutlineButton.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-170-destructiveoutlinebutton in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// C-170 DestructiveOutlineButton — "full-width neutral-outlined button with a red glyph and
/// label for a destructive action". §0: "a quiet neutral outline that does not shout, with the
/// destructive meaning carried by the red glyph and label only."
///
/// Chrome-free and width-driven (R-16): §2 "fills the width it is given, states its 46pt height,
/// paints nothing outside its box, adds no outer padding."
struct DestructiveOutlineButton: View {

    /// C-170 §4 `label: String` — "the button's text, Regular 16 in `color-error`, one line; also
    /// the accessibility label".
    let label: String
    /// C-170 §4 `glyph: Glyph` — "the 20pt glyph before the label, tinted `color-error`".
    let glyph: GlyphName
    /// C-170 §4 `onTap: () -> Void` (default `{}`, R-03) — "fired once per tap. The host decides
    /// what it means". No render effect.
    var onTap: () -> Void = {}

    var body: some View {
        SwiftUI.Button(action: onTap) {
            box
        }
        // OQ-C-170-001 (owner 2026-12-06): "the whole button at 0.6 opacity while pressed, no
        // scale or colour change". Press is ephemeral feedback (R-02), owned by the style (R-11).
        .buttonStyle(PressedOpacityStyle())
        // §2 Accessibility (R-17): "one button, `.isButton`; its accessibility label is `label`;
        // the glyph is decorative and hidden."
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
        .ui2Element("DestructiveOutlineButton")   // capture element map — UI2Element.swift
    }

    // §2 height: "46, fixed = 1 stroke + 12 + 20 content row + 12 + 1 stroke".
    private var box: some View {
        content
            // §2 content: "glyph + label centred as one group, horizontally and vertically".
            .frame(maxWidth: .infinity)
            // §2 vertical padding: `space-step-12` "above and below, inside the stroke".
            .padding(.vertical, Token.Space.step12)
            // §2 stroke "inside the box": the 1px ring is layout as well as paint.
            .padding(Self.hairline)
            // §2 fill: "none (`color-transparent`)".
            .background(Token.transparent)
            .overlay(
                RoundedRectangle(cornerRadius: Token.Radius.card)
                    .strokeBorder(Token.cardBorder, lineWidth: Self.hairline)
            )
            // §2 "Hit target: the whole box, full width × 46" — the fill is transparent, so the
            // shape is declared or only the glyph, label and ring would take taps.
            .contentShape(RoundedRectangle(cornerRadius: Token.Radius.card))
    }

    // §2: "HStack, centred both ways, gap `space-element-gap` (8)".
    private var content: some View {
        HStack(spacing: Token.Space.elementGap) {
            glyphView
            labelView
        }
        .frame(height: Self.glyphBox)
    }

    /// §2 glyph: "20×20 … library template glyph tinted `color-error`"; decorative.
    private var glyphView: some View {
        Image(glyph.rawValue, bundle: .ui2Preview)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: Self.glyphBox, height: Self.glyphBox)
            .foregroundColor(Token.error)
            .accessibilityHidden(true)
            .ui2Element("Glyph")
    }

    /// §2 label: "SF Pro Regular 16, line height normal, `color-error`, one line, no wrap, no
    /// ellipsis".
    private var labelView: some View {
        Text(label)
            .designTextStyle(Self.labelStyle)
            .foregroundColor(Token.error)
            // `lineLimit(1)` alone would tail-truncate; `fixedSize` keeps the run whole.
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .ui2Element("Label")
    }

    /// OQ-C-170-001: the whole button at 0.6 opacity while the finger is down.
    private struct PressedOpacityStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .opacity(configuration.isPressed ? DestructiveOutlineButton.pressedOpacity : 1)
        }
    }

    // FLAGGED LITERAL — C-170 §2: stroke "1px (⚑ literal — the program-wide hairline, as C-048
    // §2 / C-105 §2 flag it)".
    private static let hairline: CGFloat = 1

    // FLAGGED LITERAL — C-170 §2: glyph "20×20 (⚑ literal — no icon-size token family, as C-048
    // Lg)".
    private static let glyphBox: CGFloat = 20

    // FLAGGED LITERAL — C-170 §2: label "SF Pro Regular 16, line height normal (⚑ literal — no
    // type token is Regular 16)".
    private static let labelStyle = DesignTextStyle(weight: .regular, size: 16, lineHeight: nil, tracking: 0)

    // FLAGGED LITERAL — C-170 §2 Pressed: "0.6 opacity" (OQ-C-170-001, ratified 2026-12-06).
    private static let pressedOpacity: Double = 0.6
}
