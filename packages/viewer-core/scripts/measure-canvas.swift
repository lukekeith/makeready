// Measures render-fixtures.json the way the iPhone editor canvas lays text (member-preview D12).
//
//   swift packages/viewer-core/scripts/measure-canvas.swift --write   rewrite every fixture's `expect`
//   swift packages/viewer-core/scripts/measure-canvas.swift --check   fail unless the file is what --write gives
//
// The rule (C-092, `CanvasTextObject.swift`): each text object is its string set in its face at
// `size × u` (u = width / 440), wrapped at `transform.width × u`, with the face's natural line
// height (ascent + descent + leading) and line spacing between lines only — none above the first
// line, none below the last. No tracking. `lineHeight` counts only on a themed page, at the tier
// the page is drawn at (`TextThemeEngine.drawTier`): a line gap of `max(lineHeight × size − natural, 0)`.
// A themed page's italic and case (short tier only) are applied as drawn. Layout is CoreText on the
// TTFs the app bundles (`packages/iphone/MakeReadyUI/Resources/Fonts`).
//
// `lines` is the lines of all the page's text objects. `height` is the page's content height in
// points: the objects' rotated, scaled boxes from the topmost edge to the bottommost
// (`ActivityViewerMapper.contentExtent`), so leading above the first block or below the last would show.
// The numbers are the same at any viewport height; page placement is not measured here.
//
// A document using a feature this rule does not cover (a label box, a list style) fails loudly
// instead of being measured wrong.

import CoreText
import Foundation

let widths = [375, 393, 440]
let referenceWidth = 440.0

// MARK: - Paths

let scriptURL = URL(fileURLWithPath: #filePath).standardizedFileURL
let packageURL = scriptURL.deletingLastPathComponent().deletingLastPathComponent()
let repoURL = packageURL.deletingLastPathComponent().deletingLastPathComponent()
let fixturesURL = packageURL.appendingPathComponent("render-fixtures.json")
let fontsURL = repoURL.appendingPathComponent("packages/iphone/MakeReadyUI/Resources/Fonts")
let catalogueURL = repoURL.appendingPathComponent("packages/server/data/design-catalogue.json")

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("measure-canvas: \(message)\n".utf8))
    exit(1)
}

// MARK: - Fonts

if let files = FileManager.default.enumerator(at: fontsURL, includingPropertiesForKeys: nil) {
    for case let url as URL in files where url.pathExtension == "ttf" {
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }
}

/// `CanvasTextObject.Font.face`: the file a font key, weight and italic draw in.
func face(font key: String, weight: Int, italic: Bool, size: CGFloat) -> CTFont {
    let style: String
    switch weight {
    case ..<450: style = "Regular"
    case ..<600: style = "Medium"
    default: style = "Bold"
    }
    let italicStyle = italic ? (style == "Regular" ? "Italic" : "\(style)Italic") : style
    let name: String
    switch key {
    case "display": name = "Poppins-\(italicStyle)"
    case "classic": name = "PlayfairDisplay-\(italicStyle)"
    // Courier Prime ships 400 and 700 only, so `mono` at 500 draws 400.
    case "mono": name = "CourierPrime-\(style == "Medium" ? (italic ? "Italic" : "Regular") : italicStyle)"
    case "serif":
        let file = italic ? "SourceSerif4Variable-Italic" : "SourceSerif4Variable-Roman"
        let wght: Double = style == "Regular" ? 400 : style == "Medium" ? 500 : 700
        let attributes: [CFString: Any] = [
            kCTFontNameAttribute: file,
            kCTFontVariationAttribute: [0x7767_6874: wght],   // the OpenType `wght` axis tag
        ]
        return CTFontCreateWithFontDescriptor(CTFontDescriptorCreateWithAttributes(attributes as CFDictionary), size, nil)
    case "sans": name = "Inter-\(italicStyle)"
    default: fail("unknown font key \(key)")
    }
    let font = CTFontCreateWithName(name as CFString, size, nil)
    guard CTFontCopyPostScriptName(font) as String == name else { fail("font \(name) did not load from \(fontsURL.path)") }
    return font
}

// MARK: - Themes (the served catalogue; `TextTheme.swift` is the same data)

