//
//  VideoCover.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-168-videocover in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// C-168 VideoCover — the 16:9 video thumbnail with a centred play mark and an optional
/// duration badge.
///
/// §2: "A ZStack, clipped to a rounded rectangle." It is a picture of the player and plays
/// nothing (youtube-activity.md); it has no callback and no interactive element (§4).
///
/// §2 / R-16: fills the width it is given; height = width × 9⁄16. It paints nothing outside its
/// rounded frame and adds no outer padding.
struct VideoCover: View {

    /// C-168 §4 `image` — the cover, already resolved by the caller from the media cache
    /// (R-32, R-19). Required (R-07); `nil` renders `unresolved` (`color-black` fill).
    let image: Image?

    /// C-168 §4 `duration` — the badge text, preformatted by the caller (e.g. "7:43").
    /// Defaults to `nil` (R-07: youtube-activity's designed cover shows no badge); `nil` → no badge.
    var duration: String?

    /// §2 Frame: "Height = width × 9⁄16."
    private static let aspectRatio: CGFloat = 16 / 9

    // FLAGGED LITERAL — C-168 §2 FL-1: corner radius 12, no radius token (`radius-card` 8,
    // `radius-modal` 16); kept by OQ-youtube-activity-001.
    private static let cornerRadius: CGFloat = 12

    // FLAGGED LITERAL — C-168 §2 Literals: play circle 80×80 ("glyph 64 + 16"), no size token.
    private static let circleSize: CGFloat = 80

    // FLAGGED LITERAL — C-168 §2 Literals: play glyph 64×64, no size token (the same literal as
    // C-162's glyph size).
    private static let glyphSize: CGFloat = 64

    // FLAGGED LITERAL — C-168 §2 FL-2: badge horizontal padding 6, no spacing token.
    private static let badgeHorizontalPadding: CGFloat = 6

    var body: some View {
        // §2 Fill: "When `image` is nil the frame is filled `color-black`" (OQ-youtube-activity-003).
        Token.black
            .aspectRatio(Self.aspectRatio, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .overlay {
                // §2 Fill: "`image`, aspect-fill, centred, clipped."
                if let image {
                    image
                        .resizable()
                        .scaledToFill()
                        .ui2Element("Fill")
                }
            }
            .overlay {
                playMark
            }
            .overlay(alignment: .bottomTrailing) {
                // §2 Duration badge: "only when `duration` is non-nil".
                if let duration {
                    badge(duration)
                        // §2: "inset `space-element-gap` (8) from both edges" (deviation 4).
                        .padding(.trailing, Token.Space.elementGap)
                        .padding(.bottom, Token.Space.elementGap)
                }
            }
            // §2 Frame: "Corner radius 12 … Content is clipped to that shape."
            .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius))
            // §2 Accessibility: "the whole cover is decorative and `accessibilityHidden`, badge included."
            .accessibilityHidden(true)
            .ui2Element("VideoCover")
            // The harness measures with a numeric 0 height proposal; a `.fit` aspect ratio would
            // honour it and collapse. Freeing the vertical axis lets the height come from the
            // width alone, as §2 says it does (the C-087 / C-079 precedent).
            .fixedSize(horizontal: false, vertical: true)
    }

    /// §2 Play circle + Play glyph, centred on both axes.
    private var playMark: some View {
        ZStack {
            // §2 Play circle: "80×80 … filled `color-black-50`" (deviation 1).
            Circle()
                .fill(Token.black50)
                .frame(width: Self.circleSize, height: Self.circleSize)
                .ui2Element("Play circle")
            // §2 Play glyph: "library glyph `play-filled-alt-carbon` (template), 64×64, centred
            // on the circle, tinted `color-white-100`" (one size everywhere, OQ-C-168-1).
            Image(GlyphName.playFilledAltCarbon.rawValue, bundle: .ui2Preview)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: Self.glyphSize, height: Self.glyphSize)
                .foregroundStyle(Token.white100)
                .ui2Element("Play glyph")
        }
    }

    /// §2 Duration badge: hugs its text, padding 6 / `space-chip-gap`, `radius-card-sm`,
    /// `color-black-80` (deviation 3), text `type-caption-semibold` white with monospaced digits.
    private func badge(_ text: String) -> some View {
        Text(text)
            .designTextStyle(Token.TypeStyle.captionSemibold)
            .monospacedDigit()
            .foregroundStyle(Token.white100)
            // §2: "one line, never truncated".
            .lineLimit(1)
            .fixedSize()
            // §2 "Badge height 16" = `type-caption-semibold`'s 12 line + 2 × 2 (OQ-C-168-3).
            // SwiftUI's natural 12pt line box is taller than 12, so the token line height is
            // pinned here (the ActionSheetPreview precedent).
            .frame(height: Token.TypeStyle.captionSemibold.lineHeight)
            .padding(.horizontal, Self.badgeHorizontalPadding)
            .padding(.vertical, Token.Space.chipGap)
            .background(Token.black80, in: RoundedRectangle(cornerRadius: Token.Radius.cardSm))
            .ui2Element("Duration badge")
    }
}
