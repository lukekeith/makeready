//
//  TextThemeDocument.swift
//  text-themes D5, D6, D9-D16, D22 — pure document edits for a text page.
//
//  Applying a theme, Blank slate and re-resolving write straight into the document's raw JSON, field by
//  field, so keys this build doesn't know survive. Line height, italic and case are never written (D13).
//

import UIKit

enum TextThemeDocument {
    /// D5, D14-D16: the theme's id, background, styles and placement. Overrides, effects and animations are cleared.
    static func apply(
        _ theme: TextTheme, to doc: ActivityDocument, stock: [StockPhoto],
        measure: @escaping TextThemeEngine.Measure = TextThemeEngine.measureWithUIKit,
        in catalogue: DesignCatalogue
    ) -> ActivityDocument {
        guard isTextCanvas(doc) else { return doc }
        // text-edit-in-place D4: an empty page takes the theme's box (one per catalogue theme), empty, so the theme's type
        // reaches the page; the placeholder is drawn by C-092 and never written (D5).
        let doc = withBoxIfEmpty(doc, in: catalogue)
        let result = TextThemeEngine.resolve(
            theme: theme, texts: doc.textObjects.map(\.text), overrides: [], current: [], measure: measure)
        // The background is replaced whole: a theme owns the ground, so no earlier colour, wash or gradient may linger.
        let background = background(for: theme, doc: doc, stock: stock)
        let applied = doc.updating { raw in
            raw[path: ["theme", "id"]] = .string(theme.id)
            raw[path: ["background"]] = background
            write(result, to: &raw, clearingEffects: true)
        }
        // theme-artwork D12: the old theme's untouched shape goes, the new theme's default comes.
        return LineArtDocument.switched(applied, from: doc, in: catalogue)
    }

    /// D6, D22: no theme, a white ground, and every object on the plain defaults, stacked when there are several.
    static func blankSlate(
        _ doc: ActivityDocument, measure: @escaping TextThemeEngine.Measure = TextThemeEngine.measureWithUIKit,
        in catalogue: DesignCatalogue
    ) -> ActivityDocument {
        guard isTextCanvas(doc) else { return doc }
        // text-edit-in-place D9: Blank slate on an empty page adds one plain box.
        let doc = withBoxIfEmpty(doc, in: catalogue)
        let plain = TextThemeEngine.blankSlate
        let objects = doc.textObjects
        let gap = 12 * TextTheme.wu(1)
        let heights: [CGFloat] = objects.count == 1 ? [0] : objects.map {
            measure($0.text, plain.font, plain.weight, plain.size, CGFloat($0.lineHeight), plain.width)
        }
        var top = plain.y - (heights.reduce(0, +) + gap * CGFloat(max(0, heights.count - 1))) / 2
        var centres: [CGFloat] = []
        for height in heights {
            centres.append(objects.count == 1 ? plain.y : top + height / 2)
            top += height + gap
        }
        let cleared = doc.updating { raw in
            raw[path: ["theme"]] = nil
            raw[path: ["background"]] = .object(["color": .string(plain.background)])
            raw[path: ["content", "verticalAnchor"]] = .string(plain.verticalAnchor)
            for (index, centre) in centres.enumerated() {
                let base: [JSONPathComponent] = ["content", "objects", .index(index)]
                raw[path: base + ["font"]] = .string(plain.font)
                raw[path: base + ["weight"]] = .number(Double(plain.weight))
                raw[path: base + ["size"]] = .number(Double(plain.size))
                raw[path: base + ["color"]] = .string(plain.color)
                raw[path: base + ["alignment"]] = .string(plain.alignment)
                raw[path: base + ["themeOverrides"]] = nil
                writeTransform(x: plain.x, y: centre, width: plain.width, scale: 1, rotation: 0, to: &raw, at: base)
            }
        }
        // theme-artwork D12: the old theme's untouched shape goes; Blank slate has no default.
        return LineArtDocument.switched(cleared, from: doc, in: catalogue)
    }

    /// D12: tier, sizes and placement again, keeping each object's overridden values (D11). Unthemed pages, pages of an id
    /// this build doesn't know (D10) and pages that aren't a text canvas come back untouched.
    static func reresolve(
        _ doc: ActivityDocument, measure: @escaping TextThemeEngine.Measure = TextThemeEngine.measureWithUIKit,
        in catalogue: DesignCatalogue
    ) -> ActivityDocument {
        guard let id = doc.themeId, let theme = TextTheme.named(id, in: catalogue), isTextCanvas(doc) else { return doc }
        let objects = doc.textObjects
        let result = TextThemeEngine.resolve(
            theme: theme, texts: objects.map(\.text), overrides: objects.map(\.themeOverrides),
            current: objects.map {
                TextThemeEngine.Resolved.Style(font: $0.font, weight: $0.weight, size: CGFloat($0.size), color: $0.color, alignment: $0.alignment)
            },
            measure: measure)
        return doc.updating { write(result, to: &$0, clearingEffects: false) }
    }

