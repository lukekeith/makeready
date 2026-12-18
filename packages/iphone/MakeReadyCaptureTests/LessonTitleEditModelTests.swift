import XCTest
@testable import MakeReady

/// lesson-polish D8, D14: the Edit lesson page's state, its Save rule and what a save means.
@MainActor
final class LessonTitleEditModelTests: XCTestCase {
    func testThePageShowsTheStoredTitle() {
        let s = LessonTitleEditModel(stored: "Day 2", rename: { _ in }).state
        XCTAssertEqual([s.title, s.label, s.text, s.description, s.errorMessage], ["Edit lesson", "Title", "Day 2", "", ""])
        XCTAssertEqual(s.maxLength, 200)
        XCTAssertFalse(s.showsAISuggestions)
        XCTAssertEqual(LessonTitleEditModel(stored: nil, rename: { _ in }).state.text, "")
    }

    func testSaveNeedsANewNonBlankTitle() {
        let m = LessonTitleEditModel(stored: "Grace", rename: { _ in })
        XCTAssertEqual(["", "  ", "Grace", " Grace ", "Mercy"].map(m.canSave), [false, false, false, false, true])
    }

    func testASaveSendsTheTrimmedTitle() async {
        var sent: [String] = []
        let m = LessonTitleEditModel(stored: "Day 1", rename: { sent.append($0) })
        let blank = await m.save("  "), saved = await m.save(" Grace ")
        XCTAssertEqual([blank, saved], [.ignored, .saved])
        XCTAssertEqual(sent, ["Grace"])
        XCTAssertFalse(m.isSaving)
    }

    func testASecondSaveWhileSavingIsIgnored() async {
        var model: LessonTitleEditModel!
        var second: LessonTitleEditModel.Outcome?
        var savingShown = false
        model = LessonTitleEditModel(stored: "Day 1", rename: { _ in
            savingShown = model.state.saving
            second = await model.save("Mercy")
        })
        let first = await model.save("Grace")
        XCTAssertEqual([first, second], [.saved, .ignored])
        XCTAssertTrue(savingShown)
    }

    func testAFailureShowsTheLineAndTheNextSaveClearsIt() async {
        var error: Error? = APIHTTPError(status: 500, message: nil)
        let m = LessonTitleEditModel(stored: "Day 1", rename: { _ in if let error { throw error } })
        let failed = await m.save("Grace")
        XCTAssertEqual(failed, .failed)
        XCTAssertEqual(m.state.errorMessage, "Couldn't save the lesson")
        error = nil
        let saved = await m.save("Grace")
        XCTAssertEqual(saved, .saved)
        XCTAssertEqual(m.errorText, "")
    }

    func testOtherErrorsShowNoLine() async {
        let cases: [(Error, LessonTitleEditModel.Outcome)] = [
            (APIHTTPError(status: 404, message: nil), .gone), (APIError.unauthorized, .signOut), (CancellationError(), .cancelled)
        ]
        for (error, expected) in cases {
            let m = LessonTitleEditModel(stored: "Day 1", rename: { _ in throw error })
            let outcome = await m.save("Grace")
            XCTAssertEqual(outcome, expected)
            XCTAssertEqual(m.errorText, "")
        }
        XCTAssertEqual(LessonTitleEditModel.goneMessage, "This lesson is no longer available")
    }

    // MARK: - lesson-cover D1, D9, D10, D11, D13

    func testSaveIsOnWhenOnlyTheToggleChanges() {
        let m = LessonTitleEditModel(stored: "Grace", rename: { _ in }, cover: nil, coverOps: .noop)
        XCTAssertFalse(m.canSave("Grace"))
        _ = m.setCover(true)
        XCTAssertTrue(m.canSave("Grace"))
    }

