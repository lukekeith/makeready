//
//  CalendarLessonCard.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-171-calendar-lesson-card in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//
//  DEPENDENCIES: C-038 Avatar (§5 Consumes — round, 40, `imageURL` ← `coverImageURL`).
//  Normative source is markdown only (§1); §2's geometry is the proposal the owner ratified in
//  OQ-C-171-001 / OQ-C-171-003. The first accepted capture becomes the reference.
//

import SwiftUI

/// C-171 CalendarLessonCard — "one lesson on the calendar day page": the program cover as a
/// round avatar, then two single-line rows with a tail ellipsis.
///
/// §2: width-driven, intrinsic height (R-16). Paints no background and adds no outer padding;
/// the day-page stack owns the frame, the spacing between cards and any surface.
/// Display-only (calendar-lessons D7): no tap target, no pressed look, no button trait.
struct CalendarLessonCard: View {

    // MARK: - Props (§4, in the contract's order — R-05; all required — R-07)

    /// §4 `title` — line 1: the program name (D3), or the event title when it is empty (D6).
    /// Resolved by the caller.
    let title: String
    /// §4 `detail` — line 2: `Day <n> · <group>`, or `<group>` alone at day 0 (D3, D6).
    /// Resolved by the caller.
    let detail: String
    /// §4 `coverImageURL` — the study program's cover (D4). nil, or a failed load, gives the
    /// `placeholder` state through C-038's own fallback.
    let coverImageURL: URL?

    // MARK: - Body

    var body: some View {
        // §2: "one horizontal row, vertically centred". The 38 text block centres on the 40 avatar.
        HStack(alignment: .center, spacing: Token.Space.fieldGap) {
            // §2 Avatar — C-038, `shape: round`, `size: 40`, cover-cropped. OQ-C-171-002: the
            // no-cover ground carries C-038's `image` fallback glyph (the C-037 group-row look).
            Avatar(
                imageURL: coverImageURL,
                initials: nil,
                size: Self.avatarSize,
                shape: .round,
                fallbackGlyph: .image
            )

            // §2 Text column — fills the remaining width, leading-aligned.
            VStack(alignment: .leading, spacing: Token.Space.metaGap) {
                // §2 Line 1 — `type-subtitle-semibold`, `color-white-100`, one line, tail "…".
                Text(title)
                    .designTextStyle(Token.TypeStyle.subtitleSemibold)
                    .foregroundStyle(Token.white100)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .ui2Element("Title")
                // §2 Line 2 — `type-caption`, `color-white-50`, one line, tail "…".
                Text(detail)
                    .designTextStyle(Token.TypeStyle.caption)
                    .foregroundStyle(Token.white50)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .ui2Element("Detail")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .ui2Element("Text column")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // §2 Accessibility (R-17): one combined static element, "<title>, <detail>"; the avatar
        // is hidden from VoiceOver. No button trait (D7).
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(detail)")
        .ui2Element("CalendarLessonCard")           // capture element map — UI2Element.swift
    }

    /// §2 / §5: C-038's 40 — "already a consumed size" (C-038 §4 `size` is a diameter, not a
    /// token family).
    private static let avatarSize: CGFloat = 40
}
