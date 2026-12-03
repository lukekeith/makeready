//
//  ToggleField.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-164-togglefield in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// C-164 ToggleField — a labelled switch row: a bold title over wrapping helper text, with a
/// trailing 63×28 switch. First use: poll-editor "Response required" and "Show results".
///
/// Controlled (R-01): the caller owns `on` and hears about taps through `onChange`. The only
/// internal behaviour is the knob's slide animation (R-02). Chrome-free and width-driven (R-16):
/// no background and no outer padding beyond §2's own 16 top and 16 bottom.
struct ToggleField: View {

    /// §4 #1: the bold title line (Figma `Title`).
    let title: String
    /// §4 #2: the wrapping helper text under the title (Figma `Description`).
    let helper: String
    /// §4 #3: whether the switch is on. Owned by the caller.
    let on: Bool
    /// §4 #4: when false, the whole row is at 50% opacity and read-only.
    var enabled: Bool = true
    /// §4 #5: fires with `!on` on a tap while enabled.
    var onChange: (Bool) -> Void = { _ in }

    private enum Geometry {
        // FLAGGED LITERAL — C-164 §2: text column → switch gap 38, no spacing token (era cut over).
        static let switchGap: CGFloat = 38
        // GAP — C-164 §2: track 63×28, no size token.
        static let track = CGSize(width: 63, height: 28)
        // GAP — C-164 §2: knob 33×21, no size token.
        static let knob = CGSize(width: 33, height: 21)
        // GAP — C-164 §2: knob inset 4 horizontally, 3.5 vertically (centred), no spacing token.
        static let knobInsetH: CGFloat = 4
        static let knobInsetV: CGFloat = 3.5
        // GAP — C-164 §2: disabled row opacity 50% (`color-white-50`'s alpha), no opacity token.
        static let disabledOpacity: Double = 0.5
    }

    var body: some View {
        SwiftUI.Button {
            if enabled { onChange(!on) }
        } label: {
            // §2: Row, HStack top-aligned, padding 16 top + 16 bottom (space-stack-gap).
            HStack(alignment: .top, spacing: Geometry.switchGap) {
                // §2: Text column, VStack leading, space-meta-gap between lines.
                VStack(alignment: .leading, spacing: Token.Space.metaGap) {
                    Text(title)
                        .designTextStyle(Token.TypeStyle.summaryLabel)
                        .foregroundStyle(Token.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .ui2Element("Title")
                    Text(helper)
                        .designTextStyle(Token.TypeStyle.bodySm)
                        .foregroundStyle(Token.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .ui2Element("Helper")
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

                // §2: Switch, trailing, top-aligned with the title, does not shrink.
                // Colours ruled by OQ-C-164-1 (off) and the symbol 3547:31611 (on).
                Capsule()
                    .fill(on ? Token.white100 : Token.white20)
                    .frame(width: Geometry.track.width, height: Geometry.track.height)
                    .overlay(alignment: on ? .trailing : .leading) {
                        // Deviation 1: capsule knob instead of Figma's 10pt corner.
                        Capsule()
                            .fill(on ? Token.backgroundAlt : Token.white100)
                            .frame(width: Geometry.knob.width, height: Geometry.knob.height)
                            .padding(.horizontal, Geometry.knobInsetH)
                            .padding(.vertical, Geometry.knobInsetV)
                            .ui2Element("Knob")
                    }
                    .animation(.default, value: on)
                    .fixedSize()
                    .ui2Element("Switch")
            }
            .padding(.vertical, Token.Space.stackGap)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // §2 Disabled: read-only (SwiftUI's form of UIKit's `.notEnabled` trait, read as
        // "dimmed") and the whole row (text and switch) at 50%.
        .disabled(!enabled)
        .opacity(enabled ? 1 : Geometry.disabledOpacity)
        // §2 Accessibility (OQ-C-164-2, R-17): one element, switch trait, label = title,
        // hint = helper, value on/off; read-only comes from `.disabled` above.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityHint(helper)
        .accessibilityValue(on ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
        .ui2Element("ToggleField")
    }
}
