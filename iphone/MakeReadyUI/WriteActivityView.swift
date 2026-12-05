//
//  WriteActivityView.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-166-writeactivityview in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// C-166 WriteActivityView: the write activity on the lesson canvas as members see it. It shows
/// the title, an optional description, then 24 below the chrome-less Notes input placeholder
/// (a static caret and "Enter your thoughts").
///
/// §2: "A top-aligned, leading-aligned vertical stack that fills the width it is given. It has
/// intrinsic height, no background and no outer padding (R-16)." The view is display-only
/// (R-01). It owns no state and performs no side effects (R-04). A tap fires `onEdit` and the
/// host opens `write-editor`.
struct WriteActivityView: View {

    /// §4 `title: String`, the Bold 26/32 heading. Required.
    let title: String
    /// §4 `description: String?`. Nil or empty (after trimming whitespace) omits the line and
    /// its 8 gap. Required parameter, nullable (R-07).
    let description: String?
    /// §4 `onEdit` (default `{}`) fires on a tap anywhere on the view, the placeholder included
    /// (R-03).
    var onEdit: () -> Void = {}

    var body: some View {
        // §2: "The stack gap between its two blocks is `space-row-gap` (24)."
        VStack(alignment: .leading, spacing: Token.Space.rowGap) {
            prompt
            placeholderRow
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        // §4 onEdit: "Fired by a tap anywhere on the view". No pressed look is designed (§3), so
        // a tap gesture is used rather than a Button, whose plain style dims on press.
        .onTapGesture(perform: onEdit)
        // §4 Accessibility (R-17): "the whole view is one accessibility element (children
        // combined) with the `.isButton` trait. Its label is the title, then the description
        // when present. Its hint is "Edit write". The placeholder is decorative and is not read."
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Self.accessibilityHintText)
        .accessibilityAction { onEdit() }
        .ui2Element("WriteActivityView")            // capture element map — UI2Element.swift
    }

    // MARK: - Parts (§2 anatomy)

    // §2 Prompt: "a column with gap `space-element-gap` (8) — C-163's question block, same
    // type, colour and spacing."
    private var prompt: some View {
        VStack(alignment: .leading, spacing: Token.Space.elementGap) {
            // §2 Title: "SF Pro Bold 26/32, `color-text-primary`, leading-aligned, wraps
            // without limit, full width."
            wrapped(title, style: Self.titleStyle)
                .foregroundStyle(Token.textPrimary)
                .ui2Element("Title")
            // §2 Description: "When `description` is nil or empty (after trimming whitespace),
            // the line and its 8 gap are omitted."
            if let shownDescription {
                // "SF Pro Regular 16/22, `color-text-secondary`, wraps without limit".
                wrapped(shownDescription, style: Self.descriptionStyle)
                    .foregroundStyle(Token.textSecondary)
                    .ui2Element("Description")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .ui2Element("Prompt")
    }

    // §2 Notes input placeholder: "a row 408 wide × 24 tall, children centred vertically,
    // no gap." It is a picture of where the member will write; it never takes input.
    private var placeholderRow: some View {
        HStack(alignment: .center, spacing: 0) {
            // §2 Caret: "a 3×24 rectangle, `color-white-50`, square corners … Static — it does
            // not blink."
            // FLAGGED LITERAL — C-166 §2 FL-3: caret 3×24, no size token.
            Rectangle()
                .fill(Token.white50)
                .frame(width: 3, height: 24)
                .ui2Element("Caret")
            // §2 Placeholder: "\"Enter your thoughts\", `type-title-card` (Bold 14/20),
            // `color-white-20`, single line, flush against the caret."
            Text(Self.placeholderText)
                .font(Token.TypeStyle.titleCard.font)
                .tracking(Token.TypeStyle.titleCard.tracking)
                .foregroundStyle(Token.white20)
                .lineLimit(1)
                .ui2Element("Placeholder")
        }
        // FLAGGED LITERAL — C-166 §2 FL-3: the row is the caret's 24 tall.
        .frame(maxWidth: .infinity, minHeight: 24, maxHeight: 24, alignment: .leading)
        .accessibilityHidden(true)
        .ui2Element("Notes input placeholder")
    }

    /// The description to show, or nil when it is nil or blank after trimming (§2).
    private var shownDescription: String? {
        guard let description,
              !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return nil }
        return description
    }

    /// A wrapping text run whose n lines are exactly n × the designed line height — the same
    /// construction as C-163's question block (§2: "same type, colour and spacing").
    private func wrapped(_ text: String, style: DesignTextStyle) -> some View {
        let leading = Self.leading(style)
        return Text(text)
            .font(style.font)
            .tracking(style.tracking)
            .lineSpacing(leading)
            .padding(.vertical, leading / 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            // The capture harness measures with a numeric height proposal, so `fixedSize`
            // makes the text size to its own lines.
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The designed line box less the face's natural line height.
    private static func leading(_ style: DesignTextStyle) -> CGFloat {
        // The two styles here are FL-1 (bold) and FL-2 (regular).
        let weight: UIFont.Weight = style.weight == .bold ? .bold : .regular
        let natural = UIFont.systemFont(ofSize: style.size, weight: weight).lineHeight
        return max((style.lineHeight ?? style.size) - natural, 0)
    }

    // FLAGGED LITERAL — C-166 §2 FL-1: SF Pro Bold 26/32, no type token (OQ-poll-activity-004, D7).
    private static let titleStyle = DesignTextStyle(weight: .bold, size: 26, lineHeight: 32, tracking: 0)
    // FLAGGED LITERAL — C-166 §2 FL-2: SF Pro Regular 16/22 (OQ-poll-activity-004).
    private static let descriptionStyle = DesignTextStyle(weight: .regular, size: 16, lineHeight: 22, tracking: 0)

    // §4: "The placeholder copy \"Enter your thoughts\" … fixed, not props."
    private static let placeholderText = "Enter your thoughts"
    // §4 Accessibility: "Its hint is "Edit write"."
    private static let accessibilityHintText = "Edit write"
}
