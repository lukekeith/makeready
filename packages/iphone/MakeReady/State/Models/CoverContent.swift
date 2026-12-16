import Foundation

/// lesson-cover D2: a `cover` page's content — the theme, the small line and the subtitle. It stores no title
/// (D8): the page shows the lesson's own. A page whose content this can't read is the fallback page, as any kind is.
struct CoverContent: Decodable, Hashable {
    /// A text's face, colour and (title and subtitle only, cover-editor-polish D4) point size; nil means the theme's own.
    struct Style: Hashable {
        var font: String?
        var color: String?
        var size: Int?

        init(font: String? = nil, color: String? = nil, size: Int? = nil) {
            self.font = font
            self.color = color
            self.size = size
        }
    }

    var theme: CoverTheme
    /// Legacy (cover-designs D10): old writers stored typed text here. It stays readable; no reader shows it.
    var eyebrowText: String?
    /// D8: the date line's switch and format. Absent means on and `day`.
    var eyebrowVisible: Bool
    var eyebrowFormat: CoverDateLine.Format
    var subtitleVisible: Bool
    var subtitleText: String
    var eyebrowStyle: Style
    var titleStyle: Style
    var subtitleStyle: Style
    /// line-art-editing D14: the page's own drawings. nil = the key is absent (a line-art design draws its default);
    /// `[]` = none.
    var lineArt: [LineArtPlacement]?

    init(theme: CoverTheme, eyebrowText: String?, subtitleText: String,
         eyebrowVisible: Bool = true, eyebrowFormat: CoverDateLine.Format = .day, subtitleVisible: Bool = true,
         eyebrowStyle: Style = Style(), titleStyle: Style = Style(), subtitleStyle: Style = Style(),
         lineArt: [LineArtPlacement]? = nil) {
        self.theme = theme
        self.eyebrowText = eyebrowText
        self.eyebrowVisible = eyebrowVisible
        self.eyebrowFormat = eyebrowFormat
        self.subtitleVisible = subtitleVisible
        self.subtitleText = subtitleText
        self.eyebrowStyle = eyebrowStyle
        self.titleStyle = titleStyle
        self.subtitleStyle = subtitleStyle
        self.lineArt = lineArt
    }

    private struct Text: Decodable {
        var text: String?
        var visible: Bool?
        var format: String?
        var font: String?
        var color: String?
        var size: Double?
        var style: Style { Style(font: font, color: color, size: size.map { Int($0.rounded()) }) }
    }

    private enum CodingKeys: String, CodingKey { case theme, eyebrow, title, subtitle, lineArt }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let name = try c.decode(String.self, forKey: .theme)
        self.theme = Self.theme(forStoredId: name)
        let eyebrow = try? c.decode(Text.self, forKey: .eyebrow)
        let title = try? c.decode(Text.self, forKey: .title)
        let subtitle = try? c.decode(Text.self, forKey: .subtitle)
        eyebrowText = eyebrow?.text
        eyebrowVisible = eyebrow?.visible ?? true
        eyebrowFormat = eyebrow?.format.flatMap(CoverDateLine.Format.init(rawValue:)) ?? .day
        subtitleVisible = subtitle?.visible ?? true
        subtitleText = subtitle?.text ?? ""
        // cover-editor-polish D4: the small line has no size.
        eyebrowStyle = eyebrow.map { Style(font: $0.font, color: $0.color) } ?? Style()
        titleStyle = title?.style ?? Style()
        subtitleStyle = subtitle?.style ?? Style()
        lineArt = (try? c.decodeIfPresent([JSONValue].self, forKey: .lineArt))?.compactMap(LineArtPlacement.init(json:))
    }

    /// cover-designs D1: `top` and `bottom` are no longer designs — a stored one reads as `numeral` or `band`.
    /// D22: any other id is kept as given and draws as `middle`. The one mapping the decoder and the edit model share.
    static func theme(forStoredId id: String) -> CoverTheme {
        let legacy: [String: CoverTheme] = ["top": .numeral, "bottom": .band]
        return legacy[id] ?? CoverTheme(rawValue: id)
    }

    /// D8: the date line — nil when its switch is off or it is `day` with no lesson position. `date` is the lesson's
    /// scheduled date where the surface has one, else today.
    func dateLine(day: Int?, date: Date, uppercase: Bool) -> String? {
        guard eyebrowVisible else { return nil }
        return CoverDateLine.text(format: eyebrowFormat, day: day, date: date, uppercase: uppercase)
    }

    /// D8: whether the page shows a title line — not for a title that is missing, blank or "Day n" (lesson-polish D9).
    static func showsTitle(_ title: String?) -> Bool {
        guard let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return false }
        return trimmed.range(of: #"^day\s+\d+$"#, options: [.regularExpression, .caseInsensitive]) == nil
    }
}
