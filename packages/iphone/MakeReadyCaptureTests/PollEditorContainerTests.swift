import XCTest
@testable import MakeReady

/// poll-activity Task 11 (D1, D7, D13, D19): `poll-editor` maps the poll, saves it and shows the locked state.
@MainActor
final class PollEditorContainerTests: XCTestCase {

    private let filled = PollContent(question: "Q", description: "D", options: [.init(id: "a", label: "A"), .init(id: "b", label: "B")],
                                     multiple: true, responseRequired: false, showResults: false)
    private let samplePoll = PollEditorScreen.Poll(question: "Q", description: "", answers: ["A", "B"], choice: "one",
                                                   required: true, showResults: true)

    /// The shared state holds the poll the model opens; removed again so no other test sees it.
    override func setUp() async throws {
        let app = AppState.shared
        app.lessonVersions.upsert(LessonVersion(id: "v1", lessonId: "l1", enrollmentId: nil, number: 1, status: .draft,
                                                title: nil, estimatedSeconds: nil, publishedAt: nil))
        app.activities.upsert(ContentActivity(id: "p", lessonVersionId: "v1", activityKey: "k", position: 0, kind: "poll",
                                              title: "Poll", document: .poll(filled, background: "#112233"), estimatedSeconds: nil))
    }

    override func tearDown() async throws {
        AppState.shared.activities.remove("p")
        AppState.shared.lessonVersions.remove("v1")
    }

    func testEmptyPollSeedsTwoBlankAnswers() {
        let s = PollEditorContainer.Model.state(.empty, responseCount: 0)
        XCTAssertEqual(s.answers, ["", ""]); XCTAssertEqual(s.choice, "one"); XCTAssertTrue(s.required); XCTAssertTrue(s.showResults)
        XCTAssertEqual([s.editingIndex, s.swipedIndex, s.draggingIndex], [-1, -1, -1])
    }

    func testLockedStateCarriesTheCount() { XCTAssertEqual(PollEditorContainer.Model.state(filled, responseCount: 14).responseCount, 14) }

    func testFilledPollMapsEveryField() {
        let s = PollEditorContainer.Model.state(filled, responseCount: 0)
        XCTAssertEqual(s.question, "Q"); XCTAssertEqual(s.description, "D"); XCTAssertEqual(s.answers, ["A", "B"])
        XCTAssertEqual(s.choice, "several"); XCTAssertFalse(s.required); XCTAssertFalse(s.showResults)
    }

    func testSaveKeepsIdsOfUnchangedLabelsAndMintsOthers() {
        let prev = PollContent(question: "Q", description: "", options: [.init(id: "a", label: "A"), .init(id: "b", label: "B")], multiple: false, responseRequired: true, showResults: true)
        let poll = PollEditorScreen.Poll(question: " Q2 ", description: "", answers: ["B", " New "], choice: "several", required: false, showResults: true)
        let c = PollEditorContainer.Model.content(from: poll, previous: prev, newID: { "n1" })
        XCTAssertEqual(c.options.map(\.id), ["b", "n1"]); XCTAssertEqual(c.options.map(\.label), ["B", "New"])
        XCTAssertEqual(c.question, "Q2"); XCTAssertTrue(c.multiple); XCTAssertFalse(c.responseRequired)
    }

    func testSaveDropsBlankAnswersSoAnUntouchedPollStaysEmpty() {
        let untouched = PollEditorScreen.Poll(question: "", description: "", answers: ["", ""], choice: "one", required: true, showResults: true)
        let empty = PollEditorContainer.Model.content(from: untouched, previous: .empty, newID: { "n" })
        XCTAssertTrue(empty.options.isEmpty); XCTAssertTrue(empty.isEmpty)
        let partial = PollEditorScreen.Poll(question: "Q", description: "", answers: ["A", "  ", "B", ""], choice: "one", required: true, showResults: true)
        let ids = ["n1", "n2"]; var next = 0
        let c = PollEditorContainer.Model.content(from: partial, previous: .empty, newID: { defer { next += 1 }; return ids[next] })
        XCTAssertEqual(c.options.map(\.label), ["A", "B"]); XCTAssertEqual(c.options.map(\.id), ["n1", "n2"])
    }

    func testSavedDocumentDropsAnEmptyDescription() async {
        let spy = PollActionsSpy()
        let model = PollEditorContainer.Model(activityId: "p", actions: spy.actions, report: { _ in XCTFail("banner") })
        await model.save(samplePoll)
        XCTAssertEqual(spy.savedDocuments.count, 1)
        guard case .poll(let saved)? = spy.savedDocuments.first?.renderable else { return XCTFail("not a poll") }
        XCTAssertEqual(saved.description, ""); XCTAssertNil(spy.savedDocuments.first?.raw[path: ["content", "description"]])
        XCTAssertEqual(spy.savedDocuments.first?.background.color, "#112233")
    }

