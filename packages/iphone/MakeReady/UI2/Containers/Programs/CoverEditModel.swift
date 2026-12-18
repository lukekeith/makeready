import Foundation

/// lesson-cover D6-D9: the cover's working copy in the editor, and what each of its five tools writes. The document
/// is the edited `ActivityDocument` (saved like any editor change); the title is not in it (D8), so a title edit is
/// kept apart as `titleChange` for the container to save through `updateLessonTitle`.
@MainActor
@Observable
final class CoverEditModel {
    /// The cover as the editor will save it.
    private(set) var document: ActivityDocument
    /// The lesson title as shown on the cover, including an unsaved edit.
    private(set) var lessonTitle: String
    /// D8: the new lesson title to PATCH; nil until the leader edits it.
    private(set) var titleChange: String?

    /// The contract's limit on the subtitle the document holds.
    static let subtitleLimit = 160

    /// member-preview D11: the catalogue the cover's designs are read from — the served one, else the built-in.
    var catalogue: DesignCatalogue

    init(document: ActivityDocument, lessonTitle: String, catalogue: DesignCatalogue) {
        self.document = document
        self.lessonTitle = lessonTitle
        self.catalogue = catalogue
    }

    /// The subtitle's text; empty is allowed (hidden in the player).
    func setSubtitle(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        write(["content", "subtitle", "text"], .string(String(trimmed.prefix(Self.subtitleLimit))))
    }

    /// D8: the cover stores no title. This renames the lesson, and the document is left as it is.
    func setTitle(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        lessonTitle = trimmed
        titleChange = trimmed
    }

    func setFont(_ font: String, slot: CoverPage.Slot) {
        write(["content", .key(Self.key(of: slot)), "font"], .string(font))
    }

    func setColor(_ hex: String, slot: CoverPage.Slot) {
        write(["content", .key(Self.key(of: slot)), "color"], .string(hex))
    }

    /// cover-editor-polish D5: a title or subtitle size in whole points, clamped into the text's range; the small line
    /// has none, so it is ignored there.
    func setSize(_ points: Int, slot: CoverPage.Slot) {
        guard let range = Self.sizeRange(of: slot) else { return }
        write(["content", .key(Self.key(of: slot)), "size"], .number(Double(min(max(points, range.lowerBound), range.upperBound))))
    }

    /// cover-editor-polish D5, cover-designs D12: the sizes a title or subtitle may take (the server enforces the
    /// same); nil for the small line.
    static func sizeRange(of slot: CoverPage.Slot) -> ClosedRange<Int>? {
        switch slot {
        case .eyebrow: return nil
        case .title: return 20...72
        case .subtitle: return 12...28
        }
    }

    /// The size a text draws at when it stores none: the current design's recipe.
    func defaultSize(of slot: CoverPage.Slot) -> Int {
        Int(CoverDesign.resolve(id: theme.rawValue, in: catalogue).slot(slot).size.rounded())
    }

    /// The design the cover draws with.
    var theme: CoverTheme {
        if case .string(let id)? = document.raw[path: ["content", "theme"]] { return CoverContent.theme(forStoredId: id) }
        return .middle
    }

    /// cover-designs D4, D5: sets the theme, clears every text override, turns both texts on and keeps the date
    /// line's format. A photo design keeps the cover's image (else takes the starter, when given) and takes the
    /// recipe's wash; a solid design drops image, gradient and wash for its colour.
    func applyDesign(_ theme: CoverTheme, starterMediaId: String?) {
        let before = document
        var raw = document.raw
        raw[path: ["content", "theme"]] = .string(theme.rawValue)
        raw[path: ["lessonTheme"]] = nil   // lesson-theme-picker D42: any design but the lesson's own leaves the lesson's piece
        Self.clearTextOverrides(&raw)
        let design = CoverDesign.resolve(id: theme.rawValue, in: catalogue)
        if let solid = design.solidColor {
            // Owner walk 2026-12-13: the leader's picture stays (a solid design draws none), so the next design gets it.
            for key in ["gradient", "wash"] { raw[path: ["background", .key(key)]] = nil }
            raw[path: ["background", "color"]] = .string(solid)
        } else {
            if raw[path: ["background", "image"]] == nil, let starterMediaId {
                raw[path: ["background", "image"]] = Self.starterImage(starterMediaId)
            }
            if let wash = design.wash {
                raw[path: ["background", "wash"]] = .object(["color": .string(wash.color), "opacity": .number(wash.opacity)])
            } else {
                raw[path: ["background", "wash"]] = nil
            }
        }
        // theme-artwork D12 (supersedes line-art-editing D15): the old design's untouched drawing goes, the leader's stay,
        // and the new design's default comes — absent when nothing is left, appended marked otherwise.
        document = LineArtDocument.switched(ActivityDocument(raw: raw), from: before, in: catalogue)
    }

