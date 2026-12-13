//
//  BibleTier.swift
//  bible-themes D3, D4, D5, D6, D8, D11 — the verse-count tiers.
//
//  Pure functions: a flow page's verse count → tier → the values a theme resolves to at that tier.
//  No UI state; the containers apply, store and save what this returns.
//

import Foundation

enum BibleTier: Equatable {
    case short, medium, long, passage

    /// D3: 1 → short, 2–5 → medium, 6–8 → long, 9 and more → passage.
    static func of(verseCount: Int) -> BibleTier {
        switch verseCount {
        case ..<2: return .short
        case 2...5: return .medium
        case 6...8: return .long
        default: return .passage
        }
    }

    /// D8: the sum, over every scripture block, of its paired passage's `verseEnd − verseStart + 1`;
    /// a block with no paired passage counts 1.
    static func verseCount(in flow: FlowContent) -> Int {
        flow.blocks.filter { $0.kind == .scripture }.reduce(0) { total, block in
            guard let index = flow.passageIndex(ofBlock: block.id) else { return total + 1 }
            let passage = flow.passages[index]
            return total + max(passage.verseEnd - passage.verseStart + 1, 1)
        }
    }

    /// What a theme sets on the page at one tier, in 440-wide canvas units.
    struct Resolved: Equatable {
        let scriptureSize: Double
        let citationSize: Double
        let lineHeight: Double
        let alignment: String
        /// `"center"` for short and medium, `"top"` for long and passage (Blank slate: `"top"`).
        let verticalAlignment: String
        let padding: Double
        /// D6: the wire enum does not grow, so `lines` and `pill` store `inline`.
        let storedVerseNumbers: VerseNumbers
    }

    /// The proof's short-tier line height.
    private static let shortLineHeight = 1.18
    private static let defaultPad = 28.0
    private static let blankPad = 32.0
    private static let padRange = 16.0...64.0

    static func resolve(_ theme: BibleTheme, tier: BibleTier) -> Resolved {
        let padding = theme.isBlank ? blankPad : min(max(theme.pad ?? defaultPad, padRange.lowerBound), padRange.upperBound)
        return Resolved(
            scriptureSize: tier.scriptureSize(theme),
            citationSize: theme.isBlank ? 14 : 13,
            lineHeight: tier == .short ? shortLineHeight : theme.lineHeight,
            alignment: theme.align[tier.sizeIndex],
            verticalAlignment: !theme.isBlank && (tier == .short || tier == .medium) ? "center" : "top",
            padding: padding,
            storedVerseNumbers: storedVerseNumbers(theme, tier: tier))
    }

    /// The render half of the theme at one tier. The short tier draws no verse numbers (unless Blank
    /// slate's `plain`) and the quotation marks; only the passage tier scrolls (D3, D11).
    static func style(_ theme: BibleTheme, tier: BibleTier) -> FlowThemeStyle {
        FlowThemeStyle(
            verseStyle: tier == .short && theme.verse != .plain ? .none : theme.verse,
            citePlacement: theme.cite,
            ink: theme.ink,
            accent: theme.accent,
            badgeInk: badgeInk(theme),
            citeFont: theme.citeFont,
            citeSmallCaps: theme.citeSmallCaps,
            italic: theme.italic,
            quoteMarks: tier == .short && !theme.isBlank,
            dropCap: theme.dropCap,
            panelTop: theme.panelTop,
            scrolls: tier == .passage,
            decorations: theme.decorations,
            panel: theme.panel,
            split: theme.split,
            band: theme.band)
    }

    /// The proof's `citeHTML`: the theme's own, else the ink on a white solid or a pill theme, else near-black.
    private static func badgeInk(_ theme: BibleTheme) -> String {
        if let own = theme.badgeInk { return own }
        if case .solid("#FFFFFF") = theme.background { return theme.ink }
        return theme.verse == .pill ? theme.ink : "#111111"
    }

    private static func storedVerseNumbers(_ theme: BibleTheme, tier: BibleTier) -> VerseNumbers {
        if tier == .short && theme.verse != .plain { return .hidden }
        switch theme.verse {
        case .margin: return .gutter
        case .none: return .hidden
        case .superscript, .lines, .pill, .plain: return .inline
        }
    }

    /// The `sizes` / `align` slot: the passage tier reads the long tier's.
    private var sizeIndex: Int {
        switch self {
        case .short: return 0
        case .medium: return 1
        case .long, .passage: return 2
        }
    }

    /// D3: the passage tier is the long tier one point smaller, 14 at least.
    private func scriptureSize(_ theme: BibleTheme) -> Double {
        self == .passage ? max(theme.sizes[2] - 1, 14) : theme.sizes[sizeIndex]
    }
}
