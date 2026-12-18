//
//  YouTubeActivityView.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-167-youtubeactivityview in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// C-167 YouTubeActivityView: the filled YouTube activity on the lesson canvas as members see
/// it. It shows the C-168 16:9 cover, then 24 below the title (Bold 26/32) and 8 below
/// "Channel · duration" (Regular 16/22). It plays nothing.
///
/// §2: "A top-aligned, leading-aligned vertical stack that fills the width it is given. It has
/// intrinsic height, no background and no outer padding (R-16)." The view is display-only
/// (R-01). It owns no state and performs no side effects (R-04). A tap fires `onEdit` and the
/// host opens `youtube-editor`.
struct YouTubeActivityView: View {

    /// §4 `cover: Image?`, already resolved by the caller (R-32, R-19), passed straight to
    /// C-168 `image`. nil → `cover-unresolved`. Required parameter, nullable.
    let cover: Image?
    /// §4 `title: String`, the Bold 26/32 heading. Required.
    let title: String
    /// §4 `channel: String`, the first part of the meta line. Required.
    let channel: String
    /// §4 `duration: String?`, preformatted by the caller. nil or empty → `no-duration`.
    /// Required parameter, nullable (R-07).
    let duration: String?
    /// The text tone on a page ground (youtube-activity §9, OQ-youtube-activity-4), default nil:
    /// with nil the title and meta draw exactly as today.
    var tone: ActivityPageStyle.Tone?
    /// §4 `onEdit` (default `{}`) fires on a tap anywhere on the view, the cover included (R-03).
    var onEdit: () -> Void = {}

    var body: some View {
        // §2: "The gap between the two blocks is `space-row-gap` (24)."
        VStack(alignment: .leading, spacing: Token.Space.rowGap) {
            // §2 Cover: "C-168 VideoCover, full width, `image: cover`, `duration: nil` (no badge
            // on this view; the duration is in the meta line)."
            VideoCover(image: cover, duration: nil)
            details
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        // §4 onEdit: "Fired by a tap anywhere on the view, the cover included." No pressed look
        // is designed (§3), so a tap gesture is used rather than a Button (the C-166 precedent).
        .onTapGesture(perform: onEdit)
        // §4 Accessibility (R-17): "the whole view is one accessibility element (children
        // combined) with the `.isButton` trait. Its label is "«title», «channel», «duration»"
        // (duration omitted when nil/empty). Its hint is "Tap to edit"."
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabelText)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Self.accessibilityHintText)
        .accessibilityAction { onEdit() }
        .ui2Element("YouTubeActivityView")            // capture element map — UI2Element.swift
    }

    // MARK: - Parts (§2 anatomy)

    // §2 Details: "a column with gap `space-element-gap` (8), full width."
    private var details: some View {
        VStack(alignment: .leading, spacing: Token.Space.elementGap) {
            // §2 Title: "SF Pro Bold 26/32, `color-text-primary`, leading-aligned, wraps
            // without limit."
            wrapped(title, style: Self.titleStyle)
                .foregroundStyle(titleColor)
                .ui2Element("Title")
            // §2 Meta: "SF Pro Regular 16/22, `color-text-secondary`, leading-aligned, wraps
            // without limit."
            wrapped(metaText, style: Self.metaStyle)
                .foregroundStyle(metaColor)
                .ui2Element("Meta")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .ui2Element("Details")
    }

    /// OQ-youtube-activity-5 (owner 2026-12-18): "Light: title `color-white`, channel
    /// `color-white-80`. Dark: title `color-black`, channel `color-black-80`." Nil: as today.
    private var titleColor: Color {
        switch tone {
        case .light: Token.white100
        case .dark: Token.black
        case nil: Token.textPrimary
        }
    }

    private var metaColor: Color {
        switch tone {
        case .light: Token.white80
        case .dark: Token.black80
        case nil: Token.textSecondary
        }
    }

    /// The duration to show, or nil when it is nil or blank after trimming (§2 Meta).
    private var shownDuration: String? {
        guard let duration,
              !duration.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return nil }
        return duration
    }

    /// §2 Meta: "Text = `channel`, followed by \" · \" + `duration` only when `duration` is
    /// non-nil and non-empty after trimming whitespace."
    private var metaText: String {
        guard let shownDuration else { return channel }
        return channel + Self.separator + shownDuration
    }

    /// §4 Accessibility: "«title», «channel», «duration»" — duration omitted when nil/empty.
    private var accessibilityLabelText: String {
        [title, channel, shownDuration].compactMap { $0 }.joined(separator: ", ")
    }

    /// A wrapping text run whose n lines are exactly n × the designed line height — the same
    /// construction as C-163 / C-166's title block (§2: "the poll/write prompt title").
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

    // FLAGGED LITERAL — C-167 §2 FL-1: SF Pro Bold 26/32, no type token (OQ-poll-activity-004, D7).
    private static let titleStyle = DesignTextStyle(weight: .bold, size: 26, lineHeight: 32, tracking: 0)
    // FLAGGED LITERAL — C-167 §2 FL-2: SF Pro Regular 16/22 (OQ-poll-activity-004).
    private static let metaStyle = DesignTextStyle(weight: .regular, size: 16, lineHeight: 22, tracking: 0)

    // §4: "the \" · \" separator [is] fixed, not props."
    private static let separator = " · "
    // §4 Accessibility: "Its hint is \"Tap to edit\"."
    private static let accessibilityHintText = "Tap to edit"
}