struct Theme {
    let sizes: [Double]
    let italic: Bool
    let id: String
}

func loadThemes() -> [String: Theme] {
    guard let data = try? Data(contentsOf: catalogueURL),
          let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
          let list = root["textThemes"] as? [[String: Any]] else { fail("cannot read \(catalogueURL.path)") }
    var themes: [String: Theme] = [:]
    for entry in list {
        guard let id = entry["id"] as? String, let sizes = entry["sizes"] as? [Double] else { continue }
        themes[id] = Theme(sizes: sizes, italic: entry["italic"] as? Bool ?? false, id: id)
    }
    return themes
}

/// `TextThemeEngine.tier(forCount:)`: ≤ 120 short, ≤ 350 medium, else long. Index 0, 1, 2.
func tierIndex(forCount count: Int) -> Int { count <= 120 ? 0 : count <= 350 ? 1 : 2 }

/// `TextThemeEngine.drawTier`: a stored `top` anchor is long; otherwise from the characters' tier
/// down, the first tier whose size is the stored size of the first object without a size override.
func drawTier(objects: [[String: Any]], anchor: String, theme: Theme) -> Int {
    if anchor == "top" { return 2 }
    let count = objects.reduce(0) { $0 + ($1["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines).count }
    let counted = tierIndex(forCount: count)
    let first = objects.first { !(($0["themeOverrides"] as? [String]) ?? []).contains("size") }
    guard let stored = (first?["size"] as? NSNumber)?.doubleValue else { return counted }
    for tier in counted...2 where abs(theme.sizes[tier] - stored) <= 0.5 { return tier }
    return counted
}

// MARK: - Layout

func number(_ value: Any?, _ what: String) -> Double {
    guard let n = (value as? NSNumber)?.doubleValue else { fail("missing number: \(what)") }
    return n
}

struct Measured {
    var lines: Int
    var height: Double
}

/// One document at one viewport width: lines and content height in points.
func measure(document: [String: Any], width: Int, themes: [String: Theme], name: String) -> Measured {
    let unit = Double(width) / referenceWidth
    guard let content = document["content"] as? [String: Any], content["type"] as? String == "canvas",
          let objects = content["objects"] as? [[String: Any]] else { fail("\(name): not a canvas document") }
    let anchor = content["verticalAnchor"] as? String ?? "center"
    var theme: Theme?
    if let id = (document["theme"] as? [String: Any])?["id"] as? String {
        guard let found = themes[id] else { fail("\(name): theme \(id) is not in the catalogue") }
        theme = found
    }
    let tier = theme.map { drawTier(objects: objects, anchor: anchor, theme: $0) }
    // `TextTheme.lineHeight`: 1.18 short, 1.35 medium and long. `textCase`: Sunday caps and Citrus
    // lowercases on the short tier only. An unthemed page has neither.
    let lineHeight: Double? = tier.map { $0 == 0 ? 1.18 : 1.35 }
    let textCase: String = (tier == 0 ? (theme?.id == "sunday" ? "upper" : theme?.id == "citrus" ? "lower" : "none") : "none")

    var top = Double.infinity, bottom = -Double.infinity, lines = 0
    for object in objects {
        if let label = object["label"] as? String, label != "none" { fail("\(name): label boxes are not measured") }
        if let list = object["listStyle"] as? String, list != "none" { fail("\(name): list styles are not measured") }
        let transform = object["transform"] as? [String: Any] ?? [:]
        let size = number(object["size"], "size") * unit
        let layoutWidth = number(transform["width"], "transform.width") * unit
        let scale = number(transform["scale"], "transform.scale")
        let rotation = number(transform["rotation"], "transform.rotation") * .pi / 180
        let font = face(font: object["font"] as? String ?? "sans", weight: Int(number(object["weight"], "weight")),
                        italic: theme?.italic ?? false, size: CGFloat(size))

        var text = (object["text"] as? String) ?? ""
        if text.isEmpty { text = " " }
        switch textCase {
        case "upper": text = text.uppercased()
        case "lower": text = text.lowercased()
        default: break
        }
        let attributed = NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
        let typesetter = CTTypesetterCreateWithAttributedString(attributed)
        var start = 0, count = 0
        while start < attributed.length {
            let length = CTTypesetterSuggestLineBreak(typesetter, start, layoutWidth)
            guard length > 0 else { fail("\(name): a line could not be broken") }
            start += length
            count += 1
        }
        let natural = Double(CTFontGetAscent(font) + CTFontGetDescent(font) + CTFontGetLeading(font))
        // Line spacing between lines only: the gap follows every line but the last.
        let gap = lineHeight.map { max($0 * size - natural, 0) } ?? 0
        let textHeight = Double(count) * natural + Double(count - 1) * gap
        lines += count

        let w = layoutWidth * scale, h = textHeight * scale
        let half = (abs(w * sin(rotation)) + abs(h * cos(rotation))) / 2
        let y = number(transform["y"], "transform.y") * unit
        top = min(top, y - half)
        bottom = max(bottom, y + half)
    }
    return Measured(lines: lines, height: top <= bottom ? bottom - top : 0)
}

// MARK: - The file

func loadFixtures() -> [[String: Any]] {
    guard let data = try? Data(contentsOf: fixturesURL),
          let list = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else {
        fail("cannot read \(fixturesURL.path)")
    }
    return list
}

func measuredExpect(_ fixture: [String: Any], themes: [String: Theme]) -> [String: [String: Any]] {
    let name = fixture["name"] as? String ?? "?"
    guard let document = fixture["document"] as? [String: Any] else { fail("\(name): no document") }
    var expect: [String: [String: Any]] = [:]
    for width in widths {
        let m = measure(document: document, width: width, themes: themes, name: name)
        expect["\(width)"] = ["height": (m.height * 100).rounded() / 100, "lines": m.lines]
    }
    return expect
}

let mode = CommandLine.arguments.dropFirst().first
guard mode == "--write" || mode == "--check" else { fail("usage: measure-canvas.swift --write | --check") }
let themes = loadThemes()
let fixtures = loadFixtures()

if mode == "--write" {
    // Each fixture is written as name, document, expect (JSONSerialization alone would sort `document` first);
    // its values are pretty-printed with sorted keys, so a re-run gives the same bytes.
    var out = "[\n"
    for (index, fixture) in fixtures.enumerated() {
        let expect = measuredExpect(fixture, themes: themes)
        func json(_ value: Any, indent: Int) -> String {
            let data = try! JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes, .fragmentsAllowed])
            let pad = String(repeating: " ", count: indent)
            return String(decoding: data, as: UTF8.self).replacingOccurrences(of: " : ", with: ": ")
                .split(separator: "\n", omittingEmptySubsequences: false).enumerated()
                .map { $0.offset == 0 ? String($0.element) : pad + $0.element }.joined(separator: "\n")
        }
        let name = fixture["name"] as! String
        out += "  {\n    \"name\": \(json(name, indent: 4)),\n    \"document\": \(json(fixture["document"]!, indent: 4)),\n"
        out += "    \"expect\": \(json(expect, indent: 4))\n  }\(index == fixtures.count - 1 ? "" : ",")\n"
    }
    out += "]\n"
    try! out.write(to: fixturesURL, atomically: true, encoding: .utf8)
    print("render-fixtures.json written: \(fixtures.count) fixtures at \(widths.map(String.init).joined(separator: ", "))")
} else {
    var stale: [String] = []
    for fixture in fixtures {
        let name = fixture["name"] as? String ?? "?"
        let want = measuredExpect(fixture, themes: themes)
        let have = fixture["expect"] as? [String: [String: Any]] ?? [:]
        for width in widths {
            let key = "\(width)"
            let h = (have[key]?["height"] as? NSNumber)?.doubleValue, l = (have[key]?["lines"] as? NSNumber)?.intValue
            if l != want[key]?["lines"] as? Int || abs((h ?? -1) - (want[key]?["height"] as? Double ?? 0)) > 0.005 {
                stale.append("\(name) @\(width)")
            }
        }
    }
    if !stale.isEmpty { fail("render-fixtures.json is stale: \(stale.joined(separator: ", ")); run with --write") }
    print("render-fixtures.json up to date (\(fixtures.count) fixtures)")
}
