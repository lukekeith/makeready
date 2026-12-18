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
    /// The page ground, a hex (write-activity §9, lesson-theme-picker D44). Nil — the default —
    /// paints no background, as today; set, the view draws that ground behind itself. With no
    /// `style`, a pale ground also turns the text dark (lesson-cleanup L10, owner 2026-12-18): the
    /// 1.0 write pages were imported on white, where the white text tokens vanish.
    var ground: String?
    /// The page's style (write-activity §9, D43), default nil: "With no `style` the page draws
    /// exactly as §2 specifies today".
    var style: ActivityPageStyle?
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
        // §9 Ground: "The page ground is `ground` when set". Nil or unreadable: no background (§2).
        .background(ground.flatMap(ActivityPageStyle.color) ?? Color.clear)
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
            // §9 (`style` set): "Title — style ink, theme font."
            wrapped(title, style: Self.titleStyle)
                .foregroundStyle(style?.inkColor ?? (onPaleGround ? Token.black : Token.textPrimary))
                .ui2Element("Title")
            // §2 Description: "When `description` is nil or empty (after trimming whitespace),
            // the line and its 8 gap are omitted."
            if let shownDescription {
                // "SF Pro Regular 16/22, `color-text-secondary`, wraps without limit".
                // §9 (`style` set): "Description — style ink at 80%, theme font."
                wrapped(shownDescription, style: Self.descriptionStyle)
                    .foregroundStyle(themedInk(Self.themedDescriptionOpacity) ?? (onPaleGround ? Token.black60 : Token.textSecondary))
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
            // §9 (`style` set): "Caret (drawn here, native when the member types) — style accent."
            Rectangle()
                .fill(style?.accentColor ?? (onPaleGround ? Token.black50 : Token.white50))
                .frame(width: 3, height: 24)
                .ui2Element("Caret")
            // §2 Placeholder: "\"Enter your thoughts\", `type-title-card` (Bold 14/20),
            // `color-white-20`, single line, flush against the caret."
            Text(Self.placeholderText)
                .font(Token.TypeStyle.titleCard.font)
                .tracking(Token.TypeStyle.titleCard.tracking)
                // §9 (`style` set): "Placeholder ("Enter your thoughts") — style ink at 50%."
                .foregroundStyle(themedInk(Self.themedPlaceholderOpacity) ?? (onPaleGround ? Token.black20 : Token.white20))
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

    /// An unstyled page whose ground reads better with dark text (lesson-cleanup L10): the white
    /// text tokens become their black counterparts — title `black`, description `black60`, caret
    /// `black50`, placeholder `black20` — as the web viewer does. A styled page keeps its ink.
    private var onPaleGround: Bool {
        guard style == nil, let ground else { return false }
        return ActivityPageStyle.tone(onGround: ground) == .dark
    }

    /// The style's ink at an opacity, or nil on an unstyled page (§9).
    private func themedInk(_ opacity: Double) -> Color? {
        style.map { $0.inkColor.opacity(opacity) }
    }

    /// A wrapping text run whose n lines are exactly n × the designed line height — the same
    /// construction as C-163's question block (§2: "same type, colour and spacing").
    private func wrapped(_ text: String, style: DesignTextStyle) -> some View {
        let leading = leading(style)
        return Text(text)
            .font(self.style?.face(weight: Self.canvasWeight(style), size: style.size) ?? style.font)
            .tracking(style.tracking)
            .lineSpacing(leading)
            .padding(.vertical, leading / 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            // The capture harness measures with a numeric height proposal, so `fixedSize`
            // makes the text size to its own lines.
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The designed line box less the face's natural line height.
    private func leading(_ style: DesignTextStyle) -> CGFloat {
        // The two styles here are FL-1 (bold) and FL-2 (regular).
        let weight: UIFont.Weight = style.weight == .bold ? .bold : .regular
        // A themed page measures the theme face (§9, D43), an unthemed one SF Pro as before.
        let natural = self.style?.naturalLineHeight(weight: Self.canvasWeight(style), size: style.size)
            ?? UIFont.systemFont(ofSize: style.size, weight: weight).lineHeight
        return max((style.lineHeight ?? style.size) - natural, 0)
    }

    /// FL-1 is bold and FL-2 regular; the theme face takes the same weight.
    private static func canvasWeight(_ style: DesignTextStyle) -> CanvasTextObject.Weight {
        style.weight == .bold ? .bold : .regular
    }

    // FLAGGED LITERAL — write-activity §9 (D43): the proof's own values — description ink 80%,
    // placeholder ink 50%. No opacity token.
    private static let themedDescriptionOpacity: Double = 0.8
    private static let themedPlaceholderOpacity: Double = 0.5

    // FLAGGED LITERAL — C-166 §2 FL-1: SF Pro Bold 26/32, no type token (OQ-poll-activity-004, D7).
    private static let titleStyle = DesignTextStyle(weight: .bold, size: 26, lineHeight: 32, tracking: 0)
    // FLAGGED LITERAL — C-166 §2 FL-2: SF Pro Regular 16/22 (OQ-poll-activity-004).
    private static let descriptionStyle = DesignTextStyle(weight: .regular, size: 16, lineHeight: 22, tracking: 0)

    // §4: "The placeholder copy \"Enter your thoughts\" … fixed, not props."
    private static let placeholderText = "Enter your thoughts"
    // §4 Accessibility: "Its hint is "Edit write"."
    private static let accessibilityHintText = "Edit write"
}
