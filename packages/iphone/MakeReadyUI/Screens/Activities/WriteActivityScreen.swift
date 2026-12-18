//
//  WriteActivityScreen.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from screen write-activity in d2m (§2 layout, §3 states, §4 components).
//  §5 endpoints, cited only — this view calls none: the lesson-activity read/write routes
//  activities-editor §5 lists (§5 API-GAP: no Write activity type on the server yet).
//  PREVIEW ONLY: referenced by no app screen, route, tab, flag or navigation case.
//

import SwiftUI

/// Write activity — the write activity on the leader's edit-in-place lesson canvas, drawn as
/// members see it. §1 deviation 1: the header (C-040), status bar and activity rail (C-081)
/// belong to the host `activities-editor`, so this view renders only the write page between
/// them: C-162 ActivityZeroState centred (state `zero`), or C-166 WriteActivityView top-aligned
/// (the filled states). Standalone: the screen is not minted from a collection, so no D7
/// template applies.
struct WriteActivityScreen: View {

    /// One §3 state's inputs. Every §3 state is reachable by these alone.
    struct State {
        /// §5 `title` ("required to leave zero"). Empty = §3 `zero`.
        var title: String
        /// §5 `description` (optional). "" = §3 `filled-no-description`.
        var description: String
        /// §9 `ground: String?` — a hex. "The page ground is `ground` when set and
        /// `Token.backgroundAlt` (`color-background-alt`) when nil" (D44).
        var ground: String?
        /// §9 `style: ActivityPageStyle?` — "With no `style` the page draws exactly as §2 specifies
        /// today" (D43).
        var style: ActivityPageStyle?
    }

    let state: State
    /// §3: "Tap anywhere on the activity (zero or filled, the placeholder included) → `onEdit`:
    /// the host opens `write-editor`."
    var onEdit: () -> Void = {}

    init(state: State, onEdit: @escaping () -> Void = {}) {
        self.state = state
        self.onEdit = onEdit
    }

    /// §3 `zero`: "The write activity has no title".
    private var isZero: Bool { state.title.isEmpty }

    var body: some View {
        // §2: "The write page is the region between them: y105, 440×775, ground
        // `color-background-alt`". A ZStack of the page rectangle and the stack measures as their
        // union, so a prompt taller than the page grows the canvas (§2 Scroll) — no ScrollView at
        // the root (D22).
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
        // §9 Ground: `ground` when set, `color-background-alt` when nil (D44).
        .background(ActivityPageStyle.groundColor(state.ground))
    }

    @ViewBuilder
    private var content: some View {
        if isZero {
            // §2 zero-state: "The stack is centred vertically and horizontally in the page. One
            // element: C-162 with `glyph: write`, `title: \"New Write\"` (D79)" — the glyph alone, 128 tall (owner 2026-12-12).
            // §9 Zero state (D44): "The `zero` branch passes the screen's `ground` and `style` to
            // C-162" — the glyph tint follows the theme (OQ-poll-activity-7).
            PollZeroState(
                glyph: .write,
                title: Self.zeroTitle,
                ground: state.ground,
                style: state.style,
                onEdit: onEdit
            )
                .ui2Element("C-162 ActivityZeroState")
        } else {
            // §2 filled: "Top-aligned, leading-aligned stack in WriteActivityView". §3
            // `filled-no-description`: the description line and its 8 gap collapse (C-166's own).
            WriteActivityView(
                title: state.title,
                description: state.description.isEmpty ? nil : state.description,
                ground: state.ground,
                style: state.style,
                onEdit: onEdit
            )
            .ui2Element("C-166 WriteActivityView")
        }
    }

    // §2 zero-state: C-162 `title: "New Write"` (D79).
    private static let zeroTitle = "New Write"

    // GAP — write-activity §2: "The write page is the region between them: y105, 440×775" — the
    // host's page height, no spacing token.
    private static let pageHeight: CGFloat = 775
}

#Preview("zero") {
    WriteActivityScreen(state: .init(title: "", description: ""))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("filled") {
    WriteActivityScreen(state: .init(
        title: "How has God been at work in your life this week?",
        description: "Write about one moment where you noticed Him. It doesn’t need to be long — a few honest sentences is enough."
    ))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("filled-no-description") {
    WriteActivityScreen(state: .init(
        title: "How has God been at work in your life this week?",
        description: ""
    ))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("themed") {
    WriteActivityScreen(state: .init(
        title: "How has God been at work in your life this week?",
        description: "Write about one moment where you noticed Him. It doesn’t need to be long — a few honest sentences is enough.",
        ground: "#1A2E25",
        style: ActivityPageStyle(ink: "#F3EAD6", accent: "#C9A96A", font: "classic")
    ))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("Zero on pale ground") {
    WriteActivityScreen(state: .init(title: "", description: "", ground: "#DCEEF2"))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}
