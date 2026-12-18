//
//  PollActivityScreen.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from screen poll-activity in d2m (§2 layout, §3 states, §4 components).
//  §5 endpoints, cited only — this view calls none: the lesson-activity read/write routes
//  activities-editor §5 lists (§5 API-GAP: no Poll activity type on the server yet).
//  PREVIEW ONLY: referenced by no app screen, route, tab, flag or navigation case.
//

import SwiftUI

/// Poll activity — the poll on the leader's edit-in-place lesson canvas, drawn as members see
/// it. §1 deviation 1: the header (C-040), status bar and activity rail (C-081) belong to the
/// host `activities-editor`, so this view renders only the poll page between them: C-162
/// PollZeroState centred (state `zero`), or C-163 PollActivityView top-aligned (the filled
/// states). Standalone: the screen is not minted from a collection, so no D7 template applies.
struct PollActivityScreen: View {

    /// One §3 state's inputs. Every §3 state is reachable by these alone.
    struct State {
        /// §5 `question`. Empty together with `answers` = §3 `zero`.
        var question: String
        /// §5 `description` (optional). "" = §3 `filled-no-description`.
        var description: String
        /// §5 `choice` as C-163's raw case name: "one" | "several".
        var choice: String
        /// §5 `answers`, 2–6 ordered strings. Empty together with `question` = §3 `zero`.
        var answers: [String]
        /// §2 `ground: String?` — a hex. "The page ground is `ground` when set and
        /// `Token.backgroundAlt` when nil" (D44).
        var ground: String?
        /// §2 `style: ActivityPageStyle?` — "With `style` nil the text colours, fonts and absence
        /// of dividers are exactly as today" (D43).
        var style: ActivityPageStyle?
        /// §3 Themed rendering: the answer the themed review render draws selected — "a
        /// preview-only input — the leader's live view still never selects". Nil = none.
        var selectedIndex: Int?
    }

    let state: State
    /// §3: "Tap anywhere on the poll (zero or filled) → `onEdit`: the host opens `poll-editor`."
    var onEdit: () -> Void = {}

    init(state: State, onEdit: @escaping () -> Void = {}) {
        self.state = state
        self.onEdit = onEdit
    }

    /// §3 `zero`: "The poll has no question and no answers".
    private var isZero: Bool { state.question.isEmpty && state.answers.isEmpty }

    var body: some View {
        // §2: "The poll page … 440×775, ground `color-background-alt`". A ZStack of the page
        // rectangle and the stack measures as their union, so a poll taller than the page grows
        // the canvas (§3 scroll, OQ-poll-activity-005) — no ScrollView at the root (D22).
        ZStack(alignment: isZero ? .center : .top) {
            // Zero state (owner 2026-12-12): centred horizontally and vertically in the page
            // area — the page rectangle grows to the height its host offers, and the zero state
            // takes only the horizontal margins, so nothing offsets it vertically.
            Color.clear
                .frame(minHeight: Self.pageHeight, maxHeight: isZero ? .infinity : Self.pageHeight)
            content
                // §2 page padding: top `space-section-gap` (32), bottom `space-row-gap` (24),
                // horizontal `space-page-margin` (16).
                .padding(.top, isZero ? 0 : Token.Space.sectionGap)
                .padding(.bottom, isZero ? 0 : Token.Space.rowGap)
                .padding(.horizontal, Token.Space.pageMargin)
        }
        .frame(maxWidth: .infinity)
        // §2: ground `color-background-alt` — "or the stored `ground` when one is passed" (D44).
        .background(ActivityPageStyle.groundColor(state.ground))
    }

    @ViewBuilder
    private var content: some View {
        if isZero {
            // §2 zero-state: "The stack is centred vertically and horizontally in the page. One
            // element: C-162 PollZeroState" — the glyph alone, 128 tall (owner 2026-12-12).
            PollZeroState(ground: state.ground, style: state.style, onEdit: onEdit)
                .ui2Element("C-162 PollZeroState")
        } else {
            // §2 filled: "Top-aligned stack, left-aligned, in C-163 PollActivityView". Its C-047
            // rows (size .large, unselected) are C-163's own.
            PollActivityView(
                question: state.question,
                description: state.description.isEmpty ? nil : state.description,
                choice: PollActivityView.Choice(rawValue: state.choice) ?? .one,
                answers: state.answers,
                style: state.style,
                selectedIndex: state.selectedIndex,
                onEdit: onEdit
            )
            .ui2Element("C-163 PollActivityView")
        }
    }

    // GAP — poll-activity §2: "The poll page is the region between them: y105, 440×775" — the
    // host's page height, no spacing token.
    private static let pageHeight: CGFloat = 775
}

#Preview("zero") {
    PollActivityScreen(state: .init(question: "", description: "", choice: "one", answers: []))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("filled-one") {
    PollActivityScreen(state: .init(
        question: "Which passage spoke to you most this week?",
        description: "Think back over this week’s readings. Pick the one you keep coming back to.",
        choice: "one",
        answers: ["Genesis 1 — creation", "Psalm 23 — the shepherd", "John 1 — the Word", "Romans 8 — no condemnation"]
    ))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("filled-several") {
    PollActivityScreen(state: .init(
        question: "Which passage spoke to you most this week?",
        description: "Think back over this week’s readings. Pick the one you keep coming back to.",
        choice: "several",
        answers: ["Genesis 1 — creation", "Psalm 23 — the shepherd", "John 1 — the Word", "Romans 8 — no condemnation"]
    ))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("filled-no-description") {
    PollActivityScreen(state: .init(
        question: "Which passage spoke to you most this week?",
        description: "",
        choice: "one",
        answers: ["Genesis 1 — creation", "Psalm 23 — the shepherd", "John 1 — the Word", "Romans 8 — no condemnation"]
    ))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("themed") {
    PollActivityScreen(state: .init(
        question: "Which passage spoke to you most this week?",
        description: "Think back over this week’s readings. Pick the one you keep coming back to.",
        choice: "one",
        answers: ["Genesis 1 — creation", "Psalm 23 — the shepherd", "John 1 — the Word", "Romans 8 — no condemnation"],
        ground: "#2D5A50",
        style: ActivityPageStyle(ink: "#F3EAD6", accent: "#C9A96A", font: "classic"),
        selectedIndex: 1
    ))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}
