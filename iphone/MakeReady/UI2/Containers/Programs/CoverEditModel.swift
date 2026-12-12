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

    /// The contract's limits on the two texts the document holds.
    static let eyebrowLimit = 60
    static let subtitleLimit = 160

    init(document: ActivityDocument, lessonTitle: String) {
        self.document = document
        self.lessonTitle = lessonTitle
    }

    /// D7: empty (after trimming) stores null, which is automatic "DAY n" again; anything else is stored as typed.
    func setEyebrow(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        write(["content", "eyebrow", "text"], trimmed.isEmpty ? .null : .string(String(trimmed.prefix(Self.eyebrowLimit))))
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

    /// D9: only `content.theme` changes; texts, fonts, colours and the background are kept.
    func setTheme(_ theme: CoverTheme) {
        write(["content", "theme"], .string(theme.rawValue))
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
