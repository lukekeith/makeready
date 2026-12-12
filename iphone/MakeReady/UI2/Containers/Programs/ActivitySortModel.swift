//
//  ActivitySortModel.swift
//  MakeReady
//
//  activity-sort: the working order of a lesson's activities and what a load, a save and a back
//  mean (D6, D9-D12, D19, D20). The screen reports drops and taps; this decides what they do.
//  Pure over injected ops, so every rule is tested without a screen.
//

import Foundation
import Observation

@MainActor
@Observable
final class ActivitySortModel {

    /// The draft operations, injectable for tests.
    struct Ops {
        /// The lesson's draft activities in order (the draft is loaded first).
        var draftActivities: @MainActor (_ lessonId: String) async throws -> [ContentActivity]
        /// `PATCH /api/lesson-versions/:id/activities/order` — the exact set, in order.
        var reorder: @MainActor (_ versionId: String, _ ids: [String]) async throws -> Void

        static var live: Ops {
            let live = ActivitySlideMenu.Ops.live
            return Ops(draftActivities: live.draftActivities, reorder: live.reorder)
        }
    }

    enum LoadOutcome: Equatable { case loaded, cancelled, signOut, gone, failed, ignored }
    enum SaveOutcome: Equatable { case saved, cancelled, signOut, changedElsewhere, failed, ignored }
    enum BackAction: Equatable { case pop, confirmDiscard, ignore }

    let lessonId: String
    /// The rows the model was made with, unchanged.
    let openingRows: [ActivitySummary]
    /// The working order.
    private(set) var rows: [ActivitySummary]
    private(set) var isLoaded = false
    private(set) var isSaving = false
    /// The error behind a `gone`, `failed` or `changedElsewhere` outcome.
    private(set) var lastError: Error?

    @ObservationIgnored private let ops: Ops
    @ObservationIgnored private var startingKeys: [String]
    @ObservationIgnored private var versionId: String?
    /// lesson-cover D3: the cover is hidden from the rows and sent first on save.
    @ObservationIgnored private var coverId: String?
    @ObservationIgnored private var isLoading = false
    @ObservationIgnored private var isClosed = false

    init(lessonId: String, rows: [ActivitySummary], ops: Ops = .live) {
        self.lessonId = lessonId
        self.openingRows = rows
        let ordered = rows.sorted { $0.position < $1.position }
        self.rows = ordered
        self.startingKeys = ordered.map(\.activityKey)
        self.ops = ops
    }

    // MARK: - State the screen reads

    /// D6, D20: the order differs from the starting order, compared by `activityKey`.
    var hasChanges: Bool { rows.map(\.activityKey) != startingKeys }
    var dragEnabled: Bool { isLoaded && !isSaving && !isClosed }
    var saveEnabled: Bool { dragEnabled && hasChanges }

    /// D11: nothing while saving, a confirm with changes, else pop.
    var backAction: BackAction {
        if isSaving { return .ignore }
        return hasChanges ? .confirmDiscard : .pop
    }
    var blocksBack: Bool { backAction != .pop }

    // MARK: - Moving

    /// Moves the row at `from` to index `to`. Refused while loading or saving, out of range, or onto itself.
    @discardableResult
    func move(from: Int, to: Int) -> Bool {
        guard dragEnabled, from != to, rows.indices.contains(from), rows.indices.contains(to) else { return false }
        rows.insert(rows.remove(at: from), at: to)
        return true
    }

    /// D16: the watch line for a drop, positions counted from 1, no ids or titles.
    static func moveNote(from: Int, to: Int) -> String { "sort: moved \(from + 1) → \(to + 1)" }

    // MARK: - Load

    /// D12, D19: the draft's order becomes the starting and the working order.
    func load() async -> LoadOutcome {
        guard !isClosed, !isLoaded, !isLoading, !isSaving else { return .ignored }
        isLoading = true
        defer { isLoading = false }
        do {
            let draft = try await ops.draftActivities(lessonId)
            let all = ActivitiesEditorMapper.slideSummaries(draft)
            coverId = all.first { $0.kind == "cover" }?.id
            let loaded = all.filter { $0.kind != "cover" }
            rows = loaded
            startingKeys = loaded.map(\.activityKey)
            versionId = draft.first?.lessonVersionId
            isLoaded = true
            return .loaded
        } catch {
            if GroupActions.isCancellation(error) { return .cancelled }
            if AuthStatusPolicy.shouldSignOut(after: error) { return .signOut }
            lastError = error
            return (error as? APIHTTPError)?.status == 404 ? .gone : .failed
        }
    }

    // MARK: - Save

    /// D9, D10: sends every draft activity id in the working order. A failure keeps the order.
    func save() async -> SaveOutcome {
        guard saveEnabled, let versionId else { return .ignored }
        isSaving = true
        defer { isSaving = false }
        do {
            try await ops.reorder(versionId, ActivityOrder.coverFirst(rows.map(\.id) + [coverId].compactMap { $0 }, coverId: coverId))
            startingKeys = rows.map(\.activityKey)
            return .saved
        } catch {
            if GroupActions.isCancellation(error) { return .cancelled }
            if AuthStatusPolicy.shouldSignOut(after: error) { return .signOut }
            lastError = error
            return Self.isChangedElsewhere(error) ? .changedElsewhere : .failed
        }
    }

    /// D10: the draft changed or went away, so the same request can never succeed.
    private static func isChangedElsewhere(_ error: Error) -> Bool {
        if let actionError = error as? ActivityActionsError {
            return actionError == .notDraft || actionError == .gone || actionError == .locked
        }
        if let http = error as? APIHTTPError { return http.status == 400 || http.status == 404 }
        return false
    }

    // MARK: - Leaving

    /// The leader left: a banner's Retry after Discard loads and saves nothing (D11).
    func close() { isClosed = true }
}
