//
//  YoutubeActivityScreen.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from screen youtube-activity in d2m (§2 layout, §3 states, §4 components).
//  §5 endpoints, cited only — this view calls none: POST /api/youtube/metadata · the
//  lesson-activity read/write routes activities-editor §5 lists (§5 API-GAPs: no stored
//  title/channel/duration/cover on the `youtube` page schema yet).
//  PREVIEW ONLY: referenced by no app screen, route, tab, flag or navigation case.
//

import SwiftUI

/// YouTube activity — the YouTube activity on the leader's edit-in-place lesson canvas, drawn as
/// members see it. §1 deviation 1: the header (C-040), status bar and activity rail (C-081)
/// belong to the host `activities-editor`, so this view renders only the YouTube page between
/// them: C-162 ActivityZeroState centred (state `zero`), or C-167 YouTubeActivityView
/// top-aligned (the filled states). It plays nothing (§3). Standalone: the screen is not minted
/// from a collection, so no D7 template applies.
struct YoutubeActivityScreen: View {

    /// One §3 state's inputs. Every §3 state is reachable by these alone.
    struct State {
        /// §5 `title`. Empty = §3 `zero` ("No video saved yet").
        var title: String
        /// §5 the channel (`authorName`).
        var channel: String
        /// §5 `durationSeconds`, already formatted m:ss / h:mm:ss. "" = §3 `filled-no-duration`.
        var duration: String
        /// §5 the cover image (copied into our storage on save), by URL. "" or a URL the media
        /// cache has not resolved = §3 `filled-cover-unresolved`.
        var coverURL: String
        /// §9 `ground: String?` — a hex. "The page ground (§2) is `ground` when set and
        /// `Token.backgroundAlt` (`color-background-alt`) when `nil`" (lesson-theme-picker D44).
        var ground: String?
    }

    let state: State
    /// §3: "Tap anywhere on the activity (zero or filled, the cover included) → `onEdit`, and the
    /// host opens `youtube-editor`."
    var onEdit: () -> Void = {}

    init(state: State, onEdit: @escaping () -> Void = {}) {
        self.state = state
        self.onEdit = onEdit
    }

    /// §3 `zero`: "No video saved yet."
    private var isZero: Bool { state.title.isEmpty }

    var body: some View {
        // §2: "The YouTube page … is the region between them: y105, 440×775, ground
        // `color-background-alt`." A ZStack of the page rectangle and the stack measures as their
        // union, so a stack taller than the page grows the canvas (§2 Scroll) — no ScrollView at
        // the root (D22).
        ZStack(alignment: isZero ? .center : .top) {
            // Zero state (owner 2026-12-12): centred horizontally and vertically in the page
            // area — the page rectangle grows to the height its host offers, and the zero state
            // takes only the horizontal margins, so nothing offsets it vertically.
            Color.clear
                .frame(minHeight: Self.pageHeight, maxHeight: isZero ? .infinity : Self.pageHeight)
            content
                // §2 page padding: top `space-section-gap` (32), horizontal `space-page-margin`
                // (16) — "identical to poll-activity's and write-activity's".
                .padding(.top, isZero ? 0 : Token.Space.sectionGap)
                .padding(.bottom, isZero ? 0 : Token.Space.rowGap)
                .padding(.horizontal, Token.Space.pageMargin)
        }
        .frame(maxWidth: .infinity)
        // §2: ground `color-background-alt` — §9: or the stored `ground` when one is set (D44).
        .background(ActivityPageStyle.groundColor(state.ground))
    }

    @ViewBuilder
    private var content: some View {
        if isZero {
            // §2 zero-state: "One element: C-162 ActivityZeroState with `glyph: logo-youtube` and
            // `title: \"New YouTube\"` (D79)" — the glyph alone, 128 tall (owner 2026-12-12).
            // §9: "The zero state's C-162 follows the same rule where its title/hint text sits on
            // the ground."
            PollZeroState(glyph: .logoYoutube, title: Self.zeroTitle, ground: state.ground, onEdit: onEdit)
                .ui2Element("C-162 ActivityZeroState")
        } else {
            // §2 filled: "aligned to the top and leading edge in C-167 YouTubeActivityView".
            // §3 `filled-no-duration`: the meta reads "«channel»" alone (C-167's own rule).
            // §3 `filled-cover-unresolved`: a nil cover draws C-168's `color-black` frame.
            YouTubeActivityView(
                cover: Self.cachedImage(state.coverURL),
                title: state.title,
                channel: state.channel,
                duration: state.duration.isEmpty ? nil : state.duration,
                // §9 Text tone (D44): "when `ground` is set, the filled title and the
                // channel/duration meta line take a light or a dark tone from
                // `ActivityPageStyle.tone(onGround:)`." No ground: as today.
                tone: state.ground.map(ActivityPageStyle.tone(onGround:)),
                onEdit: onEdit
            )
            .ui2Element("C-167 YouTubeActivityView")
        }
    }

    /// C-167 `cover: Image?` is resolved by the caller (R-19 / R-32). The screen reads it from
    /// the preview module's image cache — which the capture case seeds — and loads nothing.
    @MainActor
    private static func cachedImage(_ raw: String) -> Image? {
        guard !raw.isEmpty, let url = URL(string: raw),
              let image = Ui2ImageCache.shared.image(for: url) else { return nil }
        return Image(uiImage: image)
    }

    // §2 zero-state: C-162 `title: "New YouTube"` (D79).
    private static let zeroTitle = "New YouTube"

    // GAP — youtube-activity §2: "The YouTube page … is the region between them: y105, 440×775"
    // — the host's page height, no spacing token.
    private static let pageHeight: CGFloat = 775
}

#Preview("zero") {
    YoutubeActivityScreen(state: .init(title: "", channel: "", duration: "", coverURL: ""))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("filled") {
    YoutubeActivityScreen(state: .init(
        title: "Overview: Genesis Ch. 1-11",
        channel: "BibleProject",
        duration: "7:43",
        coverURL: "http://localhost:5961/api/projects/makeready/images/genesis-creation-animals"
    ))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("filled-no-duration") {
    YoutubeActivityScreen(state: .init(
        title: "Overview: Genesis Ch. 1-11",
        channel: "BibleProject",
        duration: "",
        coverURL: "http://localhost:5961/api/projects/makeready/images/genesis-creation-animals"
    ))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("filled-cover-unresolved") {
    YoutubeActivityScreen(state: .init(
        title: "Overview: Genesis Ch. 1-11",
        channel: "BibleProject",
        duration: "7:43",
        coverURL: ""
    ))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("filled-ground-dark") {
    YoutubeActivityScreen(state: .init(
        title: "Overview: Genesis Ch. 1-11",
        channel: "BibleProject",
        duration: "7:43",
        coverURL: "http://localhost:5961/api/projects/makeready/images/genesis-creation-animals",
        ground: "#1F3B2F"
    ))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("filled-ground-light") {
    YoutubeActivityScreen(state: .init(
        title: "Overview: Genesis Ch. 1-11",
        channel: "BibleProject",
        duration: "7:43",
        coverURL: "http://localhost:5961/api/projects/makeready/images/genesis-creation-animals",
        ground: "#DCEEF2"
    ))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}
