import Foundation

/// text-activity D14/D39: the one rule for "open this activity". A canvas kind (`text`, and the imported
/// `bible`) opens the Text editor; a `video` opens the same editor on its read-only page, for Replace video
/// (video-recorder D18); a `poll` opens it on its poll page (poll-activity D8); a `write` on its write page (write-activity D3); a `youtube` on its YouTube page (youtube-activity D10); a `cover` in cover mode (lesson-cover); every other kind plays in the viewer but cannot be edited yet.
enum ActivityEntry {
    enum Result: Equatable {
        case open(UI2Destination)
        case cannotEdit(message: String)
    }

    static let cannotEditMessage = "This activity can't be edited yet."

    /// The kinds whose canvas the Text editor edits.
    static let canvasKinds = ["text", "bible"]

    /// activity-slide-type-icon (owner 2026-11-09): only a kind the editor opens is tappable on a rail.
    static func isOpenable(_ kind: String) -> Bool { canvasKinds.contains(kind) || kind == "video" || kind == "poll" || kind == "write" || kind == "youtube" || kind == "cover" }

    /// activity-slide-type-icon: the glyph a picture-less slide shows — C-086 ActivityTypeGrid's glyph for the
    /// kind (`bible` is the grid's Bible verse), as a GlyphName raw value; "" for a kind the grid has no tile for.
    static func slideGlyph(for kind: String) -> String {
        let type = kind == "bible" ? ActivityTypeGrid.ActivityType.bibleVerse : ActivityTypeGrid.ActivityType(rawValue: kind)
        return type?.glyph.rawValue ?? ""
    }

    static func destination(for kind: String, activityId: String) -> Result {
        isOpenable(kind) ? .open(.activitiesEditor(activityId: activityId)) : .cannotEdit(message: cannotEditMessage)
    }

    /// Applies the rule to one tap: pushes the editor, or hands the message to `report` (the banner).
    @MainActor
    static func open(kind: String, activityId: String, push: (UI2Destination) -> Void,
                     report: @MainActor (String) -> Void = ActivityEntry.surface) {
        switch destination(for: kind, activityId: activityId) {
        case .open(let destination): push(destination)
        case .cannotEdit(let message): report(message)
        }
    }

    /// The error-banner channel (/ios-error-surface): a user-facing message, with no retry.
    @MainActor
    static func surface(_ message: String) {
        AppState.shared.recordError(CannotEdit(), context: "ActivityEntry.open", surface: true, friendlyMessage: message)
    }

    private struct CannotEdit: Error {}
}
