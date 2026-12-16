//
//  VideoPreviewCard.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-169-videopreviewcard in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// C-169 VideoPreviewCard — the found-video preview on youtube-editor · ready: the C-168 cover,
/// then 12 below the title (Semibold 16/24, wraps) and 4 below "Channel · duration"
/// (Regular 14/24, secondary).
///
/// §2: "A top-aligned, leading-aligned vertical stack that fills the width it is given. It has
/// intrinsic height, no background, no border and no outer padding (R-16)." §4: display-only —
/// no state, no callbacks, no side effects, no async (R-01–R-04, R-19).
struct VideoPreviewCard: View {

    /// §4 `cover: Image?` — already resolved by the caller (R-32), passed to C-168 `image`.
    /// nil → `cover-unresolved`. Required, nullable.
    let cover: Image?
    /// §4 `title: String` — wraps with no limit. Required.
    let title: String
    /// §4 `channel: String` — starts the meta line. Required.
    let channel: String
    /// §4 `duration: String?` — preformatted (e.g. "7:43"). Drives the C-168 badge and
    /// " · duration"; nil or blank drops both. Required, nil allowed (R-07).
    let duration: String?
    /// `startsAt: String?` — the preformatted start-time line (e.g. "Starts at 1:30"), drawn as
    /// given on its own line under Meta; nil or blank draws nothing (youtube-activity D7, D17 b).
    var startsAt: String? = nil

    var body: some View {
        // §2 Gap: `space-step-12` between the cover and Details.
        VStack(alignment: .leading, spacing: Token.Space.step12) {
            // §2 Cover: "C-168 VideoCover, full width, `image: cover`, `duration: duration`
            // (normalized)."
            VideoCover(image: cover, duration: shownDuration)
            details
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // §2 Accessibility: "It reads as one element … with the label "<title>, <channel>" plus
        // ", <duration>" when present. The cover is `accessibilityHidden` per C-168."
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabelText)
        .ui2Element("VideoPreviewCard")
    }

    // MARK: - Parts (§2 anatomy)

    /// §2 Details: "a column, gap `space-meta-gap` (4), full width, leading-aligned."
    private var details: some View {
        VStack(alignment: .leading, spacing: Token.Space.metaGap) {
            // §2 Title: "SF Pro Semibold 16 / 24, `color-text-primary`. Wraps with no line limit
            // and is never truncated."
            wrapped(title, style: Self.titleStyle)
                .foregroundStyle(Token.textPrimary)
                .ui2Element("Title")
            // §2 Meta: "`type-input` (SF Pro Regular 14 / 24), `color-text-secondary`. Wraps
            // with no line limit."
            wrapped(metaText, style: Token.TypeStyle.input)
                .foregroundStyle(Token.textSecondary)
                .ui2Element("Meta")
            // Starts-at: "`type-input`, `color-text-secondary`" — Meta's own styling, on its own
            // line under it, only when `startsAt` is non-blank.
            if let shownStartsAt {
                wrapped(shownStartsAt, style: Token.TypeStyle.input)
                    .foregroundStyle(Token.textSecondary)
                    .ui2Element("StartsAt")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .ui2Element("Details")
    }

    /// §2 Duration normalization: "a nil or blank `duration` is treated as nil."
    private var shownDuration: String? {
        guard let duration,
              !duration.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return nil }
        return duration
    }

    /// `startsAt` normalization: a nil or blank `startsAt` is treated as nil.
    private var shownStartsAt: String? {
        guard let startsAt,
              !startsAt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return nil }
        return startsAt
    }

    /// §2 Meta: "Its text is `channel`, then \" · \" + `duration` only when `duration` is
    /// non-nil and non-empty after trimming whitespace."
    private var metaText: String {
        guard let shownDuration else { return channel }
        return channel + Self.separator + shownDuration
    }

    /// §2 Accessibility label: "<title>, <channel>" plus ", <duration>" and ", <startsAt>" when present.
    private var accessibilityLabelText: String {
        [title, channel, shownDuration, shownStartsAt].compactMap { $0 }.joined(separator: ", ")
    }

    /// A wrapping text run whose n lines are exactly n × the designed line height — the same
    /// construction as C-167's Details (its sibling at a different scale, §5).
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
        let weight: UIFont.Weight = style.weight == .semibold ? .semibold : .regular
        let natural = UIFont.systemFont(ofSize: style.size, weight: weight).lineHeight
        return max((style.lineHeight ?? style.size) - natural, 0)
    }

    // FLAGGED LITERAL — C-169 §2 FL-1: SF Pro Semibold 16/24, no type token
    // (`type-callout-bold` is 16/21 with −0.32 tracking; D7).
    private static let titleStyle = DesignTextStyle(weight: .semibold, size: 16, lineHeight: 24, tracking: 0)

    // §2 Meta: the " · " separator is fixed, not a prop.
    private static let separator = " · "
}
