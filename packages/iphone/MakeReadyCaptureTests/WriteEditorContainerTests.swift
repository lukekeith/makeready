import XCTest
@testable import MakeReady

/// write-activity Task 9 (D2, D8, D18, D20, D22, D23): `write-editor` maps the write, saves it and shows the locked state.
@MainActor
final class WriteEditorContainerTests: XCTestCase {

    func testEmptyWriteSeedsAnEmptyForm() {
        let s = WriteEditorContainer.Model.state(.empty, responseCount: 0)
        XCTAssertEqual(s.title, ""); XCTAssertEqual(s.description, ""); XCTAssertTrue(s.required)
        XCTAssertEqual(s.savedTitle, ""); XCTAssertTrue(s.savedRequired); XCTAssertEqual(s.responseCount, 0)
    }

    func testFilledAndLegacyWritesSeedSavedValues() {
        let s = WriteEditorContainer.Model.state(WriteContent(title: "Title\nHelp", description: "", responseRequired: true), responseCount: 0)
        XCTAssertEqual(s.title, "Title\nHelp"); XCTAssertEqual(s.savedTitle, "Title\nHelp")
        XCTAssertEqual(s.description, s.savedDescription); XCTAssertEqual(s.required, s.savedRequired)
    }

    func testLockedStateCarriesTheCount() {
        XCTAssertEqual(WriteEditorContainer.Model.state(WriteContent(title: "T", description: "", responseRequired: true), responseCount: 14).responseCount, 14)
    }

    func testContentFromFormTrimsAndKeepsPlaceholder() {
        var prev = WriteContent.empty; prev.placeholder = "Type here"
        let c = WriteEditorContainer.Model.content(from: .init(title: "  T  ", description: " D ", required: false), previous: prev)
        XCTAssertEqual(c.title, "T"); XCTAssertEqual(c.description, "D"); XCTAssertFalse(c.responseRequired); XCTAssertEqual(c.placeholder, "Type here")
    }

    func testSaveSendsTheWriteDocumentAndPops() async {
        let spy = WriteActionsSpy()
        let model = WriteEditorContainer.Model(activityId: "w", app: appWithWrite(background: "#123456"), actions: spy, report: { _ in XCTFail("banner") })
        var popped = false; model.pop = { popped = true }
        await model.save(.init(title: "T", description: "", required: true))
        guard case .write(let w)? = spy.savedDocument?.renderable else { return XCTFail() }
        XCTAssertEqual(w.title, "T"); XCTAssertEqual(spy.savedDocument?.background.color, "#123456"); XCTAssertTrue(popped)
    }

    func testAWriteSaveKeepsTheStyleTheMarkerAndTheGround() async {
        let app = appWithWrite(background: "#1A2E25")
        let opened = ActivityDocument.write(WriteContent(title: "Old"), background: "#1A2E25").updating { raw in
            raw[path: ["style"]] = .object(["ink": .string("#F3EAD6"), "accent": .string("#C9A96A"), "font": .string("classic")])
            raw[path: ["lessonTheme"]] = .string("evergreen")
        }
        app.activities.upsert(ContentActivity(id: "w", lessonVersionId: "v1", activityKey: "k", position: 0, kind: "write",
                                              title: "Write", document: opened, estimatedSeconds: nil))
        let spy = WriteActionsSpy()
        let model = WriteEditorContainer.Model(activityId: "w", app: app, actions: spy, report: { _ in XCTFail("banner") })
        await model.save(.init(title: "T", description: "", required: true))
        XCTAssertEqual(spy.savedDocument?.pageStyle, ActivityPageStyle(ink: "#F3EAD6", accent: "#C9A96A", font: "classic"))
        XCTAssertEqual([spy.savedDocument?.lessonTheme, spy.savedDocument?.background.color], ["evergreen", "#1A2E25"])
    }

    func testWriteLockedOnSaveReloadsWithoutBanner() async {
        let spy = WriteActionsSpy(saveError: ActivityActionsError.writeLocked)
        let model = WriteEditorContainer.Model(activityId: "w", app: appWithWrite(background: "#123456"), actions: spy, report: { _ in XCTFail("banner") })
        var popped = false; model.pop = { popped = true }
        await model.save(.init(title: "T", description: "", required: true))
        XCTAssertEqual(spy.draftReloads, 1); XCTAssertFalse(popped)
        XCTAssertGreaterThanOrEqual(model.state.responseCount, 1); XCTAssertEqual(model.screenGeneration, 1)
    }

    func testWriteLockedOnAPublishedVersionReloadsThatVersion() async {
        let spy = WriteActionsSpy(saveError: ActivityActionsError.writeLocked)
        let model = WriteEditorContainer.Model(activityId: "w", app: appWithWrite(background: "#123456", status: .published), actions: spy, report: { _ in XCTFail("banner") })
        await model.save(.init(title: "T", description: "", required: true))
        XCTAssertEqual(spy.versionReloads, ["v1"]); XCTAssertEqual(spy.draftReloads, 0)
    }

    func testOtherSaveFailureReportsTheBanner() async {
        var reported: Error?
        let model = WriteEditorContainer.Model(activityId: "w", app: appWithWrite(background: "#123456"), actions: WriteActionsSpy(saveError: URLError(.timedOut)), report: { reported = $0 })
        await model.save(.init(title: "T", description: "", required: true))
        XCTAssertNotNil(reported)
    }

    private func appWithWrite(background: String, status: LessonVersion.Status = .draft) -> AppState {
        let app = AppState()
        app.lessonVersions.upsert(LessonVersion(id: "v1", lessonId: "l1", enrollmentId: nil, number: 1, status: status,
                                                title: nil, estimatedSeconds: nil, publishedAt: nil))
        app.activities.upsert(ContentActivity(id: "w", lessonVersionId: "v1", activityKey: "k", position: 0, kind: "write",
                                              title: "Write", document: .write(WriteContent(title: "Old"), background: background), estimatedSeconds: nil))
        return app
    }
}

/// The write editor's Actions, scripted: `save` throws `saveError` when set; `reloadDraft` returns no rows.
@MainActor
final class WriteActionsSpy: ActivityActionsProtocol {
    private let saveError: Error?
    private(set) var savedDocument: ActivityDocument?
    private(set) var draftReloads = 0
    private(set) var versionReloads: [String] = []

    init(saveError: Error? = nil) { self.saveError = saveError }

    func reloadDraft(lessonId: String) async throws -> [ContentActivity] {
        draftReloads += 1
        return []
    }

    func reloadVersion(id: String) async throws -> [ContentActivity] {
        versionReloads.append(id)
        return []
    }

    func save(activityId: String, title: String?, document: ActivityDocument) async throws {
        if let saveError { throw saveError }
        savedDocument = document
    }

    func delete(activityId: String) async throws {}
}
