import SwiftUI
import XCTest
@testable import MakeReady

/// text-activity Task 25 (D16, D46; the Idle Done per the owner, 2026-11-08): the editor's save, conflict retry and back-out.
@MainActor
final class ActivitiesEditorContainerTests: XCTestCase {
    /// theme-backgrounds D22: only text, Bible and the cover take a background image.
    func testOnlyTextBibleAndCoverTakeABackgroundImage() {
        typealias C = ActivitiesEditorContainer.Model.CanvasContent
        XCTAssertTrue(ActivitiesEditorContainer.offersBackgroundImage(canvasContent: .activity))   // text, bible
        XCTAssertTrue(ActivitiesEditorContainer.offersBackgroundImage(canvasContent: .cover))
        for c: C in [.poll, .write, .youtube, .readOnly, .videoRecorder, .videoPending, .typeGrid] {   // poll, write, youtube, video
            XCTAssertFalse(ActivitiesEditorContainer.offersBackgroundImage(canvasContent: c), "\(c)")
        }
    }


    func testNotDraftRefetchesRemapsAndRePutsOnce() async {
        let actions = ScriptedActivityActions(save: [.failure(.notDraft), .success], draft: .withActivity(id: "a2", key: "k1"))
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1", actions: actions)
        model.enterEdit(at: .zero)
        model.tapEmpty(at: CGPoint(x: 220, y: 400)); model.edit(.init(index: 0, text: "Hello"))
        await model.done()
        XCTAssertEqual(actions.savedIds, ["a1", "a2"]); XCTAssertNil(model.saveError)
    }

    /// D46: another leader's no-change publish deleted the draft, so the PUT is a 404; it remaps the same way.
    func testGoneActivityRefetchesRemapsAndRePutsOnce() async {
        let actions = ScriptedActivityActions(save: [.failure(.gone), .success], draft: .withActivity(id: "a2", key: "k1"))
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1", actions: actions)
        model.enterEdit(at: .zero)
        model.tapEmpty(at: CGPoint(x: 220, y: 400)); model.edit(.init(index: 0, text: "Hello"))
        await model.done()
        XCTAssertEqual(actions.savedIds, ["a1", "a2"]); XCTAssertNil(model.saveError)
        XCTAssertEqual(model.activityId, "a2")
    }


    func testSecondFailureShowsRetryAndDiscard() async {
        let actions = ScriptedActivityActions(save: [.failure(.notDraft), .failure(.notDraft)], draft: .withActivity(id: "a2", key: "k1"))
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1", actions: actions)
        model.enterEdit(at: .zero)
        model.tapEmpty(at: CGPoint(x: 220, y: 400)); model.edit(.init(index: 0, text: "Hello"))
        await model.done()
        XCTAssertEqual(model.saveError?.message, "Couldn't save activity")
        XCTAssertEqual(model.saveError?.options, ["Retry", "Discard changes"])
    }

    /// D16 (superseded round 5): an untouched new activity is kept on back — never auto-deleted.
    func testBackingOutOfAnUntouchedActivityKeepsIt() async {
        let actions = ScriptedActivityActions()
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1", document: ActivityNewContainer.textDocument(title: "Text"), actions: actions)
        await model.back()
        XCTAssertEqual(actions.deletedIds, [])
        XCTAssertEqual(actions.savedIds, [])
    }

    /// D16: an activity with an object is kept on back; its unsaved change is saved first, then the page pops.
    func testBackingOutOfAnEditedActivitySavesAndKeepsIt() async {
        let actions = ScriptedActivityActions(save: [.success])
        let nav = RecordingEditorNavigator()
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1", document: ActivityNewContainer.textDocument(title: "Text"), actions: actions)
        model.navigator = nav
        model.enterEdit(at: .zero)
        model.tapEmpty(at: CGPoint(x: 220, y: 400))
        model.edit(.init(index: 0, text: "Hello"))
        await model.done()
        await model.back()
        XCTAssertEqual(actions.deletedIds, [])
        XCTAssertEqual(actions.savedIds, ["a1"])
        XCTAssertEqual(nav.pops, 1)
    }

    /// The edit buffer: Done drops a new object left empty, Cancel restores the document from before the edit.
    func testCancelRestoresAndDoneDropsAnEmptyNewObject() async {
        let actions = ScriptedActivityActions(save: [.success])
        let starter = ActivityNewContainer.textDocument(title: "Text")
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1", document: starter, actions: actions)
        model.enterEdit(at: .zero)
        model.tapEmpty(at: CGPoint(x: 220, y: 400))
        model.edit(.init(index: 0, text: "Hello"))
        await model.cancel()
        XCTAssertEqual(model.document, starter)
        XCTAssertEqual(model.editingIndex, -1)
        model.tapEmpty(at: CGPoint(x: 220, y: 400))
        await model.done()
        XCTAssertEqual(actions.savedDocuments, [starter])
        XCTAssertEqual(actions.savedTitles, [nil], "a text page never sends a title (activity-preview-edit D34)")
    }

    /// D46: Discard changes puts back the last saved document and clears the error.
    func testDiscardRestoresTheSavedDocument() async {
        let actions = ScriptedActivityActions(save: [.failure(.other)])
        let starter = ActivityNewContainer.textDocument(title: "Text")
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1", document: starter, actions: actions)
        model.enterEdit(at: .zero)
        model.tapEmpty(at: CGPoint(x: 220, y: 400))
        model.edit(.init(index: 0, text: "Hello"))
        await model.done()
        XCTAssertNotNil(model.saveError)
        model.discard()
        XCTAssertNil(model.saveError)
        XCTAssertEqual(model.document, starter)
    }

    /// Owner 2026-12-12 (supersedes 2026-12-10): on a page in Edit, header Done ends Edit — saved, back to Preview —
    /// and stays in the editor; only in Preview does Done (with a change to save) save and leave (2026-11-08).
    func testDoneInEditReturnsToPreviewAndStaysThenPreviewDoneLeaves() async {
        let actions = ScriptedActivityActions(save: [.success, .success, .success])
        let nav = RecordingEditorNavigator()
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1", actions: actions)
        model.navigator = nav
        model.enterEdit(at: .zero)
        model.tapEmpty(at: CGPoint(x: 220, y: 400)); model.edit(.init(index: 0, text: "Hello"))
        await model.done()                                  // ends the text edit, saves
        XCTAssertEqual(nav.pops, 0); XCTAssertEqual(model.pageMode, .edit)
        model.changeBackground(.colour("#FF0000"))
        await model.done()                                  // Edit: saves, back to Preview, stays
        XCTAssertEqual(actions.savedIds, ["a1", "a1"])
        XCTAssertEqual(model.pageMode, .preview); XCTAssertEqual(nav.pops, 0)
        await model.done()                                  // Preview, nothing to save: stays
        XCTAssertEqual(nav.pops, 0)
    }

    /// editor-cancel-save (owner 2026-12-14): the header reads "Save" once the page differs from how Edit found it —
    /// a box nobody has typed in is not a change — and "Done" again outside Edit.
    func testEditChangedFollowsThePageSinceEditBegan() async {
        let actions = ScriptedActivityActions()
        let model = starterModel(actions)
        XCTAssertFalse(model.editChanged)
        model.enterEdit(at: .zero)
        XCTAssertFalse(model.editChanged, "entering Edit changes nothing")
        model.tapEmpty(at: CGPoint(x: 220, y: 400))
        XCTAssertFalse(model.editChanged, "an empty new box is not a change")
        model.edit(.init(index: 0, text: "Hello"))
        XCTAssertTrue(model.editChanged)
        await model.tapOff()                                // saved — still a change since Edit began
        XCTAssertTrue(model.editChanged)
        await model.done()                                  // Edit ends
        XCTAssertEqual(model.pageMode, .preview); XCTAssertFalse(model.editChanged)
    }

    /// editor-cancel-save: Cancel in Edit puts the page back as it was when Edit began, changes already saved
    /// included, returns to Preview and stays in the editor.
    func testCancelInEditRestoresThePageAndReturnsToPreview() async {
        let actions = ScriptedActivityActions()
        let nav = RecordingEditorNavigator()
        let model = starterModel(actions)
        let starter = model.document                        // the starter's gradient is random: take this model's own
        model.navigator = nav
        model.enterEdit(at: .zero)
        model.tapEmpty(at: CGPoint(x: 220, y: 400)); model.edit(.init(index: 0, text: "Hello"))
        await model.tapOff()                                // saved 1: the text
        model.changeBackground(.colour("#FF0000"))
        await model.cancel()                                // saved 2: the page as Edit found it
        XCTAssertEqual(model.document, starter)
        XCTAssertEqual(model.pageMode, .preview); XCTAssertEqual(nav.pops, 0)
        XCTAssertEqual(actions.savedDocuments.last, starter)
        XCTAssertFalse(model.editChanged)
    }

    /// editor-cancel-save: Cancel with nothing changed just leaves Edit — no save.
    func testCancelInEditWithNoChangesOnlyLeavesEdit() async {
        let actions = ScriptedActivityActions()
        let model = starterModel(actions)
        model.enterEdit(at: .zero)
        if model.editingIndex >= 0 { await model.cancel() }   // an empty page opens a box: the first Cancel closes it
        await model.cancel()
        XCTAssertEqual(model.pageMode, .preview)
        XCTAssertTrue(actions.savedDocuments.isEmpty)
    }

    /// The Idle Done with nothing to save does nothing; a failed save stays on the page.
    func testIdleDoneWithNothingToSaveOrAFailedSaveStays() async {
        let actions = ScriptedActivityActions(save: [.failure(.other)])
        let nav = RecordingEditorNavigator()
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1", actions: actions)
        model.navigator = nav
        await model.done()
        XCTAssertEqual(actions.savedIds, []); XCTAssertEqual(nav.pops, 0)
        model.changeBackground(.colour("#FF0000"))
        await model.done()
        XCTAssertNotNil(model.saveError); XCTAssertEqual(nav.pops, 0)
    }

    // MARK: - calendar-lesson-edit D16: an editor pinned to one version