    func testTurningOffAnEditedCoverAsksFirst() {
        let edited = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: .init(activityId: "c", isDefault: false), coverOps: .noop)
        XCTAssertTrue(edited.setCover(false))
        let fresh = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: .init(activityId: "c", isDefault: true), coverOps: .noop)
        XCTAssertFalse(fresh.setCover(false))
        XCTAssertEqual(LessonTitleEditModel.removeCoverTitle, "Remove the cover sheet?")
    }

    func testSaveRunsTitleThenCoverAndRetriesOnlyWhatFailed() async {
        var calls: [String] = []
        var failCreate = true
        let ops = LessonTitleEditModel.CoverOps(
            create: { calls.append("create"); if failCreate { throw URLError(.timedOut) } },
            delete: { _ in calls.append("delete") })
        let m = LessonTitleEditModel(stored: "Old", rename: { calls.append("rename \($0)") }, cover: nil, coverOps: ops)
        _ = m.setCover(true)
        let first = await m.save("New")
        XCTAssertEqual(first, .failed)
        XCTAssertEqual(calls, ["rename New", "create"])
        XCTAssertEqual(m.errorText, "Couldn't save the lesson")
        failCreate = false
        let second = await m.save("New")
        XCTAssertEqual(second, .saved)
        XCTAssertEqual(calls, ["rename New", "create", "create"])
    }

    /// A create whose response was lost leaves the cover on the server: the next create answers 409 COVER_EXISTS.
    /// That is success — the model adopts the cover the draft holds.
    func testACreateTheServerAlreadyHasIsAdoptedNotRetriedForever() async {
        var calls: [String] = []
        let exists = APIHTTPError(status: 409, message: "This lesson already has a cover sheet", details: ["code": "COVER_EXISTS"])
        let ops = LessonTitleEditModel.CoverOps(
            create: { calls.append("create"); throw exists }, delete: { _ in },
            existing: { calls.append("reload"); return StoredCover(activityId: "c9", isDefault: true) })
        let m = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: nil, coverOps: ops)
        _ = m.setCover(true)
        let outcome = await m.save("G")
        XCTAssertEqual(outcome, .saved)
        XCTAssertEqual(calls, ["create", "reload"])
        XCTAssertEqual(m.errorText, "")
        let again = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: nil,
                                         coverOps: .init(create: { throw exists }, delete: { _ in }))
        _ = again.setCover(true)
        let unresolved = await again.save("G")
        XCTAssertEqual(unresolved, .failed)
    }

    func testATurnedOffCoverIsDeleted() async {
        var calls: [String] = []
        let ops = LessonTitleEditModel.CoverOps(create: { calls.append("create") }, delete: { calls.append("delete \($0)") })
        let m = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: .init(activityId: "c", isDefault: true), coverOps: ops)
        _ = m.setCover(false); _ = await m.save("G")
        XCTAssertEqual(calls, ["delete c"])
    }

    /// cover-designs D15: turning the cover on creates the one default cover — no theme goes with it.
    func testCoverToggleCreatesD15Cover() async {
        var created = 0
        let m = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: nil,
                                     coverOps: .init(create: { created += 1 }, delete: { _ in }))
        _ = m.setCover(true)
        let outcome = await m.save("G")
        XCTAssertEqual(outcome, .saved)
        XCTAssertEqual(created, 1)
    }

    /// lesson-theme-picker D38: the toggle's cover for a themed lesson is the themed cover, posted on the lesson's draft.
    func testCoverToggleOnAThemedLessonPostsTheThemedCover() async throws {
        let cat = try DesignCatalogueTests.servedCatalogue()
        var posted: (String, String, ActivityDocument)?
        var actions = ActivityNewContainer.Actions(draftVersionId: { _ in "ver1" }, create: { version, kind, _, doc in posted = (version, kind, doc); return "c1" })
        actions.themeContext = { _, _ in .init(theme: cat.lessonTheme("evergreen"), stock: [], catalogue: cat) }
        let versionId = try await LessonTitleEditModel.CoverOps.postCover(lessonId: "l1", actions: actions)
        XCTAssertEqual(versionId, "ver1")
        XCTAssertEqual([posted?.0, posted?.1], ["ver1", "cover"])
        XCTAssertEqual(posted?.2.lessonTheme, "evergreen")
        XCTAssertEqual(posted?.2.raw[path: ["content", "theme"]], .string(cat.lessonTheme("evergreen")!.cover.design))
    }

    func testKeepLeavesAnEditedCoverOnAndRemoveTurnsItOff() {
        let m = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: .init(activityId: "c", isDefault: false), coverOps: .noop)
        XCTAssertTrue(m.setCover(false))
        XCTAssertTrue(m.coverOn)
        m.confirmRemoveCover()
        XCTAssertFalse(m.coverOn)
        XCTAssertTrue(m.canSave("G"))
    }

    /// Agent walk round 1: the confirm is drawn at the foot of the screen, so the keyboard goes before it is asked.
    func testAskingToRemoveTheCoverDismissesTheKeyboard() {
        var dismissals = 0
        let edited = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: .init(activityId: "c", isDefault: false), coverOps: .noop)
        XCTAssertTrue(LessonTitleEditContainer.toggleCover(false, model: edited, dismissKeyboard: { dismissals += 1 }))
        XCTAssertEqual(dismissals, 1)
        XCTAssertTrue(edited.coverOn)
        let plain = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: .init(activityId: "c", isDefault: true), coverOps: .noop)
        XCTAssertFalse(LessonTitleEditContainer.toggleCover(false, model: plain, dismissKeyboard: { dismissals += 1 }))
        XCTAssertFalse(LessonTitleEditContainer.toggleCover(true, model: plain, dismissKeyboard: { dismissals += 1 }))
        XCTAssertEqual(dismissals, 1)
    }

    // MARK: - StoredCover.from (D10: whether turning the cover off must ask)

    /// A cover document as the server holds it, with `edit` applied to its `content` and its `background`.
    private func coverActivity(kind: String = "cover", edit: (inout [String: JSONValue], inout [String: JSONValue]) -> Void = { _, _ in })
        -> ContentActivity {
        guard case .object(var doc) = ActivityDocument.cover().raw,
              case .object(var content)? = doc["content"], case .object(var background)? = doc["background"] else { fatalError("cover shape") }
        edit(&content, &background)
        doc["content"] = .object(content)
        doc["background"] = .object(background)
        return ContentActivity(id: "c", lessonVersionId: "draft", activityKey: "k", position: 0, kind: kind, title: "Cover sheet",
                               document: ActivityDocument(raw: .object(doc)), estimatedSeconds: nil)
    }

    func testAnUntouchedCoverReadsAsDefault() {
        XCTAssertEqual(StoredCover.from([coverActivity()]), StoredCover(activityId: "c", isDefault: true))
    }

    func testAnyEditMakesTheCoverNonDefault() {
        let edits: [(inout [String: JSONValue], inout [String: JSONValue]) -> Void] = [
            { content, _ in content["subtitle"] = .object(["text": .string("Hope")]) },
            { _, bg in bg["color"] = .string("#FF0000") },
            { _, bg in bg["image"] = .object(["mediaId": .string("m1")]) },
            { content, _ in content["eyebrow"] = .object(["text": .null, "font": .string("serif")]) },
            { content, _ in content["title"] = .object(["color": .string("#FFFFFF")]) },
            { content, _ in content["subtitle"] = .object(["text": .string(""), "font": .string("mono")]) },
            { content, _ in content["subtitle"] = .object(["text": .string(""), "color": .string("#00FF00")]) },
            { content, _ in content["eyebrow"] = .object(["visible": .bool(false), "format": .string("day")]) },
            { content, _ in content["eyebrow"] = .object(["visible": .bool(true), "format": .string("year")]) },
            { content, _ in content["subtitle"] = .object(["text": .string(""), "visible": .bool(false)]) }
        ]
        for (n, edit) in edits.enumerated() {
            XCTAssertEqual(StoredCover.from([coverActivity(edit: edit)])?.isDefault, false, "edit \(n)")
        }
    }

    /// D15: the shape includes `theme: middle` — a picked design (here with its starter photo never placed) is not the default.
    func testACoverWithAPickedDesignIsNotDefault() {
        let banded = coverActivity { content, _ in content["theme"] = .string("band") }
        XCTAssertEqual(StoredCover.from([banded])?.isDefault, false)
        let legacy = coverActivity { content, _ in content["theme"] = .string("bottom") }
        XCTAssertEqual(StoredCover.from([legacy])?.isDefault, false)
    }

    /// D15: a legacy `eyebrow.text` neither makes a cover non-default nor is compared.
    func testIsDefaultIgnoresLegacyEyebrowText() {
        let legacy = coverActivity { content, _ in content["eyebrow"] = .object(["text": .string("WEEK ONE"), "visible": .bool(true), "format": .string("day")]) }
        XCTAssertEqual(StoredCover.from([legacy])?.isDefault, true)
    }

    func testNoCoverOrAnUndecodableOneGivesNoDefault() {
        XCTAssertNil(StoredCover.from([]))
        let other = coverActivity(kind: "text")
        XCTAssertNil(StoredCover.from([other]))
        let broken = coverActivity { content, _ in content["theme"] = .number(7) }
        let stored = StoredCover.from([broken])
        XCTAssertEqual(stored?.isDefault, false)
        XCTAssertEqual(stored?.activityId, "c")
    }

    // MARK: - Retrying a partly saved Edit lesson

    func testAFailedDeleteRetriesOnlyTheDeleteAfterTheRename() async {
        var calls: [String] = []
        var failDelete = true
        let ops = LessonTitleEditModel.CoverOps(create: { calls.append("create") },
            delete: { calls.append("delete \($0)"); if failDelete { throw URLError(.timedOut) } })
        let m = LessonTitleEditModel(stored: "Old", rename: { calls.append("rename \($0)") },
                                     cover: .init(activityId: "c", isDefault: true), coverOps: ops)
        _ = m.setCover(false)
        let first = await m.save("New")
        XCTAssertEqual(first, .failed)
        XCTAssertEqual(calls, ["rename New", "delete c"])
        failDelete = false
        let second = await m.save("New")
        XCTAssertEqual(second, .saved)
        XCTAssertEqual(calls, ["rename New", "delete c", "delete c"])
        XCTAssertFalse(m.canSave("New"))
    }
}
