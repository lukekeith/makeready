import Foundation

/// cover-designs D8: the cover's date line — one of five formats, in US English, in the design's case.
enum CoverDateLine {
    enum Format: String, CaseIterable {
        case day, monthDay, weekday, year, monthYear
    }

    /// The text for `format`; nil when it is `.day` and the lesson has no position. `uppercase` upper-cases the result.
    static func text(format: Format, day: Int?, date: Date, uppercase: Bool) -> String? {
        let text: String
        switch format {
        case .day:
            guard let day else { return nil }
            text = "Day \(day)"
        case .monthDay: text = monthDayFormatter.string(from: date)
        case .weekday: text = weekdayFormatter.string(from: date)
        case .year: text = yearFormatter.string(from: date)
        case .monthYear: text = monthYearFormatter.string(from: date)
        }
        return uppercase ? text.uppercased() : text
    }

    private static func formatter(_ pattern: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = pattern
        return f
    }

    private static let monthDayFormatter = formatter("MMM d")
    private static let weekdayFormatter = formatter("EEEE")
    private static let yearFormatter = formatter("yyyy")
    private static let monthYearFormatter = formatter("MMM yyyy")
}