    /// A Model on a1/k1, lesson l1, pinned to `version`, with a silent log.
    private func pinned(_ actions: ScriptedActivityActions, version: String) -> ActivitiesEditorContainer.Model {
        ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1", lessonId: "l1", lessonVersionId: version,
                                        pinnedVersionId: version, actions: actions, log: { _, _ in })
    }

    func testAPinnedPublishedVersionOpensFromTheStore() {
        let model = ActivitiesEditorContainer.Model.resolving(activityId: "a1", pinnedVersionId: "v1", app: appWithActivityOutsideADraft())
        XCTAssertEqual(model.phase, .ready)
        XCTAssertEqual([model.activityId, model.lessonVersionId, model.lessonId], ["a1", "v1", "l1"])
        XCTAssertEqual(ActivitiesEditorContainer.Model.resolving(activityId: "a1", app: appWithActivityOutsideADraft()).phase, .loading)
    }

    func testAPinnedLoadReadsItsVersionAndNeverTheDraft() async {
        let actions = ScriptedActivityActions(draft: .withActivity(id: "a2", key: "k1"))
        let model = ActivitiesEditorContainer.Model(activityId: "a2", activityKey: "", phase: .loading, pinnedVersionId: "v2", actions: actions, log: { _, _ in })
        await model.load(app: AppState())
        XCTAssertEqual(model.phase, .ready); XCTAssertEqual(model.lessonVersionId, "v2")
        XCTAssertEqual(actions.versionReloads, ["v2"]); XCTAssertEqual(actions.reloads, 0)
    }

    func testAPinnedSaveRetriesOnItsOwnVersion() async {
        let actions = ScriptedActivityActions(save: [.failure(.notDraft), .success], draft: .withActivity(id: "a1", key: "k1"))
        let model = pinned(actions, version: "v2")
        model.changeBackground(.colour("#FF0000")); await model.done()
        XCTAssertEqual(actions.savedIds, ["a1", "a1"]); XCTAssertNil(model.saveError)
        XCTAssertEqual(actions.versionReloads, ["v2"]); XCTAssertEqual(actions.reloads, 0)
    }

    func testALockedSaveShowsTheAlertAtOnce() async {
        let actions = ScriptedActivityActions(save: [.failure(.locked)])
        let model = pinned(actions, version: "v2")
        model.changeBackground(.colour("#FF0000")); await model.done()
        XCTAssertEqual(model.saveError?.message, "Couldn't save activity")
        XCTAssertEqual(actions.savedIds, ["a1"]); XCTAssertEqual(actions.versionReloads, []); XCTAssertEqual(actions.reloads, 0)
    }

    func testAPinnedDeleteRetryAndStillStayOnTheirVersion() async {
        let app = appWithDraft([videoActivity("a", key: "k-a", version: "ver1")])
        app.lessonVersions.upsert(LessonVersion(id: "ver9", lessonId: "l1", enrollmentId: nil, number: 9, status: .draft, title: nil, estimatedSeconds: nil, publishedAt: nil))
        let actions = ScriptedActivityActions(deleteSteps: [.failure(.gone)], draft: [])
        let model = videoEditor(app: app, actions: actions, at: "a", pin: "ver1")
        model.readDeleteEverywhere = { _ in .allowed }; model.readVersionStatus = { _ in .published }
        model.waitForVideo = { _ in true }
        await model.followMissingStill(app: app)
        await model.openDeleteConfirm(app: app); await model.removeVideo(everywhere: false, app: app)
        XCTAssertEqual(actions.versionReloads, ["ver1", "ver1"]); XCTAssertEqual(actions.reloads, 0)
        XCTAssertEqual(model.lessonVersionId, "ver1")
    }

    func testThePinnedGridCreatesInItsVersion() async throws {
        XCTAssertEqual(pinned(ScriptedActivityActions(), version: "v2").newActivityActions.pinnedVersionId, "v2")
        XCTAssertNil(ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1").newActivityActions.pinnedVersionId)
    }

    // MARK: - Load

    /// An activity opened outside a loaded draft: its lesson is known, its draft is not.
    private func appWithActivityOutsideADraft() -> AppState {
        let app = AppState()
        app.lessonVersions.upsert(LessonVersion(id: "v1", lessonId: "l1", enrollmentId: nil, number: 1, status: .published,
                                                title: nil, estimatedSeconds: nil, publishedAt: nil))
        app.activities.upsert(ContentActivity(id: "a1", lessonVersionId: "v1", activityKey: "k1", position: 0, kind: "text",
                                              title: "Text", document: ActivityNewContainer.textDocument(title: "Text"),
                                              estimatedSeconds: nil))
        return app
    }

    func testLoadTakesTheDraftActivityWithTheSameKey() async {
        let actions = ScriptedActivityActions(draft: .withActivity(id: "a2", key: "k1"))
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "", phase: .loading, actions: actions,
                                                    log: { _, _ in })
        await model.load(app: appWithActivityOutsideADraft())
        XCTAssertEqual(model.phase, .ready)
        XCTAssertEqual(model.activityId, "a2")
        XCTAssertEqual(model.lessonVersionId, "v2")
    }

    /// A failed load shows the screen's Load-failed state, then back pops (nothing is deleted or saved).
    func testFailedLoadShowsLoadFailedAndBackPops() async {
        let actions = ScriptedActivityActions(reloadFails: true)
        let nav = RecordingEditorNavigator()
        var logged: [String] = []
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "", phase: .loading, actions: actions,
                                                    log: { _, context in logged.append(context) })
        model.navigator = nav
        await model.load(app: appWithActivityOutsideADraft())
        XCTAssertEqual(model.phase, .failed)
        XCTAssertEqual(logged, [ActivitiesEditorContainer.loadContext])
        XCTAssertTrue(ActivitiesEditorContainer.screenState(model, app: AppState()).loadFailed)
        await model.back()
        XCTAssertEqual(nav.pops, 1)
        XCTAssertEqual(actions.deletedIds, [])
        XCTAssertEqual(actions.savedIds, [])
    }

    /// Fix E1 (agent walk round 1): Add → Text on a lesson whose draft was never loaded — the created activity
    /// names a version that isn't in state, and only the program read's `draftVersionId` ties it to its lesson.
    func testLoadFindsTheLessonOfANewActivityFromTheLessonsDraftId() async {
        let app = AppState()
        var lesson = Lesson(id: "l1", studyProgramId: nil, position: 1)
        lesson.draftVersionId = "v2"
        app.lessons.upsert(lesson)
        app.activities.upsert(ContentActivity(id: "a2", lessonVersionId: "v2", activityKey: "k1", position: 0, kind: "text",
                                              title: "Text", document: ActivityNewContainer.textDocument(title: "Text"),
                                              estimatedSeconds: nil))
        let actions = ScriptedActivityActions(draft: .withActivity(id: "a2", key: "k1"))
        let model = ActivitiesEditorContainer.Model(activityId: "a2", activityKey: "", phase: .loading, actions: actions,
                                                    log: { _, _ in })
        await model.load(app: app)
        XCTAssertEqual(model.phase, .ready)
        XCTAssertEqual(model.lessonId, "l1")
        XCTAssertEqual(model.activityId, "a2")
    }

    func testLoadFailsWhenTheLessonIsUnknown() async {
        let actions = ScriptedActivityActions(draft: .withActivity(id: "a2", key: "k1"))
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "", phase: .loading, actions: actions,
                                                    log: { _, _ in })
        await model.load(app: AppState())
        XCTAssertEqual(model.phase, .failed)
    }

    func testLoadFailsOnADocumentTheEditorCannotEdit() async {
        let row = ContentActivity(id: "a2", lessonVersionId: "v2", activityKey: "k1", position: 0, kind: "video", title: "Video",
                                  document: ActivityDocument(raw: .object([:])), estimatedSeconds: nil)
        let actions = ScriptedActivityActions(draft: [row])
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "", phase: .loading, actions: actions,
                                                    log: { _, _ in })
        await model.load(app: appWithActivityOutsideADraft())
        XCTAssertEqual(model.phase, .failed)
    }

    // MARK: - text-activity-v2: tap-off, tap-another and the save moments (D10, D19, D20)

    private func starterModel(_ actions: ScriptedActivityActions) -> ActivitiesEditorContainer.Model {
        ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1",
                                        document: ActivityNewContainer.textDocument(title: "Text"), actions: actions)
    }

    func testTapOffWhileEditingCommitsAndSavesOnce() async {
        let actions = ScriptedActivityActions()
        let model = starterModel(actions)
        model.enterEdit(at: .zero)
        model.tapEmpty(at: CGPoint(x: 220, y: 400)); model.edit(.init(index: 0, text: "Hello"))
        await model.tapOff()
        XCTAssertEqual(model.editingIndex, -1)
        XCTAssertEqual(actions.savedDocuments.count, 1)
        XCTAssertEqual(ActivitiesEditorMapper.text(at: 0, in: actions.savedDocuments[0]), "Hello")
    }

    func testTapOffOnAnAddedEmptyObjectDropsIt() async {
        let actions = ScriptedActivityActions()
        let model = starterModel(actions)
        model.enterEdit(at: .zero)
        model.tapEmpty(at: CGPoint(x: 220, y: 400))
        await model.tapOff()
        XCTAssertTrue(ActivitiesEditorMapper.rawObjects(model.document).isEmpty)
        XCTAssertEqual(actions.savedDocuments.count, 1)
    }

    func testTapOffInIdleDoesNothing() async {
        let actions = ScriptedActivityActions()
        let model = starterModel(actions)
        await model.tapOff()
        XCTAssertTrue(actions.savedIds.isEmpty)
    }

    func testTappingAnotherObjectCommitsThenEditsIt() async {
        let actions = ScriptedActivityActions()
        let model = starterModel(actions)
        model.enterEdit(at: .zero)
        model.tapEmpty(at: CGPoint(x: 220, y: 300)); model.edit(.init(index: 0, text: "One"))
        await model.tapOff()
        model.tapEmpty(at: CGPoint(x: 220, y: 600)); model.edit(.init(index: 1, text: "Two"))
        await model.tapObject(0)
        XCTAssertEqual(model.editingIndex, 0)
        XCTAssertEqual(actions.savedDocuments.count, 2)
        XCTAssertEqual(ActivitiesEditorMapper.text(at: 1, in: actions.savedDocuments[1]), "Two")
    }

    func testCancelRestoresOnlyTheObjectAndSavesPageEdits() async {
        let actions = ScriptedActivityActions()
        let model = starterModel(actions)
        model.enterEdit(at: .zero)
        model.tapEmpty(at: CGPoint(x: 220, y: 400)); model.edit(.init(index: 0, text: "Original"))
        await model.tapOff()                                            // saved 1
        await model.tapObject(0); model.edit(.init(index: 0, text: "Changed"))
        model.changeActions([.init(id: "x1", kind: .write, label: "Go", placement: .inline, value: "", body: "")])
        await model.cancel()                                            // saved 2: the action, not the text
        XCTAssertEqual(ActivitiesEditorMapper.text(at: 0, in: model.document), "Original")
        XCTAssertEqual(actions.savedDocuments.count, 2)
        XCTAssertEqual(actions.savedDocuments[1].actions.map(\.label), ["Go"])
        XCTAssertEqual(ActivitiesEditorMapper.text(at: 0, in: actions.savedDocuments[1]), "Original")
    }

    func testActionEditsSaveWhenTheRailClosesAndEmptyOnesDrop() async {
        let actions = ScriptedActivityActions()
        let model = starterModel(actions)
        model.changeActions([.init(id: "x1", kind: .write, label: "Go", placement: .inline, value: "", body: ""),
                             .init(id: "x2", kind: .write, label: "", placement: .inline, value: "", body: "")])
        XCTAssertTrue(actions.savedIds.isEmpty)
        await model.closePageRails()
        XCTAssertEqual(actions.savedDocuments.count, 1)
        XCTAssertEqual(actions.savedDocuments[0].actions.map(\.label), ["Go"])
    }

    /// activity-preview-edit D31: a rail's save that waited its turn leaves out what was begun meanwhile — a text just
    /// added and an action with no label yet — and both stay on the page.
    func testARailsWaitingSaveLeavesOutWhatWasJustBegun() async {
        let actions = ScriptedActivityActions(saveDelayNanoseconds: 50_000_000)
        let model = starterModel(actions)
        model.changeBackground(.colour("#445566"))
        let earlier = Task { await model.closePageRails() }
        while actions.savedIds.isEmpty { await Task.yield() }
        model.changeBackground(.colour("#112233"))
        let close = Task { await model.closePageRails() }
        for _ in 0..<20 { await Task.yield() }
        model.enterEdit(at: CGPoint(x: 220, y: 400))
        model.changeActions([.init(id: "x1", kind: .write, label: "", placement: .inline, value: "", body: "")])
        await earlier.value; await close.value
        XCTAssertEqual(actions.savedDocuments.map(\.background.color), ["#445566", "#112233"])
        XCTAssertEqual(actions.savedDocuments[1].textObjects.count, 0)
        XCTAssertEqual(actions.savedDocuments[1].actions.count, 0)
        XCTAssertEqual([model.document.textObjects.count, model.document.actions.count, model.editingIndex], [1, 1, 0])
    }

    // MARK: - text-activity-v2: the Background rail (D13, D14, D18, D22)

    func testBackgroundCommandsPatchLiveAndSaveOnRailClose() async {
        let actions = ScriptedActivityActions()
        let model = starterModel(actions)
        model.random = AnyRandomNumberGenerator(SeededRandom(seed: 21))
        let before = model.document.background.gradient
        model.changeBackground(.shuffle)
        XCTAssertNotEqual(model.document.background.gradient, before)
        model.changeBackground(.palette(3))
        XCTAssertEqual(model.document.background.gradient?.base, ActivityBackgroundPalettes.darkest(ActivityBackgroundPalettes.all[3]))
        model.changeBackground(.colour("#112233"))
        XCTAssertEqual(ActivitiesEditorMapper.backgroundOption(of: model.document), .colour)
        model.changeBackground(.gradient)
        XCTAssertEqual(ActivitiesEditorMapper.backgroundOption(of: model.document), .gradient)
        XCTAssertTrue(actions.savedIds.isEmpty)
        await model.closePageRails()
        XCTAssertEqual(actions.savedIds.count, 1)
    }

    func testMoreImagesPushesTheChooserOnceAndTheOldCommandsAreNoOps() {
        let model = starterModel(ScriptedActivityActions())
        let nav = RecordingEditorNavigator()
        model.navigator = nav
        model.changeBackground(.moreImages)
        XCTAssertEqual(nav.pushed, [.chooseActivityBackground(activityId: "a1")])
        let before = model.document
        model.changeBackground(.image("m9"), app: AppState())
        model.changeBackground(.photoLibrary)
        model.changeBackground(.loadMoreImages)
        XCTAssertEqual(model.document, before)
        XCTAssertEqual(nav.pushed.count, 1)
    }

    func testImageWithNoImageOpensTheChooserAndWithOneDoesNot() {
        let model = starterModel(ScriptedActivityActions())
        let nav = RecordingEditorNavigator()
        model.navigator = nav
        model.selectImageOption()
        XCTAssertEqual(nav.pushed, [.chooseActivityBackground(activityId: "a1")])
        let mailbox = ActivityBackgroundPick()
        mailbox.deliver(mediaId: "m1", for: model.activityId)
        model.takeBackgroundPick(mailbox)
        model.selectImageOption()
        XCTAssertEqual(nav.pushed.count, 1)
    }

    func testImageOptionDoesNotOpenTheChooserWhileAPhotoUploads() async {
        let model = starterModel(ScriptedActivityActions())
        let nav = RecordingEditorNavigator()
        model.navigator = nav
        await model.uploadBackgroundPhoto(loading: { model.selectImageOption(); return Data("not an image".utf8) })
        XCTAssertTrue(nav.pushed.isEmpty)
    }

    /// editor-thumb-and-bar: with Image selected and an image set, the cover's Background panel shows the image's
    /// thumbnail beside the Image option (no Change image button); Colour or Gradient shows none; Image with no image
    /// keeps D12's Choose image.
    func testTheImageOptionShowsAThumbnailOnlyWhenImageIsSelectedWithAnImage() {
        typealias Container = ActivitiesEditorContainer
        XCTAssertEqual(Container.imageControl(option: "image", hasImage: true, uploading: false), .thumbnail(uploading: false))
        XCTAssertEqual(Container.imageControl(option: "image", hasImage: true, uploading: true), .thumbnail(uploading: true))
        XCTAssertEqual(Container.imageControl(option: "colour", hasImage: true, uploading: false), .none)
        XCTAssertEqual(Container.imageControl(option: "gradient", hasImage: true, uploading: false), .none)
        XCTAssertEqual(Container.imageControl(option: "colour", hasImage: false, uploading: false), .none)
        XCTAssertEqual(Container.imageControl(option: "image", hasImage: false, uploading: false),
                       .choose(label: "Choose image", enabled: true))
        XCTAssertEqual(Container.imageControl(option: "image", hasImage: false, uploading: true),
                       .choose(label: "Uploading…", enabled: false))
    }

    /// editor-thumb-and-bar: tapping the thumbnail opens the chooser (what Change image did); never while uploading.
    func testTappingTheImageThumbnailOpensTheChooserButNotWhileAPhotoUploads() async {
        let model = starterModel(ScriptedActivityActions())
        let nav = RecordingEditorNavigator()
        model.navigator = nav
        let mailbox = ActivityBackgroundPick()
        mailbox.deliver(mediaId: "m1", for: model.activityId)
        model.takeBackgroundPick(mailbox)
        model.tapImageThumbnail()
        XCTAssertEqual(nav.pushed, [.chooseActivityBackground(activityId: "a1")])
        await model.uploadBackgroundPhoto(loading: { model.tapImageThumbnail(); return Data("not an image".utf8) })
        XCTAssertEqual(nav.pushed.count, 1)
    }

    // MARK: - text-activity-v2 round 5: one editor view (D26, D27, D28)

    private func appWithLesson(_ docs: [(id: String, kind: String)]) -> AppState {
        let app = AppState()
        for (index, entry) in docs.enumerated() {
            let document = entry.kind == "text" ? ActivityNewContainer.textDocument(title: entry.id)
                : ActivityDocument(raw: .object(["schemaVersion": .number(1), "kind": .string(entry.kind),
                                                 "background": .object(["color": .string("#000000")]),
                                                 "content": .object(["type": .string(entry.kind)])]))
            app.activities.upsert(ContentActivity(id: entry.id, lessonVersionId: "v1", activityKey: "k-\(entry.id)",
                                                  position: index, kind: entry.kind, title: entry.id,
                                                  document: document, estimatedSeconds: nil))
        }
        return app
    }

    func testAChipSwapsTheActivityInPlaceAfterSaving() async {
        let app = appWithLesson([("a1", "text"), ("a2", "text")])
        let actions = ScriptedActivityActions()
        let nav = RecordingEditorNavigator()
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k-a1",
                                                    document: app.activities["a1"]!.document, actions: actions)
        model.navigator = nav
        model.enterEdit(at: .zero)
        model.tapEmpty(at: CGPoint(x: 220, y: 400)); model.edit(.init(index: 0, text: "Hi"))
        await model.selectSlide("a2", app: app)
        XCTAssertEqual(actions.savedIds, ["a1"])                 // the open edit committed and saved first
        XCTAssertEqual(model.activityId, "a2")
        XCTAssertEqual(model.document, app.activities["a2"]!.document)
        XCTAssertEqual(model.editingIndex, -1)
        XCTAssertEqual(model.canvasContent, .activity)
        XCTAssertTrue(nav.pushed.isEmpty)
        XCTAssertEqual(nav.pops, 0)
    }

    func testAKindTheEditorCantEditShowsReadOnly() async {
        let app = appWithLesson([("a1", "text"), ("v1", "video")])
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k-a1",
                                                    document: app.activities["a1"]!.document, actions: ScriptedActivityActions())
        await model.selectSlide("v1", app: app)
        XCTAssertEqual(model.activityId, "v1")
        XCTAssertEqual(model.canvasContent, .readOnly)
    }

    func testPlusShowsTheGridInPlaceAndAChipClosesIt() async {
        let app = appWithLesson([("a1", "text"), ("a2", "text")])
        let nav = RecordingEditorNavigator()
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k-a1",
                                                    document: app.activities["a1"]!.document, actions: ScriptedActivityActions())
        model.navigator = nav
        await model.addActivity()
        XCTAssertEqual(model.canvasContent, .typeGrid)
        await model.selectSlide("a1", app: app)
        XCTAssertEqual(model.canvasContent, .activity)
        XCTAssertEqual(model.activityId, "a1")
        XCTAssertTrue(nav.pushed.isEmpty)
    }

    func testPickingTextCreatesItAndOpensItInPlace() async {
        let app = appWithLesson([("a1", "text")])
        var createdKinds: [String] = []
        let newActions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "v1" },
            create: { version, kind, title, document in
                createdKinds.append(kind)
                app.activities.upsert(ContentActivity(id: "n1", lessonVersionId: version, activityKey: "k-n1", position: 1,
                                                      kind: kind, title: title, document: document, estimatedSeconds: nil))
                return "n1"
            })
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k-a1",
                                                    document: app.activities["a1"]!.document,
                                                    actions: ScriptedActivityActions(), newActivityActions: newActions)
        await model.addActivity()
        await model.pickType("video")                           // unavailable tile: nothing happens
        XCTAssertTrue(createdKinds.isEmpty)
        await model.pickType("text", app: app)
        XCTAssertEqual(createdKinds, ["text"])
        XCTAssertEqual(model.activityId, "n1")
        XCTAssertEqual(model.canvasContent, .activity)
    }

    /// poll-activity D19f: the in-place grid enables Poll and creates the same empty poll.
    func testPickingPollCreatesItAndOpensItInPlace() async {
        let app = appWithLesson([("a1", "text")])
        var createdKinds: [String] = []
        let newActions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "v1" },
            create: { version, kind, title, document in
                createdKinds.append(kind)
                app.activities.upsert(ContentActivity(id: "p1", lessonVersionId: version, activityKey: "k-p1", position: 1,
                                                      kind: kind, title: title, document: document, estimatedSeconds: nil))
                return "p1"
            })
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k-a1",
                                                    document: app.activities["a1"]!.document,
                                                    actions: ScriptedActivityActions(), newActivityActions: newActions)
        let nav = RecordingEditorNavigator()
        model.navigator = nav
        await model.addActivity()
        await model.pickType("poll", app: app)
        XCTAssertEqual(createdKinds, ["poll"])
        XCTAssertEqual(model.activityId, "p1")
        XCTAssertEqual(model.pendingType, "")
        // Owner 2026-12-03: a new poll opens straight in `poll-editor`.
        XCTAssertEqual(nav.pushed, [.pollEditor(activityId: "p1")])
    }

    /// write-activity D4: the in-place grid enables Write, creates the empty write and opens `write-editor`.
    func testGridPickWriteCreatesAndOpensTheEditor() async {
        let app = appWithLesson([("a1", "text")])
        var createdKinds: [String] = []
        let newActions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "v1" },
            create: { version, kind, title, document in
                createdKinds.append(kind)
                app.activities.upsert(ContentActivity(id: "w1", lessonVersionId: version, activityKey: "k-w1", position: 1,
                                                      kind: kind, title: title, document: document, estimatedSeconds: nil))
                return "w1"
            })
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k-a1",
                                                    document: app.activities["a1"]!.document,
                                                    actions: ScriptedActivityActions(), newActivityActions: newActions)
        let nav = RecordingEditorNavigator()
        model.navigator = nav
        await model.addActivity()
        await model.pickType(ActivityTypeGrid.ActivityType.write.rawValue, app: app)
        XCTAssertEqual(createdKinds, ["write"])
        XCTAssertEqual(model.activityId, "w1")
        XCTAssertEqual(model.pendingType, "")
        XCTAssertEqual(nav.pushed, [.writeEditor(activityId: "w1")])
    }

    /// youtube-activity D9: the in-place grid enables YouTube, creates the empty activity and opens `youtube-editor`.
    func testInPlaceGridCreatesAYouTube() async {
        let app = appWithLesson([("a1", "text")])
        var createdKinds: [String] = []
        let newActions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "v1" },
            create: { version, kind, title, document in
                createdKinds.append(kind)
                app.activities.upsert(ContentActivity(id: "y1", lessonVersionId: version, activityKey: "k-y1", position: 1,
                                                      kind: kind, title: title, document: document, estimatedSeconds: nil))
                return "y1"
            })
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k-a1",
                                                    document: app.activities["a1"]!.document,
                                                    actions: ScriptedActivityActions(), newActivityActions: newActions)
        let nav = RecordingEditorNavigator()
        model.navigator = nav
        await model.addActivity()
        await model.pickType(ActivityTypeGrid.ActivityType.youtube.rawValue, app: app)
        XCTAssertEqual(createdKinds, ["youtube"])
        XCTAssertEqual(model.activityId, "y1")
        XCTAssertEqual(model.pendingType, "")
        XCTAssertEqual(nav.pushed, [.youtubeEditor(activityId: "y1")])
    }

    /// write-activity D4: when selecting the created write bails (it never reached the store), the editor is still on the
    /// previous activity — `write-editor` must not open on that one.
    func testGridPickWriteDoesNotOpenTheEditorWhenSelectionBails() async {
        let app = appWithLesson([("a1", "text")])
        let newActions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "v1" },
            create: { _, _, _, _ in "w1" })
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k-a1",
                                                    document: app.activities["a1"]!.document,
                                                    actions: ScriptedActivityActions(), newActivityActions: newActions)
        let nav = RecordingEditorNavigator()
        model.navigator = nav
        await model.addActivity()
        await model.pickType(ActivityTypeGrid.ActivityType.write.rawValue, app: app)
        XCTAssertEqual(model.activityId, "a1")
        XCTAssertEqual(nav.pushed, [])
    }

    /// poll-activity D18/D7: a poll opens as the poll page, and a tap on it pushes `poll-editor` (never an overlay).
    func testPollPageTapPushesThePollEditor() {
        let app = appWithLesson([("a1", "text")])
        let poll = ActivityDocument.poll(.empty, background: "#0E4A4D")
        app.activities.upsert(ContentActivity(id: "p1", lessonVersionId: "v1", activityKey: "k-p1", position: 1,
                                              kind: "poll", title: "Poll", document: poll, estimatedSeconds: nil))
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k-a1",
                                                    document: app.activities["a1"]!.document, actions: ScriptedActivityActions())
        let nav = RecordingEditorNavigator()
        model.navigator = nav
        model.open(app.activities["p1"]!)
        XCTAssertEqual(model.canvasContent, .poll)
        XCTAssertEqual(ActivitiesEditorContainer.screenState(model, app: app).canvasContent, "poll")
        model.openPollEditor()
        XCTAssertEqual(nav.pushed, [.pollEditor(activityId: "p1")])
    }

    // MARK: cover-preview-mode (owner 2026-12-12): the cover opens in Preview and edits like a text page

    private func coverModel(eyebrow: String? = nil, subtitle: String = "John 10",
                            actions: ScriptedActivityActions? = nil) -> (ActivitiesEditorContainer.Model, AppState) {
        let app = appWithLesson([("a1", "text")])
        var raw = ActivityDocument.cover().raw
        raw[path: ["content", "eyebrow", "text"]] = eyebrow.map { .string($0) } ?? .null
        raw[path: ["content", "subtitle", "text"]] = .string(subtitle)
        // A cover is always first (cover-editor-polish D1, D2 read the order).
        app.activities.upsert(ContentActivity(id: "c1", lessonVersionId: "v1", activityKey: "k-c1", position: -1,
                                              kind: "cover", title: "Cover sheet", document: ActivityDocument(raw: raw),
                                              estimatedSeconds: nil))
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k-a1",
                                                    document: app.activities["a1"]!.document, actions: actions ?? ScriptedActivityActions())
        model.open(app.activities["c1"]!)
        return (model, app)
    }

    private func coverContent(_ model: ActivitiesEditorContainer.Model) -> CoverContent? {
        guard case .cover(let content) = model.document.renderable else { return nil }
        return content
    }

    func testACoverOpensInPreview() {
        let (model, app) = coverModel()
        XCTAssertEqual(model.canvasContent, .cover)
        XCTAssertEqual(model.coverPageMode, .preview)
        XCTAssertNil(model.coverEditingSlot)
        XCTAssertNil(model.coverTool)
        XCTAssertEqual(ActivitiesEditorContainer.coverPreviewState(model, app: app)?.mode, .player)
    }

    func testATapOnTheCoverInPreviewEntersEditWithNothingBeingEdited() {
        let (model, app) = coverModel()
        model.enterCoverEdit()
        XCTAssertEqual(model.coverPageMode, .edit)
        XCTAssertNil(ActivitiesEditorContainer.coverState(model, app: app)?.editingSlot)
    }

    /// editor-cancel-save: on the cover, Cancel in Edit undoes the session and returns to Preview.
    func testCancelInCoverEditRestoresTheCoverAndReturnsToPreview() async {
        let (model, _) = coverModel()
        let before = model.document
        model.enterCoverEdit()
        XCTAssertFalse(model.editChanged)
        model.editCover { $0.setSubtitle("Something else") }
        XCTAssertTrue(model.editChanged)
        await model.cancel()
        XCTAssertEqual(model.coverPageMode, .preview)
        XCTAssertEqual(model.document, before)
        XCTAssertFalse(model.editChanged)
    }

    func testATapOnACoverTextInPreviewDoesNotEditIt() async {
        let (model, _) = coverModel()
        await model.tapCoverText(.subtitle)
        XCTAssertNil(model.coverEditingSlot)
        XCTAssertEqual(model.coverPageMode, .preview)
    }

    /// Owner walk 2026-12-13: with a panel open, a tap on a text only closes the panel — it opens no text.
    func testATapOnACoverTextWithAPanelOpenOnlyClosesThePanel() async {
        let (model, _) = coverModel()
        model.enterCoverEdit()
        await model.selectCoverTool(.background)
        XCTAssertEqual(model.coverTool, .background)
        await model.tapCoverText(.subtitle)
        XCTAssertNil(model.coverTool)
        XCTAssertNil(model.coverEditingSlot)
    }

    /// Owner walk 2026-12-13: a tap on the page with a panel open closes it.
    func testATapOnThePageClosesAnOpenPanel() async {
        let (model, _) = coverModel()
        model.enterCoverEdit()
        await model.selectCoverTool(.elements)
        await model.endCoverTextEdit()
        XCTAssertNil(model.coverTool)
    }

    func testTappingACoverTextInEditEditsItInPlace() async {
        let (model, app) = coverModel()
        model.enterCoverEdit()
        await model.tapCoverText(.subtitle)
        XCTAssertEqual(model.coverEditingSlot, .subtitle)
        XCTAssertNil(model.coverTool)
        XCTAssertEqual(ActivitiesEditorContainer.coverState(model, app: app)?.editingSlot, .subtitle)
        XCTAssertEqual(ActivitiesEditorContainer.coverState(model, app: app)?.subtitle, "John 10")
    }

    func testTypingKeepsWhatWasTypedOnThePageAndWritesTheCover() async {
        let (model, app) = coverModel()
        model.enterCoverEdit()
        await model.tapCoverText(.subtitle)
        model.changeCoverText(.subtitle, "Grace ")
        XCTAssertEqual(ActivitiesEditorContainer.coverState(model, app: app)?.subtitle, "Grace ")
        XCTAssertEqual(coverContent(model)?.subtitleText, "Grace")
    }

    func testTypingIntoATextThatIsNotBeingEditedIsIgnored() async {
        let (model, _) = coverModel()
        model.enterCoverEdit()
        await model.tapCoverText(.subtitle)
        model.changeCoverText(.title, "WEEK ONE")
        XCTAssertNil(model.cover?.titleChange)
        XCTAssertEqual(coverContent(model)?.subtitleText, "John 10")
    }

    func testTheCheckEndsTheTextEditFirstThenReturnsToPreview() async {
        let (model, _) = coverModel()
        model.enterCoverEdit()
        await model.tapCoverText(.subtitle)
        await model.selectCoverTool(.colour)
        await model.coverDone()
        XCTAssertNil(model.coverEditingSlot)
        XCTAssertNil(model.coverTool)
        XCTAssertEqual(model.coverPageMode, .edit)
        await model.coverDone()
        XCTAssertEqual(model.coverPageMode, .preview)
    }

    func testFontAndColourApplyToTheTextBeingEdited() async {
        let (model, _) = coverModel()
        model.enterCoverEdit()
        await model.tapCoverText(.subtitle)
        await model.selectCoverTool(.font)
        XCTAssertEqual(model.coverTool, .font)
        XCTAssertEqual(model.coverSlot, .subtitle)
        model.editCover { $0.setFont("serif", slot: model.coverSlot) }
        XCTAssertEqual(coverContent(model)?.subtitleStyle.font, "serif")
    }

    func testTappingAnotherTextMovesTheEditAndKeepsAFontOrColourPanelOpen() async {
        let (model, _) = coverModel()
        model.enterCoverEdit()
        await model.tapCoverText(.subtitle)
        await model.selectCoverTool(.colour)
        await model.tapCoverText(.title)
        XCTAssertEqual(model.coverEditingSlot, .title)
        XCTAssertEqual(model.coverSlot, .title)
        XCTAssertEqual(model.coverTool, .colour)
    }

    /// cover-designs D7: the date line is never a tap target.
    func testTheDateLineIsNeverEdited() async {
        let (model, _) = coverModel()
        model.enterCoverEdit()
        await model.tapCoverText(.eyebrow)
        XCTAssertNil(model.coverEditingSlot)
    }

    func testOpeningAnotherActivityAndBackReturnsTheCoverToPreview() async {
        let (model, app) = coverModel()
        model.enterCoverEdit()
        await model.tapCoverText(.subtitle)
        model.open(app.activities["a1"]!)
        model.open(app.activities["c1"]!)
        XCTAssertEqual(model.coverPageMode, .preview)
        XCTAssertNil(model.coverEditingSlot)
    }

    /// D6/D10: Uploading… is on while the photo is read and while it uploads; the upload sets the background.
    func testAPhotoPickReadsAndUploadsUnderUploading() async {
        let (model, _) = coverModel()
        model.enterCoverEdit()
        let png = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).pngData { $0.fill(CGRect(x: 0, y: 0, width: 4, height: 4)) }
        var uploadingWhileReading = false, uploadingDuringUpload = false
        model.uploadPhoto = { _, _ in
            uploadingDuringUpload = model.isPhotoUploading
            return try JSONDecoder().decode(MediaActions.UploadedPhoto.self,
                                            from: Data(#"{"id":"m-up","url":"https://r2/up.jpg","thumbnailUrl":null}"#.utf8))
        }
        await model.uploadBackgroundPhoto(loading: { uploadingWhileReading = model.isPhotoUploading; return png })
        XCTAssertTrue(uploadingWhileReading)
        XCTAssertTrue(uploadingDuringUpload)
        XCTAssertFalse(model.isPhotoUploading)
        XCTAssertEqual(model.document.background.image?.mediaId, "m-up")
    }

    /// D6/D10: a loader that throws, or bytes that are no image, banner the read message and change nothing.
    func testAPhotoThatCannotBeReadLeavesTheBackground() async {
        let (model, _) = coverModel()
        model.enterCoverEdit()
        let before = model.document.background
        AppState.shared.activeSurfacedError = nil
        await model.uploadBackgroundPhoto(loading: { throw URLError(.cannotDecodeContentData) })
        XCTAssertEqual(AppState.shared.activeSurfacedError?.message, "Couldn't read that photo")
        AppState.shared.activeSurfacedError = nil
        await model.uploadBackgroundPhoto(loading: { Data("not an image".utf8) })
        XCTAssertEqual(AppState.shared.activeSurfacedError?.message, "Couldn't read that photo")
        XCTAssertEqual(model.document.background, before)
        XCTAssertFalse(model.isPhotoUploading)
    }

    func testAFailedPhotoUploadLeavesTheBackgroundAsItWas() async {
        let (model, _) = coverModel()
        model.enterCoverEdit()
        let before = model.document.background
        let png = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).pngData { $0.fill(CGRect(x: 0, y: 0, width: 4, height: 4)) }
        model.uploadPhoto = { _, _ in throw URLError(.notConnectedToInternet) }
        await model.uploadBackgroundPhoto(loading: { png })
        XCTAssertEqual(model.document.background, before)
        XCTAssertFalse(model.isPhotoUploading)
    }

    /// Owner walk 2026-12-12: a new YouTube activity (no video, C-162) never scrolls; one with a video (C-167) does.
    func testOnlyAYouTubePageWithAVideoScrolls() {
        XCTAssertFalse(ActivitiesEditorContainer.youtubeScrolls(.init(title: "", channel: "", duration: "", coverURL: "")))
        XCTAssertTrue(ActivitiesEditorContainer.youtubeScrolls(.init(title: "Sermon", channel: "Church", duration: "4:05", coverURL: "")))
    }

    /// Owner walk 2026-12-12: the YouTube page swipes like a page, with its neighbours and the cover before it.
    func testTheYouTubePageSwipesWithItsNeighbours() {
        let (model, app) = coverModel()
        // The new YouTube activity sits right after the cover (-1) and before the text page (0).
        app.activities.upsert(ContentActivity(id: "y1", lessonVersionId: "v1", activityKey: "k-y1", position: -1,
                                              kind: "youtube", title: "YouTube", document: ActivityNewContainer.youtubeDocument(),
                                              estimatedSeconds: nil))
        let cover = app.activities["c1"]!
        app.activities.upsert(ContentActivity(id: cover.id, lessonVersionId: cover.lessonVersionId, activityKey: cover.activityKey,
                                              position: -2, kind: cover.kind, title: cover.title, document: cover.document,
                                              estimatedSeconds: nil))
        model.open(app.activities["y1"]!)
        XCTAssertEqual(model.canvasContent, .youtube)
        let state = ActivitiesEditorContainer.screenState(model, app: app)
        XCTAssertTrue(state.youtubePreview)
        XCTAssertTrue(state.previousIsCover)
        XCTAssertEqual(ActivitiesEditorContainer.previousCover(model, app: app)?.id, "c1")
    }

    /// Owner 2026-12-12 ("Every activity behaves the same outside Edit" rule 2): a poll, write or YouTube page sliding
    /// in is drawn as the container hosts it, never a blank ground — the screen is told which side is hosted and the
    /// container hands it that neighbour's activity.
    func testAHostedNeighbourIsDrawnAsTheContainerHostsIt() {
        let (model, app) = coverModel()
        app.activities.upsert(ContentActivity(id: "y1", lessonVersionId: "v1", activityKey: "k-y1", position: 1,
                                              kind: "youtube", title: "YouTube", document: ActivityNewContainer.youtubeDocument(),
                                              estimatedSeconds: nil))
        model.open(app.activities["a1"]!)
        let state = ActivitiesEditorContainer.screenState(model, app: app)
        XCTAssertTrue(state.nextHosted)
        XCTAssertFalse(state.previousHosted)                  // the cover keeps its own neighbour
        XCTAssertTrue(state.nextPage.isEmpty)
        XCTAssertEqual(ActivitiesEditorContainer.neighbourActivity(model, side: 1, app: app)?.id, "y1")
        XCTAssertEqual(ActivitiesEditorContainer.neighbourActivity(model, side: -1, app: app)?.id, "c1")

        model.open(app.activities["y1"]!)
        let back = ActivitiesEditorContainer.screenState(model, app: app)
        XCTAssertFalse(back.previousHosted)                   // a text page is the screen's own Preview page
        XCTAssertEqual(back.previousPage.count, 1)
    }

    /// Owner 2026-12-12 (Every activity behaves the same outside Edit, rule 1): the poll and write pages swipe like a
    /// page, as YouTube does — the Preview flag set, their neighbours passed, the cover before them brought back in.
    func testThePollAndWritePagesSwipeWithTheirNeighbours() {
        for (kind, document) in [("poll", ActivityNewContainer.pollDocument()), ("write", ActivityNewContainer.writeDocument())] {
            let (model, app) = coverModel()
            // Right after the cover (-1) and before the text page (0).
            app.activities.upsert(ContentActivity(id: "h1", lessonVersionId: "v1", activityKey: "k-h1", position: -1,
                                                  kind: kind, title: kind, document: document, estimatedSeconds: nil))
            let cover = app.activities["c1"]!
            app.activities.upsert(ContentActivity(id: cover.id, lessonVersionId: cover.lessonVersionId,
                                                  activityKey: cover.activityKey, position: -2, kind: cover.kind,
                                                  title: cover.title, document: cover.document, estimatedSeconds: nil))
            model.open(app.activities["h1"]!)
            let state = ActivitiesEditorContainer.screenState(model, app: app)
            XCTAssertEqual(state.canvasContent, kind)
            XCTAssertEqual(state.pollPreview, kind == "poll", kind)
            XCTAssertEqual(state.writePreview, kind == "write", kind)
            XCTAssertFalse(state.youtubePreview, kind)
            XCTAssertTrue(state.previousIsCover, kind)
            XCTAssertEqual(state.nextPage.count, 1, kind)
            XCTAssertEqual(ActivitiesEditorContainer.previousCover(model, app: app)?.id, "c1", kind)
        }
    }

    func testOnlyPollWriteAndYouTubeAreHostedKinds() {
        typealias Container = ActivitiesEditorContainer
        XCTAssertEqual(Container.hostedKind(of: "poll"), .poll)
        XCTAssertEqual(Container.hostedKind(of: "write"), .write)
        XCTAssertEqual(Container.hostedKind(of: "youtube"), .youtube)
        for kind in ["text", "bible", "cover", "video", ""] { XCTAssertNil(Container.hostedKind(of: kind), kind) }
    }

    // cover-designs Task 10: the ThemeSheet, apply, Elements, tone

    private func stockedApp(_ stock: [String: String]) -> (ActivitiesEditorContainer.Model, AppState) {
        let (model, app) = coverModel()
        for (id, mediaId) in stock {
            app.stockPhotos[id] = StockPhoto(id: id, mediaId: mediaId, url: "https://x/\(id).jpg", thumbnailUrl: nil, width: nil, height: nil)
        }
        return (model, app)
    }

    func testATapMarksWithoutChangingTheDocumentAndSelectApplies() async {
        let (model, app) = stockedApp(["river": "m-river"])
        model.enterCoverEdit()
        await model.selectCoverTool(.design, app: app)
        XCTAssertEqual(model.themeSheetTitle, "Cover themes")
        XCTAssertEqual(model.markedThemeID, model.cover?.theme.rawValue)
        let before = model.document
        model.markTheme("band")
        XCTAssertEqual(model.document, before); XCTAssertTrue(model.themeSheetSelectEnabled)
        await model.confirmThemeSheet(app: app)
        XCTAssertEqual(model.document.raw[path: ["content", "theme"]], .string("band")); XCTAssertFalse(model.themeSheetOpen)
    }

    func testCancelAndAnUnchangedSelectLeaveThePageAsItWas() async {
        let (model, app) = stockedApp(["river": "m-river"])
        model.enterCoverEdit()
        let before = model.document
        await model.selectCoverTool(.design, app: app); model.markTheme("frame"); await model.cancelThemeSheet()
        XCTAssertEqual(model.document, before); XCTAssertFalse(model.themeSheetOpen)
        await model.selectCoverTool(.design, app: app); await model.confirmThemeSheet(app: app)
        XCTAssertEqual(model.document, before); XCTAssertFalse(model.themeSheetOpen)
    }

    /// theme-artwork D20: Select with the page's own design still marked brings a deleted shape back and touches nothing else;
    /// on an untouched page it changes nothing.
    func testSelectOnTheSameThemeRestoresADeletedShapeAndTouchesNothingElse() async {
        let (model, app) = stockedApp(["river": "m-river"])
        model.enterCoverEdit()
        await model.selectCoverTool(.design, app: app); model.markTheme("horizon"); await model.confirmThemeSheet(app: app)
        let untouched = model.document
        await model.selectCoverTool(.design, app: app); await model.confirmThemeSheet(app: app)
        XCTAssertEqual(model.document, untouched); XCTAssertFalse(model.themeSheetOpen)          // nothing to restore
        await model.deleteLineArt(ActivitiesEditorContainer.Model.implicitLineArtID)
        XCTAssertEqual(model.document.lineArt, [])
        var expected = model.document.raw
        expected[path: ["content", "lineArt"]] = nil
        await model.selectCoverTool(.design, app: app); await model.confirmThemeSheet(app: app)
        XCTAssertEqual(model.document.raw, expected)                                             // only content.lineArt changed
        XCTAssertEqual(LineArtMapper.placements(for: model.document, in: .builtIn).map(\.artKey), ["horizon"])
    }

    func testDesignOpensSheetOnlyInEdit() async {
        let (model, _) = coverModel()
        await model.selectCoverTool(.design)
        XCTAssertFalse(model.themeSheetOpen)
        model.enterCoverEdit()
        await model.selectCoverTool(.design)
        XCTAssertTrue(model.themeSheetOpen)
        await model.closeThemeSheet()
        XCTAssertFalse(model.themeSheetOpen)
    }

    func testSelectDesignAppliesThenSetsStarter() async {
        let (model, app) = stockedApp(["river": "m-river"])
        model.enterCoverEdit()
        await model.selectDesign(.band, app: app)
        XCTAssertEqual(model.document.raw[path: ["content", "theme"]], .string("band"))
        XCTAssertEqual(model.document.raw[path: ["background", "image", "mediaId"]], .string("m-river"))
    }

    func testSelectDesignLoadsTheStockListWhenItIsMissing() async {
        let (model, app) = coverModel()
        model.loadStock = {
            app.stockPhotos["river"] = StockPhoto(id: "river", mediaId: "m-river", url: "https://x/r.jpg", thumbnailUrl: nil, width: nil, height: nil)
        }
        model.enterCoverEdit()
        await model.selectDesign(.band, app: app)
        XCTAssertEqual(model.document.raw[path: ["content", "theme"]], .string("band"))
        XCTAssertEqual(model.document.raw[path: ["background", "image", "mediaId"]], .string("m-river"))
    }

    func testStockFailureSurfacesWithRetryAndKeepsDesign() async {
        let (model, app) = coverModel()
        model.loadStock = { throw URLError(.notConnectedToInternet) }
        model.enterCoverEdit()
        await model.selectDesign(.band, app: app)
        XCTAssertEqual(model.document.raw[path: ["content", "theme"]], .string("band"))
        XCTAssertNil(model.document.raw[path: ["background", "image"]])
        XCTAssertEqual(app.errors.last?.surface, true)
        XCTAssertNotNil(app.errors.last?.retry)
    }

    func testASolidDesignTakesNoStarterAndLoadsNothing() async {
        let (model, app) = coverModel()
        model.loadStock = { XCTFail("a solid design needs no stock") }
        model.enterCoverEdit()
        await model.selectDesign(.frame, app: app)
        XCTAssertNil(model.document.raw[path: ["background", "image"]])
    }

    func testElementsPanelTogglesDateLineAndSubtitle() async {
        let (model, _) = coverModel()
        model.enterCoverEdit()
        await model.selectCoverTool(.elements)
        XCTAssertEqual(model.coverTool, .elements)
        model.setEyebrowVisible(false); model.setEyebrowFormat(.year); model.setSubtitleVisible(false)
        XCTAssertEqual(model.document.raw[path: ["content", "eyebrow", "visible"]], .bool(false))
        XCTAssertEqual(model.document.raw[path: ["content", "eyebrow", "format"]], .string("year"))
        XCTAssertEqual(model.document.raw[path: ["content", "subtitle", "visible"]], .bool(false))
    }

    func testToolbarToneFromBaseColour() async {
        let (model, app) = stockedApp(["ridge": "m-ridge"])
        model.enterCoverEdit()
        await model.selectDesign(.arch, app: app)
        XCTAssertEqual(model.coverToolbarTone, ActivitiesEditorContainer.tone(forHex: CoverDesign.of(.arch).baseColor!))
    }

    func testAThemeCardIsThisLessonsCoverInThatDesign() {
        let (model, app) = stockedApp(["river": "m-river"])
        let card = ActivitiesEditorContainer.themeCardState(.band, model: model, app: app)
        XCTAssertEqual(card?.theme, .band)
        XCTAssertEqual(card?.subtitle, "John 10")
        XCTAssertEqual(card?.mode, .thumbnail)
        XCTAssertNil(model.document.raw[path: ["background", "image"]]) // the cover itself is untouched
    }

    /// line-art-editing D29: a card shows the design alone, never the page's placed drawings.
    func testAThemeCardShowsTheDesignsOwnDrawingNotThePagesPlacedOnes() {
        let (model, app) = stockedApp(["river": "m-river"])
        var raw = model.document.raw
        raw[path: ["content", "lineArt"]] = .array([.object(["id": .string("a1b2c3d4"), "artKey": .string("star")])])
        model.open(ContentActivity(id: "c1", lessonVersionId: "v1", activityKey: "k-c1", position: -1, kind: "cover",
                                   title: "Cover sheet", document: ActivityDocument(raw: raw), estimatedSeconds: nil))
        let doorway = ActivitiesEditorContainer.themeCardState(.doorway, model: model, app: app)
        XCTAssertEqual(doorway?.lineArt.map(\.id), ["design"])
        XCTAssertEqual(doorway?.lineArt.first?.name, CoverDesign.of(.doorway).lineArt?.item.name)
        XCTAssertEqual(ActivitiesEditorContainer.themeCardState(.band, model: model, app: app)?.lineArt.count, 0)
    }

    /// Owner 2026-12-14 (supersedes D19's order): the sheet opens at once with skeleton cards — before the stock list
    /// is loaded and the pictures are seeded — and its cards are built once both are in.
    func testTheSheetOpensAtOnceAndBuildsItsCardsAfterLoading() async {
        let (model, app) = coverModel()
        var openAtLoad: Bool?, openAtSeed: Bool?, cardsAtSeed: Int?
        model.loadStock = { openAtLoad = model.themeSheetOpen }
        model.seedImages = { _ in openAtSeed = model.themeSheetOpen; cardsAtSeed = model.themeCards.count }
        model.enterCoverEdit()
        await model.selectCoverTool(.design, app: app)
        XCTAssertEqual(openAtLoad, true)
        XCTAssertEqual(openAtSeed, true)
        XCTAssertEqual(cardsAtSeed, 0, "skeletons until the pictures are in")
        XCTAssertTrue(model.themeSheetOpen)
        XCTAssertEqual(model.themeCards.count, CoverTheme.catalogue.count)
    }

    /// Closing the sheet while its cards load builds none and reopens nothing.
    func testClosingTheSheetWhileItLoadsBuildsNoCards() async {
        let (model, app) = coverModel()
        model.loadStock = {}
        model.seedImages = { _ in await model.closeThemeSheet() }
        model.enterCoverEdit()
        await model.selectCoverTool(.design, app: app)
        XCTAssertFalse(model.themeSheetOpen)
        XCTAssertTrue(model.themeCards.isEmpty)
    }

    func testAStockFailureStillOpensTheSheet() async {
        let (model, app) = coverModel()
        model.loadStock = { throw URLError(.notConnectedToInternet) }
        model.seedImages = { _ in }
        model.enterCoverEdit()
        await model.selectCoverTool(.design, app: app)
        XCTAssertTrue(model.themeSheetOpen)
    }

    /// F11 (review round 1): the cards are built once per open and again only when the image or words change.
    func testTheCardsAreBuiltOncePerOpenNotPerRead() async {
        let (model, app) = stockedApp(["river": "m-river", "ridge": "m-ridge"])
        model.seedImages = { _ in }
        model.enterCoverEdit()
        await model.selectCoverTool(.design, app: app)
        XCTAssertEqual(model.themeCardBuilds, 1)
        for _ in 0..<5 { _ = model.themeCards["band"] }
        XCTAssertEqual(model.themeCardBuilds, 1)
        await model.selectDesign(.frame, app: app)          // a solid design: the image and words are the same
        XCTAssertEqual(model.themeCardBuilds, 1)
        await model.selectDesign(.band, app: app)           // the starter lands: the cover's image changed
        XCTAssertEqual(model.themeCardBuilds, 2)
        XCTAssertEqual(model.themeCards["band"]?.theme, .band)
    }

    /// M1 (review round 1): a starter that lands after Done is saved by its own write.
    func testAStarterLandingAfterDoneIsSaved() async {
        let actions = ScriptedActivityActions(save: [.success])
        let (model, app) = coverModel(actions: actions)
        model.seedImages = { _ in }
        model.enterCoverEdit()
        model.loadStock = {}
        await model.selectCoverTool(.design, app: app)
        XCTAssertTrue(model.themeSheetOpen)
        model.loadStock = {
            await model.closeThemeSheet()
            app.stockPhotos["river"] = StockPhoto(id: "river", mediaId: "m-river", url: "https://x/r.jpg", thumbnailUrl: nil, width: nil, height: nil)
        }
        await model.selectDesign(.band, app: app)       // the list loads while the leader taps Done
        XCTAssertFalse(model.themeSheetOpen)
        XCTAssertEqual(model.document.raw[path: ["background", "image", "mediaId"]], .string("m-river"))
        XCTAssertEqual(actions.savedDocuments.last?.raw[path: ["background", "image", "mediaId"]], .string("m-river"))
    }

    // text-themes Task 6: the Themes sheet on a text page (D3, D6, D10, D14, D18, D19)

    /// D18: two taps then Done save once with the last theme.
    func testTwoTapsOneSave() async {
        let (model, api) = ActivitiesEditorContainerFixture.textPage(text: "Short")
        await model.openThemeSheetForTest()
        await model.selectTextTheme("paper"); await model.selectTextTheme("midnight")
        await model.closeThemeSheet()
        XCTAssertEqual(api.putCount, 1); XCTAssertEqual(api.lastPutDocument?.themeId, "midnight")
    }

    /// D3, D10, D18: the sheet is Blank slate then the 24; an unknown id rings no card, a known one rings itself.
    func testRinging() {
        XCTAssertNil(ActivitiesEditorContainerFixture.textPage(text: "x", themeId: "harvest-moon").0.textThemeSelectedId)
        XCTAssertEqual(ActivitiesEditorContainerFixture.textPage(text: "x", themeId: "paper").0.textThemeSelectedId, "paper")
        let ids = ActivitiesEditorContainer.textThemeSheetItems(.builtIn).map(\.id)
        XCTAssertEqual(ids.first, "blank"); XCTAssertEqual(ids.count, 25); XCTAssertEqual(ids[1], "paper")
    }

    /// D18: the sheet opens on a text page in Edit only, never in Preview, and builds one card per item.
    func testTextThemeSheetOpensInEditWithACardPerItem() async {
        let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "Short")
        await model.openTextThemeSheet(app: AppState())
        XCTAssertFalse(model.themeSheetOpen)
        await model.openThemeSheetForTest()
        XCTAssertTrue(model.themeSheetOpen)
        XCTAssertEqual(Set(model.textThemeCards.keys), Set(ActivitiesEditorContainer.textThemeSheetItems(.builtIn).map(\.id)))
        XCTAssertEqual(model.textThemeCards["paper"]?.themeId, "paper")
        XCTAssertNil(model.textThemeCards["blank"]?.themeId)
    }

    /// text-edit-in-place D10: an empty page's cards draw the themes' demo line, which is never stored.
    func testAnEmptyPagesCardsDrawTheSampleText() async {
        let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "")
        let before = model.document
        await model.openThemeSheetForTest()
        XCTAssertEqual(model.textThemeCards["paper"]?.document.textObjects.map(\.text), ["Are you walking with God, or just walking near Him?"])
        XCTAssertEqual(model.document, before)
    }

    /// Owner walk 2026-12-13: a drag that barely moved is a tap off the cover's panel.
    func testABarelyMovedDragIsATap() {
        XCTAssertTrue(ActivitiesEditorContainer.isTap(CGSize(width: 2, height: -3)))
        XCTAssertFalse(ActivitiesEditorContainer.isTap(CGSize(width: 0, height: 12)))
    }

    /// Owner walk 2026-12-13: the cover's key changes when its picture lands in the cache, so the page reads it again.
    func testCoverPictureKeyChangesWhenThePictureLands() {
        let url = URL(string: "https://example.com/cover-key-\(UUID().uuidString).jpg")!
        let background = ActivityCanvas<AnyView>.Background(color: .black, gradient: nil,
                                                            image: .init(imageURL: url, focal: CGPoint(x: 0.5, y: 0.5)), wash: nil)
        let before = ActivitiesEditorContainer.coverPictureKey(background)
        Ui2ImageCache.shared.seed(UIImage(), for: url)
        XCTAssertNotEqual(ActivitiesEditorContainer.coverPictureKey(background), before)
        XCTAssertEqual(ActivitiesEditorContainer.coverPictureKey(.init(color: .black, gradient: nil, image: nil, wash: nil)), "none")
    }

    /// text-edit-in-place D8: an edit that leaves a page's only box empty keeps it.
    func testCommitKeepsTheOnlyEmptyBox() async {
        let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "", themeId: "paper")
        model.enterEdit(at: .zero)
        await model.tapObject(0)
        let dropped = await model.commitEdit()
        XCTAssertNil(dropped)
        XCTAssertEqual(model.document.textObjects.count, 1)
    }

    /// text-edit-in-place D8: an empty box beside real text is still dropped.
    func testCommitDropsAnEmptyBoxBesideText() async {
        let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "Hello", themeId: "paper")
        model.enterEdit(at: .zero)
        model.tapEmpty(at: CGPoint(x: 220, y: 700))
        let dropped = await model.commitEdit()
        XCTAssertEqual(dropped, 1)
        XCTAssertEqual(model.document.textObjects.map(\.text), ["Hello"])
    }

    /// text-edit-in-place D7: closing the Themes sheet with its Done opens the page's empty box; picking themes doesn't.
    func testThemeSheetDoneOpensTheEmptyBox() async {
        let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "")
        await model.openThemeSheetForTest()
        await model.selectTextTheme("paper")
        XCTAssertEqual(model.editingIndex, -1)
        await model.closeThemeSheet(opensEmptyBox: true)
        XCTAssertEqual(model.editingIndex, 0)
    }

    /// text-edit-in-place D7: leaving Edit closes the sheet without opening the box.
    func testLeavingEditDoesNotOpenTheBox() async {
        let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "")
        await model.openThemeSheetForTest()
        await model.exitEdit()
        XCTAssertEqual(model.editingIndex, -1)
    }

    /// text-edit-in-place D7: a page with words keeps the sheet's close as it was.
    func testThemeSheetDoneLeavesAPageWithWords() async {
        let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "Short")
        await model.openThemeSheetForTest()
        await model.closeThemeSheet(opensEmptyBox: true)
        XCTAssertEqual(model.editingIndex, -1)
    }

    /// D6, D18: Blank slate clears the theme at once and is never ringed.
    func testBlankSlateClearsTheThemeAndRingsNothing() async {
        let (model, api) = ActivitiesEditorContainerFixture.textPage(text: "Short", themeId: "paper")
        await model.openThemeSheetForTest()
        await model.selectBlankSlate()
        XCTAssertNil(model.document.themeId); XCTAssertNil(model.textThemeSelectedId)
        XCTAssertEqual(model.document.background.color, "#FFFFFF")
        await model.closeThemeSheet()
        XCTAssertEqual(api.putCount, 1)
    }

    /// D14: a photo theme's starter not yet loaded lands once the stock list loads.
    func testAPhotoThemesStarterLandsWhenTheStockLoads() async {
        let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "Short")
        let app = AppState()
        guard let photo = TextTheme.catalogue.first(where: {
            if case .photo(stockID: "ridge", _) = $0.background { return true } else { return false }
        }) else { return XCTFail("no ridge photo theme") }
        await model.openThemeSheetForTest()
        var loaded = false
        model.loadStock = {
            loaded = true
            app.stockPhotos["ridge"] = StockPhoto(id: "ridge", mediaId: "m-ridge", url: "https://x/r.jpg", thumbnailUrl: nil, width: nil, height: nil)
        }
        await model.selectTextTheme(photo.id, app: app)
        XCTAssertTrue(loaded, "the starter was not held, so the list loads after the theme applies")
        XCTAssertEqual(model.document.themeId, photo.id)
        XCTAssertEqual(model.document.raw[path: ["background", "image", "mediaId"]], .string("m-ridge"))
    }

    /// D14: a failed stock load surfaces with Retry and keeps the theme.
    func testAFailedStarterLoadSurfacesWithRetry() async {
        let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "Short")
        let app = AppState()
        model.loadStock = { throw URLError(.notConnectedToInternet) }
        guard let photo = TextTheme.catalogue.first(where: {
            if case .photo = $0.background { return true } else { return false }
        }) else { return XCTFail("no photo theme") }
        await model.openThemeSheetForTest()
        await model.selectTextTheme(photo.id, app: app)
        XCTAssertEqual(model.document.themeId, photo.id)
        XCTAssertEqual(app.errors.last?.surface, true); XCTAssertNotNil(app.errors.last?.retry)
    }

    // text-themes Task 7: editing a themed page (D7, D9, D10, D11, D12, D17, D19)
    // The fixture opens in Preview and Idle, so each test enters Edit (and, where it ends or cancels a text edit,
    // taps the object) before the plan's steps; the assertions are the plan's.

    /// D11, D9: a size edit pins the size and survives the next text change and save.
    func testSizeOverrideSurvives() async {
        let (model, api) = ActivitiesEditorContainerFixture.textPage(text: "Short", themeId: "paper")
        model.enterEdit(at: .zero); await model.tapObject(0)
        model.edit(.init(index: 0, size: 50))
        model.edit(.init(index: 0, text: String(repeating: "a", count: 400)))
        await model.commitEdit()
        let o = api.lastPutDocument!.textObjects[0]
        XCTAssertEqual(o.size, 50); XCTAssertEqual(o.themeOverrides, ["size"]); XCTAssertEqual(o.alignment, "left")
        XCTAssertTrue([400, 500, 700].contains(o.weight))
    }

    /// D12: opening a themed page placed by an old build moves nothing.
    func testNoReresolveOnOpen() {
        let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "Short", themeId: "paper", x: 300, rotation: 10)
        XCTAssertEqual(model.document.textObjects[0].transform.x, 300); XCTAssertEqual(model.document.textObjects[0].transform.rotation, 10)
    }

    /// D4, D12: crossing 350 characters re-resolves to the long tier.
    func testTypingCrossesTier() {
        let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "Short", themeId: "paper")
        model.enterEdit(at: .zero)
        model.edit(.init(index: 0, text: String(repeating: "a", count: 351)))
        XCTAssertEqual(model.document.raw[path: "content.verticalAnchor"] as? String, "top")
    }

    /// D19: a themed page locks placement and ignores a transform edit.
    func testPlacementLocked() {
        let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "Short", themeId: "paper")
        model.enterEdit(at: .zero)
        XCTAssertTrue(model.screenState.placementLocked)
        let x = model.document.textObjects[0].transform.x
        model.edit(.init(index: 0, transform: .init(x: 10, y: 10, scale: 2, rotation: 30)))
        XCTAssertEqual(model.document.textObjects[0].transform.x, x)
    }

    /// D19: tapEmpty on a themed page stacks the new object in the zone.
    func testTapEmptyStacks() {
        let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "Short", themeId: "paper")
        model.enterEdit(at: .zero)
        model.tapEmpty(at: CGPoint(x: 30, y: 900))
        XCTAssertEqual(model.document.textObjects.count, 2); XCTAssertEqual(model.document.textObjects[1].transform.x, 220, accuracy: 0.01)
        // Not at the tap: stacked below the first object, inside the zone.
        let objects = model.document.textObjects
        XCTAssertNotEqual(objects[1].transform.y, 900); XCTAssertGreaterThan(objects[1].transform.y, objects[0].transform.y)
    }

    /// D19: Cancel also undoes what a re-resolve changed outside the edited object (the page's anchor).
    func testCancelRestoresThePageAnchor() async {
        let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "Short", themeId: "paper")
        model.enterEdit(at: .zero); await model.tapObject(0)
        let before = model.document
        model.edit(.init(index: 0, text: String(repeating: "a", count: 351)))
        XCTAssertEqual(model.document.raw[path: ["content", "verticalAnchor"]], .string("top"))
        await model.cancel()
        XCTAssertEqual(model.document, before)
    }

    /// D19: Cancel restores theme and objects from the edit's start.
    func testCancelRestores() async {
        let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "Short", themeId: "paper")
        model.enterEdit(at: .zero); await model.tapObject(0)
        let before = model.document
        model.edit(.init(index: 0, text: "Changed")); model.edit(.init(index: 0, color: "#FF0000"))
        await model.cancel()
        XCTAssertEqual(model.document, before)
    }

    /// D10, D19: on an unknown id tapEmpty appends at today's default, nothing re-resolves, and overrides still record.
    func testUnknownIdAppendsAtTheTapAndStillRecordsOverrides() {
        let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "Short", themeId: "harvest-moon", x: 300)
        model.enterEdit(at: .zero)
        XCTAssertTrue(model.screenState.placementLocked)
        model.tapEmpty(at: CGPoint(x: 30, y: 900))
        XCTAssertEqual(model.document.textObjects.count, 2)
        XCTAssertEqual(model.document.textObjects[1].transform.y, 900); XCTAssertEqual(model.document.textObjects[0].transform.x, 300)
        model.edit(.init(index: 1, text: "Hi", color: "#FF0000"))
        XCTAssertEqual(model.document.textObjects[1].themeOverrides, ["color"])
        XCTAssertEqual(model.document.textObjects[0].transform.x, 300)
    }

    /// D19: on a themed page an existing object emptied of its words and closed with Done is removed.
    func testAnEmptiedObjectIsRemovedByDone() async {
        let (model, api) = ActivitiesEditorContainerFixture.textPage(text: "Short", themeId: "paper")
        model.enterEdit(at: .zero); await model.tapObject(0)
        model.edit(.init(index: 0, text: "  "))
        await model.done()
        XCTAssertTrue(model.document.textObjects.isEmpty)
        XCTAssertEqual(api.lastPutDocument?.textObjects.count, 0)
    }

    /// D12: a save with no text change sends the document as stored.
    func testAnUnrelatedSaveSendsTheDocumentAsStored() async {
        let (model, api) = ActivitiesEditorContainerFixture.textPage(text: "Short", themeId: "paper", x: 300, rotation: 10)
        model.enterEdit(at: .zero); await model.tapObject(0)
        model.edit(.init(index: 0, color: "#FF0000"))
        await model.commitEdit()
        let o = api.lastPutDocument!.textObjects[0]
        XCTAssertEqual(o.transform.x, 300); XCTAssertEqual(o.transform.rotation, 10); XCTAssertEqual(o.color, "#FF0000")
    }

    // cover-editor-polish D5: the right-edge size rail for the title and subtitle

    func testCoverSizeRailShowsOnlyForTitleAndSubtitleAndWritesOnLift() async {
        let (model, app) = coverModel()
        model.enterCoverEdit()
        XCTAssertNil(ActivitiesEditorContainer.coverState(model, app: app)?.sizeValue)
        await model.tapCoverText(.title)
        XCTAssertEqual(ActivitiesEditorContainer.coverState(model, app: app)?.sizeValue ?? -1, 20.0 / 52.0, accuracy: 0.001) // 40 in 20–72
        model.changeCoverSize(1)
        XCTAssertEqual(ActivitiesEditorContainer.coverState(model, app: app)?.titleStyle.size, 72)
        XCTAssertNil(coverContent(model)?.titleStyle.size)             // display only until lift
        await model.endCoverSize()
        XCTAssertEqual(coverContent(model)?.titleStyle.size, 72)
        XCTAssertNil(model.coverSizeDraft)
        await model.tapCoverText(.subtitle)
        model.changeCoverSize(0); await model.endCoverSize()
        XCTAssertEqual(coverContent(model)?.subtitleStyle.size, 12)
    }

    // cover-editor-polish D7–D12: header Done finishes cover Edit; Reset asks, then resets the look only

    func testHeaderDoneInCoverEditReturnsToPreviewWithoutLeaving() async {
        let (model, app) = coverModel()
        let nav = RecordingEditorNavigator()
        model.navigator = nav
        XCTAssertFalse(ActivitiesEditorContainer.screenState(model, app: app).coverEditing)
        model.enterCoverEdit()
        XCTAssertTrue(ActivitiesEditorContainer.screenState(model, app: app).coverEditing)
        await model.tapCoverText(.subtitle)
        XCTAssertFalse(ActivitiesEditorContainer.screenState(model, app: app).coverEditing)
        await model.done()                                   // ends the text edit (D9)
        XCTAssertEqual(model.coverPageMode, .edit)
        await model.done()                                   // finishes cover Edit (D7)
        XCTAssertEqual(model.coverPageMode, .preview); XCTAssertEqual(nav.pops, 0)
        await model.done()                                   // in Preview it leaves (D8)
        XCTAssertEqual(nav.pops, 1)
    }

    func testResetAsksThenResetsTheTextToTheDesign() async {
        let (model, _) = coverModel()
        model.enterCoverEdit()
        model.editCover { $0.setFont("serif", slot: .title); $0.setSize(50, slot: .title); $0.setColor("#FF0000", slot: .subtitle) }
        model.changeBackground(.colour("#509CEF"))
        await model.openResetCover()
        XCTAssertTrue(model.isResetCoverOpen)
        model.cancelPresentation()
        XCTAssertFalse(model.isResetCoverOpen)
        XCTAssertEqual(coverContent(model)?.titleStyle.size, 50)
        await model.openResetCover(); await model.confirmResetCover()
        XCTAssertFalse(model.isResetCoverOpen)
        XCTAssertNil(coverContent(model)?.titleStyle.size); XCTAssertNil(coverContent(model)?.titleStyle.font)
        XCTAssertNil(coverContent(model)?.subtitleStyle.color)
        XCTAssertEqual(model.document.raw[path: ["background"]], .object(["color": .string("#509CEF")])) // D6: the ground stays
        XCTAssertEqual(coverContent(model)?.subtitleText, "John 10")
        XCTAssertEqual(coverContent(model)?.theme, .middle)
    }

    func testResetIsNotOfferedWhileATextIsTyped() async {
        let (model, _) = coverModel()
        model.enterCoverEdit()
        await model.tapCoverText(.title)
        await model.openResetCover()
        XCTAssertFalse(model.isResetCoverOpen)
    }

    // cover-editor-polish D1, D2: the cover swipes in Preview, and slides back in from the page after it

    func testCoverPreviewFlagFollowsTheCoverMode() {
        let (model, app) = coverModel()
        XCTAssertTrue(ActivitiesEditorContainer.screenState(model, app: app).coverPreview)
        model.enterCoverEdit()
        XCTAssertFalse(ActivitiesEditorContainer.screenState(model, app: app).coverPreview)
    }

    func testTheCoverInPreviewHasTheNextPage() {
        let (model, app) = coverModel()
        var state = ActivitiesEditorContainer.screenState(model, app: app)
        state.nextPage = []
        ActivitiesEditorContainer.applyNeighbourPages(model, app: app, to: &state)
        XCTAssertEqual(state.nextPage.count, 1)
        XCTAssertFalse(state.previousIsCover)
    }

    func testThePageAfterTheCoverBringsTheCoverBackIn() {
        let (model, app) = coverModel()
        model.open(app.activities["a1"]!)
        let state = ActivitiesEditorContainer.screenState(model, app: app)
        XCTAssertTrue(state.previousIsCover)
        XCTAssertTrue(state.previousPage.isEmpty)
        XCTAssertEqual(ActivitiesEditorContainer.previousCover(model, app: app)?.id, "c1")
        let cover = ActivitiesEditorContainer.coverNeighbourState(app.activities["c1"]!, lessonId: model.lessonId, app: app)
        XCTAssertEqual(cover?.theme, .middle); XCTAssertEqual(cover?.mode, .player); XCTAssertEqual(cover?.subtitle, "John 10")
    }

    // Owner walk 2026-12-12: Cancel · ✓ header, tap-off saves, the page lifts above the keyboard

    func testTheHeaderShowsCancelAndTheCheckOnlyWhileACoverTextIsEdited() async {
        let (model, app) = coverModel()
        model.enterCoverEdit()
        XCTAssertFalse(ActivitiesEditorContainer.screenState(model, app: app).coverTextEditing)
        await model.tapCoverText(.subtitle)
        XCTAssertTrue(ActivitiesEditorContainer.screenState(model, app: app).coverTextEditing)
    }

    func testTheHeaderCheckKeepsWhatWasTypedAndEndsTheEditWithoutLeaving() async {
        let (model, _) = coverModel()
        let nav = RecordingEditorNavigator()
        model.navigator = nav
        model.enterCoverEdit()
        await model.tapCoverText(.subtitle)
        model.changeCoverText(.subtitle, "Grace")
        await model.done()
        XCTAssertNil(model.coverEditingSlot)
        XCTAssertEqual(model.coverPageMode, .edit)
        XCTAssertEqual(coverContent(model)?.subtitleText, "Grace")
        XCTAssertEqual(nav.pops, 0)
    }

    func testHeaderCancelPutsTheTextBackAsItWasAndEndsTheEdit() async {
        let (model, _) = coverModel()
        let nav = RecordingEditorNavigator()
        model.navigator = nav
        model.enterCoverEdit()
        await model.tapCoverText(.subtitle)
        model.changeCoverText(.subtitle, "Grace")
        await model.cancel()
        XCTAssertNil(model.coverEditingSlot)
        XCTAssertEqual(coverContent(model)?.subtitleText, "John 10")
        XCTAssertEqual(nav.pops, 0)
    }

    func testTappingOffTheTextKeepsWhatWasTypedAndEndsTheEdit() async {
        let (model, _) = coverModel()
        model.enterCoverEdit()
        await model.tapCoverText(.subtitle)
        model.changeCoverText(.subtitle, "Grace")
        await model.endCoverTextEdit()
        XCTAssertNil(model.coverEditingSlot)
        XCTAssertEqual(model.coverPageMode, .edit)
        XCTAssertEqual(coverContent(model)?.subtitleText, "Grace")
    }

    /// The page rises so the text being edited clears the strip on the keyboard: fully for a bottom text, half for a
    /// centred one, not at all for a text at the top.
    func testThePageLiftsByWhereTheThemePutsTheTextBeingEdited() {
        let keyboard: CGFloat = 370
        let covered = keyboard + ActivitiesEditorContainer.coverStripClearance
        let lift = { (theme: CoverTheme, slot: CoverPage.Slot?, overlap: CGFloat) in
            ActivitiesEditorContainer.coverPageLift(theme: theme, slot: slot, keyboardOverlap: overlap, catalogue: .builtIn)
        }
        // cover-designs D17: the anchor is the design recipe's.
        XCTAssertEqual(lift(.band, .title, keyboard), covered - ActivitiesEditorContainer.coverBottomTextInset)
        XCTAssertEqual(lift(.numeral, .title, keyboard), covered - ActivitiesEditorContainer.coverBottomTextInset)
        XCTAssertEqual(lift(.center, .eyebrow, keyboard), covered - ActivitiesEditorContainer.coverBottomTextInset)
        XCTAssertEqual(lift(.middle, .subtitle, keyboard), covered / 2)
        XCTAssertEqual(lift(.center, .title, keyboard), covered / 2)
        XCTAssertEqual(lift(.whisper, .title, keyboard), 0)
        XCTAssertEqual(lift(.band, .eyebrow, keyboard), 0)
        XCTAssertEqual(lift(.band, .title, 0), 0)
        XCTAssertEqual(lift(.band, nil, keyboard), 0)
    }

    /// The bar stands where a text page's Edit bar does: above the home indicator at rest, above the keyboard while a
    /// text is typed — measured from the screen's bottom edge (owner walk 2026-12-12: it sat 34 pt low at rest).
    func testTheBarStandsAboveTheHomeIndicatorAtRestAndTheKeyboardWhileTyping() {
        XCTAssertEqual(ActivitiesEditorContainer.coverStripLift(editing: true, keyboardOverlap: 370, safeBottom: 34), 370)
        XCTAssertEqual(ActivitiesEditorContainer.coverStripLift(editing: false, keyboardOverlap: 0, safeBottom: 34), 34)
        XCTAssertEqual(ActivitiesEditorContainer.coverStripLift(editing: true, keyboardOverlap: 0, safeBottom: 34), 34)
    }

    /// youtube-activity D10/D17: a YouTube activity opens as the YouTube page, and its edit pushes `youtube-editor`.
    func testTappingAYoutubeSlideOpensItsPageAndEditPushesTheEditor() {
        let app = appWithLesson([("a1", "text")])
        let clip = ActivityDocument(raw: .object([
            "schemaVersion": .number(1), "kind": .string("youtube"),
            "background": .object(["color": .string("#000000")]),
            "content": .object(["type": .string("youtube"), "youtubeVideoId": .string("GQI72THyO5I")])]))
        app.activities.upsert(ContentActivity(id: "y1", lessonVersionId: "v1", activityKey: "k-y1", position: 1,
                                              kind: "youtube", title: "YouTube", document: clip, estimatedSeconds: nil))
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k-a1",
                                                    document: app.activities["a1"]!.document, actions: ScriptedActivityActions())
        let nav = RecordingEditorNavigator()
        model.navigator = nav
        model.open(app.activities["y1"]!)
        XCTAssertEqual(ActivitiesEditorContainer.screenState(model, app: app).canvasContent, "youtube")
        model.editYouTube()
        XCTAssertEqual(nav.pushed.last, .youtubeEditor(activityId: "y1"))
    }

    /// D37 (owner walk round 13): while the grid shows, an empty placeholder chip sits right after the selected
    /// activity and is the active chip; a chip tap closes the grid and the placeholder goes.
    func testPlusAddsAPlaceholderChipAfterTheSelectedActivity() async {
        let app = appWithLesson([("a1", "text"), ("a2", "text"), ("a3", "text")])
        let model = ActivitiesEditorContainer.Model(activityId: "a3", activityKey: "k-a3",
                                                    document: app.activities["a3"]!.document, actions: ScriptedActivityActions())
        await model.selectSlide("a1", app: app)
        await model.addActivity()
        let grid = ActivitiesEditorContainer.screenState(model, app: app)
        XCTAssertEqual(grid.slideIDs, ["a1", ActivityNewMapper.placeholderID, "a2", "a3"])
        XCTAssertEqual(grid.slideLabels[1], ActivityNewMapper.placeholderLabel)
        XCTAssertEqual(grid.activeID, ActivityNewMapper.placeholderID)
        await model.selectSlide("a2", app: app)
        let closed = ActivitiesEditorContainer.screenState(model, app: app)
        XCTAssertEqual(closed.slideIDs, ["a1", "a2", "a3"])
        XCTAssertEqual(closed.activeID, "a2")
    }

    /// D37: the picked type's activity takes the placeholder's place — created (appended by the server), then the
    /// draft is reordered so it follows the activity that was selected.
    func testThePickedActivityLandsAfterTheSelectedOne() async {
        let app = appWithLesson([("a1", "text"), ("a2", "text")])
        var reorders: [[String]] = []
        let newActions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "v1" },
            create: { version, kind, title, document in
                app.activities.upsert(ContentActivity(id: "n1", lessonVersionId: version, activityKey: "k-n1", position: 2,
                                                      kind: kind, title: title, document: document, estimatedSeconds: nil))
                return "n1"
            },
            reorder: { _, ids in reorders.append(ids) })
        let model = ActivitiesEditorContainer.Model(activityId: "a2", activityKey: "k-a2",
                                                    document: app.activities["a2"]!.document,
                                                    actions: ScriptedActivityActions(), newActivityActions: newActions)
        await model.selectSlide("a1", app: app)
        await model.addActivity()
        await model.pickType("text", app: app)
        XCTAssertEqual(reorders, [["a1", "n1", "a2"]])
        XCTAssertEqual(model.activityId, "n1")
    }

    /// D37: with the last activity selected the new one already lands in place — no reorder.
    func testAddingAfterTheLastActivityNeedsNoReorder() async {
        let app = appWithLesson([("a1", "text")])
        var reorders: [[String]] = []
        let newActions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "v1" },
            create: { version, kind, title, document in
                app.activities.upsert(ContentActivity(id: "n1", lessonVersionId: version, activityKey: "k-n1", position: 1,
                                                      kind: kind, title: title, document: document, estimatedSeconds: nil))
                return "n1"
            },
            reorder: { _, ids in reorders.append(ids) })
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k-a1",
                                                    document: app.activities["a1"]!.document,
                                                    actions: ScriptedActivityActions(), newActivityActions: newActions)
        await model.addActivity()
        await model.pickType("text", app: app)
        XCTAssertTrue(reorders.isEmpty)
    }

    // MARK: - video-recorder D18: the inline recorder, the pending row and Replace video

    private var recorderDir: URL!

    override func setUp() async throws {
        recorderDir = FileManager.default.temporaryDirectory.appendingPathComponent("EditorRecorder-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: recorderDir, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        UserDefaults.standard.removePersistentDomain(forName: recorderDir.lastPathComponent)
        try FileManager.default.removeItem(at: recorderDir)
    }

    /// `holds` keeps the export from ending, so the video stays "being saved".
    private func makeSaver(queue: QueueSpy, holds: Bool = false) -> VideoSaver {
        VideoSaver(drafts: VideoDraftStore(root: recorderDir), queue: queue,
                   nextTitle: { MemoActions.nextDefaultTitle(prefix: "Video", existingTitles: queue.items.map(\.title)) },
                   report: { _, message, _ in XCTFail(message) },
                   export: { _, _, _, _, _, url in
                       if holds { try await Task.sleep(for: .seconds(60)) }
                       return ExportedVideo(url: url, durationSeconds: 3, posterImage: nil)
                   },
                   transcribe: { _, _ in nil }, waitForForeground: { false })
    }

    private func makeRecorderModel(entry: VideoRecorderEntry, queue: QueueSpy, saver: VideoSaver? = nil) -> VideoRecorderModel {
        VideoRecorderModel(
            entry: entry,
            engine: VideoCaptureEngine(session: FakeCaptureSession(), drafts: VideoDraftStore(root: recorderDir),
                                       freeBytes: { nil }, notificationCenter: NotificationCenter()),
            settings: RecorderSettings(defaults: UserDefaults(suiteName: recorderDir.lastPathComponent)!),
            player: ReviewPlayerSpy(), saver: saver ?? makeSaver(queue: queue), recoverDraft: { nil }, beep: { _ in },
            report: { _, message in XCTFail(message) }, loadNotes: {}, now: { 0 })
    }

    private func queued(localId: String, attach: VideoAttach?, stage: VideoUploadStage = .queued,
                        serverId: String? = nil, poster: String? = nil) -> VideoQueueItem {
        VideoQueueItem(
            localId: localId, fileName: "\(localId).mp4", posterFileName: poster, title: attach?.title ?? "V", durationSeconds: 12,
            source: .recording, transcript: nil, createdAt: Date(timeIntervalSince1970: 0), streamUid: nil, serverId: serverId,
            stage: stage, failures: 0, polls: 0, nextAttemptAt: nil, attach: attach, ownerUserId: "u1", environment: "test")
    }

    private func saving(localId: String, attach: VideoAttach?) -> VideoSavingItem {
        VideoSavingItem(localId: localId, title: attach?.title ?? "V", durationSeconds: 12,
                        savedAt: Date(timeIntervalSince1970: 0), attach: attach)
    }

    private func editor(app: AppState, at id: String, queue: QueueSpy, saver: VideoSaver? = nil) -> ActivitiesEditorContainer.Model {
        let model = ActivitiesEditorContainer.Model(
            activityId: id, activityKey: "k-\(id)", document: app.activities[id]!.document, lessonId: "l1",
            lessonVersionId: "v1", actions: ScriptedActivityActions())
        model.makeRecorder = { self.makeRecorderModel(entry: $0, queue: queue, saver: saver) }
        return model
    }

    func testTheHeaderCheckSavesTheInlineRecording() async throws {
        let app = appWithLesson([("a1", "text")]), queue = QueueSpy()
        let model = editor(app: app, at: "a1", queue: queue)
        await model.addActivity()
        await model.pickType("video", app: app)
        let recorder = try XCTUnwrap(model.recorder)
        func check() -> Bool { ActivitiesEditorContainer.screenState(model, app: app).reviewSaving }
        recorder.recordTapped(); recorder.tick(recorded: 3); recorder.recordTapped()
        XCTAssertFalse(check())
        recorder.done()
        XCTAssertTrue(check())
        async let first: Void = model.saveReview()
        async let second: Void = model.saveReview()
        _ = await (first, second)
        XCTAssertEqual(queue.items.count, 1)
        XCTAssertFalse(check())
    }

    func testPendingVideoActivity() {
        let q = [queued(localId: "L1", attach: VideoAttach(versionId: "ver1", activityId: nil, title: "Video 3")),
                 queued(localId: "L2", attach: VideoAttach(versionId: "other", activityId: nil, title: "Video 4"))]
        let rows = ActivitiesEditorMapper.pendingVideoActivities(queued: q, versionId: "ver1")
        XCTAssertEqual(rows.map(\.id), ["local:L1"])
        XCTAssertEqual(rows.first?.statusText, "Uploading…")
    }

    func testAReplacementOrAFinishedAttachIsNotAPendingActivity() {
        let new = VideoAttach(versionId: "ver1", activityId: nil, title: "Video 3")
        let q = [queued(localId: "L1", attach: VideoAttach(versionId: "ver1", activityId: "a1", title: "V")),
                 queued(localId: "L2", attach: new, stage: .attaching, serverId: "s2"),
                 queued(localId: "L3", attach: new, stage: .processing, serverId: "s3"),
                 queued(localId: "L4", attach: new, stage: .creating, serverId: "s4"),
                 queued(localId: "L5", attach: nil)]
        XCTAssertEqual(ActivitiesEditorMapper.pendingVideoActivities(queued: q, versionId: "ver1").map(\.id), ["local:L4"])
        // The activity landed before the stage moved on.
        XCTAssertEqual(ActivitiesEditorMapper.pendingVideoActivities(queued: q, versionId: "ver1", attachedVideoIds: ["s4"]), [])
    }

    /// D12: a video still exporting is listed too, once.
    func testAVideoBeingSavedIsAPendingActivityUntilTheQueueHoldsIt() {
        let attach = VideoAttach(versionId: "ver1", activityId: nil, title: "Video 3")
        let items = [saving(localId: "L1", attach: attach),
                     saving(localId: "L2", attach: VideoAttach(versionId: "other", activityId: nil, title: "V")),
                     saving(localId: "L3", attach: nil)]
        let rows = ActivitiesEditorMapper.pendingVideoActivities(queued: [], saving: items, versionId: "ver1")
        XCTAssertEqual(rows.map(\.id), ["local:L1"])
        XCTAssertEqual(rows.first?.statusText, "Uploading…")
        let both = ActivitiesEditorMapper.pendingVideoActivities(
            queued: [queued(localId: "L1", attach: attach, poster: "L1.jpg")], saving: items, versionId: "ver1")
        XCTAssertEqual(both.map(\.id), ["local:L1"])
        XCTAssertNotNil(both.first?.posterURL)
        // Attached while the saver still lists it: no pending row comes back.
        XCTAssertEqual(ActivitiesEditorMapper.pendingVideoActivities(
            queued: [queued(localId: "L1", attach: attach, stage: .processing)], saving: items, versionId: "ver1"), [])
    }

    func testReplaceVideoAttach() async {
        let queue = QueueSpy()
        let m = makeRecorderModel(entry: .lesson(versionId: "ver1", activityId: "act9"), queue: queue)
        m.recordTapped(); m.tick(recorded: 3); m.recordTapped()
        await m.save()
        XCTAssertEqual(queue.items.first?.attach, VideoAttach(versionId: "ver1", activityId: "act9", title: "Video 1"))
    }

    func testReplaceVideoOpensTheInlineRecorderForThatActivity() async {
        let app = appWithLesson([("a1", "text"), ("v1", "video")])
        let queue = QueueSpy()
        let model = editor(app: app, at: "a1", queue: queue)
        await model.selectSlide("v1", app: app)
        model.replaceVideo(app: app)
        XCTAssertEqual(model.recorder?.entry, .lesson(versionId: "v1", activityId: "v1"))
        let state = ActivitiesEditorContainer.screenState(model, app: app)
        XCTAssertEqual(state.canvasContent, "videoRecorder")
        XCTAssertEqual(state.activeID, "v1")
        XCTAssertEqual(state.slideIDs, ["a1", "v1"])
    }

    /// P3: the header and the strip hide from the countdown to the stop, and show otherwise.
    func testTheChromeHidesOnlyWhileRecording() async throws {
        let app = appWithLesson([("a1", "text")])
        let model = editor(app: app, at: "a1", queue: QueueSpy())
        await model.addActivity()
        await model.pickType("video", app: app)
        let recorder = try XCTUnwrap(model.recorder)
        func hidden() -> Bool { ActivitiesEditorContainer.screenState(model, app: app).videoRecorderHidesChrome }
        XCTAssertFalse(hidden())
        recorder.recordTapped()
        XCTAssertTrue(hidden())
        recorder.tick(recorded: 55)
        XCTAssertTrue(hidden())
        recorder.recordTapped()
        XCTAssertFalse(hidden())
        recorder.rail(.countdown)
        recorder.recordTapped()
        XCTAssertTrue(hidden())
        recorder.recordTapped()
        XCTAssertFalse(hidden())
        await recorder.settled()
    }

    func testTheGridsVideoTileOpensTheRecorderWithAPlaceholderChip() async {
        let app = appWithLesson([("a1", "text"), ("a2", "text")])
        let model = editor(app: app, at: "a1", queue: QueueSpy())
        await model.addActivity()
        await model.pickType("video", app: app)
        XCTAssertEqual(model.recorder?.entry, .lesson(versionId: "v1", activityId: nil))
        let state = ActivitiesEditorContainer.screenState(model, app: app)
        XCTAssertEqual(state.canvasContent, "videoRecorder")
        // The server appends the activity, so its chip waits at the end.
        XCTAssertEqual(state.slideIDs, ["a1", "a2", "placeholder"])
        XCTAssertEqual(state.activeID, "placeholder")
    }

    func testSavingANewVideoShowsItsPendingActivity() async {
        let app = appWithLesson([("a1", "text")])
        let queue = QueueSpy()
        let saver = makeSaver(queue: queue, holds: true)
        app.videoSaves = saver
        let model = editor(app: app, at: "a1", queue: queue, saver: saver)
        await model.addActivity()
        await model.pickType("video", app: app)
        let recorder = model.recorder!
        recorder.recordTapped(); recorder.tick(recorded: 3); recorder.recordTapped()
        let save = Task { await recorder.save() }
        for _ in 0..<200 where model.recorder != nil { await Task.yield() }
        let localId = saver.saving[0].localId
        XCTAssertNil(model.recorder)
        let state = ActivitiesEditorContainer.screenState(model, app: app)
        XCTAssertEqual(state.canvasContent, "videoPending")
        XCTAssertEqual(state.slideIDs, ["a1", "local:\(localId)"])
        XCTAssertEqual(state.slideLabels.last, "Video 1, Uploading…")
        XCTAssertEqual(state.activeID, "local:\(localId)")
        // Another chip and back.
        await model.selectSlide("a1", app: app)
        XCTAssertEqual(model.canvasContent, .activity)
        await model.selectSlide("local:\(localId)", app: app)
        XCTAssertEqual(model.canvasContent, .videoPending)
        saver.cancel()
        await save.value
    }

    func testSavingAReplacementShowsThePendingVideoOnItsActivity() async {
        let app = appWithLesson([("a1", "text"), ("v1", "video")])
        let queue = QueueSpy()
        let saver = makeSaver(queue: queue, holds: true)
        app.videoSaves = saver
        let model = editor(app: app, at: "a1", queue: queue, saver: saver)
        await model.selectSlide("v1", app: app)
        model.replaceVideo(app: app)
        let recorder = model.recorder!
        recorder.recordTapped(); recorder.tick(recorded: 3); recorder.recordTapped()
        let save = Task { await recorder.save() }
        for _ in 0..<200 where model.recorder != nil { await Task.yield() }
        let state = ActivitiesEditorContainer.screenState(model, app: app)
        XCTAssertEqual(state.activeID, "v1")
        XCTAssertEqual(state.slideIDs, ["a1", "v1"])
        XCTAssertEqual(state.canvasContent, "videoPending")
        saver.cancel()
        await save.value
        XCTAssertEqual(ActivitiesEditorContainer.screenState(model, app: app).canvasContent, "readOnly")
    }

    func testAPendingVideoBecomesItsActivityOnceAttached() async {
        let app = appWithLesson([("a1", "text")])
        let model = editor(app: app, at: "a1", queue: QueueSpy())
        let attach = VideoAttach(versionId: "v1", activityId: nil, title: "Video 1")
        let pending = ActivitiesEditorMapper.pendingVideoActivities(queued: [queued(localId: "L1", attach: attach)], versionId: "v1")
        await model.selectSlide("local:L1", app: app, pending: pending)
        XCTAssertEqual(model.canvasContent, .videoPending)
        app.activities.upsert(ContentActivity(id: "new1", lessonVersionId: "v1", activityKey: "k-new1", position: 1, kind: "video",
                                              title: "Video 1", document: LiveVideoUploadAPI.videoDocument(videoId: "s1", title: "Video 1"),
                                              estimatedSeconds: nil))
        await model.settlePendingVideo(app: app, pending: [], serverId: { $0 == "L1" ? "s1" : nil })
        XCTAssertEqual(model.activityId, "new1")
        XCTAssertEqual(model.canvasContent, .readOnly)
    }

    /// D18: a refused attach (or a deleted video) leaves no activity to show.
    func testAPendingVideoThatNeverAttachesFallsBackToTheFirstActivity() async {
        let app = appWithLesson([("a1", "text"), ("a2", "text")])
        let model = editor(app: app, at: "a2", queue: QueueSpy())
        let attach = VideoAttach(versionId: "v1", activityId: nil, title: "Video 1")
        let pending = ActivitiesEditorMapper.pendingVideoActivities(queued: [queued(localId: "L1", attach: attach)], versionId: "v1")
        await model.selectSlide("local:L1", app: app, pending: pending)
        await model.settlePendingVideo(app: app, pending: pending, serverId: { _ in nil })
        XCTAssertEqual(model.activityId, "local:L1")
        await model.settlePendingVideo(app: app, pending: [], serverId: { _ in nil })
        XCTAssertEqual(model.activityId, "a1")
        XCTAssertEqual(model.canvasContent, .activity)
    }

    func testLeavingTheRecorderWithAClipAsksFirst() async throws {
        let app = appWithLesson([("a1", "text"), ("a2", "text")])
        let nav = RecordingEditorNavigator()
        let model = editor(app: app, at: "a1", queue: QueueSpy())
        model.navigator = nav
        await model.addActivity()
        await model.pickType("video", app: app)
        let recorder = try XCTUnwrap(model.recorder)
        recorder.recordTapped(); recorder.tick(recorded: 3); recorder.recordTapped()
        await recorder.settled()
        await model.back()
        XCTAssertEqual(recorder.confirm, .discard)
        XCTAssertEqual(nav.pops, 0)
        // Not discarded: the recorder stays, and the next way out is the one that counts.
        recorder.dismissConfirm()
        XCTAssertNotNil(model.recorder)
        await model.selectSlide("a2", app: app)
        XCTAssertEqual(recorder.confirm, .discard)
        recorder.discardConfirmed()
        for _ in 0..<50 { await Task.yield() }
        XCTAssertNil(model.recorder)
        XCTAssertEqual(model.activityId, "a2")
        XCTAssertEqual(model.canvasContent, .activity)
        XCTAssertEqual(nav.pops, 0)
        await recorder.settled()
    }

    func testBackFromAnEmptyRecorderLeavesTheEditor() async {
        let app = appWithLesson([("a1", "text")])
        let nav = RecordingEditorNavigator()
        let model = editor(app: app, at: "a1", queue: QueueSpy())
        model.navigator = nav
        await model.addActivity()
        await model.pickType("video", app: app)
        let recorder = model.recorder!
        await model.back()
        for _ in 0..<50 { await Task.yield() }
        XCTAssertEqual(nav.pops, 1)
        XCTAssertTrue(recorder.isClosed)
        await recorder.settled()
    }

    /// The New Activity page's Video tile: no activity yet, so the editor opens on the recorder.
    func testTheEditorCanOpenOnTheRecorderWithNoActivity() async {
        let app = AppState()
        let nav = RecordingEditorNavigator()
        let queue = QueueSpy()
        let model = ActivitiesEditorContainer.Model.recording(lessonId: "l1", versionId: "v1")
        model.navigator = nav
        XCTAssertEqual(ActivitiesEditorContainer.screenState(model, app: app).canvasContent, "videoRecorder")
        model.makeRecorder = { self.makeRecorderModel(entry: $0, queue: queue) }
        model.openPendingRecorder(app: app)
        XCTAssertEqual(model.recorder?.entry, .lesson(versionId: "v1", activityId: nil))
        XCTAssertEqual(ActivitiesEditorContainer.screenState(model, app: app).slideIDs, ["placeholder"])
        let recorder = model.recorder!
        model.openPendingRecorder(app: app)
        XCTAssertTrue(model.recorder === recorder)
        await recorder.settled()
    }

    func testARecorderThatCannotOpenLeavesNoBlankPage() {
        let nav = RecordingEditorNavigator()
        let model = ActivitiesEditorContainer.Model.recording(lessonId: "l1", versionId: "v1")
        model.navigator = nav
        model.makeRecorder = { _ in nil }
        model.openPendingRecorder(app: AppState())
        XCTAssertEqual(nav.pops, 1)
    }

    // MARK: - video-recorder D18: the editor opened on a video activity

    private func videoActivity(_ id: String, key: String = "k", version: String, position: Int = 0) -> ContentActivity {
        ContentActivity(id: id, lessonVersionId: version, activityKey: key, position: position, kind: "video", title: "Video",
                        document: LiveVideoUploadAPI.videoDocument(videoId: "vid1", title: "Video"), estimatedSeconds: nil)
    }

    private func appWithDraft(_ activities: [ContentActivity]) -> AppState {
        let app = AppState()
        app.lessonVersions.upsert(LessonVersion(id: "ver1", lessonId: "l1", enrollmentId: nil, number: 1, status: .draft,
                                                title: nil, estimatedSeconds: nil, publishedAt: nil))
        activities.forEach { app.activities.upsert($0) }
        return app
    }

    private func videoEntry(poster: String? = nil, playback: String = "https://x/v.m3u8") -> MediaMapEntry {
        MediaMapEntry(url: playback, width: nil, height: nil, kind: "video", playbackUrl: playback, posterUrl: poster,
                      durationSeconds: nil, uploaderName: nil)
    }

    /// A Model on lesson l1, version ver1, with a silent log, opened on the video activity `at`.
    private func videoEditor(app: AppState, actions: ScriptedActivityActions, at id: String = "vi1", pin: String? = nil,
                             log: @escaping (Error, String) -> Void = { _, _ in }) -> ActivitiesEditorContainer.Model {
        let model = ActivitiesEditorContainer.Model(activityId: "", activityKey: "", lessonId: "l1", lessonVersionId: "ver1",
                                                    pinnedVersionId: pin, actions: actions, log: log)
        model.open(app.activities[id]!)
        return model
    }

    func testAVideoPageShowsItsStillAndNoTitle() async {
        let app = appWithDraft([videoActivity("vi1", version: "ver1")])
        app.mergeMedia(["vid1": videoEntry(poster: "https://x/still")])
        let model = ActivitiesEditorContainer.Model.resolving(activityId: "vi1", app: app)
        let state = ActivitiesEditorContainer.screenState(model, app: app)
        XCTAssertEqual([state.readOnlyPosterURL, state.readOnlyTitle], ["https://x/still", ""])
        XCTAssertNil(model.missingStillVideoId(app: app))
        XCTAssertTrue(ActivitiesEditorContainer.pageImageURLs(of: state).contains("https://x/still"))
    }

    func testAMissingStillIsFollowedThenTheDraftReloads() async {
        let app = appWithDraft([videoActivity("vi1", version: "ver1")])
        let actions = ScriptedActivityActions()
        var logged: [String] = []
        let model = videoEditor(app: app, actions: actions, log: { _, context in logged.append(context) })
        XCTAssertEqual(model.missingStillVideoId(app: app), "vid1")
        model.waitForVideo = { _ in false }
        await model.followMissingStill(app: app)
        model.waitForVideo = { _ in throw URLError(.timedOut) }
        await model.followMissingStill(app: app)
        model.waitForVideo = { _ in true }
        let cancelled = Task { await model.followMissingStill(app: app) }
        cancelled.cancel()
        await cancelled.value
        XCTAssertEqual(actions.reloads, 0)
        XCTAssertEqual(logged, ["ActivitiesEditorContainer.followMissingStill"])
        await model.followMissingStill(app: app)
        XCTAssertEqual(actions.reloads, 1)
    }

    // MARK: - video-activity-basics D4, D5, D7, D11, D15: remove from the lesson, delete everywhere

    private var a2: ContentActivity { videoActivity("a2", key: "k-a", version: "ver2") }
    private var z: ContentActivity { videoActivity("z", key: "k-z", version: "ver2", position: 1) }

    /// One video activity per id (key `k-<id>`, all of vid1, in ver1), the editor on `at`. Confirm reads answer allowed, draft;
    /// a video delete or a banner fails the test unless the test swaps it.
    private func deleting(_ ids: [String], at: String = "a", draft: [ContentActivity] = [],
                          steps: [ScriptedActivityActions.Step] = [])
        -> (app: AppState, model: ActivitiesEditorContainer.Model, actions: ScriptedActivityActions) {
        let app = appWithDraft(ids.enumerated().map { videoActivity($1, key: "k-\($1)", version: "ver1", position: $0) })
        let actions = ScriptedActivityActions(deleteSteps: steps, draft: draft)
        let model = videoEditor(app: app, actions: actions, at: at)
        model.readDeleteEverywhere = { _ in .allowed }
        model.readVersionStatus = { _ in .draft }
        model.deleteVideo = { id in XCTFail("deleted video \(id)") }
        model.report = { _, text in XCTFail("banner \(text)") }
        return (app, model, actions)
    }

    private func remove(_ d: (app: AppState, model: ActivitiesEditorContainer.Model, actions: ScriptedActivityActions),
                        everywhere: Bool = false) async {
        await d.model.openDeleteConfirm(app: d.app)
        await d.model.removeVideo(everywhere: everywhere, app: d.app)
    }

    private func shown(_ d: (app: AppState, model: ActivitiesEditorContainer.Model, actions: ScriptedActivityActions))
        -> ActivitiesEditorScreen.State {
        ActivitiesEditorContainer.screenState(d.model, app: d.app)
    }

    func testRemoveOpensTheNextThenThePreviousThenTheGrid() async {
        for (ids, at, next) in [(["a", "b", "c"], "b", "c"), (["a", "b"], "b", "a"), (["a"], "a", "")] {
            let d = deleting(ids, at: at)
            await remove(d)
            XCTAssertEqual(d.actions.deletedIds + [d.model.activityId], [at, next])
            XCTAssertEqual(d.model.canvasContent, next.isEmpty ? .typeGrid : .readOnly)
            XCTAssertEqual(d.actions.savedIds, [])
        }
    }

    func testEverywhereDeletesTheActivityThenTheVideo() async {
        let d = deleting(["a", "b"])
        var order: [String] = [], banners: [String] = []
        d.actions.onDelete = { order.append("activity") }
        d.model.deleteVideo = { order.append($0); throw URLError(.badServerResponse) }
        d.model.report = { banners.append($1) }
        await remove(d, everywhere: true)
        XCTAssertEqual(order, ["activity", "vid1"])
        XCTAssertEqual(banners, ["Removed from the lesson, but couldn't delete the video"])
        XCTAssertEqual(d.model.activityId, "b")
    }

    func testAFailedRemovalKeepsThePageAndTheVideo() async {
        let steps: [[ScriptedActivityActions.Step]] = [[.failure(.other)], [.failure(.notDraft), .failure(.notDraft)]]
        for (failing, id) in zip(steps, ["a", "a2"]) {
            let d = deleting(["a", "b"], draft: [a2], steps: failing)
            var banners: [String] = []
            d.model.report = { banners.append($1) }
            await remove(d, everywhere: true)
            XCTAssertEqual(banners, ["Couldn't remove the video"])
            XCTAssertEqual(d.model.activityId, id)
            XCTAssertFalse(d.model.isDeleting)
        }
    }

    func testAFrozenDraftRetriesOnceByKey() async {
        for failure in [ScriptedActivityActions.Failure.notDraft, .gone] {
            let d = deleting(["a"], draft: [a2], steps: [.failure(failure)])
            await remove(d)
            XCTAssertEqual(d.actions.deletedIds, ["a", "a2"])
            XCTAssertEqual(d.model.lessonVersionId, "ver2")
        }
        let absent = deleting(["a"], draft: [z], steps: [.failure(.gone)])
        absent.app.activities.upsert(z)
        await remove(absent)
        XCTAssertEqual(absent.actions.deletedIds + [absent.model.activityId], ["a", "z"])
    }

    func testTheConfirmReadsTheCounts() async {
        let d = deleting(["a", "b"])
        XCTAssertEqual(shown(d).deleteEverywhereNote, "Checking where it's used…")
        d.model.readDeleteEverywhere = { _ in .published }
        await d.model.openDeleteConfirm(app: d.app)
        XCTAssertEqual(shown(d).deleteEverywhereNote, "Used in a published lesson")
        XCTAssertFalse(shown(d).deleteEverywhereEnabled)
        await remove(d, everywhere: true)
        XCTAssertEqual(d.actions.deletedIds, [])
        d.model.readDeleteEverywhere = { _ in throw URLError(.timedOut) }
        await d.model.openDeleteConfirm(app: d.app)
        XCTAssertEqual(d.model.deleteEverywhereState, .unknown)
        d.model.readDeleteEverywhere = { _ in await d.model.selectSlide("b", app: d.app); return .allowed }
        await d.model.openDeleteConfirm(app: d.app)
        XCTAssertEqual(d.model.deleteEverywhereState, .checking)
    }

    /// D19, D20: once the counts allow, the server's status of the open version decides, not the cached one.
    func testAPublishedVersionCannotDeleteEverywhere() async {
        let d = deleting(["a", "b"])
        var read: [String] = []
        d.model.readVersionStatus = { read.append($0); return .published }
        XCTAssertEqual(d.app.lessonVersions["ver1"]?.status, .draft)
        await d.model.openDeleteConfirm(app: d.app)
        XCTAssertEqual(read, ["ver1"])
        XCTAssertEqual(shown(d).deleteEverywhereNote, "Used in a published lesson")
        XCTAssertFalse(shown(d).deleteEverywhereEnabled)
        await d.model.removeVideo(everywhere: true, app: d.app)
        XCTAssertEqual(d.actions.deletedIds, [])
        for answer in [VideoDeleteEverywhere.otherLessons(2), .unknown] {
            d.model.readDeleteEverywhere = { _ in answer }
            await d.model.openDeleteConfirm(app: d.app)
            XCTAssertEqual(d.model.deleteEverywhereState, answer)
        }
        await d.model.removeVideo(everywhere: false, app: d.app)
        XCTAssertEqual(d.actions.deletedIds, ["a"])
    }

    func testAServerDraftCanDeleteEverywhereWhateverTheCacheHolds() async {
        let d = deleting(["a", "b"])
        d.app.lessonVersions.upsert(LessonVersion(id: "ver1", lessonId: "l1", enrollmentId: nil, number: 1, status: .published,
                                                  title: nil, estimatedSeconds: nil, publishedAt: nil))
        await d.model.openDeleteConfirm(app: d.app)
        XCTAssertTrue(shown(d).deleteEverywhereEnabled)
        XCTAssertEqual(shown(d).deleteEverywhereNote, "")
    }

    func testAFailedStatusReadCannotDeleteEverywhere() async {
        for failure in [URLError(.timedOut), APIHTTPError(status: 404, message: "x", details: [:])] as [Error] {
            let d = deleting(["a", "b"])
            d.model.readVersionStatus = { _ in throw failure }
            await d.model.openDeleteConfirm(app: d.app)
            XCTAssertEqual(shown(d).deleteEverywhereNote, "Couldn't check where it's used")
            XCTAssertFalse(shown(d).deleteEverywhereEnabled)
            await d.model.removeVideo(everywhere: false, app: d.app)
            XCTAssertEqual(d.actions.deletedIds, ["a"])
        }
    }

    /// Checking until both answers are in; one that comes after the page was left is dropped.
    func testALateStatusIsDropped() async {
        for answer in [LessonVersion.Status.draft, .published] {
            let d = deleting(["a", "b"])
            d.model.readVersionStatus = { _ in
                XCTAssertEqual(d.model.deleteEverywhereState, .checking)
                await d.model.selectSlide("b", app: d.app)
                return answer
            }
            await d.model.openDeleteConfirm(app: d.app)
            XCTAssertEqual(d.model.deleteEverywhereState, .checking)
        }
    }

    func testTheStatusReadLeavesUnsavedEditsAndTheStoresAlone() async {
        let d = deleting(["a", "b"])
        let api = StubAPIClient()
        api.stub("GET", "/api/lesson-versions/ver1", json: #"{"version":{"id":"ver1","lessonId":"l1","enrollmentId":null,"number":1,"status":"PUBLISHED","title":null,"estimatedSeconds":null,"publishedAt":null},"activities":[],"media":{}}"#)
        let live = ActivityActions(api: api, state: d.app)
        d.model.readVersionStatus = { try await live.versionStatus(id: $0) }
        d.model.changeBackground(.colour("#123456"), app: d.app)
        let unsaved = d.model.document
        XCTAssertNotEqual(unsaved, d.app.activities["a"]?.document)
        await d.model.openDeleteConfirm(app: d.app)
        XCTAssertEqual(shown(d).deleteEverywhereNote, "Used in a published lesson")
        XCTAssertEqual(d.model.document, unsaved)
        XCTAssertTrue(shown(d).canSave)
        XCTAssertEqual(d.app.activities(forVersion: "ver1").map(\.id), ["a", "b"])
        XCTAssertEqual(d.app.lessonVersions["ver1"]?.status, .draft)
    }

    func testChoicesAreIgnoredWhileDeleting() async {
        let d = deleting(["a", "b"])
        d.model.makeRecorder = { _ in XCTFail("deleting"); return nil }
        d.model.makePlayer = { XCTFail("deleting"); return FakeInlinePlayer() }
        d.app.mergeMedia(["vid1": videoEntry()])
        d.actions.onDelete = {
            d.model.replaceVideo(app: d.app)
            d.model.videoTapped(app: d.app)
            await d.model.removeVideo(everywhere: false, app: d.app)
        }
        await remove(d)
        XCTAssertEqual(d.actions.deletedIds, ["a"])
    }

    // MARK: - final review: the page's video follows the store, and a removal holds the page still

    /// The open page's activity, its document replaced by one of video `videoId` (what a Replace's save or a reload does).
    private func replaceVideo(of activity: ContentActivity, with videoId: String, in app: AppState) {
        app.activities.upsert(ContentActivity(id: activity.id, lessonVersionId: activity.lessonVersionId, activityKey: activity.activityKey,
                                              position: activity.position, kind: "video", title: "Video",
                                              document: LiveVideoUploadAPI.videoDocument(videoId: videoId, title: "Video"),
                                              estimatedSeconds: nil))
    }

    func testAReplacedVideoIsTheOneTappedConfirmedAndDeleted() async {
        let d = deleting(["a", "b"])
        d.app.mergeMedia(["vid1": videoEntry(playback: "https://x/old.m3u8"), "vid2": videoEntry(playback: "https://x/new.m3u8")])
        var players: [FakeInlinePlayer] = []
        d.model.makePlayer = { let p = FakeInlinePlayer(); players.append(p); return p }
        d.model.videoTapped(app: d.app)
        replaceVideo(of: d.app.activities["a"]!, with: "vid2", in: d.app)
        d.model.videoTapped(app: d.app)
        XCTAssertEqual(players.map { $0.urls.map(\.absoluteString) }, [["https://x/old.m3u8"], ["https://x/new.m3u8"]])
        XCTAssertEqual(players.map(\.stops), [1, 0])
        var read: [String] = [], deleted: [String] = []
        d.model.readDeleteEverywhere = { read.append($0); return .allowed }
        d.model.deleteVideo = { deleted.append($0) }
        await remove(d, everywhere: true)
        XCTAssertEqual(read + deleted, ["vid2", "vid2"])
    }

    func testAConfirmReadForAnotherVideoDeletesNothing() async {
        let d = deleting(["a", "b"])
        await d.model.openDeleteConfirm(app: d.app)
        replaceVideo(of: d.app.activities["a"]!, with: "vid2", in: d.app)
        await d.model.removeVideo(everywhere: true, app: d.app)
        XCTAssertEqual(d.actions.deletedIds, [])
        XCTAssertEqual(d.model.activityId, "a")
    }

    func testNavigationIsIgnoredWhileDeleting() async {
        let d = deleting(["a", "b"])
        var seen: [(String, ActivitiesEditorContainer.Model.CanvasContent, String?)] = []
        d.actions.onDelete = {
            await d.model.selectSlide("b", app: d.app)
            await d.model.addActivity()
            await d.model.back()
            await d.model.done()
            seen.append((d.model.activityId, d.model.canvasContent, d.model.insertAfterID))
        }
        await remove(d)
        XCTAssertEqual(seen.count, 1)
        XCTAssertEqual(seen[0].0, "a")
        XCTAssertEqual(seen[0].1, .readOnly)
        XCTAssertNil(seen[0].2)
        XCTAssertEqual(d.model.activityId, "b")
    }

    func testAMissingStillFollowsTheNewDraftsRow() async {
        let d = deleting(["a"], draft: [a2])
        d.app.mergeMedia(["vid1": videoEntry()])
        d.model.waitForVideo = { _ in true }
        d.app.activities.upsert(a2)
        await d.model.followMissingStill(app: d.app)
        XCTAssertEqual([d.model.activityId, d.model.lessonVersionId], ["a2", "ver2"])
    }

    func testAnEmptyNewDraftIsFollowedByVersion() async {
        let d = deleting(["a"], steps: [.failure(.gone)])
        d.app.lessonVersions.upsert(LessonVersion(id: "ver2", lessonId: "l1", enrollmentId: nil, number: 2, status: .draft,
                                                  title: nil, estimatedSeconds: nil, publishedAt: nil))
        await remove(d)
        XCTAssertEqual(d.model.lessonVersionId, "ver2")
        XCTAssertEqual(d.model.canvasContent, .typeGrid)
    }

    // MARK: - Owner walk 2026-11-25: the confirm's "Delete video everywhere" toggle

    func testTheEverywhereToggleStartsOffAndDecidesTheDelete() async {
        let d = deleting(["a", "b"])
        var deleted: [String] = []
        d.model.deleteVideo = { deleted.append($0) }
        await d.model.openDeleteConfirm(app: d.app)
        XCTAssertFalse(shown(d).deleteEverywhereOn)
        d.model.setDeleteEverywhere(true)
        XCTAssertTrue(shown(d).deleteEverywhereOn)
        await d.model.confirmVideoDelete(app: d.app)
        XCTAssertEqual(d.actions.deletedIds, ["a"])
        XCTAssertEqual(deleted, ["vid1"])
    }

    func testTheEverywhereToggleOffRemovesFromTheLessonOnly() async {
        let d = deleting(["a", "b"])
        await d.model.openDeleteConfirm(app: d.app)
        await d.model.confirmVideoDelete(app: d.app)
        XCTAssertEqual(d.actions.deletedIds, ["a"])
    }

    func testTheEverywhereToggleStaysOffWhenNotAllowedAndResetsOnReopen() async {
        let d = deleting(["a", "b"])
        await d.model.openDeleteConfirm(app: d.app)
        d.model.setDeleteEverywhere(true)
        d.model.readDeleteEverywhere = { _ in .otherLessons(2) }
        await d.model.openDeleteConfirm(app: d.app)
        XCTAssertFalse(shown(d).deleteEverywhereOn)
        d.model.setDeleteEverywhere(true)
        XCTAssertFalse(shown(d).deleteEverywhereOn)
        await d.model.confirmVideoDelete(app: d.app)
        XCTAssertEqual(d.actions.deletedIds, ["a"])
    }

    // MARK: - video-activity-basics D3, D12: tap to play inline

    @MainActor
    private final class FakeInlinePlayer: VideoPlaying {
        var elapsed: Double = 0
        var isPlaying = false
        var isReady = true
        let layer: CALayer? = CALayer()
        private(set) var loads = 0
        private(set) var stops = 0
        private(set) var urls: [URL] = []
        func load(url: URL, duration: Double) { loads += 1; urls.append(url) }
        func play() { isPlaying = true }
        func pause() { isPlaying = false }
        func seek(to seconds: Double) { elapsed = seconds }
        func skip(by seconds: Double) { elapsed += seconds }
        func stop() { stops += 1; isPlaying = false }
    }

    /// An editor on video page vi1 (of vi1, vi2) whose player is `player`; `playback` is the stream vid1 has.
    private func playing(_ player: FakeInlinePlayer, playback: String? = "https://x/v.m3u8")
        -> (AppState, ActivitiesEditorContainer.Model) {
        let app = appWithDraft([videoActivity("vi1", version: "ver1"), videoActivity("vi2", version: "ver1", position: 1)])
        app.mergeMedia(["vid1": MediaMapEntry(url: "https://x/v", width: nil, height: nil, kind: "video", playbackUrl: playback,
                                              posterUrl: "https://x/still", durationSeconds: nil, uploaderName: nil)])
        let model = videoEditor(app: app, actions: ScriptedActivityActions())
        model.makePlayer = { player }
        model.makeRecorder = { self.makeRecorderModel(entry: $0, queue: QueueSpy()) }
        return (app, model)
    }

    /// Owner walk 2026-11-25: the play glyph hides while playing; the scrubber shows once loaded and scrubbing pauses.
    func testTheInlineScrubberAndPlayGlyphFollowThePlayer() {
        let player = FakeInlinePlayer()
        let (app, model) = playing(player)
        var shown = ActivitiesEditorContainer.screenState(model, app: app)
        XCTAssertFalse(shown.videoScrubberVisible)
        XCTAssertFalse(shown.videoPlaying)
        model.videoTapped(app: app)
        shown = ActivitiesEditorContainer.screenState(model, app: app)
        XCTAssertTrue(shown.videoScrubberVisible)
        XCTAssertTrue(shown.videoPlaying)
        model.setVideoScrubbing(true)
        XCTAssertFalse(player.isPlaying)
        model.seekVideo(to: 3)
        XCTAssertEqual(ActivitiesEditorContainer.screenState(model, app: app).videoElapsed, 3)
        model.setVideoScrubbing(false)
        XCTAssertTrue(player.isPlaying)
        model.videoTapped(app: app)
        model.setVideoScrubbing(true)
        model.setVideoScrubbing(false)
        XCTAssertFalse(player.isPlaying)
    }

    func testATapPlaysAndPausesTheVideo() {
        let player = FakeInlinePlayer()
        let (app, model) = playing(player)
        XCTAssertEqual(player.loads, 0)
        model.videoTapped(app: app)
        XCTAssertTrue(player.isPlaying)
        XCTAssertTrue(model.videoLayer === player.layer)
        model.videoTapped(app: app)
        XCTAssertFalse(player.isPlaying)
        model.videoTapped(app: app)
        XCTAssertTrue(player.isPlaying)
        XCTAssertEqual(player.loads, 1)
    }

    func testATapWithNoStreamDoesNothing() {
        for playback in [nil, ""] {
            let player = FakeInlinePlayer()
            let (app, model) = playing(player, playback: playback)
            model.videoTapped(app: app)
            XCTAssertFalse(player.isPlaying)
            XCTAssertNil(model.videoLayer)
        }
    }

    func testLeavingOrBackgroundingStopsTheVideo() async {
        let leaving: [(ActivitiesEditorContainer.Model, AppState) async -> Void] = [
            { m, app in await m.selectSlide("vi2", app: app) },
            { m, _ in await m.addActivity() },
            { m, _ in await m.back() },
            { m, app in m.replaceVideo(app: app) }
        ]
        for leave in leaving {
            let player = FakeInlinePlayer()
            let (app, model) = playing(player)
            model.videoTapped(app: app)
            await leave(model, app)
            XCTAssertEqual(player.stops, 1)
            XCTAssertNil(model.videoLayer)
        }
        let player = FakeInlinePlayer()
        let (app, model) = playing(player)
        model.videoTapped(app: app)
        model.pauseVideo()
        XCTAssertFalse(player.isPlaying)
        XCTAssertNotNil(model.videoLayer)
    }

    /// Replace video is reachable in a lesson whose only activity is a video.
    private func assertReplaceVideoOpens(app: AppState, on id: String) {
        let queue = QueueSpy()
        let model = ActivitiesEditorContainer.Model.resolving(activityId: id, app: app)
        model.makeRecorder = { self.makeRecorderModel(entry: $0, queue: queue) }
        XCTAssertEqual(model.phase, .ready)
        XCTAssertEqual(model.canvasContent, .readOnly)
        XCTAssertEqual(ActivitiesEditorContainer.screenState(model, app: app).readOnlyKind, "video")
        model.replaceVideo(app: app)
        XCTAssertEqual(model.recorder?.entry, .lesson(versionId: "ver1", activityId: id))
    }

    func testAVideoOnlyLessonOpensOnItsVideoWithReplaceVideo() {
        assertReplaceVideoOpens(app: appWithDraft([videoActivity("vi1", version: "ver1")]), on: "vi1")
    }

    func testAMixedLessonOpensOnItsVideoAndItsTextStaysEditable() async {
        let text = ContentActivity(id: "a1", lessonVersionId: "ver1", activityKey: "k-a1", position: 0, kind: "text", title: "Text",
                                   document: ActivityNewContainer.textDocument(title: "Text"), estimatedSeconds: nil)
        let app = appWithDraft([text, videoActivity("vi1", version: "ver1", position: 1)])
        assertReplaceVideoOpens(app: app, on: "vi1")
        let model = ActivitiesEditorContainer.Model.resolving(activityId: "vi1", app: app)
        XCTAssertEqual(ActivitiesEditorContainer.screenState(model, app: app).slideIDs, ["a1", "vi1"])
        await model.selectSlide("a1", app: app)
        XCTAssertEqual(model.canvasContent, .activity)
        XCTAssertEqual(ActivitiesEditorContainer.Model.resolving(activityId: "a1", app: app).canvasContent, .activity)
    }

    /// The same, for a slide of a lesson whose draft is not loaded.
    func testLoadOpensADraftsVideoReadOnly() async {
        let app = appWithActivityOutsideADraft()
        let row = videoActivity("a2", key: "k1", version: "ver2")
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "", phase: .loading,
                                                    actions: ScriptedActivityActions(draft: [row]), log: { _, _ in })
        await model.load(app: app)
        XCTAssertEqual(model.phase, .ready)
        XCTAssertEqual(model.canvasContent, .readOnly)
        XCTAssertEqual(model.kind, "video")
        XCTAssertEqual(model.lessonVersionId, "ver2")
    }

    // MARK: - One save at a time

    /// Three saves started together run one after another: never two PUTs at once.
    func testConcurrentSavesRunOneAtATime() async {
        let actions = ScriptedActivityActions(saveDelayNanoseconds: 20_000_000)
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1", actions: actions)
        let first = Task { await model.retry() }
        let second = Task { await model.retry() }
        let third = Task { await model.retry() }
        await first.value; await second.value; await third.value
        XCTAssertEqual(actions.savedIds.count, 3)
        XCTAssertEqual(actions.maxConcurrentSaves, 1)
        XCTAssertFalse(model.isSaving)
    }

    // MARK: - activity-preview-edit: text pages open in Preview and edit in place (D1, D2, D13, D26, D27, D29, D31)

    private func textModel(objects: Int, actions: ScriptedActivityActions? = nil,
                           document: ActivityDocument? = nil, themeId: String? = nil) -> ActivitiesEditorContainer.Model {
        var document = document ?? ActivityNewContainer.textDocument(title: "Text")
        for index in 0..<objects {
            document = ActivitiesEditorMapper.appendObject(to: document, centerY: Double(300 + 200 * index), in: .builtIn).document
        }
        if let themeId { document.themeId = themeId }
        return ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1", document: document,
                                               actions: actions ?? ScriptedActivityActions())
    }

    func testAnUnthemedTextPageStartsWithSelectDisabledAndBlankSlateAppliesOnSelect() async {
        let model = textModel(objects: 1)
        model.enterEdit(at: .zero)
        await model.openTextThemeSheet(app: AppState())
        XCTAssertTrue(model.themeSheetOpen); XCTAssertNil(model.markedThemeID); XCTAssertFalse(model.themeSheetSelectEnabled)
        let before = model.document
        model.markTheme(ActivitiesEditorContainer.Model.blankSlateID)
        XCTAssertEqual(model.document, before)
        await model.confirmThemeSheet(app: AppState())
        XCTAssertEqual(model.document.background.color.uppercased(), "#FFFFFF"); XCTAssertFalse(model.themeSheetOpen)
    }

    private func screenState(_ model: ActivitiesEditorContainer.Model) -> ActivitiesEditorScreen.State {
        ActivitiesEditorContainer.screenState(model, app: AppState())
    }

    private func activity(id: String, kind: String) -> ContentActivity {
        ContentActivity(id: id, lessonVersionId: "v1", activityKey: "k-\(id)", position: 0, kind: kind, title: id,
                        document: ActivityNewContainer.textDocument(title: id), estimatedSeconds: nil)
    }

    /// Objects reaching y 1400, one rotated 30 degrees, two inline actions (160 wu of rows).
    private static let tallText: ActivityDocument = {
        func object(_ id: String, y: Double, rotation: Double) -> JSONValue {
            .object(["id": .string(id), "role": .string("body"), "text": .string("Line \(id)"), "font": .string("sans"),
                     "weight": .number(700), "size": .number(40), "lineHeight": .number(1.25), "color": .string("#FFFFFF"),
                     "alignment": .string("center"), "marks": .array([]), "highlights": .array([]),
                     "transform": .object(["x": .number(220), "y": .number(y), "width": .number(392), "scale": .number(1),
                                           "rotation": .number(rotation)])])
        }
        let base = ActivityNewContainer.textDocument(title: "Text")
            .updating { $0[path: ["content", "objects"]] = .array([object("o1", y: 300, rotation: 0), object("o2", y: 900, rotation: 30),
                                                                    object("o3", y: 1400, rotation: 0)]) }
        return ActivitiesEditorMapper.applyActions([
            .init(id: "x1", kind: .write, label: "One", placement: .inline, value: "", body: ""),
            .init(id: "x2", kind: .write, label: "Two", placement: .inline, value: "", body: "")
        ], to: base)
    }()

    func testATextPageOpensInPreviewAndATapEntersEdit() async {
        let model = textModel(objects: 1)
        XCTAssertEqual(screenState(model).pageMode, "preview")
        await model.tapObject(0)
        XCTAssertEqual(model.editingIndex, -1, "Preview selects nothing")
        model.enterEdit(at: CGPoint(x: 220, y: 300))
        XCTAssertEqual(screenState(model).pageMode, "edit")
        XCTAssertEqual(model.editingIndex, -1)
        await model.tapObject(0)
        XCTAssertEqual(model.editingIndex, 0)
    }

    /// D27: in Preview a tap on the empty page, an edit and a drop on the trash change nothing.
    func testPreviewIgnoresEveryEditingCommand() async {
        let actions = ScriptedActivityActions()
        let model = textModel(objects: 1, actions: actions)
        let before = model.document
        model.tapEmpty(at: CGPoint(x: 220, y: 600))
        model.edit(.init(index: 0, text: "Typed"))
        await model.dropDelete(objectIndex: 0)
        XCTAssertEqual(model.document, before)
        XCTAssertEqual(model.editingIndex, -1)
        XCTAssertTrue(actions.savedIds.isEmpty)
    }

    func testAnEmptyTextPageStartsANewTextAndACreatedOneOpensInEdit() {
        let empty = textModel(objects: 0)
        XCTAssertEqual(empty.pageMode, .preview)
        empty.enterEdit(at: CGPoint(x: 220, y: 300))
        XCTAssertEqual(empty.editingIndex, 0)
        NewTextActivity.shared.note("new1")
        let created = textModel(objects: 0)
        created.open(activity(id: "new1", kind: "text"))
        XCTAssertEqual(created.pageMode, .edit)
    }

    /// D26: the note is taken once, and only for its own activity.
    func testACreatedNoteIsTakenOnceAndOnlyByItsActivity() {
        NewTextActivity.shared.note("new2")
        let other = textModel(objects: 0)
        other.open(activity(id: "other", kind: "text"))
        XCTAssertEqual(other.pageMode, .preview)
        other.open(activity(id: "new2", kind: "text"))
        XCTAssertEqual(other.pageMode, .edit)
        other.open(activity(id: "new2", kind: "text"))
        XCTAssertEqual(other.pageMode, .preview)
    }

    /// D26: the New Activity page replaces itself with the editor, whose onAppear takes the note — once, per id.
    func testOnAppearTakesTheNoteAndOnlyTheCreatedActivityOpensInEdit() {
        NewTextActivity.shared.note("a1")
        let created = textModel(objects: 0)
        XCTAssertEqual(created.pageMode, .preview)
        created.takeNewTextNote()
        XCTAssertEqual(created.pageMode, .edit)
        let second = textModel(objects: 0)
        second.takeNewTextNote()
        XCTAssertEqual(second.pageMode, .preview)
    }

    func testResolvingNeverTakesTheNote() {
        let app = appWithLesson([("a1", "text")])
        app.lessonVersions.upsert(LessonVersion(id: "v1", lessonId: "l1", enrollmentId: nil, number: 1, status: .draft, title: nil, estimatedSeconds: nil, publishedAt: nil))
        NewTextActivity.shared.note("a1")
        let model = ActivitiesEditorContainer.Model.resolving(activityId: "a1", app: app)
        XCTAssertEqual(model.pageMode, .preview)
        XCTAssertTrue(NewTextActivity.shared.take("a1"))
    }

    /// The image picker leaves the page mode alone.
    func testThePickersLeaveThePageMode() {
        let model = textModel(objects: 1)
        model.navigator = RecordingEditorNavigator()
        model.enterEdit(at: .zero)
        model.pickImage()
        let mailbox = ActivityBackgroundPick()
        mailbox.deliver(mediaId: "m1", for: model.activityId)
        model.takeBackgroundPick(mailbox)
        XCTAssertEqual(model.pageMode, .edit)
    }

    func testLeavingEditCommitsTypingButAddsNoSave() async {
        let actions = ScriptedActivityActions()
        let model = textModel(objects: 1, actions: actions)
        model.enterEdit(at: .zero)
        model.changeBackground(.colour("#112233"))
        await model.exitEdit()
        XCTAssertEqual(model.pageMode, .preview)
        XCTAssertEqual(actions.savedDocuments.count, 0)
        model.enterEdit(at: .zero)
        await model.tapObject(0)
        model.edit(.init(index: 0, text: "Typed"))
        await model.exitEdit()
        XCTAssertEqual(actions.savedDocuments.count, 1)
        XCTAssertEqual(model.editingIndex, -1)
    }

    func testAChipResetsToPreview() async {
        let app = appWithLesson([("a1", "text"), ("a2", "text")])
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k-a1",
                                                    document: app.activities["a1"]!.document, actions: ScriptedActivityActions())
        model.enterEdit(at: .zero)
        XCTAssertEqual(model.pageMode, .edit)
        await model.selectSlide("a2", app: app)
        XCTAssertEqual(model.pageMode, .preview)
    }

    /// D2: switching mode must not re-create the screen, which would cut its transition.
    func testChangingTheModeNeverBumpsTheScreenGeneration() async {
        let model = textModel(objects: 1)
        let generation = model.screenGeneration
        model.enterEdit(at: .zero)
        await model.exitEdit()
        XCTAssertEqual(model.screenGeneration, generation)
    }

    /// Only text and Bible pages have the two modes.
    func testOtherKindsHaveNoPageMode() {
        let model = ActivitiesEditorContainer.Model(activityId: "p1", activityKey: "kp", document: .poll(.empty, background: "#000000"),
                                                    kind: "poll", actions: ScriptedActivityActions())
        model.enterEdit(at: .zero)
        XCTAssertEqual(screenState(model).pageMode, "")
    }

    /// D27: Preview draws what the player draws, so labels, effects and marks come from the document.
    func testPreviewCarriesTheObjectsLabelsEffectsAndMarks() {
        let document = ActivityNewContainer.textDocument(title: "Text").updating {
            $0[path: ["content", "objects"]] = .array([.object([
                "id": .string("o1"), "text": .string("Hello"), "font": .string("sans"), "weight": .number(400), "size": .number(30),
                "color": .string("#FFFFFF"), "alignment": .string("center"), "label": .string("solidDark"),
                "effect": .string("neon"),
                "marks": .array([.object(["start": .number(0), "end": .number(2), "kind": .string("bold")])]),
                "transform": .object(["x": .number(220), "y": .number(400), "width": .number(392), "scale": .number(1), "rotation": .number(0)])
            ])])
        }
        let state = screenState(textModel(objects: 0, document: document))
        XCTAssertEqual(state.objectLabels, ["solidDark"])
        XCTAssertEqual(state.objectEffects, ["neon"])
        XCTAssertEqual(state.objectMarks, [[.init(start: 0, end: 2, kind: .bold)]])
    }

    func testThePreviewAndThePlayerUseOnePageHeight() throws {
        let model = textModel(objects: 0, document: Self.tallText)
        let extent = try XCTUnwrap(ActivityViewerMapper.objectExtent(of: Self.tallText, in: .builtIn))
        XCTAssertEqual(screenState(model).textContentExtent, extent)
        let placed = ActivityCanvas<AnyView>.placement(viewportHeight: 956, contentExtent: extent.lowerBound...(extent.upperBound + 160), unit: 1)
        let payload = LessonVersionPayload(
            version: LessonVersion(id: "v1", lessonId: "l1", enrollmentId: nil, number: 1, status: .draft,
                                   title: "Day 1", estimatedSeconds: nil, publishedAt: nil),
            activities: [ContentActivity(id: "a0", lessonVersionId: "v1", activityKey: "k0", position: 0, kind: "text",
                                         title: "T", document: Self.tallText, estimatedSeconds: nil)],
            media: [:])
        XCTAssertEqual(ActivityViewerMapper.pageHeights(payload, size: CGSize(width: 440, height: 956), catalogue: .builtIn)[0], Double(placed.pageHeight), accuracy: 0.01)
    }

    // MARK: - line-art-editing: line art on a text page (D5, D10, D11, D12, D21, D23, D24, D26)

    private var lineArtLibrary: [LineArtDrawing] {
        [LineArtDrawing(key: "dove", name: "Dove", kind: "object", w: 169.7, h: 212, tags: ["peace"],
                        strokes: [LineArtStroke(d: "M0,0 L1,1", tone: nil, opacity: nil, dash: nil, fill: nil)]),
         LineArtDrawing(key: "waves", name: "Waves", kind: "edge", w: 212, h: 51.7, tags: ["peace"],
                        strokes: [LineArtStroke(d: "M0,9", tone: nil, opacity: nil, dash: nil, fill: nil)])]
    }

    private func add(_ key: String, to model: ActivitiesEditorContainer.Model, app: AppState) async {
        await model.openLineArtPicker(swap: nil, app: app); model.lineArtPicker?.mark(key); await model.confirmLineArtPicker()
    }

    func testAddSelectSwapCancelAndDeleteOnATextPage() async throws {
        let app = AppState(); app.lineArt = lineArtLibrary
        let model = textModel(objects: 1)
        await add("dove", to: model, app: app)
        var entry = try XCTUnwrap(model.document.lineArt?.first)
        XCTAssertEqual([entry.artKey, entry.color], ["dove", "#FFFFFF"]); XCTAssertEqual([entry.x, entry.width, entry.rotation], [220, 200, 0])
        XCTAssertEqual(model.selectedLineArtID, entry.id); XCTAssertNil(model.lineArtPicker)
        await model.tapObject(0); XCTAssertNil(model.selectedLineArtID)                     // D26: one selection at a time
        model.selectLineArt(entry.id); XCTAssertLessThan(model.editingIndex, 0)
        model.editLineArt(.init(id: entry.id, x: 100, y: 200, width: 320, rotation: 45)); model.setLineArtColor("#112233")
        await model.openLineArtPicker(swap: entry.id, app: app)
        XCTAssertEqual(model.lineArtPicker?.markedKey, "dove")
        let before = model.document
        model.lineArtPicker?.mark("waves"); model.cancelLineArtPicker()
        XCTAssertEqual(model.document, before)
        await model.openLineArtPicker(swap: entry.id, app: app); model.lineArtPicker?.mark("waves"); await model.confirmLineArtPicker()
        let id = entry.id; entry = try XCTUnwrap(model.document.lineArt?.first)
        XCTAssertEqual([entry.id, entry.artKey, entry.color], [id, "waves", "#112233"])
        XCTAssertEqual([entry.x, entry.y, entry.width, entry.rotation], [100, 200, 320, 45])
        await model.deleteLineArt(id)
        XCTAssertEqual(model.document.lineArt, []); XCTAssertNil(model.selectedLineArtID)
    }

    func testADrawingMovesOnAThemedPageAndTheToolDisablesAtTwelve() async throws {
        let app = AppState(); app.lineArt = lineArtLibrary
        let model = textModel(objects: 1, themeId: "sage")
        XCTAssertNotNil(model.lineArtSwatches)
        XCTAssertTrue(ActivitiesEditorMapper.pageBarTools(kind: "text", isFlow: false).contains(.lineArt))
        for _ in 0..<12 { await add("dove", to: model, app: app) }
        XCTAssertEqual(model.document.lineArt?.count, 12); XCTAssertFalse(model.lineArtToolEnabled)
        await model.openLineArtPicker(swap: nil, app: app)
        XCTAssertNil(model.lineArtPicker)
        let id = try XCTUnwrap(model.document.lineArt?.first?.id)
        model.editLineArt(.init(id: id, x: 50, y: 60, width: nil, rotation: nil))
        XCTAssertEqual(model.document.lineArt?.first?.x, 50)
    }

    // MARK: - line-art-editing: line art on a cover (D4, D10, D12, D14, D15, D24, D25, D26)

    private func summitCover() async -> (ActivitiesEditorContainer.Model, AppState) {
        let (model, app) = coverModel()
        app.lineArt = lineArtLibrary
        model.enterCoverEdit()
        await model.selectDesign(.summit, app: app)
        return (model, app)
    }

    func testTheDesignsDrawingIsWrittenOnItsFirstEditAndDeleteLeavesAnEmptyArray() async throws {
        let (model, _) = await summitCover()
        model.selectLineArt("design")
        XCTAssertNil(model.document.lineArt); XCTAssertEqual(model.selectedLineArtID, "design")
        model.setLineArtColor("#FF0000")
        let entry = try XCTUnwrap(model.document.lineArt?.first)
        XCTAssertEqual([entry.artKey, entry.color], ["mountain", "#FF0000"]); XCTAssertEqual(model.selectedLineArtID, entry.id)
        await model.deleteLineArt(entry.id)
        XCTAssertEqual(model.document.raw[path: ["content", "lineArt"]], .array([])); XCTAssertNil(model.selectedLineArtID)
    }

    func testAddingToACoverUsesTheDesignsFirstColourKeepsTheDefaultAndStopsAtTwelve() async throws {
        let (model, app) = await summitCover()
        XCTAssertEqual(model.lineArtSwatches, LineArtPalette.coverPage(.summit, in: .builtIn))
        await model.selectCoverTool(.lineArt, app: app); model.lineArtPicker?.mark("waves"); await model.confirmLineArtPicker()
        let art = try XCTUnwrap(model.document.lineArt)
        XCTAssertEqual(art.map(\.artKey), ["mountain", "waves"])
        XCTAssertEqual(art.last?.color, LineArtPalette.coverPage(.summit, in: .builtIn).first)
        XCTAssertEqual([art.last?.x, art.last?.width], [220, 440]); XCTAssertEqual(model.selectedLineArtID, art.last?.id)
        await model.selectCoverTool(.elements)
        XCTAssertNil(model.selectedLineArtID)   // D26
        for _ in 0..<10 { await model.selectCoverTool(.lineArt, app: app); model.lineArtPicker?.mark("dove"); await model.confirmLineArtPicker() }
        XCTAssertEqual(model.document.lineArt?.count, 12); XCTAssertFalse(model.lineArtToolEnabled)   // D24
    }

    func testADesignChangeKeepsTheDrawingAndResetRemovesIt() async throws {
        let (model, app) = await summitCover()
        model.selectLineArt("design"); model.editLineArt(.init(id: "design", x: 100, y: 100, width: 300, rotation: 45))
        let moved = try XCTUnwrap(model.document.lineArt)
        await model.selectCoverTool(.design, app: app); model.markTheme("frame"); await model.confirmThemeSheet(app: app)
        // theme-artwork D12: the moved (edited) drawing is kept as it is, and a switch clears the selection.
        XCTAssertEqual(model.document.lineArt, moved); XCTAssertNil(model.selectedLineArtID)
        await model.openResetCover(); await model.confirmResetCover()
        XCTAssertNil(model.document.raw[path: ["content", "lineArt"]]); XCTAssertNil(model.selectedLineArtID)
    }
}

