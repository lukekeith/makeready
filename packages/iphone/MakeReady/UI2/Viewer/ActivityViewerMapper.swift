import SwiftUI
import UIKit

/// The pure mapping the editor, the thumbnails and the theme cards share: a cover's state and ground, a canvas
/// page's text layout and content extent. (The native lesson viewer that also used it is gone: Preview opens the
/// web viewer.)
///
/// Units: points unless marked; geometry in width units (wu) is `u = viewportWidth / 440` (02 §4).
enum ActivityViewerMapper {

    /// 02 §4: the reference canvas.
    static let referenceWidth = 440.0

    /// lesson-cover D7, D8, D18, D20: C-173's state for a cover — the one date-line resolver. The date line is the cover's
    /// format over `date` (the lesson's scheduled date, else today); the title is
    /// the lesson's own, none when it is blank or "Day n" (`showsTitle`), so the player draws no title line. The
    /// subtitle is the cover's; C-173 hides it in `player` while empty.
    static func coverState(_ content: CoverContent, lessonTitle: String?, day: Int?, date: Date = Date(), mode: CoverPage.Mode,
                           background: ActivityCanvas<AnyView>.Background = .init(color: Token.layoutBackground),
                           catalogue: DesignCatalogue)
        -> CoverPage.State {
        func style(_ style: CoverContent.Style) -> CoverPage.TextStyle {
            .init(font: style.font, color: style.color, size: style.size.map { CGFloat($0) })
        }
        return CoverPage.State(
            theme: content.theme,
            // The proof draws the date line in caps in every design (D8), and no recipe sets the case itself.
            eyebrow: content.dateLine(day: day, date: date, uppercase: true) ?? "",
            eyebrowVisible: content.eyebrowVisible,
            day: day,
            eyebrowIsDay: content.eyebrowFormat == .day,
            title: CoverContent.showsTitle(lessonTitle) ? lessonTitle ?? "" : "",
            subtitle: content.subtitleVisible ? content.subtitleText : "",
            subtitleVisible: content.subtitleVisible,
            eyebrowStyle: style(content.eyebrowStyle),
            titleStyle: style(content.titleStyle),
            subtitleStyle: style(content.subtitleStyle),
            background: background,
            // line-art-editing D14: absent draws the design's default, `[]` none, entries as stored.
            lineArt: LineArtMapper.items(for: content, in: catalogue),
            mode: mode
        )
    }

    /// The cover's ground as C-091's type — colour, gradient, picture with its focal point, and wash.
    static func coverBackground(_ background: ActivityBackground, media: [String: MediaMapEntry])
        -> ActivityCanvas<AnyView>.Background {
        var ground = ActivityCanvas<AnyView>.Background(color: ActivityThumbnail.color(background.color))
        ground.gradient = ActivityThumbnail.canvasGradient(background.gradient)
        ground.image = background.image.flatMap { image in
            media[image.mediaId].flatMap { URL(string: $0.url) }.map {
                .init(imageURL: $0, focal: CGPoint(x: image.focal?.x ?? 0.5, y: image.focal?.y ?? 0.5))
            }
        }
        ground.wash = background.wash.map { .init(color: ActivityThumbnail.color($0.color), opacity: $0.opacity) }
        return ground
    }

    /// D29: a canvas document's content extent in wu — its objects' rotated, scaled boxes, without the action
    /// rows — or nil when it has no canvas objects. The editor's Preview starts here.
    /// text-themes D13: a themed text page is measured at the drawn tier's style, the one its objects are drawn at.
    static func objectExtent(of document: ActivityDocument, in catalogue: DesignCatalogue) -> ClosedRange<CGFloat>? {
        guard case .canvas(let canvas) = document.renderable else { return nil }
        return contentExtent(objects: objects(canvas: canvas, raw: document.raw), inlineRows: 0, unit: 1,
                             theme: themeMeasure(document, in: catalogue))
    }

    /// What a text theme changes about how its objects lay out, at the tier the page is drawn at (D13): the line
    /// height (a ratio of each object's size), the italic face and the case.
    struct ThemeMeasure: Equatable {
        var lineHeight: CGFloat
        var italic = false
        var textCase = TextTheme.TextCase.none
    }

