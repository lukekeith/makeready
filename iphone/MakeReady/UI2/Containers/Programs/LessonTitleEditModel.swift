//
//  LessonTitleEditModel.swift
//  MakeReady
//
//  lesson-polish D8, D14 and lesson-cover D1, D9-D11, D13: the Edit lesson page's state, its Save rule and what
//  a save means — the title, the cover toggle and the cover theme saved together. The screen reports the typed
//  text; this decides what it does. Pure over an injected `rename` and `coverOps`, so every rule is tested
//  without a screen.
//

import Foundation
import Observation

/// lesson-cover D10: the lesson's stored cover as Edit lesson sees it.
struct StoredCover: Equatable {
    var activityId: String
    var theme: CoverTheme
    /// True while its subtitle, small line, fonts, colours and background are a new cover's defaults (D13) — turning it
    /// off then loses nothing, so it asks nothing.
    var isDefault: Bool

    /// The cover among a draft's activities; nil when it has none.
    static func from(_ activities: [ContentActivity]) -> StoredCover? {
        guard let activity = activities.first(where: { $0.kind == "cover" }) else { return nil }
        guard case .cover(let content) = activity.document.renderable else {
            return StoredCover(activityId: activity.id, theme: .middle, isDefault: false)
        }
        let isDefault = activity.document.background == ActivityDocument.cover().background
            && content.eyebrowText == nil && content.eyebrowVisible && content.eyebrowFormat == .day && content.subtitleVisible && content.subtitleText.isEmpty
            && content.eyebrowStyle == CoverContent.Style() && content.titleStyle == CoverContent.Style()
            && content.subtitleStyle == CoverContent.Style()
        return StoredCover(activityId: activity.id, theme: content.theme, isDefault: isDefault)
    }
}

@MainActor
@Observable
final class LessonTitleEditModel {
    /// The three cover writes as a seam: the live ones go through `ActivityActions` on the lesson's draft.
    struct CoverOps {
        var create: @MainActor (_ theme: CoverTheme) async throws -> Void
        var setTheme: @MainActor (_ activityId: String, _ theme: CoverTheme) async throws -> Void
        var delete: @MainActor (_ activityId: String) async throws -> Void
        /// Reloads the lesson's draft and returns the cover it holds. Read when a create answers 409 `COVER_EXISTS`.
        var existing: @MainActor () async throws -> StoredCover? = { nil }

        static let noop = CoverOps(create: { _ in }, setTheme: { _, _ in }, delete: { _ in })
    }

    enum Outcome: Equatable { case saved, failed, gone, signOut, cancelled, ignored }

    static let saveFailedMessage = "Couldn't save the lesson"
    static let goneMessage = "This lesson is no longer available"
    /// D10: the confirm before turning off a cover that holds edits.
    static let removeCoverTitle = "Remove the cover sheet?"
    static let removeCoverBody = "Its subtitle and background will be lost."
    static let removeCoverConfirm = "Remove"
    static let removeCoverKeep = "Keep"

    private(set) var isSaving = false
    /// The inline line above Save; "" draws none.
    private(set) var errorText = ""
    /// The error behind a `failed` or `gone` outcome.
    private(set) var lastError: Error?

    /// D11: the draft cover state, until Save sends it. Back discards it with the model.
    private(set) var coverOn: Bool
    private(set) var coverTheme: CoverTheme
    /// False while the lesson's draft is still being read: the toggle and picker wait for it.
    private(set) var isCoverLoaded: Bool

    // What the server holds now. A save that stops part way leaves these at the last write that worked, so the
    // next Save re-sends only what still differs (D11).
    @ObservationIgnored private var storedTitle: String
    @ObservationIgnored private var storedCover: StoredCover?
    @ObservationIgnored private let rename: @MainActor (String) async throws -> Void
    @ObservationIgnored private let coverOps: CoverOps

    init(stored: String?, rename: @escaping @MainActor (String) async throws -> Void,
         cover: StoredCover? = nil, coverOps: CoverOps = .noop, coverLoaded: Bool = true) {
        storedTitle = stored ?? ""
        self.rename = rename
        storedCover = cover
        self.coverOps = coverOps
        coverOn = cover != nil
        coverTheme = cover?.theme ?? .middle
        isCoverLoaded = coverLoaded
    }