// MARK: - Doubles

@MainActor
final class RecordingEditorNavigator: ActivitiesEditorNavigating {
    var pushed: [UI2Destination] = []
    var replaced: [UI2Destination] = []
    var pops = 0
    /// Destinations pushed together in one path write (`pushAll`).
    var pushedTogether: [[UI2Destination]] = []
    func push(_ destination: UI2Destination) { pushed.append(destination) }
    func pushAll(_ destinations: [UI2Destination]) { pushedTogether.append(destinations) }
    func replace(with destination: UI2Destination) { replaced.append(destination) }
    func pop() { pops += 1 }
}

/// The editor's Actions, scripted: each `save` takes the next step; `reloadDraft` returns `draft`.
@MainActor
final class ScriptedActivityActions: ActivityActionsProtocol {
    enum Failure { case notDraft, gone, locked, other }
    enum Step { case success, failure(Failure) }

    private struct Other: Error {}

    private var steps: [Step]
    private var deleteSteps: [Step]
    /// Runs inside `delete`, after the id is recorded and before its step.
    var onDelete: () async -> Void = {}
    private let draft: [ContentActivity]
    private let reloadFails: Bool
    private let saveDelayNanoseconds: UInt64
    private var activeSaves = 0
    private(set) var maxConcurrentSaves = 0
    private(set) var savedIds: [String] = []
    private(set) var savedDocuments: [ActivityDocument] = []
    /// The title each `save` was asked to send, a failed one's included; nil = none.
    private(set) var savedTitles: [String?] = []
    private(set) var deletedIds: [String] = []
    private(set) var reloads = 0
    /// The version ids `reloadVersion(id:)` was asked for.
    private(set) var versionReloads: [String] = []

