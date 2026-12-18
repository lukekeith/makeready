//
//  PollActivityView.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-163-pollactivityview in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// C-163 PollActivityView: the poll on the lesson canvas as members see it. It shows the
/// question, an optional description, the choose hint, then one unselected C-047 radio row
/// per answer.
///
/// §2: "A top-aligned, leading-aligned vertical stack that fills the width it is given. It
/// has intrinsic height, no background and no outer padding (R-16)." The view is display-only
/// (R-01). It owns no state and performs no side effects (R-04). A tap fires `onEdit` and the
/// host opens `poll-editor`.
struct PollActivityView: View {

    /// §4 `choice` (R-06 enum, R-36 nested): how many answers members may pick. It selects
    /// the hint copy only. The rows are radio dots for both (poll-activity.md Decided 3).
    enum Choice: String {
        case one
        case several
    }

    /// §4 `question: String`, the Bold 26/32 heading. Required.
    let question: String
    /// §4 `description: String?`. Nil or empty omits the line and its 8 gap. Required
    /// parameter, nullable (R-07).
    let description: String?
    /// §4 `choice: Choice`, which selects the hint copy.
    let choice: Choice
    /// §4 `answers: [String]`, one C-047 row each, in display order (2–6; the editor
    /// enforces the range, and the view renders what it is given).
    let answers: [String]
    /// The page's style (lesson-theme-picker D43), default nil: "With `style` nil the text
    /// colours, fonts and absence of dividers are exactly as today."
    var style: ActivityPageStyle?
    /// Preview-only (poll-activity §3 Themed rendering): the answer drawn selected in the themed
    /// review render, "so the dot can be checked … the leader's live view still never selects".
    /// Nil — the default — selects nothing.
    var selectedIndex: Int?
    /// §4 `onEdit` (default `{}`) fires on a tap anywhere on the view, answer rows included.
    /// C-047's `onSelect` forwards to it (R-03).
    var onEdit: () -> Void = {}

    var body: some View {
        // §2: "The stack gap between its three blocks is `space-row-gap` (24)."
        VStack(alignment: .leading, spacing: Token.Space.rowGap) {
            questionBlock
            hint
            answerRows
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        // §4 onEdit: "Fired by a tap anywhere on the view". No pressed look is designed
        // (§3), so a tap gesture is used rather than a Button, whose plain style dims on press.
        .onTapGesture(perform: onEdit)
        // §4 Accessibility (R-17): "the whole view is one accessibility element (children
        // combined) with the `.isButton` trait. Its label is the question, then the
        // description, then the hint, then the answers. Its hint is "Edit poll"."
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Self.accessibilityHintText)
        .accessibilityAction { onEdit() }
        .ui2Element("PollActivityView")             // capture element map — UI2Element.swift
    }

    // MARK: - Parts (§2 anatomy)

