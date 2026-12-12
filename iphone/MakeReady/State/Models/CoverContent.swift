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
    /// D7: nil is automatic ("DAY n"); typed text is stored and shown as typed.
    var eyebrowText: String?
    var subtitleText: String
    var eyebrowStyle: Style
    var titleStyle: Style
    var subtitleStyle: Style

    init(theme: CoverTheme, eyebrowText: String?, subtitleText: String,
         eyebrowStyle: Style = Style(), titleStyle: Style = Style(), subtitleStyle: Style = Style()) {
        self.theme = theme
        self.eyebrowText = eyebrowText
        self.subtitleText = subtitleText
        self.eyebrowStyle = eyebrowStyle
        self.titleStyle = titleStyle
        self.subtitleStyle = subtitleStyle
    }

    private struct Text: Decodable {
        var text: String?
        var font: String?
        var color: String?
        var size: Double?
        var style: Style { Style(font: font, color: color, size: size.map { Int($0.rounded()) }) }
    }

    private enum CodingKeys: String, CodingKey { case theme, eyebrow, title, subtitle }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let name = try c.decode(String.self, forKey: .theme)
        // cover-designs D1: `top` and `bottom` are no longer designs — they read as `numeral` and `band`.
        let legacy = ["top": CoverTheme.numeral, "bottom": .band]
        guard let theme = legacy[name] ?? CoverTheme(rawValue: name) else {
            throw DecodingError.dataCorruptedError(forKey: .theme, in: c, debugDescription: "Unknown cover theme \(name)")
        }
        self.theme = theme
        let eyebrow = try? c.decode(Text.self, forKey: .eyebrow)
        let title = try? c.decode(Text.self, forKey: .title)
        let subtitle = try? c.decode(Text.self, forKey: .subtitle)
        eyebrowText = eyebrow?.text
        subtitleText = subtitle?.text ?? ""
        // cover-editor-polish D4: the small line has no size.
        eyebrowStyle = eyebrow.map { Style(font: $0.font, color: $0.color) } ?? Style()
        titleStyle = title?.style ?? Style()
        subtitleStyle = subtitle?.style ?? Style()
    }

    /// D7/D20: the small line — the typed text, else "DAY n" for the lesson's 1-based position, else nothing.
    func eyebrowLine(day: Int?) -> String {
        if let eyebrowText { return eyebrowText }
        return day.map { "DAY \($0)" } ?? ""
    }

    /// D8: whether the page shows a title line — not for a title that is missing, blank or "Day n" (lesson-polish D9).
    static func showsTitle(_ title: String?) -> Bool {
        guard let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return false }
        return trimmed.range(of: #"^day\s+\d+$"#, options: [.regularExpression, .caseInsensitive]) == nil
    }
}