    init(save: [Step] = [], deleteSteps: [Step] = [], draft: [ContentActivity] = [], reloadFails: Bool = false,
         saveDelayNanoseconds: UInt64 = 0) {
        steps = save
        self.deleteSteps = deleteSteps
        self.draft = draft
        self.reloadFails = reloadFails
        self.saveDelayNanoseconds = saveDelayNanoseconds
    }

    func reloadDraft(lessonId: String) async throws -> [ContentActivity] {
        reloads += 1
        if reloadFails { throw Other() }
        return draft
    }

    func reloadVersion(id: String) async throws -> [ContentActivity] {
        versionReloads.append(id)
        if reloadFails { throw Other() }
        return draft
    }

    func save(activityId: String, title: String?, document: ActivityDocument) async throws {
        savedIds.append(activityId)
        savedTitles.append(title)
        activeSaves += 1
        maxConcurrentSaves = max(maxConcurrentSaves, activeSaves)
        defer { activeSaves -= 1 }
        if saveDelayNanoseconds > 0 { try? await Task.sleep(nanoseconds: saveDelayNanoseconds) }
        let step = steps.isEmpty ? .success : steps.removeFirst()
        switch step {
        case .success: savedDocuments.append(document)
        case .failure(.notDraft): throw ActivityActionsError.notDraft
        case .failure(.gone): throw ActivityActionsError.gone
        case .failure(.locked): throw ActivityActionsError.locked
        case .failure(.other): throw Other()
        }
    }