    // §2 Question block: "a column with gap `space-element-gap` (8)".
    private var questionBlock: some View {
        VStack(alignment: .leading, spacing: Token.Space.elementGap) {
            // §2 Question: "SF Pro Bold 26/32, `color-text-primary`, leading-aligned, wraps
            // without limit, full width."
            // D43 (`style` set): "question — ink, theme font".
            wrapped(question, style: Self.questionStyle)
                .foregroundStyle(style?.inkColor ?? Token.textPrimary)
                .ui2Element("Question")
            // §2 Description: "When `description` is nil or empty, the line and its 8 gap
            // are omitted."
            if let description, !description.isEmpty {
                // "SF Pro Regular 16/22, `color-text-secondary`, wraps without limit".
                // D43 (`style` set): "description — ink at 80%, theme font".
                wrapped(description, style: Self.descriptionStyle)
                    .foregroundStyle(style.map { $0.inkColor.opacity(Self.themedDescriptionOpacity) } ?? Token.textSecondary)
                    .ui2Element("Description")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .ui2Element("Question block")
    }

    // §2 Choose hint: "`type-page-title` (Regular 14/20), `color-white-50`, single line. The
    // copy comes from `choice`."
    private var hint: some View {
        Text(hintText)
            .font(Token.TypeStyle.pageTitle.font)
            .tracking(Token.TypeStyle.pageTitle.tracking)
            // D43 (`style` set): "choose hint — ink at 55%, UI font (not the theme font)".
            .foregroundStyle(style.map { $0.inkColor.opacity(Self.themedHintOpacity) } ?? Token.white50)
            .lineLimit(1)
            // SwiftUI has no line height for a single line, so the designed 20pt line box is
            // pinned as a frame.
            .frame(height: Token.TypeStyle.pageTitle.lineHeight ?? Token.TypeStyle.pageTitle.size)
            .ui2Element("Choose hint")
    }

    // §2 Answers: "a column with no gap and one C-047 RadioOptionRow per answer, in order …
    // `size: .large`, `selected: false`, `description: nil`, `recommended: false`,
    // `disabled: false`."
    private var answerRows: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(answers.enumerated()), id: \.offset) { index, answer in
                RadioOptionRow(
                    title: answer,
                    description: nil,
                    selected: index == selectedIndex,
                    recommended: false,
                    disabled: false,
                    size: .large,
                    style: style,
                    // §4 onEdit: "C-047's `onSelect` forwards to it, and nothing is selected."
                    onSelect: onEdit
                )
                .ui2Element("Answer \(index + 1)")
                // D43 (`style` set): "under each answer row a 1 pt divider, ink at 14%"
                // (OQ-poll-activity-6: C-163 draws the divider itself).
                if let style {
                    Rectangle()
                        .fill(style.inkColor.opacity(Self.themedDividerOpacity))
                        .frame(height: Self.themedDividerHeight)
                        .ui2Element("Divider \(index + 1)")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .ui2Element("Answers")
    }

    private var hintText: String {
        switch choice {
        case .one: "Choose one answer"
        case .several: "Choose all that apply"
        }
    }

    /// A wrapping text run whose n lines are exactly n × the designed line height. Using
    /// `designTextStyle` here would add (lineHeight − size) to the face's natural line height,
    /// which overshoots the pitch. Instead, only the line box minus the natural line is spent:
    /// between lines, and half above / half below. This is the same construction as the C-047
    /// description.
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
        // A themed page measures the theme face (D43), an unthemed one SF Pro as before.
        let natural = self.style?.naturalLineHeight(weight: Self.canvasWeight(style), size: style.size)
            ?? UIFont.systemFont(ofSize: style.size, weight: weight).lineHeight
        return max((style.lineHeight ?? style.size) - natural, 0)
    }

    /// FL-1 is bold and FL-2 regular; the theme face takes the same weight.
    private static func canvasWeight(_ style: DesignTextStyle) -> CanvasTextObject.Weight {
        style.weight == .bold ? .bold : .regular
    }

    // FLAGGED LITERAL — poll-activity §2 Page ground and style (D43): the proof's own values
    // (`lesson-themes-proof.html:551–561`) — description ink 80%, hint ink 55%, a 1pt divider in
    // ink at 14%. No opacity token.
    private static let themedDescriptionOpacity: Double = 0.8
    private static let themedHintOpacity: Double = 0.55
    private static let themedDividerOpacity: Double = 0.14
    private static let themedDividerHeight: CGFloat = 1

    // FLAGGED LITERAL — C-163 §2 FL-1: SF Pro Bold 26/32, "no type token, kept as a literal
    // by the owner (OQ-poll-activity-004, D7)".
    private static let questionStyle = DesignTextStyle(weight: .bold, size: 26, lineHeight: 32, tracking: 0)
    // FLAGGED LITERAL — C-163 §2 FL-2: SF Pro Regular 16/22 (OQ-poll-activity-004).
    private static let descriptionStyle = DesignTextStyle(weight: .regular, size: 16, lineHeight: 22, tracking: 0)

    // §4 Accessibility: "Its hint is "Edit poll"."
    private static let accessibilityHintText = "Edit poll"
}