    /// The draft arrived: adopt its cover, unless the leader already touched the controls.
    func adoptStoredCover(_ cover: StoredCover?) {
        let untouched = !isCoverLoaded && coverOn == (storedCover != nil) && coverTheme == (storedCover?.theme ?? .middle)
        storedCover = cover
        isCoverLoaded = true
        if untouched {
            coverOn = cover != nil
            coverTheme = cover?.theme ?? .middle
        }
    }

    /// The page as the shared single-field screen draws it; saving locks the input and Save, with no spinner (D14).
    var state: EditTextSingleFieldScreen.State {
        var s = FieldEditRules.single(title: "Edit lesson", description: "", text: storedTitle, saving: isSaving, errorMessage: errorText)
        s.label = "Title"
        return s
    }

    /// The page as the Edit lesson screen draws it: the title field and the cover toggle (no theme picker, D16).
    var lessonState: EditLessonScreen.State {
        var s = EditLessonScreen.State(title: "Edit lesson", label: "Title", placeholder: "", text: storedTitle,
                                       loadedValue: storedTitle, focused: false, saving: isSaving,
                                       coverOn: coverOn)
        s.coverToggleEnabled = isCoverLoaded
        s.errorMessage = errorText
        s.editable = true
        s.focusOnAppear = true
        return s
    }

    /// D1, D10, D13: turns the cover on or off. Returns true when the toggle must ask first (a cover that holds
    /// edits, D10) — nothing changes until `confirmRemoveCover`; Keep changes nothing. Turning on preselects `middle`.
    func setCover(_ on: Bool) -> Bool {
        if on {
            if !coverOn {
                coverOn = true
                if storedCover == nil { coverTheme = .middle }
            }
            return false
        }
        if coverOn, let storedCover, !storedCover.isDefault { return true }
        coverOn = false
        return false
    }

    /// D10: Remove was chosen on the confirm.
    func confirmRemoveCover() {
        coverOn = false
    }

    /// D9: the picker's choice.
    func setTheme(_ theme: CoverTheme) {
        coverTheme = theme
    }

    /// D11: the title is valid (D8: not blank, within 200 characters) and the title, the toggle or the theme differs.
    func canSave(_ typed: String) -> Bool {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 200 else { return false }
        return trimmed != storedTitle || coverChanged
    }

    private var coverChanged: Bool {
        guard let storedCover else { return coverOn }
        return !coverOn || coverTheme != storedCover.theme
    }

    /// D11: title PATCH, then the cover create, theme update or delete. A failure stops there; what already worked
    /// is remembered, so the next save sends only what still differs. A second save while one runs, or one that
    /// `canSave` refuses, sends nothing.
    func save(_ typed: String) async -> Outcome {
        guard !isSaving, canSave(typed) else { return .ignored }
        isSaving = true
        errorText = ""
        defer { isSaving = false }
        do {
            let title = typed.trimmingCharacters(in: .whitespacesAndNewlines)
            if title != storedTitle {
                try await rename(title)
                storedTitle = title
            }
            try await saveCover()
            return .saved
        } catch {
            switch FieldEditRules.failure(for: error) {
            case .cancelled: return .cancelled
            case .signOut: return .signOut
            case .gone:
                lastError = error
                return .gone
            case .retry:
                lastError = error
                errorText = Self.saveFailedMessage
                return .failed
            }
        }
    }

    private func saveCover() async throws {
        switch (storedCover, coverOn) {
        case (nil, true):
            do {
                try await coverOps.create(coverTheme)
                // The created cover's id is only needed by a later edit page, which reads it from the draft.
                storedCover = StoredCover(activityId: "", theme: coverTheme, isDefault: true)
            } catch let error as APIHTTPError where error.status == 409 && error.details["code"] == "COVER_EXISTS" {
                // An earlier create reached the server but its answer was lost: the cover is there. Take it, and give
                // it the chosen theme; with no cover found the conflict is a failure like any other.
                guard let found = try await coverOps.existing() else { throw error }
                storedCover = found
                if found.theme != coverTheme {
                    try await coverOps.setTheme(found.activityId, coverTheme)
                    storedCover?.theme = coverTheme
                }
            }
        case (let stored?, false):
            try await coverOps.delete(stored.activityId)
            storedCover = nil
        case (let stored?, true) where stored.theme != coverTheme:
            try await coverOps.setTheme(stored.activityId, coverTheme)
            storedCover?.theme = coverTheme
        default:
            break
        }
    }
}
