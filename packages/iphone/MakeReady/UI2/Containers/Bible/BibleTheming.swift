//
//  BibleTheming.swift
//  bible-themes D5–D12 — writing a Bible theme into a flow page.
//
//  Pure document edits over the raw JSON, field by field, so keys this build doesn't know survive. The tier
//  values come from `BibleTier`; the page's background goes through text-themes' image rule. Quotation marks and
//  italics are never written (D11, D12): the renderer draws them from the theme id.
//

import Foundation

enum BibleTheming {
    /// nil when the page is unthemed or its id is not in this build's catalogue (D7). Blank slate is never stored.
    static func theme(of document: ActivityDocument, in catalogue: DesignCatalogue = .builtIn) -> BibleTheme? {
        guard let id = document.themeId, let theme = BibleTheme.named(id, in: catalogue), !theme.isBlank else { return nil }
        return theme
    }

    /// D5, D9: the theme's id, background, block styles, padding, vertical alignment and citation order. Blank slate
    /// removes the theme instead. A page that is not a flow page comes back untouched.
    static func apply(_ theme: BibleTheme, to document: ActivityDocument, stock: [StockPhoto] = [],
                      in catalogue: DesignCatalogue = .builtIn) -> ActivityDocument {
        guard let flow = document.flow else { return document }
        let resolved = BibleTier.resolve(theme, tier: BibleTier.of(verseCount: BibleTier.verseCount(in: flow)))
        let blocks = ordered(rawBlocks(document), citation: theme.cite).map { block in
            styled(block, with: theme, resolved: resolved)
        }
        let ground = background(for: theme, in: document, stock: stock)
        let applied = document.updating { raw in
            raw[path: ["theme", "id"]] = theme.isBlank ? nil : .string(theme.id)
            if theme.isBlank { raw[path: ["theme"]] = nil }
            raw[path: ["background"]] = ground
            raw[path: ["content", "padding"]] = .number(resolved.padding)
            raw[path: ["content", "verticalAlignment"]] = .string(resolved.verticalAlignment)
            raw[path: ["content", "blocks"]] = .array(blocks)
        }
        // theme-artwork D12: the old theme's untouched shape goes, the new theme's default comes (Blank slate has none).
        return LineArtDocument.switched(applied, from: document, in: catalogue)
    }

    /// D3, D10: the tier again from the page's new verse count — sizes, line height, alignment, vertical alignment and
    /// stored verse numbers. A block whose size is not what `previous` resolved for its role is a leader's override and
    /// keeps its size. Unthemed pages and ids this build doesn't know come back unchanged (D7).
    static func retier(_ document: ActivityDocument, from previous: ActivityDocument,
                       in catalogue: DesignCatalogue = .builtIn) -> ActivityDocument {
        guard let theme = theme(of: document, in: catalogue), let flow = document.flow else { return document }
        let before = BibleTier.resolve(theme, tier: BibleTier.of(verseCount: previous.flow.map(BibleTier.verseCount(in:)) ?? 1))
        let now = BibleTier.resolve(theme, tier: BibleTier.of(verseCount: BibleTier.verseCount(in: flow)))
        let blocks = rawBlocks(document).map { block -> JSONValue in
            guard let kind = kind(of: block) else { return block }
            let isCitation = kind == .text && role(of: block) == "citation"
            guard kind != .spacer else { return block }
            let old = isCitation ? before.citationSize : before.scriptureSize
            let new = isCitation ? now.citationSize : now.scriptureSize
            var fields: [(String, JSONValue?)] = []
            var stored: Double?
            if case .number(let size)? = block[path: ["size"]] { stored = size }
            if stored == nil || stored == old { fields.append(("size", .number(new))) }
            // A leader's alignment choice (D10) stays, as a size override does.
            var storedAlignment: String?
            if case .string(let align)? = block[path: ["alignment"]] { storedAlignment = align }
            if storedAlignment == nil || storedAlignment == before.alignment { fields.append(("alignment", .string(now.alignment))) }
            if !isCitation {
                fields.append(("lineHeight", .number(now.lineHeight)))
                if kind == .scripture { fields.append(("verseNumbers", .string(now.storedVerseNumbers.rawValue))) }
            }
            return patched(block, fields)
        }
        return document.updating { raw in
            raw[path: ["content", "verticalAlignment"]] = .string(now.verticalAlignment)
            raw[path: ["content", "blocks"]] = .array(blocks)
        }
    }

    // MARK: Blocks

    private static func styled(_ block: JSONValue, with theme: BibleTheme, resolved: BibleTier.Resolved) -> JSONValue {
        guard let kind = kind(of: block), kind != .spacer else { return block }
        if kind == .text, role(of: block) == "citation" {
            // A badge reference sits on a pill the theme colours; storing the ink keeps a released build readable (D4).
            let colour = theme.isBlank || theme.cite == .badge ? theme.ink : theme.accent
            return patched(block, [
                ("font", .string(theme.citeFont)), ("weight", .number(700)), ("size", .number(resolved.citationSize)),
                ("color", .string(colour)), ("alignment", .string(resolved.alignment))])
        }
        var fields: [(String, JSONValue?)] = [
            // The server stores only 400/500/700 (activity-document.ts); a 600 theme snaps as text themes do.
            ("font", .string(theme.font)), ("weight", .number(Double(TextThemeEngine.snapWeight(theme.weight)))),
            ("size", .number(resolved.scriptureSize)),
            ("color", .string(theme.ink)), ("alignment", .string(resolved.alignment)),
            ("lineHeight", .number(resolved.lineHeight))]
        if kind == .scripture { fields.append(("verseNumbers", .string(resolved.storedVerseNumbers.rawValue))) }
        return patched(block, fields)
    }

