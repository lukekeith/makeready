//
//  LessonSortModel.swift
//  MakeReady
//
//  lesson-sort: the working order of a program's lessons and what a load, a save, a back and the
//  preview overlay's steps mean (D1, D4, D7-D10, D12, D13, D17, D19, D20). The screen reports drops
//  and taps; this decides what they do. Pure over injected ops, so every rule is tested without a screen.
//

import Foundation
import Observation

@MainActor
@Observable
final class LessonSortModel {

    /// The program operations, injectable for tests.
    struct Ops {
        /// Loads the program, then gives its lessons in order.
        var load: @MainActor (_ programId: String) async throws -> [Lesson]
        /// `POST /api/programs/:id/reorder-lessons` — every lesson id, in order.
        var reorder: @MainActor (_ programId: String, _ lessonIds: [String]) async throws -> Void

        static var live: Ops {
            Ops(
                load: { programId in
                    try await ProgramActions().loadProgram(id: programId)
                    return AppState.shared.lessonsFor(programId: programId)
                },
                reorder: { programId, lessonIds in
                    try await ProgramActions().reorderLessons(programId: programId, lessonIds: lessonIds)
                })
        }
    }

    enum LoadOutcome: Equatable { case loaded, cancelled, signOut, gone, failed, ignored }
    enum SaveOutcome: Equatable { case saved, cancelled, signOut, changedElsewhere, failed, ignored }
    enum BackAction: Equatable { case pop, confirmDiscard, ignore }

    let programId: String
    /// The working order.
    private(set) var lessons: [Lesson]
    private(set) var isLoaded = false
    private(set) var isSaving = false
    /// The error behind a `gone`, `failed` or `changedElsewhere` outcome.
    private(set) var lastError: Error?
    /// The lesson the overlay shows (it follows the id, not the place), nil when closed.
    private(set) var previewLessonId: String?
    private(set) var previewPage = 0

    @ObservationIgnored private let ops: Ops
    @ObservationIgnored private var startingIds: [String]
    @ObservationIgnored private var isLoading = false
    @ObservationIgnored private var isClosed = false

    init(programId: String, lessons: [Lesson], ops: Ops = .live) {
        self.programId = programId
        let ordered = lessons.sorted { $0.position < $1.position }
        self.lessons = ordered
        self.startingIds = ordered.map(\.id)
        self.ops = ops
    }

    // MARK: - State the screen reads

    /// D1: the order differs from the starting order, compared by lesson id.
    var hasChanges: Bool { lessons.map(\.id) != startingIds }
    var dragEnabled: Bool { isLoaded && !isSaving && !isClosed }
    var saveEnabled: Bool { dragEnabled && hasChanges }

    /// D13: nothing while saving, a confirm with changes, else pop.
    var backAction: BackAction {
        if isSaving { return .ignore }
        return hasChanges ? .confirmDiscard : .pop
    }
    /// D13: the edge swipe rests while the overlay is open, else it is Back.
    var swipeAction: BackAction { previewLessonId != nil ? .ignore : backAction }

    // MARK: - Moving

    /// Moves the lesson at `from` to place `to`. Refused until the load lands, while saving, out of range, or onto itself.
    @discardableResult
    func move(from: Int, to: Int) -> Bool {
        guard dragEnabled, from != to, lessons.indices.contains(from), lessons.indices.contains(to) else { return false }
        lessons.insert(lessons.remove(at: from), at: to)
        return true
    }

    /// D17: the watch line for a drop, places counted from 1, no ids or titles.
    static func moveNote(from: Int, to: Int) -> String { "lesson sort: moved \(from + 1) → \(to + 1)" }
    /// D17: the watch line for a lesson step in the overlay.
    static func stepNote(from: Int, to: Int) -> String { "lesson sort: preview \(from + 1) → \(to + 1)" }

    // MARK: - Load

    /// D19: the loaded order becomes the starting and the working order; an open preview keeps its lesson.
    func load() async -> LoadOutcome {
        guard !isClosed, !isLoaded, !isLoading, !isSaving else { return .ignored }
        isLoading = true
        defer { isLoading = false }
        do {
            let loaded = try await ops.load(programId).sorted { $0.position < $1.position }
            guard !isClosed else { return .ignored }
            lessons = loaded
            startingIds = loaded.map(\.id)
            isLoaded = true
            settlePreview()
            return .loaded
        } catch {
            if GroupActions.isCancellation(error) { return .cancelled }
            if AuthStatusPolicy.shouldSignOut(after: error) { return .signOut }
            lastError = error
            if (error as? APIHTTPError)?.status == 404 {
                closePreview()
                return .gone
            }
            return .failed
        }
    }

    // MARK: - Save

    /// D10, D12: sends every lesson id in the working order. A failure keeps the order.
    func save() async -> SaveOutcome {
        guard saveEnabled else { return .ignored }
        isSaving = true
        defer { isSaving = false }
        do {
            try await ops.reorder(programId, lessons.map(\.id))
            startingIds = lessons.map(\.id)
            return .saved
        } catch {
            if GroupActions.isCancellation(error) { return .cancelled }
            if AuthStatusPolicy.shouldSignOut(after: error) { return .signOut }
            lastError = error
            let status = (error as? APIHTTPError)?.status
            return status == 400 || status == 404 ? .changedElsewhere : .failed
        }
    }

    // MARK: - Leaving

    /// The leader left: a banner's Retry after Discard loads and saves nothing (D13).
    func close() { isClosed = true }

    // MARK: - The preview overlay (D7-D9, D20)

    /// A lesson's activities as the overlay's pages, in `position` order.
    static func pages(of lesson: Lesson) -> [ActivitySummary] {
        lesson.activities.sorted { $0.position < $1.position }
    }

    /// The showing lesson's place in the working order, nil when closed.
    var previewIndex: Int? {
        previewLessonId.flatMap { id in lessons.firstIndex { $0.id == id } }
    }

    /// The lessons the overlay keeps pictures for: showing, next, previous. Empty when closed.
    var previewWindow: [Lesson] {
        guard let index = previewIndex else { return [] }
        return [index, index + 1, index - 1].filter(lessons.indices.contains).map { lessons[$0] }
    }

    /// Opens the overlay on the lesson at place `index`, at its first page. Works before the load lands.
    @discardableResult
    func openPreview(at index: Int) -> Bool {
        guard !isSaving, !isClosed, lessons.indices.contains(index) else { return false }
        previewLessonId = lessons[index].id
        previewPage = 0
        return true
    }

    func closePreview() {
        previewLessonId = nil
        previewPage = 0
    }

    /// Shows page `page` of the showing lesson, clamped to its pages (0 for an empty lesson).
    func showPage(_ page: Int) {
        previewPage = clampedPage(page)
    }

    /// Steps to the previous (-1) or next (1) lesson in the working order, at its first page. Nothing past either end.
    @discardableResult
    func stepLesson(by delta: Int) -> Bool {
        guard abs(delta) == 1, let index = previewIndex, lessons.indices.contains(index + delta) else { return false }
        previewLessonId = lessons[index + delta].id
        previewPage = 0
        return true
    }

    private func clampedPage(_ page: Int) -> Int {
        guard let index = previewIndex else { return 0 }
        return max(0, min(page, Self.pages(of: lessons[index]).count - 1))
    }

    /// D8, D19: a load under the overlay keeps the same lesson, its page clamped; a lesson that is gone closes it.
    private func settlePreview() {
        guard previewLessonId != nil else { return }
        if previewIndex == nil { closePreview() } else { previewPage = clampedPage(previewPage) }
    }
}
