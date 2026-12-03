//
//  AnswerRow.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-161-answer-row in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// C-161 AnswerRow — "Poll answer row: plain row with a drag handle; tap turns the row into a
/// Text input; drag to reorder; swipe left reveals Delete; no × button." (owner).
///
/// Controlled (R-01): the caller owns `text` and `mode`; every §3 state is reachable through the
/// props alone. The handle drag reports its vertical translation and the poll-editor container
/// moves the rows and places the drop slot (OQ-C-161-002). Chrome-free and width-driven (R-16):
/// fills the width it is given, 44 tall, no outer padding, no background outside the row.
struct AnswerRow: View {

    /// C-161 §4 `mode` — the Figma `state` axis minus Placeholder (`resting` + empty text)
    /// (R-06, R-36).
    enum Mode: String {
        case resting
        case editing
        case dragging
        case dropSlot
        case swiped
        case locked
    }

    /// §4 #1: the answer as the caller holds it; empty → `placeholder` shows.
    let text: String
    /// §4 #2: "Answer N"; shown when `text` is empty; passed to C-045 while editing.
    let placeholder: String
    /// §4 #3.
    let mode: Mode
    /// §4 #4: swipe-to-delete allowed; false when only two answers remain.
    let deletable: Bool
    /// §4 #5: resting row tapped; the caller sets `mode = .editing`.
    var onTap: () -> Void = {}
    /// §4 #6: every edit while editing (from C-045).
    var onChange: (String) -> Void = { _ in }
    /// §4 #7: the input lost focus or Return was pressed; the caller sets `mode = .resting`.
    var onEditingEnd: () -> Void = {}
    /// §4 #8: swipe rested open (true) or closed (false). No render effect while the C-142
    /// slot is a stub (see `swipeStub`).
    var onSwipeChange: (Bool) -> Void = { _ in }
    /// §4 #9: Delete action tapped (or the accessibility action); the caller removes the answer.
    var onDelete: () -> Void = {}
    /// §4 #10: a drag that started on the handle moved; vertical translation in points.
    var onReorderChange: (CGFloat) -> Void = { _ in }
    /// §4 #11: that drag ended; the caller drops the row into the slot.
    var onReorderEnd: () -> Void = {}
    /// §4 #12: accessibility "Move up" on the handle.
    var onMoveUp: () -> Void = {}
    /// §4 #13: accessibility "Move down" on the handle.
    var onMoveDown: () -> Void = {}

    var body: some View {
        content
            // FLAGGED LITERAL — C-161 §2: intrinsic height 44, the row height (= C-045 single).
            .frame(maxWidth: .infinity, minHeight: Self.rowHeight, maxHeight: Self.rowHeight)
            .ui2Element("AnswerRow")
    }

    @ViewBuilder private var content: some View {
        switch mode {
        case .resting:
            restingRow
        case .editing:
            // §2 Editing: the row is replaced by C-045 TextInput single, focused, full width,
            // 44 tall, no handle, no row fill (C-045 draws its own border and caret). §5:
            // onFocusChange(false) → onEditingEnd (OQ-C-161-004).
            TextInput(
                text: text,
                placeholder: placeholder,
                kind: .single,
                focused: true,
                onChange: onChange,
                onFocusChange: { focused in if !focused { onEditingEnd() } }
            )
        case .dragging:
            // §2 Dragging: the resting row plus `elevation-lifted-row`; the container places it.
            row(handle: true)
                // One shadow under the card's silhouette, not one per glyph inside it.
                .compositingGroup()
                .designShadow(Token.Elevation.liftedRow)
        case .dropSlot:
            dropSlot
        case .swiped:
            swiped
        case .locked:
            row(handle: false)
                // R-17: Locked is static text.
                .accessibilityElement(children: .combine)
        }
    }

    // MARK: - Rows

    /// Resting: tappable (no pressed look — OQ-C-161-004), Delete as a row accessibility action
    /// when `deletable` (R-17).
    private var restingRow: some View {
        row(handle: true)
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .accessibilityElement(children: .contain)
            .accessibilityAction(named: "Delete") { if deletable { onDelete() } }
    }

