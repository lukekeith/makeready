//
//  GlyphButton.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-021-glyph-button in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//
//  ARTWORK: the nine designed vectors are the ones exported from the normative Figma set
//  (C-021 §1); `undo` (Deviation 2) is the library's `rotate-ccw` at the set's 1.5 weight;
//  `arrow-up` / `arrow-down` (owner, 2026-12-08) and `arrow-up-down` (owner, 2026-12-10)
//  are the library's own vectors, used as is.
//  All are carried in Resources/Glyphs.xcassets and keyed by the contract's own glyph
//  names — so the asset name IS the §3 value and there is no mapping table to drift. The
//  catalog is the only way iOS renders these: a raw .svg in a bundle is not loadable.
//

import SwiftUI

/// Resolves the framework's own bundle. `Bundle.module` is generated for SwiftPM targets
/// only; an Xcode framework finds its bundle from any class it declares, which is all this
/// token exists for.
private final class BundleToken {}

extension Bundle {
    static let ui2Preview = Bundle(for: BundleToken.self)
}

/// C-021 GlyphButton — the program's single-glyph tappable control.
///
/// Chrome-free: it paints no background and adds no outer padding. It lays out at the 24pt
/// glyph and owns its 44pt tap area through an expanded content shape (OQ-C-021-001).
struct GlyphButton: View {

    /// C-021 §3 — the closed set of thirteen glyphs (nine designed, `undo` owner-added by
    /// Deviation 2, `arrow-up` / `arrow-down` owner-added 2026-12-08, `arrow-up-down` owner-added
    /// 2026-12-10). Raw values are the contract's own names, which are also the
    /// asset-catalog names and the fixture's prop values.
    enum Glyph: String, CaseIterable {
        case export, settings, back, add, send
        case arrowForward = "arrow-forward"
        case threeDots = "three-dots"
        case search, calendar
        /// C-021 §3 Deviation 2 (owner, 2026-11-21): counter-clockwise arrow, same 24×24 box,
        /// stroke weight and `color-accent` ink as the drawn glyphs.
        case undo
        /// C-021 §3 (owner, 2026-12-08, calendar-home Today action): an upward / downward arrow,
        /// same 24×24 box and `color-accent` ink. The library's `arrow-up` / `arrow-down` vectors.
        case arrowUp = "arrow-up"
        case arrowDown = "arrow-down"
        /// C-021 §3 (owner, 2026-12-10, lesson-sort D5): an upward and a downward arrow side by
        /// side — the library vector Sort activities already draws, in `color-accent` ink.
        case arrowUpDown = "arrow-up-down"

        /// R-17: every interactive element carries a label. The contract names no strings,
        /// so each is the glyph's §3 geometry word in plain English.
        var accessibilityLabel: String {
            switch self {
            case .export: "Export"
            case .settings: "Settings"
            case .back: "Back"
            case .add: "Add"
            case .send: "Send"
            case .arrowForward: "Forward"
            case .threeDots: "More"
            case .search: "Search"
            case .calendar: "Calendar"
            case .undo: "Undo"                          // C-021 §4: labelled "Undo"
            case .arrowUp: "Up"
            case .arrowDown: "Down"
            case .arrowUpDown: "Sort"                   // C-021 §4: labelled "Sort"
            }
        }
    }

    // GAP — C-021 §2: "Visual size: 24×24"; no glyph-size token yet. OQ-C-021-4 (owner,
    // 2026-10-20): mint `size-glyph` = 24 and cite it — this becomes that token's member
    // once a spec run lands the row.
    private static let visualSize: CGFloat = 24
    // GAP — C-021 §2: "Hit target: 44pt minimum, extending beyond the 24pt visual bounds";
    // no hit-target token yet. Normative for every host by OQ-C-021-2 (owner, 2026-09-16);
    // OQ-C-021-4 (owner, 2026-10-20): mint `size-hit-target` = 44 and cite it.
    private static let hitTarget: CGFloat = 44

    /// C-021 §4: `glyph` — which of the ten vectors renders.
    let glyph: Glyph
    /// C-021 §4: `enabled` (`Bool = true`, D78) — false renders the §3 `disabled` look
    /// (`color-accent-50`) and ignores taps. The default leaves every existing consumer unchanged.
    var enabled: Bool = true
    /// C-021 §4: `onTap` (D14 / R-03, D46 / R-33) — invoked on tap while enabled; carries no
    /// render effect. A defaulted no-op so the promoted view keeps its real signature.
    var onTap: () -> Void = {}

    var body: some View {
        SwiftUI.Button(action: { if enabled { onTap() } }) {
            Image(glyph.rawValue, bundle: .ui2Preview)
                // The catalog marks every glyph template-rendering, so the vector is a
                // mask and the tint below is the whole of its colour (§2, OQ-C-064-7).
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: Self.visualSize, height: Self.visualSize)
                // §2: tint `color-accent`; `color-accent-50` when disabled (§3 `disabled`, D78).
                // The component draws its own dim — a host must not also dim it (§3).
                .foregroundStyle(enabled ? Token.accent : Token.accent50)
                .ui2Element("Glyph (\(glyph.rawValue))")
                // OQ-C-021-001 (owner, 2026-09-16): the component owns its 44pt tap area
                // via an expanded content shape on a 24pt layout frame — containers add
                // nothing, and consumers' geometry (C-040's 16 + 24 + 16 bar) is unchanged.
                .contentShape(Rectangle().inset(by: -(Self.hitTarget - Self.visualSize) / 2))
        }
        // OQ-C-021-1 (owner, 2026-09-16): pressed = the system highlight, no geometry
        // change. Its "no disabled state" half is reversed by D78 for the designed case:
        // `enabled: false` never fires `onTap` and shows no pressed highlight (§3 `disabled`).
        // Not `.disabled(_:)` on the visible button: the plain style dims a disabled label a
        // second time, so the glyph would read at ~25% rather than the token's 50% (§3 warns
        // against exactly that double dim). Hit testing is switched off instead.
        .buttonStyle(.plain)
        .allowsHitTesting(enabled)
        .background(Token.transparent)                  // §2: no background
        // §4 Accessibility: a label and `.isButton`; `enabled: false` adds not-enabled. The
        // accessibility tree reads a real disabled button, which carries that trait.
        .accessibilityRepresentation {
            SwiftUI.Button(glyph.accessibilityLabel, action: onTap)
                .disabled(!enabled)
        }
        .accessibilityLabel(glyph.accessibilityLabel)
        .accessibilityAddTraits(.isButton)
        .ui2Element("GlyphButton")
    }
}
