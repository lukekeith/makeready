//
//  InlineNotice.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-165-inline-notice in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// C-165 InlineNotice — a non-interactive, inline warning notice: an amber title over a dimmed
/// amber message, with a trailing `alert-triangle` glyph. First use: poll-editor `locked`.
///
/// No state, no callbacks (R-01, R-02, R-03). Chrome-free and width-driven (R-16): it fills the
/// width it is given, states its own intrinsic height, and paints no background, border, padding
/// or radius — the call site places it.
struct InlineNotice: View {

    /// §4 #1: the bold amber headline; the caller formats the count.
    let title: String
    /// §4 #2: the dimmed explanation under the title.
    let message: String

    private enum Geometry {
        // GAP — C-165 §2: "glyph — alert-triangle, 24×24"; no glyph-size token yet.
        // OQ-C-021-4 (owner, 2026-10-20) rules `size-glyph` = 24 — this becomes its member once
        // a spec run lands the row.
        static let glyph: CGFloat = 24
        // FLAGGED LITERAL — C-165 §2: message opacity 0.5
        static let messageOpacity: Double = 0.5
    }

    var body: some View {
        // §2: HStack(alignment: .top, spacing: space-stack-gap 16).
        HStack(alignment: .top, spacing: Token.Space.stackGap) {
            // §2: VStack(alignment: .leading, spacing: space-meta-gap 4), fills the remaining width.
            VStack(alignment: .leading, spacing: Token.Space.metaGap) {
                Text(title)
                    .designTextStyle(Token.TypeStyle.navLabel)
                    .foregroundStyle(Token.amber500)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .ui2Element("Title")
                Text(message)
                    .designTextStyle(Token.TypeStyle.bodySm)
                    .foregroundStyle(Token.amber500.opacity(Geometry.messageOpacity))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .ui2Element("Message")
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // §2: alert-triangle, 24×24, color-amber-500, top-aligned with the title. Decorative.
            Image(GlyphName.alertTriangle.rawValue, bundle: .ui2Preview)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: Geometry.glyph, height: Geometry.glyph)
                .foregroundStyle(Token.amber500)
                .accessibilityHidden(true)
                .ui2Element("Glyph")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // §2 Accessibility: one static element, read as title then message; no button trait.
        .accessibilityElement(children: .combine)
        .ui2Element("InlineNotice")
    }
}