    /// lesson-theme-picker D42: the lesson's own card — only the look comes back: the design, the D31 background (photo,
    /// tone, wash), cleared text-style overrides and the marker. The leader's words, the date line's format, visibility
    /// and own drawings stay, as `applyDesign` keeps them.
    func applyLessonTheme(_ theme: LessonThemeCreation.Theme, stock: [StockPhoto]) {
        let before = document
        let lessons = LessonThemeCreation.cover(theme: theme, stock: stock, in: catalogue).raw
        var raw = document.raw
        raw[path: ["content", "theme"]] = lessons[path: ["content", "theme"]]
        raw[path: ["lessonTheme"]] = lessons[path: ["lessonTheme"]]
        raw[path: ["background"]] = lessons[path: ["background"]]
        for slot in ["eyebrow", "title", "subtitle"] {
            for key in ["font", "color", "size"] { raw[path: ["content", .key(slot), .key(key)]] = nil }
        }
        document = LineArtDocument.switched(ActivityDocument(raw: raw), from: before, in: catalogue)
    }

    /// line-art-editing D14, theme-artwork D11: a line-art edit; the document is prepared first (the reading rule, then
    /// the design's implicit drawing written out, marked), then `edit` runs on the result and clears the mark it touches.
    func editLineArt(_ edit: (ActivityDocument) -> ActivityDocument) {
        document = edit(LineArtDocument.prepared(document, in: catalogue))
    }

    /// cover-designs D4: the starter photo arrives after the design was applied (the stock list loads late); it
    /// goes in only while the cover still has no image of its own.
    func setStarterImage(_ mediaId: String) {
        guard document.raw[path: ["background", "image"]] == nil else { return }
        write(["background", "image"], Self.starterImage(mediaId))
    }

    /// A starter photo as the contract stores an image: the server requires `focal`, so it goes in centred, as the
    /// Background tool's image pick does (agent walk round 1).
    private static func starterImage(_ mediaId: String) -> JSONValue {
        .object(["mediaId": .string(mediaId), "focal": .object(["x": .number(0.5), "y": .number(0.5)])])
    }

    /// cover-designs D6: every text's font, colour and size back to the design's, both texts on; background and
    /// date format stay. Line art goes too (D25).
    func resetToDesign() {
        var raw = document.raw
        Self.clearTextOverrides(&raw)
        raw[path: ["content", "lineArt"]] = nil   // line-art-editing D25: back to the design's own drawing, or none
        document = ActivityDocument(raw: raw)
    }

    func setEyebrowVisible(_ visible: Bool) { write(["content", "eyebrow", "visible"], .bool(visible)) }
    func setSubtitleVisible(_ visible: Bool) { write(["content", "subtitle", "visible"], .bool(visible)) }
    func setEyebrowFormat(_ format: CoverDateLine.Format) { write(["content", "eyebrow", "format"], .string(format.rawValue)) }

    private static func clearTextOverrides(_ raw: inout JSONValue) {
        for slot in ["eyebrow", "title", "subtitle"] {
            for key in ["font", "color", "size"] { raw[path: ["content", .key(slot), .key(key)]] = nil }
        }
        raw[path: ["content", "eyebrow", "visible"]] = .bool(true)
        raw[path: ["content", "subtitle", "visible"]] = .bool(true)
    }

    /// The text a slot holds now, for the Text tool's field.
    func text(of slot: CoverPage.Slot) -> String {
        switch slot {
        case .title: return lessonTitle
        case .eyebrow, .subtitle:
            if case .string(let text)? = document.raw[path: ["content", .key(Self.key(of: slot)), "text"]] { return text }
            return ""
        }
    }

    /// Applies an editor change to the background (Background tool): the document is replaced whole.
    func replaceDocument(_ document: ActivityDocument) {
        self.document = document
    }

    private func write(_ path: [JSONPathComponent], _ value: JSONValue) {
        var raw = document.raw
        raw[path: path] = value
        document = ActivityDocument(raw: raw)
    }

    private static func key(of slot: CoverPage.Slot) -> String {
        switch slot {
        case .eyebrow: return "eyebrow"
        case .title: return "title"
        case .subtitle: return "subtitle"
        }
    }
}
