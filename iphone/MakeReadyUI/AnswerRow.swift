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
/// fills the width it is given, 48 tall in every state, no outer padding, no background outside
/// the row.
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
    /// §4 #8: swipe rested open (true) or closed (false), from C-142's `onOpenSideChange`.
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
    /// poll-activity walk fix (C-045 T9e precedent): passed to C-045 `editing` while the row is
    /// `editing` — nil (the default) keeps the static render every preview and capture draws;
    /// non-nil makes the row a live text field at run time.
    var editing: TextInput.Editing? = nil

    /// Ephemeral (R-02): true while a handle drag is live. SwiftUI resets it when the drag ends
    /// OR is cancelled (a swipe or a scroll taking over), and `onEnded` fires only on the first —
    /// so a cancelled drag still reports `onReorderEnd` and the row never stays lifted.
    @GestureState private var reorderActive = false

    var body: some View {
        content
            // FLAGGED LITERAL — C-161 §2: intrinsic height 48 in every state (owner 2026-12-03:
            // = C-142's 48 pt action circle, shown whole). Editing centres C-045's 44 inside it.
            .frame(maxWidth: .infinity, minHeight: Self.rowHeight, maxHeight: Self.rowHeight)
            .ui2Element("AnswerRow")
    }

    @ViewBuilder private var content: some View {
        switch mode {
        case .resting, .dragging:
            // §2 Dragging: the resting row plus `elevation-lifted-row`; the container places it.
            // Drawn through the SAME view tree as resting (the lift is a modifier, not a branch):
            // swapping trees on the first drag update would remove the handle that owns the live
            // DragGesture, cancelling it with no `onEnded`, and the row would stay lifted.
            swipeable(open: false)
        case .editing:
            // §2 Editing: outer height stays 48; inside it C-045 TextInput single, focused, full
            // width, its own 44 tall, centred vertically (2 above / 2 below) by the row frame, no
            // handle, no row fill (C-045 draws its own border and caret). §5:
            // onFocusChange(false) → onEditingEnd (OQ-C-161-004).
            TextInput(
                text: text,
                placeholder: placeholder,
                kind: .single,
                focused: true,
                onChange: onChange,
                onFocusChange: { focused in if !focused { onEditingEnd() } },
                editing: editing
            )
        case .dropSlot:
            dropSlot
        case .swiped:
            swipeable(open: true)
        case .locked:
            row(handle: false)
                // R-17: Locked is static text.
                .accessibilityElement(children: .combine)
        }
    }

    // MARK: - Rows

    /// Resting: tappable (no pressed look — OQ-C-161-004). Delete's row accessibility action is
    /// C-142's when `deletable` (R-17, §2 Accessibility).
    private var restingRow: some View {
        row(handle: true)
            // Dragging: one shadow under the card's silhouette, not one per glyph inside it.
            .compositingGroup()
            .designShadow(rowShadow)
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .accessibilityElement(children: .contain)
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
        // §2: the card itself is 48 tall — inside C-142 (which sizes its content to fit) a
        // fill-the-frame row would collapse to its text height.
        .frame(maxWidth: .infinity, minHeight: Self.rowHeight, maxHeight: .infinity, alignment: .leading)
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
                    .updating($reorderActive) { _, active, _ in active = true }
                    .onChanged { onReorderChange($0.translation.height) }
                    .onEnded { _ in onReorderEnd() }
            )
            .onChange(of: reorderActive) { _, active in if !active { onReorderEnd() } }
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

    /// §2 Drop slot: 48 tall, no fill, 1px dashed `color-layout-border`, `radius-card`.
    private var dropSlot: some View {
        RoundedRectangle(cornerRadius: Token.Radius.card)
            // FLAGGED LITERAL — C-161 §2: Figma default dash, 4 on / 4 off.
            .strokeBorder(Token.layoutBorder, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityHidden(true)
            .ui2Element("Drop slot")
    }

    // MARK: - Swiped

    /// §2 Swiped (OQ-C-161-001, owner 2026-12-02): the resting row wrapped in C-142 SwipeActions
    /// with one trailing Delete. The swipe, the circle look, arm/full-swipe and haptics are
    /// C-142's; `mode == .swiped` is C-142's `openSide: .trailing`. Off — C-142 not applied —
    /// when `deletable` is false. Tap or an armed release calls `onDelete` at once, no
    /// confirmation (OQ-C-161-003).
    @ViewBuilder private func swipeable(open: Bool) -> some View {
        if deletable {
            SwipeActions(
                trailing: [
                    SwipeActionsAction(
                        label: "Delete",
                        glyph: .trash2,
                        tint: Token.error,
                        fullSwipe: true,
                        onAction: onDelete
                    ),
                ],
                openSide: open ? .trailing : nil,
                onOpenSideChange: { onSwipeChange($0 != nil) },
                content: { restingRow }
            )
        } else {
            restingRow
        }
    }

    /// §2 Dragging: `elevation-lifted-row`; every other mode the same shadow fully transparent,
    /// so the row's view tree never changes between resting and dragging.
    private var rowShadow: DesignShadow {
        let lifted = Token.Elevation.liftedRow
        return mode == .dragging ? lifted : DesignShadow(color: .clear, x: lifted.x, y: lifted.y, blur: lifted.blur)
    }

    // MARK: - Geometry

    // FLAGGED LITERAL — C-161 §2: row height 48 in every state (owner ruling 2026-12-03).
    private static let rowHeight: CGFloat = 48
}