    /// §2 Row (resting · dragging · locked): `color-card-background`, `radius-card`; HStack
    /// centred vertically. With the handle: leading `space-step-12`, trailing
    /// `space-card-padding`, gap `space-step-12`. Locked: no handle, `space-card-padding` both
    /// sides.
    private func row(handle: Bool) -> some View {
        HStack(spacing: Token.Space.step12) {
            if handle { dragHandle }
            answerText
        }
        .padding(.leading, handle ? Token.Space.step12 : Token.Space.cardPadding)
        .padding(.trailing, Token.Space.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Token.Radius.card)
                .fill(Token.cardBackground)
        )
        .ui2Element("Row")
    }

    /// §2 Drag handle: library glyph `grip-vertical`, 20 × 20, `color-text-secondary`.
    private var dragHandle: some View {
        Image(GlyphName.gripVertical.rawValue, bundle: .ui2Preview)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            // FLAGGED LITERAL — C-161 §2: handle glyph 20 × 20, no glyph size step for 20.
            .frame(width: 20, height: 20)
            .foregroundStyle(Token.textSecondary)
            .contentShape(Rectangle())
            // The reorder drag is vertical — it reports translation.height (OQ-C-161-002).
            .gesture(
                // pan-ok: vertical reorder drag on the handle, never a sideways pan
                DragGesture()
                    .onChanged { onReorderChange($0.translation.height) }
                    .onEnded { _ in onReorderEnd() }
            )
            // R-17: handle label "Reorder", actions "Move up" / "Move down".
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Reorder")
            .accessibilityAction(named: "Move up", onMoveUp)
            .accessibilityAction(named: "Move down", onMoveDown)
            .ui2Element("Drag handle")
    }

    /// §2 Answer text: `type-input`, `color-text-primary`, one line, tail-truncated; empty →
    /// `placeholder` in `color-text-secondary`.
    private var answerText: some View {
        Text(text.isEmpty ? placeholder : text)
            .designTextStyle(Token.TypeStyle.input)
            .foregroundColor(text.isEmpty ? Token.textSecondary : Token.textPrimary)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, alignment: .leading)
            // R-17: resting row is a button labelled by its text, hint "Edit answer".
            .accessibilityAddTraits(mode == .locked ? [] : .isButton)
            .accessibilityHint(mode == .locked ? "" : "Edit answer")
            .ui2Element(text.isEmpty ? "Placeholder" : "Answer text")
    }

    /// §2 Drop slot: 44 tall, no fill, 1px dashed `color-layout-border`, `radius-card`.
    private var dropSlot: some View {
        RoundedRectangle(cornerRadius: Token.Radius.card)
            // FLAGGED LITERAL — C-161 §2: Figma default dash, 4 on / 4 off.
            .strokeBorder(Token.layoutBorder, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityHidden(true)
            .ui2Element("Drop slot")
    }

    // MARK: - Swiped

    /// OQ-C-161-001 (owner 2026-12-02): the row is wrapped in C-142 SwipeActions with a trailing
    /// [Delete] and takes C-142's circle look — overriding §2's inline 96 × 44 Delete block.
    /// C-142 is not a linked §5 part of this row, so its slot is a stub: the row rests open by
    /// C-142's one-action full reveal and the revealed slot is drawn unfinished.
    private var swiped: some View {
        ZStack(alignment: .trailing) {
            swipeStub
            row(handle: true)
                .offset(x: -Self.oneActionReveal)
        }
        .clipped()
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Delete") { if deletable { onDelete() } }
    }

    // STUB — C-142 SwipeActions, not a linked component (OQ-C-161-001 wraps the row in it).
    private var swipeStub: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Token.Radius.card)
                .strokeBorder(Token.textSecondary, style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
            Text("STUB")
                .designTextStyle(Token.TypeStyle.caption)
                .foregroundColor(Token.textSecondary)
        }
        // STUB — C-142 §2: the 48 pt action circle, inset by space-element-gap.
        .frame(width: Self.stubCircle, height: Self.rowHeight)
        .padding(.horizontal, Token.Space.elementGap)
        .accessibilityHidden(true)
        .ui2Element("Delete action (C-142 stub)")
    }

    // MARK: - Geometry

    // FLAGGED LITERAL — C-161 §2: row height 44.
    private static let rowHeight: CGFloat = 44
    // STUB — C-142 §2: FLAGGED LITERAL 48 pt action circle.
    private static let stubCircle: CGFloat = 48
    /// C-142 §2 "Full reveal = n × 48 + (n + 1) × space-element-gap", n = 1 → 64.
    private static var oneActionReveal: CGFloat { stubCircle + 2 * Token.Space.elementGap }
}