    /// The page's drawn-tier theme measure; nil for an unthemed page, whose objects' `lineHeight` is ignored (D12).
    static func themeMeasure(_ document: ActivityDocument, in catalogue: DesignCatalogue) -> ThemeMeasure? {
        guard let tier = TextThemeEngine.drawTier(document, in: catalogue),
              let theme = document.themeId.flatMap({ TextTheme.named($0, in: catalogue) }) else { return nil }
        return ThemeMeasure(lineHeight: theme.lineHeight(tier), italic: theme.italic, textCase: theme.textCase(tier))
    }

    /// `ActivitiesPlayerScreen`'s §2 Canvas placement, from measured text: the objects' rotated,
    /// scaled box, then the inline rows. In wu. `theme` is a themed page's; nil measures at the face's natural leading.
    static func contentExtent(objects: [(TextObject, Bool)], inlineRows: Int,
                              unit: CGFloat, theme: ThemeMeasure? = nil) -> ClosedRange<CGFloat>? {
        var top = CGFloat.infinity
        var bottom = -CGFloat.infinity
        for (object, labeled) in objects {
            let radians = object.transform.rotation * .pi / 180
            let width = CGFloat(layoutWidth(object)) * object.transform.scale
            let height = CGFloat(textLayout(object, labeled: labeled, theme: theme).height) * object.transform.scale
            let half = (abs(width * sin(radians)) + abs(height * cos(radians))) / 2
            top = min(top, object.transform.y - half)
            bottom = max(bottom, object.transform.y + half)
        }
        guard top <= bottom else { return nil }
        return extentAddingInlineRows(top: top, bottom: bottom, inlineRows: inlineRows, unit: unit)
    }

    /// A content extent in wu, grown by the inline action rows that follow it.
    private static func extentAddingInlineRows(top: CGFloat, bottom: CGFloat, inlineRows: Int,
                                               unit: CGFloat) -> ClosedRange<CGFloat> {
        var bottom = bottom
        var rowTop = bottom + Layout.inlineGap - Layout.inlineGlyphInset / unit
        for _ in 0..<inlineRows {
            bottom = rowTop + Layout.inlineRowHeight / unit
            rowTop = bottom + Layout.inlinePitch
        }
        return top...bottom
    }

    /// member-preview D12: a canvas document's lines (all its text objects') and content height in points at a viewport
    /// `width` — the objects' rotated, scaled boxes from the topmost edge to the bottommost, no inline rows. What
    /// `render-fixtures.json` pins for both renderers.
    static func measure(document: ActivityDocument, width: CGFloat,
                        catalogue: DesignCatalogue) -> (lines: Int, height: Double) {
        guard case .canvas(let canvas) = document.renderable else { return (0, 0) }
        let unit = Double(max(width, 1) / referenceWidth)
        let measured = objects(canvas: canvas, raw: document.raw)
        let theme = themeMeasure(document, in: catalogue)
        let lines = measured.reduce(0) { $0 + textLayout($1.0, labeled: $1.1, theme: theme).lines }
        let extent = contentExtent(objects: measured, inlineRows: 0, unit: 1, theme: theme)
        return (lines, extent.map { Double($0.upperBound - $0.lowerBound) * unit } ?? 0)
    }

    /// One object's line count and text height in wu, laid out as C-092 draws it (D12): wrapped at its layout width
    /// (a label box takes 8 / 4 wu padding), the face's natural line height unrounded, and line spacing — a themed
    /// page's `lineHeight × size` less the natural line, never below zero — between lines only: none above the first
    /// line or below the last. No tracking; an unthemed object's stored `lineHeight` is ignored.
    static func textLayout(_ object: TextObject, labeled: Bool, theme: ThemeMeasure? = nil) -> (lines: Int, height: Double) {
        let font = uiFont(key: object.font, weight: ActivitiesEditorMapper.weightName(object.weight), size: object.size,
                          italic: theme?.italic ?? false)
        let width = max(1, layoutWidth(object) - (labeled ? 2 * Layout.labelPaddingX : 0))
        var text = object.text.isEmpty ? " " : object.text
        switch theme?.textCase {
        case .upper: text = text.uppercased()
        case .lower: text = text.lowercased()
        default: break
        }
        let typesetter = CTTypesetterCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        var lines = 0, start = 0
        while start < (text as NSString).length {
            let length = CTTypesetterSuggestLineBreak(typesetter, start, width)
            guard length > 0 else { break }
            start += length
            lines += 1
        }
        lines = max(lines, 1)
        // The face's natural line height, unrounded; line spacing only between lines.
        let natural = Double(CTFontGetAscent(font) + CTFontGetDescent(font) + CTFontGetLeading(font))
        let gap = theme.map { max(Double($0.lineHeight) * object.size - natural, 0) } ?? 0
        let height = Double(lines) * natural + Double(lines - 1) * gap
        return (lines, height + (labeled ? 2 * Layout.labelPaddingY : 0))
    }

