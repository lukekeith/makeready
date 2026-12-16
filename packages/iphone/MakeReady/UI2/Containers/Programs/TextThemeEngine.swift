//
//  TextThemeEngine.swift
//  text-themes D4, D5, D9, D11, D13, D17, D22 — the tier engine.
//
//  Pure functions: characters → tier → resolved styles and placement, in 440-wide canvas units.
//  No UI state; the containers apply, store and save what this returns.
//

import UIKit

enum TextThemeEngine {
    /// One text object's resolved styles and placement. Line height is returned by `resolve` for
    /// drawing only and is never stored here (D13).
    struct Resolved: Equatable {
        /// The five stored style values (D9); also the shape of a page's current values (D11).
        struct Style: Equatable {
            var font: String
            var weight: Int
            var size: CGFloat
            var color: String
            var alignment: String
        }

        struct Transform: Equatable {
            var x: CGFloat
            var y: CGFloat
            var width: CGFloat
            var scale: CGFloat
            var rotation: CGFloat
        }

        var font: String
        var weight: Int
        var size: CGFloat
        var color: String
        var alignment: String
        var transform: Transform

        var style: Style {
            Style(font: font, weight: weight, size: size, color: color, alignment: alignment)
        }
    }

    struct Result: Equatable {
        let tier: TextTheme.Tier
        /// `"center"` for short and medium, `"top"` for long (D4).
        let verticalAnchor: String
        let objects: [Resolved]
        /// The stacked text height in 440 units, the gaps included (C-176's `contentHeight`).
        let contentHeight: CGFloat
    }

    /// D22 — what Blank slate sets, in 440 units.
    struct BlankSlate: Equatable {
        let font: String
        let weight: Int
        let size: CGFloat
        let color: String
        let alignment: String
        let x: CGFloat
        let width: CGFloat
        let y: CGFloat
        let verticalAnchor: String
        let background: String
    }

    static let blankSlate = BlankSlate(
        font: "sans", weight: 400, size: 20.2, color: "#111111", alignment: "left",
        x: 220, width: 392, y: 478, verticalAnchor: "center", background: "#FFFFFF")

    /// `(text, font, weight, size, lineHeight, width) -> height`, in 440 units.
    typealias Measure = (String, String, Int, CGFloat, CGFloat, CGFloat) -> CGFloat

    /// D17: the sum over objects of the trimmed text's `Character` count (`\r\n` is one).
    static func characterCount(_ texts: [String]) -> Int {
        texts.reduce(0) { $0 + $1.trimmingCharacters(in: .whitespacesAndNewlines).count }
    }

    /// D4: ≤ 120 short, ≤ 350 medium, else long. Empty is short.
    static func tier(forCount count: Int) -> TextTheme.Tier {
        if count <= 120 { return .short }
        if count <= 350 { return .medium }
        return .long
    }

    /// D20: the tier a themed canvas `text` page is drawn at — read from what is stored, never re-resolved (D12): a
    /// stored `top` anchor is long; otherwise, from the characters' tier down, the first tier whose size is the stored
    /// size of the first object without a size override — the tier an overflow step-down (D17) chose. No such object
    /// or no match → the characters' tier. nil for an unthemed page, an id this build doesn't know (D10), a flow page
    /// or another kind.
    static func drawTier(_ doc: ActivityDocument, in catalogue: DesignCatalogue = .builtIn) -> TextTheme.Tier? {
        guard let id = doc.themeId, let theme = TextTheme.named(id, in: catalogue), TextThemeDocument.isTextCanvas(doc),
              case .canvas(let canvas) = doc.renderable else { return nil }
        if canvas.verticalAnchor == "top" { return .long }
        let counted = tier(forCount: characterCount(doc.textObjects.map(\.text)))
        guard let stored = doc.textObjects.first(where: { !$0.themeOverrides.contains("size") })?.size else { return counted }
        var candidate: TextTheme.Tier? = counted
        while let tier = candidate {
            if abs(theme.size(tier) - CGFloat(stored)) <= 0.5 { return tier }
            candidate = nextTier(after: tier)
        }
        return counted
    }

