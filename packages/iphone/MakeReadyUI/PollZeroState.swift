//
//  PollZeroState.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-162-pollzerostate in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// C-162 ActivityZeroState (type name kept from PollZeroState) — an activity before any content:
/// just its `glyph` (default help-circle), 128pt, in white-20, centred. No title and no action line
/// are drawn; `title` is the accessibility label only (owner 2026-12-12). The same render is the
/// activity's rail thumbnail.
///
/// §2: "Just the glyph, centred horizontally. Width-driven (R-16): it fills the width it is given
/// and states its intrinsic height, 128. It paints no background." It owns no state (R-01/R-02)
/// and performs no side effects (R-04).
struct PollZeroState: View {

    /// §4 `glyph` — "the 128pt glyph, the only thing drawn (D79). Designed values: `help-circle`
    /// (poll), `write` (write-activity, IBM Carbon *Edit*), YouTube's glyph (youtube-activity)."
    var glyph: GlyphName = .helpCircle

    /// §4 `title` — "the accessibility label only; nothing is drawn from it (owner 2026-12-12)."
    var title: String = "New Poll"

    /// The page ground, a hex (lesson-theme-picker D44). Nil — the default — paints no background,
    /// as today; set, the component draws that ground behind its glyph.
    var ground: String?

    /// The page's style (D43). Nil — the default — changes nothing. It sets the glyph's tint only
    /// (OQ-poll-activity-7).
    var style: ActivityPageStyle?

    /// §4 `onEdit` — "fired on a tap anywhere on the component; the host opens that activity's
    /// editor". No-op default (R-03), so a rail thumbnail can render it inert.
    var onEdit: () -> Void = {}

    var body: some View {
        // §2 Glyph: "the library glyph `glyph` (default `help-circle`), 128×128 …, template-tinted
        // `color-white-20` (deviation 3), centred". `Glyph` offers only 16 / 24 / 32, so the
        // imageset is sized here directly (the C-132 / C-123 construction).
        Image(glyph.rawValue, bundle: .ui2Preview)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: Self.glyphSize, height: Self.glyphSize)
            .foregroundStyle(glyphTint)
            .accessibilityHidden(true)
            .ui2Element("Glyph")
            .frame(maxWidth: .infinity)
            // D44: "The zero state (C-162) takes the same `ground` and `style` inputs and draws the
            // same ground." Nil or unreadable: no background, as today (deviation 2).
            .background(ground.flatMap(ActivityPageStyle.color) ?? Color.clear)
            .contentShape(Rectangle())
            // §2 Interaction: "a tap anywhere on the component fires `onEdit`. No pressed look is
            // designed, so none is built."
            .onTapGesture(perform: onEdit)
            // §2 Accessibility (R-17): "one element with the button trait, labelled with `title`
            // ("New Poll" by default) with the hint "Tap to edit". The glyph itself is decorative."
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityHint(Self.accessibilityHint)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onEdit() }
            .ui2Element("PollZeroState")              // capture element map — UI2Element.swift
    }

    /// OQ-poll-activity-7 (owner 2026-12-18): "With `style` set the glyph is the style's ink at
    /// 20%; with only a `ground` set it is white or black at 20%, whichever
    /// `ActivityPageStyle.tone(onGround:)` picks; with neither, white 20% as today."
    private var glyphTint: Color {
        if let style { return style.inkColor.opacity(Self.glyphOpacity) }
        if let ground, ActivityPageStyle.tone(onGround: ground) == .dark { return Token.black20 }
        return Token.white20
    }

    // FLAGGED LITERAL — OQ-poll-activity-7: the themed glyph is "the style's ink at 20%", the
    // same 20% `color-white-20` carries; no opacity token.
    private static let glyphOpacity: Double = 0.2

    // §2 Accessibility: the hint "Tap to edit" is fixed, not a prop.
    private static let accessibilityHint = "Tap to edit"

    // FLAGGED LITERAL — C-162 §2: glyph "128×128 (⚠️ flagged literal 128, no size token; was 64,
    // doubled by the owner 2026-12-12)".
    private static let glyphSize: CGFloat = 128
}
