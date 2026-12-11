//
//  LessonTitleEditModel.swift
//  MakeReady
//
//  lesson-polish D8, D14: the Edit lesson page's state, its Save rule and what a save means. The screen
//  reports the typed text; this decides what it does. Pure over an injected `rename`, so every rule is
//  tested without a screen.
//

import Foundation
import Observation

@MainActor
@Observable
final class LessonTitleEditModel {
    enum Outcome: Equatable { case saved, failed, gone, signOut, cancelled, ignored }

    static let saveFailedMessage = "Couldn't save the title"
    static let goneMessage = "This lesson is no longer available"

    private(set) var isSaving = false
    /// The inline line above Save; "" draws none.
    private(set) var errorText = ""
    /// The error behind a `failed` or `gone` outcome.
    private(set) var lastError: Error?

    @ObservationIgnored private let stored: String
    @ObservationIgnored private let rename: @MainActor (String) async throws -> Void

    init(stored: String?, rename: @escaping @MainActor (String) async throws -> Void) {
        self.stored = stored ?? ""
        self.rename = rename
    }

    /// The page as the shared single-field screen draws it; saving locks the input and Save, with no spinner (D14).
    var state: EditTextSingleFieldScreen.State {
        var s = FieldEditRules.single(title: "Edit lesson", description: "", text: stored, saving: isSaving, errorMessage: errorText)
        s.label = "Title"
        return s
    }

    /// D8: the trimmed text is not empty, within 200 characters, and differs from the stored title.
    func canSave(_ typed: String) -> Bool {
        FieldEditRules.nameCanSave(typed, stored: stored)
    }

    /// Sends the trimmed text. A second save while one runs, or one that `canSave` refuses, sends nothing.
    func save(_ typed: String) async -> Outcome {
        guard !isSaving, canSave(typed) else { return .ignored }
        isSaving = true
        errorText = ""
        defer { isSaving = false }
        do {
            try await rename(typed.trimmingCharacters(in: .whitespacesAndNewlines))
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
}