    /// The face C-092 draws a font key and weight (400 · 500 · 700) in, for measuring a page-laid-out scripture.
    static func measuringFont(key: String, weight: Int, size: Double) -> UIFont {
        uiFont(key: key, weight: ActivitiesEditorMapper.weightName(weight), size: size)
    }

    // MARK: - Internals

    /// `ActivitiesPlayerScreen` §2's flagged literals that the page height depends on, in wu unless
    /// marked (the screen keeps its own copies private).
    private enum Layout {
        static let slotWidth: Double = 392
        static let inlineGap: CGFloat = 58
        /// Points.
        static let inlineGlyphInset: CGFloat = 10
        static let inlineRowHeight: CGFloat = 44
        static let inlinePitch: CGFloat = 24
        /// C-092 §2 Label: box padding 8 / 4 wu.
        static let labelPaddingX: Double = 8
        static let labelPaddingY: Double = 4
    }

    private static func objects(canvas: CanvasContent, raw: JSONValue) -> [(TextObject, Bool)] {
        let raws = rawObjects(raw)
        return canvas.objects.enumerated().map { index, object in
            (object, raws.indices.contains(index) ? label(raws[index]) : false)
        }
    }

    private static func rawObjects(_ raw: JSONValue) -> [JSONValue] {
        if case .array(let items)? = raw[path: ["content", "objects"]] { return items }
        return []
    }

    private static func label(_ raw: JSONValue?) -> Bool {
        if case .string(let label)? = raw?[path: ["label"]] { return label != "none" }
        return false
    }

    private static func layoutWidth(_ object: TextObject) -> Double {
        object.transform.width > 0 ? object.transform.width : Layout.slotWidth
    }

    /// The face C-092 draws a font key in (D18), as a UIFont for measuring. Asking C-092 for a face
    /// first registers the bundled families.
    private static func uiFont(key: String, weight: String, size: Double, italic: Bool = false) -> UIFont {
        _ = CanvasTextObject.Font.sans.face(weight: .regular, size: 1)
        let base: String
        switch weight {
        case "regular": base = "Regular"
        case "medium": base = "Medium"
        default: base = "Bold"
        }
        // The static families name their italics "Italic", "MediumItalic", "BoldItalic".
        let style = italic ? (base == "Regular" ? "Italic" : "\(base)Italic") : base
        let size = CGFloat(size)
        switch key {
        case "display": return UIFont(name: "Poppins-\(style)", size: size) ?? .systemFont(ofSize: size)
        case "classic": return UIFont(name: "PlayfairDisplay-\(style)", size: size) ?? .systemFont(ofSize: size)   // bible-activity-defaults D9
        case "mono": return UIFont(name: "CourierPrime-\(base == "Medium" ? (italic ? "Italic" : "Regular") : style)", size: size) ?? .systemFont(ofSize: size)
        case "serif":
            let wght: Double = style == "Regular" ? 400 : style == "Medium" ? 500 : 700
            let descriptor = UIFontDescriptor(fontAttributes: [
                .name: italic ? "SourceSerif4Variable-Italic" : "SourceSerif4Variable-Roman",
                UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [0x7767_6874: wght]
            ])
            return UIFont(descriptor: descriptor, size: size)
        default: return UIFont(name: "Inter-\(style)", size: size) ?? .systemFont(ofSize: size)
        }
    }
}