    /// D9: each citation moves next to the scripture block it is paired with — after it for `bottom` and Blank slate,
    /// before it otherwise. A citation is paired with the scripture block directly before or after it; a page with no
    /// citation gets none.
    private static func ordered(_ blocks: [JSONValue], citation placement: FlowThemeStyle.CitePlacement) -> [JSONValue] {
        var claimed = Set<Int>()
        var pairs: [Int: Int] = [:]
        for (index, block) in blocks.enumerated() where kind(of: block) == .scripture {
            let neighbours = [index - 1, index + 1].filter { blocks.indices.contains($0) && !claimed.contains($0) }
            if let found = neighbours.first(where: { isCitation(blocks[$0]) }) {
                claimed.insert(found)
                pairs[index] = found
            }
        }
        var result: [JSONValue] = []
        for (index, block) in blocks.enumerated() where !claimed.contains(index) {
            guard let cite = pairs[index] else { result.append(block); continue }
            result += placement == .bottom ? [block, blocks[cite]] : [blocks[cite], block]
        }
        return result
    }

    private static func isCitation(_ block: JSONValue) -> Bool { kind(of: block) == .text && role(of: block) == "citation" }

    private static func kind(of block: JSONValue) -> FlowBlock.Kind? {
        guard case .string(let name)? = block[path: ["kind"]] else { return nil }
        return FlowBlock.Kind(rawValue: name)
    }

    private static func role(of block: JSONValue) -> String? {
        guard case .string(let name)? = block[path: ["role"]] else { return nil }
        return name
    }

    private static func rawBlocks(_ document: ActivityDocument) -> [JSONValue] {
        if case .array(let items)? = document.raw[path: ["content", "blocks"]] { return items }
        return []
    }

    /// `object` with `fields` written; a nil value removes its key. Every other key is kept.
    private static func patched(_ object: JSONValue, _ fields: [(String, JSONValue?)]) -> JSONValue {
        guard case .object(var keys) = object else { return object }
        for (key, value) in fields {
            if let value { keys[key] = value } else { keys.removeValue(forKey: key) }
        }
        return .object(keys)
    }

    // MARK: Background

    private static let black = "#000000"
    private static let tintWashOpacity = 0.8

    /// The page's ground, replaced whole so no earlier colour, wash or gradient lingers (as text-themes D14).
    private static func background(for theme: BibleTheme, in document: ActivityDocument, stock: [StockPhoto]) -> JSONValue {
        switch theme.background {
        case .solid(let color):
            return .object(["color": .string(color)])
        case .photo(let stockID, let wash):
            var fields: [String: JSONValue] = ["color": .string(black)]
            fields["image"] = TextThemeDocument.image(stockID, doc: document, stock: stock)
            if wash > 0 { fields["wash"] = .object(["color": .string(black), "opacity": .number(wash)]) }
            return .object(fields)
        case .tint(let stockID, let rgb):
            var fields: [String: JSONValue] = [
                "color": .string(black),
                "wash": .object(["color": .string(hex(fromRGB: rgb)), "opacity": .number(tintWashOpacity)])]
            fields["image"] = TextThemeDocument.image(stockID, doc: document, stock: stock)
            return .object(fields)
        case .gradient(let css):
            // A string that doesn't parse still gets a ground: its first stop, else white — never the ink.
            guard let gradient = blobGradient(fromLinear: css) else {
                return .object(["color": .string(firstHex(in: css) ?? "#FFFFFF")])
            }
            return .object(["color": .string(gradient.base), "gradient": gradient.jsonValue])
        }
    }

    private static func firstHex(in css: String) -> String? {
        guard let range = css.range(of: "#[0-9A-Fa-f]{6}", options: .regularExpression) else { return nil }
        return String(css[range])
    }

    /// The proof's `"r,g,b"` as `#RRGGBB`.
    private static func hex(fromRGB rgb: String) -> String {
        let parts = rgb.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        guard parts.count == 3 else { return black }
        return "#" + parts.map { String(format: "%02X", min(max($0, 0), 255)) }.joined()
    }

    /// A CSS `linear-gradient(<angle>deg, <#hex> [<n>%], …)` as the document's blob gradient: the first stop is the base
    /// and every stop is a blob placed along the gradient's axis. nil when the string isn't that shape.
    static func blobGradient(fromLinear css: String) -> ActivityBackground.Gradient? {
        guard let open = css.firstIndex(of: "("), let close = css.lastIndex(of: ")") else { return nil }
        var parts = css[css.index(after: open)..<close].split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count > 2, let degrees = Double(parts.removeFirst().replacingOccurrences(of: "deg", with: "")) else { return nil }
        let stops: [(color: String, position: Double)] = parts.enumerated().compactMap { index, part in
            let pieces = part.split(separator: " ")
            guard let color = pieces.first, color.hasPrefix("#") else { return nil }
            let percent = pieces.count > 1 ? Double(pieces[1].replacingOccurrences(of: "%", with: "")) : nil
            return (String(color), (percent ?? Double(index) / Double(parts.count - 1) * 100) / 100)
        }
        guard stops.count == parts.count, let first = stops.first else { return nil }
        let angle = degrees * .pi / 180
        let blobs = stops.map { stop in
            ActivityBackground.Gradient.Blob(
                x: 0.5 + sin(angle) * (stop.position - 0.5), y: 0.5 - cos(angle) * (stop.position - 0.5), r: 0.9, color: stop.color)
        }
        return ActivityBackground.Gradient(base: first.color, blobs: blobs)
    }
}
