//
//  PollZeroState.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-162-pollzerostate in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// C-162 ActivityZeroState (type name kept from PollZeroState) — an activity before any content:
/// a 64pt `glyph` (default help-circle) in white-20, `title` (default "New Poll"), and "Tap to edit" with its arrow centred below. The same render is the poll's rail thumbnail.
///
/// §2: "A vertical stack, centred horizontally, with gap `space-row-gap` (24) between its two
/// blocks. Width-driven (R-16): it fills the width it is given and states its intrinsic height,
/// 184 (104 + 24 + 24 + 8 + 24; owner 2026-12-03). It paints no background." It owns no state (R-01/R-02) and performs no
/// side effects (R-04).
struct PollZeroState: View {

    /// §4 `glyph` — "the 64pt glyph (D79). Designed values: `help-circle` (poll), `write`
    /// (write-activity, IBM Carbon *Edit*)."
    var glyph: GlyphName = .helpCircle

    /// §4 `title` — "the title line and the accessibility label (D79). Designed values: "New Poll"
    /// (poll), "New Write" (write-activity)."
    var title: String = "New Poll"

    /// §4 `onEdit` — "fired on a tap anywhere on the component; the host opens `poll-editor`".
    /// No-op default (R-03), so a rail thumbnail can render it inert.
    var onEdit: () -> Void = {}

    var body: some View {
        VStack(spacing: Token.Space.rowGap) {
            questionBlock
            actionLine
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        // §2 Interaction: "a tap anywhere on the component fires `onEdit`. No pressed look is
        // designed, so none is built."
        .onTapGesture(perform: onEdit)
        // §2 Accessibility (R-17): "one element with the button trait, labelled with `title` ("New
        // Poll" by default) with the hint "Tap to edit". Both glyphs are decorative and hidden from accessibility."
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityHint(Self.actionLabel)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onEdit() }
        .ui2Element("PollZeroState")              // capture element map — UI2Element.swift
    }

    // MARK: - Parts (§2 anatomy)

    // §2 Question block: "column, centred, full width, gap `space-element-gap` (8)".
    private var questionBlock: some View {
        VStack(spacing: Token.Space.elementGap) {
            // §2 Glyph: "the library glyph `glyph` (default `help-circle`), 64×64 …, template-tinted
            // `color-white-20`" (owner 2026-12-03; was amber-500). `Glyph` offers only 16 / 24 / 32, so the imageset is sized here
            // directly (the C-132 / C-123 construction).
            Image(glyph.rawValue, bundle: .ui2Preview)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: Self.glyphSize, height: Self.glyphSize)
                .foregroundStyle(Token.white20)
                .accessibilityHidden(true)
                .ui2Element("Glyph")
            // §2 Title: `title` (default "New Poll"), SF Pro Bold 26/32, `color-text-primary`, centred, one line.
            Text(title)
                .font(Self.titleStyle.font)
                .tracking(Self.titleStyle.tracking)
                .foregroundColor(Token.textPrimary)
                .multilineTextAlignment(.center)
                .lineLimit(1)
                // SwiftUI has no line-height for a single line: the designed line box is pinned
                // as a frame (the SectionHeader / C-132 construction).
                .frame(height: Self.titleStyle.lineHeight ?? Self.titleStyle.size)
                .ui2Element("Title")
        }
        .frame(maxWidth: .infinity)
        .ui2Element("Question block")
    }

    // §2 Action line: a centred column, gap `space-element-gap` (8) — the label, then the arrow
    // centred below it (owner 2026-12-03; was a row with the arrow trailing).
    private var actionLine: some View {
        VStack(spacing: Token.Space.elementGap) {
            // §2 Label: "Tap to edit", SF Pro Bold 16/24, `color-text-secondary` (deviation 1),
            // one line.
            Text(Self.actionLabel)
                .font(Self.labelStyle.font)
                .tracking(Self.labelStyle.tracking)
                .foregroundColor(Token.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .frame(height: Self.labelStyle.lineHeight ?? Self.labelStyle.size)
                .ui2Element("Label")
            // §2 Arrow: "library glyph `arrow-right-carbon`, 24×24, template-tinted
            // `color-text-secondary`".
            Glyph(.arrowRightCarbon, size: .md, tint: Token.textSecondary)
                .accessibilityHidden(true)
                .ui2Element("Arrow")
        }
        .fixedSize()
        .ui2Element("Action line")
    }

    // §2: "The action copy is fixed: "Tap to edit" is the design's words, not a prop."
    private static let actionLabel = "Tap to edit"

    // FLAGGED LITERAL — C-162 §2: glyph "64×64 (⚠️ flagged literal 64, no size token; the same
    // value as C-132's disc and C-123)".
    private static let glyphSize: CGFloat = 64
    // FLAGGED LITERAL — C-162 §2 FL-1: "SF Pro Bold 26/32 (owner kept it a literal,
    // OQ-poll-activity-004)".
    private static let titleStyle = DesignTextStyle(weight: .bold, size: 26, lineHeight: 32, tracking: 0)
    // FLAGGED LITERAL — C-162 §2 FL-3: "SF Pro Bold 16/24 (OQ-poll-activity-004)".
    private static let labelStyle = DesignTextStyle(weight: .bold, size: 16, lineHeight: 24, tracking: 0)
}