    func delete(activityId: String) async throws {
        deletedIds.append(activityId)
        await onDelete()
        switch deleteSteps.isEmpty ? .success : deleteSteps.removeFirst() {
        case .success: return
        case .failure(.notDraft): throw ActivityActionsError.notDraft
        case .failure(.gone): throw ActivityActionsError.gone
        case .failure(.locked): throw ActivityActionsError.locked
        case .failure(.other): throw Other()
        }
    }
}

extension Array where Element == ContentActivity {
    /// A reloaded draft holding one activity with this id and key.
    @MainActor
    static func withActivity(id: String, key: String) -> [ContentActivity] {
        [ContentActivity(id: id, lessonVersionId: "v2", activityKey: key, position: 0, kind: "text", title: "Text",
                         document: ActivityNewContainer.textDocument(title: "Text"), estimatedSeconds: nil)]
    }
}

/// text-themes: a text page with one object holding `text`, optionally themed, its stock and image loads silenced.
@MainActor
enum ActivitiesEditorContainerFixture {
    /// `x` and `rotation` place the object as an old build may have left it.
    static func textPage(text: String, themeId: String? = nil, x: Double = 220, rotation: Double = 0)
        -> (ActivitiesEditorContainer.Model, ScriptedActivityActions) {
        let added = ActivitiesEditorMapper.appendObject(to: ActivityNewContainer.textDocument(title: "Text"), centerY: 478, in: .builtIn)
        var document = ActivitiesEditorMapper.apply(.init(index: added.index, text: text), to: added.document, in: .builtIn)
        document = document.updating {
            $0[path: ["content", "objects", 0, "transform", "x"]] = .number(x)
            $0[path: ["content", "objects", 0, "transform", "rotation"]] = .number(rotation)
        }
        if let themeId { document = document.updating { $0[path: ["theme", "id"]] = .string(themeId) } }
        let actions = ScriptedActivityActions()
        let model = ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1", document: document, actions: actions)
        model.seedImages = { _ in }
        model.loadStock = {}
        return (model, actions)
    }
}

extension ScriptedActivityActions {
    /// Every successful PUT.
    var putCount: Int { savedDocuments.count }
    var lastPutDocument: ActivityDocument? { savedDocuments.last }
}

extension ActivitiesEditorContainer.Model {
    /// The page in Edit, then the bar's Theme tapped, on an app of its own.
    func openThemeSheetForTest() async {
        enterEdit(at: .zero)
        await openTextThemeSheet(app: AppState())
    }

    /// The screen's state on an app of its own.
    var screenState: ActivitiesEditorScreen.State { ActivitiesEditorContainer.screenState(self, app: AppState()) }
}

extension JSONValue {
    /// Test-only: the value at a dotted key path, unwrapped to a Swift string, number or bool.
    subscript(path path: String) -> Any? {
        switch self[path: path.split(separator: ".").map { JSONPathComponent.key(String($0)) }] {
        case .string(let value)?: return value
        case .number(let value)?: return value
        case .bool(let value)?: return value
        default: return nil
        }
    }
}