    /// D13: the line height a themed canvas `text` page's objects are drawn (and so measured) at — the drawn tier's;
    /// nil wherever `drawTier` is nil.
    static func drawLineHeight(_ doc: ActivityDocument, in catalogue: DesignCatalogue = .builtIn) -> CGFloat? {
        guard let tier = drawTier(doc, in: catalogue),
              let theme = doc.themeId.flatMap({ TextTheme.named($0, in: catalogue) }) else { return nil }
        return theme.lineHeight(tier)
    }

    /// D9: the server stores 400, 500 and 700; 600 and 800 are 700, anything else is the nearest.
    static func snapWeight(_ w: Int) -> Int {
        if w == 600 || w == 800 { return 700 }
        return [400, 500, 700].min { abs($0 - w) < abs($1 - w) } ?? 400
    }

    /// Resolves every object for the theme. `overrides[i]` keys (`font`, `weight`, `size`, `color`,
    /// `alignment`) keep `current[i]`'s value (D11). The tier steps down while the stack overflows
    /// the zone (D17).
    static func resolve(
        theme: TextTheme, texts: [String], overrides: [Set<String>], current: [Resolved.Style?],
        measure: Measure = measureWithUIKit
    ) -> Result {
        let k = TextTheme.wu(1)
        let gap = 12 * k
        let width = theme.zone.width - 2 * theme.panelInset
        let available = theme.zone.height - 2 * theme.panelInset

        func styles(at tier: TextTheme.Tier) -> [Resolved.Style] {
            texts.indices.map { i in
                let keep = overrides.indices.contains(i) ? overrides[i] : []
                let saved = current.indices.contains(i) ? current[i] : nil
                func pick<T>(_ key: String, _ themed: T, _ stored: KeyPath<Resolved.Style, T>) -> T {
                    if keep.contains(key), let saved { return saved[keyPath: stored] }
                    return themed
                }
                return Resolved.Style(
                    font: pick("font", theme.font, \.font),
                    weight: pick("weight", theme.weight, \.weight),
                    size: pick("size", theme.size(tier), \.size),
                    color: pick("color", theme.ink, \.color),
                    alignment: pick("alignment", theme.alignment(tier), \.alignment))
            }
        }

        func heights(_ list: [Resolved.Style], _ tier: TextTheme.Tier) -> [CGFloat] {
            zip(texts, list).map { text, style in
                measure(text, style.font, style.weight, style.size, theme.lineHeight(tier), width)
            }
        }

        func stacked(_ h: [CGFloat]) -> CGFloat {
            h.reduce(0, +) + gap * CGFloat(max(0, h.count - 1))
        }

        var tier = tier(forCount: characterCount(texts))
        var list = styles(at: tier)
        var h = heights(list, tier)
        while stacked(h) > available, let next = nextTier(after: tier) {
            tier = next
            list = styles(at: tier)
            h = heights(list, tier)
        }

        let total = stacked(h)
        var top = tier == .long ? theme.zone.minY + theme.panelInset : theme.zone.midY - total / 2
        var objects: [Resolved] = []
        for (style, height) in zip(list, h) {
            let transform = Resolved.Transform(
                x: theme.zone.midX, y: top + height / 2, width: width, scale: 1, rotation: 0)
            objects.append(Resolved(
                font: style.font, weight: style.weight, size: style.size, color: style.color,
                alignment: style.alignment, transform: transform))
            top += height + gap
        }
        return Result(tier: tier, verticalAnchor: tier == .long ? "top" : "center", objects: objects, contentHeight: total)
    }

    private static func nextTier(after tier: TextTheme.Tier) -> TextTheme.Tier? {
        switch tier {
        case .short: return .medium
        case .medium: return .long
        case .long: return nil
        }
    }

    /// The default measure: UIKit over the face the editor draws, with the theme's line height.
    static func measureWithUIKit(
        _ text: String, _ font: String, _ weight: Int, _ size: CGFloat, _ lineHeight: CGFloat, _ width: CGFloat
    ) -> CGFloat {
        let face = ActivityViewerMapper.measuringFont(key: font, weight: weight, size: Double(size))
        let paragraph = NSMutableParagraphStyle()
        paragraph.minimumLineHeight = size * lineHeight
        paragraph.maximumLineHeight = size * lineHeight
        let box = ((text.isEmpty ? " " : text) as NSString).boundingRect(
            with: CGSize(width: max(1, width), height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: face, .paragraphStyle: paragraph], context: nil)
        return ceil(box.height)
    }
}
