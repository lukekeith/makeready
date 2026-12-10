import XCTest
@testable import MakeReady

/// text-activity Task 22 (§Contract rows 1-6, D46): the draft endpoints write the stores and
/// refresh what the program home derives from them.
@MainActor
final class ActivityActionsTests: XCTestCase {
    private var state: AppState!
    private var api: StubAPIClient!

    override func setUp() {
        super.setUp()
        StatePersistence.shared.clear()
        state = AppState()
        api = StubAPIClient()
    }

    override func tearDown() {
        StatePersistence.shared.clear()
        super.tearDown()
    }

    private var actions: ActivityActions { ActivityActions(api: api, state: state) }

    private enum Fixture {
        static let textDocument = ##"{"schemaVersion":1,"kind":"text","background":{"color":"#000000"},"content":{"type":"canvas","objects":[]},"actions":[]}"##

        static func activity(_ id: String, position: Int, version: String = "v1", title: String = "Text", seconds: String = "null") -> String {
            #"{"id":"\#(id)","lessonVersionId":"\#(version)","activityKey":"k-\#(id)","position":\#(position),"kind":"text","title":"\#(title)","document":\#(textDocument),"estimatedSeconds":\#(seconds)}"#
        }

        static let createResponse = #"{"activity":\#(activity("a1", position: 0)),"media":{"m1":{"url":"https://cdn.example/m1.jpg","kind":"image"}}}"#

        static func version(_ id: String = "v1", status: String = "DRAFT") -> String {
            #"{"id":"\#(id)","lessonId":"l1","enrollmentId":null,"number":1,"status":"\#(status)","title":"Day one","estimatedSeconds":null,"publishedAt":null}"#
        }
    }

    private func seed(_ id: String, position: Int, version: String = "v1", seconds: Int? = nil) throws {
        let json = Fixture.activity(id, position: position, version: version, seconds: seconds.map(String.init) ?? "null")
        state.activities.upsert(try JSONDecoder.apiDecoder.decode(ContentActivity.self, from: Data(json.utf8)))
    }

    private func seedLesson() throws {
        state.lessons.upsert(Lesson(id: "l1", studyProgramId: "p1", position: 1))
        state.lessonVersions.upsert(try JSONDecoder.apiDecoder.decode(LessonVersion.self, from: Data(Fixture.version().utf8)))
    }

    private var emptyText: ActivityDocument {
        ActivityDocument(raw: (try? JSONDecoder().decode(JSONValue.self, from: Data(Fixture.textDocument.utf8))) ?? .null)
    }

    // MARK: - Create

    func testCreateAppendsToTheVersionAndStoresMedia() async throws {
        api.stub("POST", "/api/lesson-versions/v1/activities", json: Fixture.createResponse)
        let act = try await actions.create(versionId: "v1", kind: "text", title: "Text", document: emptyText)
        XCTAssertEqual(state.activities(forVersion: "v1").map(\.id), [act.id])
        XCTAssertNotNil(state.mediaMap["m1"])
    }

    func testCreateSendsTheKindTitleAndWholeDocument() async throws {
        api.stub("POST", "/api/lesson-versions/v1/activities", json: Fixture.createResponse)
        _ = try await actions.create(versionId: "v1", kind: "text", title: "Text", document: emptyText)
        let body = try XCTUnwrap(api.calls.last?.body)
        XCTAssertEqual(body["kind"] as? String, "text")
        XCTAssertEqual(body["title"] as? String, "Text")
        XCTAssertEqual((body["document"] as? [String: Any])?["kind"] as? String, "text")
    }

    func testCreateRefreshesTheLessonRowsRailSummaries() async throws {
        try seedLesson()
        api.stub("POST", "/api/lesson-versions/v1/activities", json: Fixture.createResponse)
        _ = try await actions.create(versionId: "v1", kind: "text", title: "Text", document: emptyText)
        XCTAssertEqual(state.lessons["l1"]?.activities.map(\.id), ["a1"])
        XCTAssertEqual(state.lessons["l1"]?.draftVersionId, "v1")
    }

    // MARK: - Delete