    /// D14: whether the page's image is one of the starter photos (so a photo theme may replace it).
    static func isStockImage(_ doc: ActivityDocument, stock: [StockPhoto]) -> Bool {
        guard let mediaId = doc.background.image?.mediaId else { return false }
        return stock.contains { $0.mediaId == mediaId }
    }

    /// SPEC §iphone: scoped to `kind == "text"` pages drawn as a canvas; a Bible (or any other) page is never touched.
    static func isTextCanvas(_ doc: ActivityDocument) -> Bool {
        guard case .canvas = doc.renderable, case .string("text")? = doc.raw[path: ["kind"]] else { return false }
        return true
    }

    /// text-edit-in-place D4, D9: a page with no text objects gets one empty object, placed and styled by the caller.
    private static func withBoxIfEmpty(_ doc: ActivityDocument, in catalogue: DesignCatalogue) -> ActivityDocument {
        guard doc.textObjects.isEmpty else { return doc }
        return ActivitiesEditorMapper.appendObject(to: doc, centerY: 478, in: catalogue).document
    }

    // MARK: Writing

    /// D9: the resolved styles (weight snapped) and transforms into each object, and the anchor into the content.
    private static func write(_ result: TextThemeEngine.Result, to raw: inout JSONValue, clearingEffects: Bool) {
        raw[path: ["content", "verticalAnchor"]] = .string(result.verticalAnchor)
        for (index, object) in result.objects.enumerated() {
            let base: [JSONPathComponent] = ["content", "objects", .index(index)]
            raw[path: base + ["font"]] = .string(object.font)
            raw[path: base + ["weight"]] = .number(Double(TextThemeEngine.snapWeight(object.weight)))
            raw[path: base + ["size"]] = .number(Double(object.size))
            raw[path: base + ["color"]] = .string(object.color)
            raw[path: base + ["alignment"]] = .string(object.alignment)
            let t = object.transform
            writeTransform(x: t.x, y: t.y, width: t.width, scale: t.scale, rotation: t.rotation, to: &raw, at: base)
            if clearingEffects {
                raw[path: base + ["themeOverrides"]] = nil
                raw[path: base + ["effect"]] = nil
                raw[path: base + ["animation"]] = nil
            }
        }
    }

    private static func writeTransform(
        x: CGFloat, y: CGFloat, width: CGFloat, scale: CGFloat, rotation: CGFloat,
        to raw: inout JSONValue, at base: [JSONPathComponent]
    ) {
        raw[path: base + ["transform", "x"]] = .number(Double(x))
        raw[path: base + ["transform", "y"]] = .number(Double(y))
        raw[path: base + ["transform", "width"]] = .number(Double(width))
        raw[path: base + ["transform", "scale"]] = .number(Double(scale))
        raw[path: base + ["transform", "rotation"]] = .number(Double(rotation))
    }

    // MARK: Background

    private static let blackWash = "#000000"
    private static let meadowGround = "#13261A"

    private static func background(for theme: TextTheme, doc: ActivityDocument, stock: [StockPhoto]) -> JSONValue {
        func wash(_ color: String, _ opacity: Double) -> JSONValue {
            .object(["color": .string(color), "opacity": .number(opacity)])
        }
        switch theme.background {
        case .solid(let color):
            return .object(["color": .string(color)])
        case .photo(let stockID, let washOpacity):
            // Meadow is the one photo theme with no wash; its ground is the deep green its split panel shares.
            var fields: [String: JSONValue] = ["color": .string(washOpacity == nil ? meadowGround : blackWash)]
            fields["image"] = image(stockID, doc: doc, stock: stock)
            if let washOpacity { fields["wash"] = wash(blackWash, washOpacity) }
            return .object(fields)
        case .tint(let stockID, let washColor):
            var fields: [String: JSONValue] = ["color": .string(blackWash), "wash": wash(washColor, TextTheme.tintWashOpacity)]
            fields["image"] = image(stockID, doc: doc, stock: stock)
            return .object(fields)
        case .gradient(let base, let blobs):
            let gradient = ActivityBackground.Gradient(
                base: base, blobs: blobs.map { .init(x: $0.x, y: $0.y, r: $0.r, color: $0.color) })
            return .object(["color": .string(base), "gradient": gradient.jsonValue])
        case .window(let color, let stockID):
            // Window follows the same D14 keep-own-image rule as the other photo themes: lake is its starter, not a mandate.
            var fields: [String: JSONValue] = ["color": .string(color)]
            fields["image"] = image(stockID, doc: doc, stock: stock)
            return .object(fields)
        }
    }

    /// D14: a leader's own image stays; otherwise the starter, when it has loaded (it lands later when it hasn't), at the
    /// centre — the server's envelope requires `focal`, as `ActivitiesEditorMapper.settingBackgroundImage` writes it.
    static func image(_ stockID: String, doc: ActivityDocument, stock: [StockPhoto]) -> JSONValue? {
        if doc.background.image != nil, !isStockImage(doc, stock: stock) { return doc.raw[path: ["background", "image"]] }
        guard let starter = stock.first(where: { $0.id == stockID }) else { return nil }
        return .object(["mediaId": .string(starter.mediaId), "focal": .object(["x": .number(0.5), "y": .number(0.5)])])
    }
}