    func testAPollSaveKeepsTheStyleTheMarkerAndTheGround() async {
        let opened = ActivityDocument.poll(filled, background: "#2D5A50").updating { raw in
            raw[path: ["style"]] = .object(["ink": .string("#F3EAD6"), "accent": .string("#C9A96A"), "font": .string("classic")])
            raw[path: ["lessonTheme"]] = .string("evergreen")
        }
        let app = AppState()
        app.activities.upsert(ContentActivity(id: "p", lessonVersionId: "v1", activityKey: "k", position: 0, kind: "poll",
                                              title: "Poll", document: opened, estimatedSeconds: nil))
        let spy = PollActionsSpy()
        let model = PollEditorContainer.Model(activityId: "p", app: app, actions: spy.actions, report: { _ in XCTFail("banner") })
        await model.save(samplePoll)
        let saved = spy.savedDocuments.first
        XCTAssertEqual(saved?.pageStyle, ActivityPageStyle(ink: "#F3EAD6", accent: "#C9A96A", font: "classic"))
        XCTAssertEqual([saved?.lessonTheme, saved?.background.color], ["evergreen", "#2D5A50"])
    }

    func testSavePopsToThePollPage() async {
        let spy = PollActionsSpy()
        let model = PollEditorContainer.Model(activityId: "p", actions: spy.actions, report: { _ in XCTFail("banner") })
        model.pop = { spy.popped = true }
        await model.save(samplePoll)
        XCTAssertEqual(spy.savedIds, ["p"]); XCTAssertTrue(spy.popped)
    }

    func testPollLockedOnSaveReloadsWithoutBanner() async {
        let spy = PollActionsSpy(saveError: ActivityActionsError.pollLocked)
        let model = PollEditorContainer.Model(activityId: "p", actions: spy.actions, report: { _ in XCTFail("banner") })
        model.pop = { spy.popped = true }
        await model.save(samplePoll)
        XCTAssertEqual(spy.draftReloads, 1); XCTAssertFalse(spy.popped)
    }

    /// D1/D19c: after the reload the screen is locked, even if the reloaded row carries no count.
    func testPollLockedOnSaveShowsTheLockedState() async {
        let spy = PollActionsSpy(saveError: ActivityActionsError.pollLocked, draft: [lockedRow(count: 14)])
        let model = PollEditorContainer.Model(activityId: "p", actions: spy.actions, report: { _ in XCTFail("banner") })
        XCTAssertEqual(model.state.responseCount, 0)
        await model.save(samplePoll)
        XCTAssertEqual(model.state.responseCount, 14)
    }

    /// calendar-lesson-edit D16: a published stored version is reloaded by its id, never through the lesson's draft.
    func testPollLockedOnAPublishedVersionReloadsThatVersion() async {
        AppState.shared.lessonVersions.upsert(LessonVersion(id: "v1", lessonId: "l1", enrollmentId: "en1", number: 2, status: .published, title: nil, estimatedSeconds: nil, publishedAt: nil))
        let spy = PollActionsSpy(saveError: ActivityActionsError.pollLocked, draft: [lockedRow(count: 3)])
        let model = PollEditorContainer.Model(activityId: "p", actions: spy.actions, report: { _ in XCTFail("banner") })
        await model.save(samplePoll)
        XCTAssertEqual(spy.versionReloads, ["v1"]); XCTAssertEqual(spy.draftReloads, 0); XCTAssertEqual(model.state.responseCount, 3)
    }

    func testOtherFailuresReachTheBanner() async {
        struct Boom: Error {}
        let spy = PollActionsSpy(saveError: Boom())
        var reported = 0
        let model = PollEditorContainer.Model(activityId: "p", actions: spy.actions, report: { _ in reported += 1 })
        model.pop = { spy.popped = true }
        await model.save(samplePoll)
        XCTAssertEqual(reported, 1); XCTAssertEqual(spy.draftReloads, 0); XCTAssertFalse(spy.popped)
    }

    private func lockedRow(count: Int) -> ContentActivity {
        ContentActivity(id: "p", lessonVersionId: "v1", activityKey: "k", position: 0, kind: "poll", title: "Poll",
                        document: .poll(filled, background: "#112233"), estimatedSeconds: nil, responseCount: count)
    }
}

/// The poll editor's Actions, scripted: `save` throws `saveError` when set; `reloadDraft` returns `draft`.
@MainActor
final class PollActionsSpy: ActivityActionsProtocol {
    private let saveError: Error?
    private let draft: [ContentActivity]
    private(set) var savedIds: [String] = []
    private(set) var savedDocuments: [ActivityDocument] = []
    private(set) var draftReloads = 0
    private(set) var versionReloads: [String] = []
    var popped = false

    init(saveError: Error? = nil, draft: [ContentActivity] = []) {
        self.saveError = saveError
        self.draft = draft
    }

    var actions: ActivityActionsProtocol { self }

    func reloadDraft(lessonId: String) async throws -> [ContentActivity] {
        draftReloads += 1
        return draft
    }

    func reloadVersion(id: String) async throws -> [ContentActivity] {
        versionReloads.append(id)
        return draft
    }

    func save(activityId: String, title: String?, document: ActivityDocument) async throws {
        savedIds.append(activityId)
        if let saveError { throw saveError }
        savedDocuments.append(document)
    }

    func delete(activityId: String) async throws {}
}