    func testDeleteRemovesAndClosesUpPositions() async throws {
        try seed("a", position: 0)
        try seed("b", position: 1)
        api.stub("DELETE", "/api/content-activities/a", json: #"{"success":true}"#)
        try await actions.delete(activityId: "a")
        XCTAssertEqual(state.activities(forVersion: "v1").map { [$0.id, String($0.position)] }, [["b", "0"]])
    }

    func testDeleteLeavesOtherVersionsAlone() async throws {
        try seed("a", position: 0)
        try seed("x", position: 3, version: "v2")
        api.stub("DELETE", "/api/content-activities/a", json: #"{"success":true}"#)
        try await actions.delete(activityId: "a")
        XCTAssertEqual(state.activities(forVersion: "v2").map(\.position), [3])
    }

    // MARK: - Save

    func testSaveConflictThrowsNotDraft() async {
        api.errorFor = { _, _ in APIHTTPError(status: 409, message: "x", details: ["code": "NOT_DRAFT"]) }
        do {
            try await actions.save(activityId: "a", title: nil, document: emptyText)
            XCTFail("expected a throw")
        } catch {
            XCTAssertEqual(error as? ActivityActionsError, .notDraft)
        }
    }

    func testPollLockedMapsToError() async {
        api.errorFor = { _, _ in APIHTTPError(status: 409, message: "x", details: ["code": "POLL_LOCKED"]) }
        do {
            try await actions.save(activityId: "p", title: nil, document: emptyText)
            XCTFail("expected a throw")
        } catch ActivityActionsError.pollLocked {
        } catch {
            XCTFail("\(error)")
        }
    }

    func testWriteLockedMapsToError() async {
        api.errorFor = { _, _ in APIHTTPError(status: 409, message: "x", details: ["code": "WRITE_LOCKED"]) }
        do {
            try await actions.save(activityId: "w", title: nil, document: emptyText)
            XCTFail("expected a throw")
        } catch ActivityActionsError.writeLocked {
        } catch {
            XCTFail("\(error)")
        }
    }

    func testOtherConflictsAreNotNotDraft() async {
        api.errorFor = { _, _ in APIHTTPError(status: 409, message: "x", details: ["code": "CONFLICT"]) }
        do {
            try await actions.save(activityId: "a", title: nil, document: emptyText)
            XCTFail("expected a throw")
        } catch {
            XCTAssertNil(error as? ActivityActionsError)
            XCTAssertEqual((error as? APIHTTPError)?.status, 409)
        }
    }

    /// D46: a no-change publish deleted the draft with its activities, so the PUT is a 404.
    func testSaveOfADeletedActivityThrowsGone() async {
        api.errorFor = { _, _ in APIHTTPError(status: 404, message: "Not found", details: ["code": "NOT_FOUND"]) }
        do {
            try await actions.save(activityId: "a", title: nil, document: emptyText)
            XCTFail("expected a throw")
        } catch {
            XCTAssertEqual(error as? ActivityActionsError, .gone)
        }
    }

    /// D15: the row was already deleted (a no-change publish), so the DELETE is a 404.
    func testDeletingAGoneActivityThrowsGone() async {
        api.errorFor = { _, _ in APIHTTPError(status: 404, message: "Not found", details: ["code": "NOT_FOUND"]) }
        do { try await actions.delete(activityId: "a"); XCTFail("no throw") } catch { XCTAssertEqual(error as? ActivityActionsError, .gone) }
    }

    func testSaveReplacesTheActivityAndOmitsAnUnchangedTitle() async throws {
        try seed("a1", position: 0)
        api.stub("PUT", "/api/content-activities/a1", json: Fixture.createResponse.replacingOccurrences(of: #""title":"Text""#, with: #""title":"Renamed""#))
        try await actions.save(activityId: "a1", title: nil, document: emptyText)
        XCTAssertNil(api.calls.last?.body?["title"])
        XCTAssertEqual(state.activities["a1"]?.title, "Renamed")
        XCTAssertNotNil(state.mediaMap["m1"])
    }

    // MARK: - Reads

    func testLoadDraftReplacesTheVersionsActivitiesAndStoresTheVersion() async throws {
        try seed("gone", position: 0)
        api.stub("GET", "/api/lessons/l1/draft", json: #"{"version":\#(Fixture.version()),"activities":[\#(Fixture.activity("a1", position: 0))],"media":{}}"#)
        try await actions.loadDraft(lessonId: "l1")
        XCTAssertEqual(state.activities(forVersion: "v1").map(\.id), ["a1"])
        XCTAssertEqual(state.draftVersionId(forLesson: "l1"), "v1")
    }

    /// activity-sort D19, F9: the draft read keeps the HTTP status, so a 404 can be told from an outage.
    func testLoadDraftKeepsTheStatus() async {
        api.errorFor = { _, _ in APIHTTPError(status: 404, message: "Not found") }
        do {
            try await actions.loadDraft(lessonId: "l1")
            XCTFail("expected a throw")
        } catch { XCTAssertEqual((error as? APIHTTPError)?.status, 404) }
        XCTAssertEqual(api.statusEndpoints, ["/api/lessons/l1/draft"])
    }

    /// A loaded draft replaces the lesson's other program drafts (frozen by a publish made elsewhere), so the
    /// stale one can't be picked as the draft again.
    func testLoadDraftDropsTheLessonsOtherProgramDrafts() async throws {
        try seedLesson()
        try seed("old", position: 0)
        let newDraft = Fixture.version("v2").replacingOccurrences(of: #""number":1"#, with: #""number":2"#)
        api.stub("GET", "/api/lessons/l1/draft",
                 json: #"{"version":\#(newDraft),"activities":[\#(Fixture.activity("a2", position: 0, version: "v2"))],"media":{}}"#)
        try await actions.loadDraft(lessonId: "l1")
        XCTAssertNil(state.lessonVersions["v1"])
        XCTAssertNil(state.activities["old"])
        XCTAssertEqual(state.draftVersionId(forLesson: "l1"), "v2")
    }

    /// The program read's draft id is the freshest: it wins over a loaded draft another leader has since published.
    func testDraftVersionIdPrefersTheLessonRowsDraftId() throws {
        try seedLesson()
        var lesson = try XCTUnwrap(state.lessons["l1"])
        lesson.draftVersionId = "v3"
        state.lessons.upsert(lesson)
        XCTAssertEqual(state.draftVersionId(forLesson: "l1"), "v3")
    }

    func testLoadVersionStoresAPublishedVersion() async throws {
        api.stub("GET", "/api/lesson-versions/v9", json: #"{"version":\#(Fixture.version("v9", status: "PUBLISHED")),"activities":[\#(Fixture.activity("a9", position: 0, version: "v9"))],"media":{}}"#)
        try await actions.loadVersion(id: "v9")
        XCTAssertEqual(state.activities(forVersion: "v9").map(\.id), ["a9"])
        XCTAssertNil(state.draftVersionId(forLesson: "l1"))
    }

    /// D46: after another leader published, the store still holds the old draft and may hold a
    /// group's enrollment draft of the same lesson; the refetch reads the newest program draft.
    func testReloadDraftReturnsTheNewestProgramDraft() async throws {
        try seedLesson()
        try seed("old", position: 0)
        state.lessonVersions.upsert(LessonVersion(id: "e9", lessonId: "l1", enrollmentId: "en1", number: 9, status: .draft,
                                                  title: nil, estimatedSeconds: nil, publishedAt: nil))
        try seed("group", position: 0, version: "e9")
        let newDraft = Fixture.version("v2").replacingOccurrences(of: #""number":1"#, with: #""number":2"#)
        api.stub("GET", "/api/lessons/l1/draft",
                 json: #"{"version":\#(newDraft),"activities":[\#(Fixture.activity("a2", position: 0, version: "v2"))],"media":{}}"#)
        let rows = try await actions.reloadDraft(lessonId: "l1")
        XCTAssertEqual(rows.map(\.id), ["a2"])
    }

    // MARK: - A group's own lesson (calendar-lesson-edit)

    /// A version of `l1` in the state: PUBLISHED, owned by `enrollment` when given.
    private func store(_ id: String, enrollment: String?) {
        state.lessonVersions.upsert(LessonVersion(id: id, lessonId: "l1", enrollmentId: enrollment, number: 5, status: .published,
                                                  title: nil, estimatedSeconds: nil, publishedAt: nil))
    }

    func testAGroupsOrAnOlderPublishedVersionLeavesTheLessonRowAlone() throws {
        try seedLesson(); try seed("mine", position: 0)
        state.refreshLessonSummary(versionId: "v1")
        store("own", enrollment: "en1"); try seed("theirs", position: 0, version: "own")
        store("pub", enrollment: nil); try seed("old", position: 0, version: "pub")
        let before = state.lessons["l1"]
        state.refreshLessonSummary(versionId: "own"); state.refreshLessonSummary(versionId: "pub")
        XCTAssertEqual(state.lessons["l1"], before)
        XCTAssertEqual(state.lessons["l1"]?.activities.map(\.id), ["mine"])
    }

    func testOnlyTheLessonsOwnPublishedVersionRefreshesIt() throws {
        state.lessons.upsert(Lesson(id: "l1", studyProgramId: "p1", position: 1, publishedVersionId: "pub"))
        for id in ["pub", "older"] { store(id, enrollment: nil); try seed("a-\(id)", position: 0, version: id) }
        state.refreshLessonSummary(versionId: "pub"); state.refreshLessonSummary(versionId: "older")
        XCTAssertEqual(state.lessons["l1"]?.activities.map(\.id), ["a-pub"])
    }

    func testReloadVersionReturnsThatVersionAndNeverAsksForADraft() async throws {
        api.stub("GET", "/api/lesson-versions/v9", json: #"{"version":\#(Fixture.version("v9", status: "PUBLISHED")),"activities":[\#(Fixture.activity("a9", position: 0, version: "v9"))],"media":{}}"#)
        let rows = try await actions.reloadVersion(id: "v9")
        XCTAssertEqual(rows.map(\.id), ["a9"])
        XCTAssertEqual(api.calls.map(\.endpoint), ["/api/lesson-versions/v9"])
    }

    func testASentLessonsWriteThrowsLocked() async {
        api.errorToThrow = APIHTTPError(status: 409, message: nil, details: ["code": "LOCKED"])
        do { try await actions.save(activityId: "a1", title: nil, document: emptyText); XCTFail("saved") } catch { XCTAssertEqual(error as? ActivityActionsError, .locked) }
    }

    // MARK: - Reorder

    func testReorderStoresTheServersOrder() async throws {
        try seed("a", position: 0)
        try seed("b", position: 1)
        api.stub("PATCH", "/api/lesson-versions/v1/activities/order",
                 json: #"{"activities":[\#(Fixture.activity("b", position: 0)),\#(Fixture.activity("a", position: 1))]}"#)
        try await actions.reorder(versionId: "v1", activityIds: ["b", "a"])
        XCTAssertEqual(state.activities(forVersion: "v1").map(\.id), ["b", "a"])
        XCTAssertEqual(api.calls.last?.body?["activityIds"] as? [String], ["b", "a"])
    }

    // MARK: - Session

    func testActivitiesVersionsAndMediaPersistAcrossTheDiskCache() throws {
        try seed("a1", position: 0)
        try seedLesson()
        state.mediaMap["m1"] = MediaMapEntry(url: "u", width: nil, height: nil, kind: "image", playbackUrl: nil,
                                             posterUrl: nil, durationSeconds: nil, uploaderName: nil)
        let snapshot = PersistedState(from: state)
        XCTAssertEqual(snapshot.activities.map(\.id), ["a1"])
        XCTAssertEqual(snapshot.lessonVersions.map(\.id), ["v1"])
        XCTAssertNotNil(snapshot.mediaMap["m1"])
    }

    // MARK: - YouTube summary survives the memberwise copies (youtube-activity F15)

    private static let genesis = #","youtube":{"videoId":"GQI72THyO5I","title":"Genesis","channelTitle":"BibleProject","durationSeconds":463,"coverUrl":null,"embeddable":true,"privacyStatus":"public"}"#

    private func seedYoutube(_ id: String, position: Int) throws {
        let json = Fixture.activity(id, position: position).replacingOccurrences(of: #""estimatedSeconds":null"#, with: #""estimatedSeconds":null\#(Self.genesis)"#)
        state.activities.upsert(try JSONDecoder.apiDecoder.decode(ContentActivity.self, from: Data(json.utf8)))
    }

    func testRefreshLessonSummaryKeepsYoutube() throws {
        try seedLesson()
        try seedYoutube("y", position: 0)
        state.refreshLessonSummary(versionId: "v1")
        XCTAssertEqual(state.lessons["l1"]?.activities.first?.youtube?.title, "Genesis")
    }

    func testDeleteRenumbersWithoutDroppingYoutube() async throws {
        try seed("a", position: 0)
        try seedYoutube("y", position: 1)
        api.stub("DELETE", "/api/content-activities/a", json: #"{"success":true}"#)
        try await actions.delete(activityId: "a")
        XCTAssertEqual(state.activities["y"]?.position, 0)
        XCTAssertEqual(state.activities["y"]?.youtube?.title, "Genesis")
    }
}
