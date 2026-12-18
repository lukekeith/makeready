import XCTest
import UIKit
@testable import MakeReady

/// ui2-programs Task 9 (§Contract, D5/D8/D10/D11): the program patch, create without a template,
/// one field's PATCH, the cover save, forgetting a program, and loading every lesson page.
@MainActor
final class ProgramActionsTests: XCTestCase {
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

    private var actions: ProgramActions { ProgramActions(api: api, state: state) }

    private func json(_ patch: ProgramPatch) throws -> String {
        let data = try JSONSerialization.data(withJSONObject: patch.body, options: [.sortedKeys])
        return String(decoding: data, as: UTF8.self)
    }

    private func programJSON(_ extra: String = "") -> String {
        #"{"id":"p1","title":"Walk","createdAt":"2026-10-28T00:00:00Z","updatedAt":"2026-10-28T00:00:00Z""# + extra + "}"
    }

    // MARK: - The lesson's theme (lesson-theme-picker D14)

    private func lessonJSON(_ extra: String) -> String {
        #"{"id":"l9","programId":"p1","position":4,"dayNumber":4,"title":null,"activities":[],"createdAt":"2026-12-17T00:00:00Z","updatedAt":"2026-12-17T00:00:00Z""# + extra + "}"
    }

    func testALessonCarriesItsThemeAndAddLessonPostsIt() async throws {
        let decode = { (extra: String) in try JSONDecoder.apiDecoder.decode(Lesson.self, from: Data(self.lessonJSON(extra).utf8)) }
        XCTAssertEqual(try decode(#","theme":"evergreen""#).theme, "evergreen")
        XCTAssertNil(try decode(#","theme":null"#).theme); XCTAssertNil(try decode("").theme)
        api.stub("POST", "/api/programs/p1/lessons", json: #"{"success":true,"lesson":"# + lessonJSON(#","theme":"evergreen""#) + #","media":{}}"#)
        _ = try await actions.addLesson(programId: "p1", theme: "evergreen")
        XCTAssertEqual(state.lessons["l9"]?.theme, "evergreen")
        XCTAssertEqual(api.recordedCalls(method: "POST").last?.body?["theme"] as? String, "evergreen")
        _ = try await actions.addLesson(programId: "p1")
        XCTAssertEqual(api.recordedCalls(method: "POST").last?.body?.isEmpty, true)
    }

    // MARK: - ProgramPatch (D10)

    func testEachPatchEncodesOneKeyWithExplicitNulls() throws {
        XCTAssertEqual(try json(.name("Walk")), #"{"name":"Walk"}"#)
        XCTAssertEqual(try json(.description(nil)), #"{"description":null}"#)
        XCTAssertEqual(try json(.description("Daily")), #"{"description":"Daily"}"#)
        XCTAssertEqual(try json(.isPrivate(true)), #"{"isPrivate":true}"#)
        XCTAssertEqual(try json(.maxMembers(nil)), #"{"maxMembers":null}"#)
        XCTAssertEqual(try json(.maxMembers(40)), #"{"maxMembers":40}"#)
        XCTAssertEqual(try json(.memberDirectoryAccess("NAMES_ONLY")), #"{"memberDirectoryAccess":"NAMES_ONLY"}"#)
        XCTAssertEqual(try json(.leaderId(nil)), #"{"leaderId":null}"#)
        XCTAssertEqual(try json(.leaderId("u2")), #"{"leaderId":"u2"}"#)
    }

    func testAgeRangeIsNestedWithNullBounds() throws {
        XCTAssertEqual(try json(.ageRange(nil)), #"{"ageRange":null}"#)
        XCTAssertEqual(try json(.ageRange(AgeRange(min: 18, max: nil))), #"{"ageRange":{"max":null,"min":18}}"#)
        XCTAssertEqual(try json(.ageRange(AgeRange(min: 18, max: 35))), #"{"ageRange":{"max":35,"min":18}}"#)
    }

    // MARK: - Create (D8)

    func testCreateSendsOnlyTheNameAndStoresTheProgram() async throws {
        api.stub("POST", "/api/programs", json: #"{"success":true,"program":"# + programJSON(#","days":0,"creatorName":"Luke","leaderName":"Luke""#) + "}")
        let program = try await actions.createProgram(name: "Walk")
        XCTAssertEqual(api.calls.last?.body?.count, 1)
        XCTAssertEqual(api.calls.last?.body?["name"] as? String, "Walk")
        XCTAssertEqual(program.leaderName, "Luke")
        XCTAssertEqual(state.programs["p1"]?.name, "Walk")
    }

    // MARK: - Update (D10)

    func testUpdateSendsThePatchAndStoresTheResponse() async throws {
        state.programs.upsert(StudyProgram(id: "p1", name: "Walk", maxMembers: 10))
        api.stub("PATCH", "/api/programs/p1", json: #"{"success":true,"program":"# + programJSON(#","maxMembers":null,"leaderName":"Nathan""#) + "}")
        let program = try await actions.updateProgram(id: "p1", patch: .maxMembers(nil))
        XCTAssertEqual(api.calls.last?.method, "PATCH")
        XCTAssertEqual(api.calls.last?.body?.count, 1)
        XCTAssertTrue(api.calls.last?.body?["maxMembers"] is NSNull)
        XCTAssertNil(program.maxMembers)
        XCTAssertNil(state.programs["p1"]?.maxMembers)
        XCTAssertEqual(state.programs["p1"]?.leaderName, "Nathan")
    }

    // MARK: - Cover (D11)

    private func image() -> UIImage {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 40, height: 20), format: format).image { ctx in
            UIColor.red.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 40, height: 20))
        }
    }

    func testSaveCoverSendsFramingAndOriginalAndPatchesTheProgram() async throws {
        state.programs.upsert(StudyProgram(id: "p1", name: "Walk", coverImageUrl: "https://img/old.jpeg"))
        api.stub("POST", "/api/programs/p1/cover-image", json: #"{"success":true,"coverImageUrl":"https://img/new.jpeg","coverOriginalUrl":"https://img/o.jpeg","coverFraming":{"scale":2,"rotation":0,"offsetX":0,"offsetY":0}}"#)
        let framing = ImageFraming(scale: 2, rotation: 0, offsetX: 0, offsetY: 0)
        let result = try await actions.saveCover(programId: "p1", rendered: image(), framing: framing, original: image())
        let body = try XCTUnwrap(api.calls.last?.body)
        XCTAssertFalse((body["imageData"] as? String ?? "").isEmpty)
        XCTAssertFalse((body["originalData"] as? String ?? "").isEmpty)
        XCTAssertEqual((body["framing"] as? [String: Any])?["scale"] as? Double, 2)
        XCTAssertEqual(result.coverImageUrl, "https://img/new.jpeg")
        XCTAssertEqual(state.programs["p1"]?.coverImageUrl, "https://img/new.jpeg")
        XCTAssertEqual(state.programs["p1"]?.coverOriginalUrl, "https://img/o.jpeg")
        XCTAssertEqual(state.programs["p1"]?.coverFraming, framing)
    }

    func testReEditSendsNoOriginal() async throws {
        state.programs.upsert(StudyProgram(id: "p1", name: "Walk"))
        api.stub("POST", "/api/programs/p1/cover-image", json: #"{"success":true,"coverImageUrl":"https://img/new.jpeg"}"#)
        _ = try await actions.saveCover(programId: "p1", rendered: image(), framing: .identity, original: nil)
        XCTAssertNil(api.calls.last?.body?["originalData"])
    }

    func testNewPickSendsTakenAt() async throws {
        state.programs.upsert(StudyProgram(id: "p1", name: "Walk"))
        api.stub("POST", "/api/programs/p1/cover-image", json: #"{"success":true,"coverImageUrl":"https://img/new.jpeg"}"#)
        _ = try await actions.saveCover(programId: "p1", rendered: image(), framing: .identity,
                                        original: image(), takenAt: "2025-06-14T09:30:00-05:00")
        XCTAssertEqual(api.calls.last?.body?["takenAt"] as? String, "2025-06-14T09:30:00-05:00")
    }

    func testNoTakenAtSendsNoKey() async throws {
        state.programs.upsert(StudyProgram(id: "p1", name: "Walk"))
        api.stub("POST", "/api/programs/p1/cover-image", json: #"{"success":true,"coverImageUrl":"https://img/new.jpeg"}"#)
        _ = try await actions.saveCover(programId: "p1", rendered: image(), framing: .identity, original: nil)
        XCTAssertNil(api.calls.last?.body?["takenAt"])
    }

    // MARK: - Forget (D5)

    func testForgetClearsTheProgramItsLessonsAndItsEnrollmentsIndex() {
        state.programs.upsert(StudyProgram(id: "p1", name: "Walk"))
        state.programLessonIndex.add(parentId: "p1", childId: "l1")
        state.programEnrollmentIndex.add(parentId: "p1", childId: "e1")
        actions.forgetProgram(id: "p1")
        XCTAssertNil(state.programs["p1"])
        XCTAssertTrue(state.programLessonIndex.get("p1").isEmpty)
        XCTAssertTrue(state.programEnrollmentIndex.get("p1").isEmpty)
    }

    func testForgetClearsTheProgramPagesEnrollments() throws {
        let json = #"{"id":"pe1","groupId":"g1","studyProgramId":"p1","startDate":"2026-10-01T00:00:00Z","endDate":"2026-11-01T00:00:00Z"}"#
        state.programEnrollments.upsert(try JSONDecoder.apiDecoder.decode(ProgramEnrollment.self, from: Data(json.utf8)))
        state.programProgramEnrollmentIndex.add(parentId: "p1", childId: "pe1")
        actions.forgetProgram(id: "p1")
        XCTAssertTrue(state.programEnrollmentsFor(programId: "p1").isEmpty)
        XCTAssertNil(state.programEnrollments["pe1"])
    }

    // MARK: - Every lesson page (D5)

    private func lessonJSON(_ id: String, day: Int) -> String {
        #"{"id":"\#(id)","programId":"p1","position":\#(day),"title":"Day \#(day)","activities":[],"createdAt":"2026-10-28T00:00:00Z","updatedAt":"2026-10-28T00:00:00Z"}"#
    }

    func testLoadProgramPagesByHasMoreAndReplacesTheLessonIndex() async throws {
        state.programLessonIndex.add(parentId: "p1", childId: "gone")
        api.stub("GET", "/api/programs/p1?lessonPage=1&lessonLimit=60",
                 json: #"{"success":true,"program":"# + programJSON(#","lessons":["# + lessonJSON("l1", day: 1) + "]") +
                       #","pagination":{"page":1,"limit":60,"totalLessons":2,"totalPages":2,"hasMore":true}}"#)
        api.stub("GET", "/api/programs/p1?lessonPage=2&lessonLimit=60",
                 json: #"{"success":true,"program":"# + programJSON(#","lessons":["# + lessonJSON("l2", day: 2) + "]") +
                       #","pagination":{"page":2,"limit":60,"totalLessons":2,"totalPages":2,"hasMore":false}}"#)
        try await actions.loadProgram(id: "p1")
        XCTAssertEqual(state.programLessonIndex.get("p1").sorted(), ["l1", "l2"])
        XCTAssertNotNil(state.lessons["l2"])
    }

    func testLoadProgramKeepsA404sStatus() async {
        api.errorFor = { endpoint, _ in endpoint.hasPrefix("/api/programs/p1") ? APIHTTPError(status: 404, message: nil) : nil }
        do {
            try await actions.loadProgram(id: "p1")
            XCTFail("expected a 404")
        } catch let error as APIHTTPError {
            XCTAssertEqual(error.status, 404)
        } catch {
            XCTFail("expected APIHTTPError, got \(error)")
        }
    }

    // MARK: - Delete lesson (program-lesson-add-activity D15)

    private func seedTwoLessons() {
        for (id, day) in [("l1", 1), ("l2", 2)] {
            let json = #"{"id":"\#(id)","programId":"p1","position":\#(day),"title":"Day \#(day)","activities":[],"createdAt":"2026-10-28T00:00:00Z","updatedAt":"2026-10-28T00:00:00Z"}"#
            state.lessons.upsert(try! JSONDecoder.apiDecoder.decode(Lesson.self, from: Data(json.utf8)))
            state.programLessonIndex.add(parentId: "p1", childId: id)
        }
        let version = #"{"id":"v1","lessonId":"l1","enrollmentId":null,"number":1,"status":"DRAFT","title":null,"estimatedSeconds":null,"publishedAt":null}"#
        state.lessonVersions.upsert(try! JSONDecoder.apiDecoder.decode(LessonVersion.self, from: Data(version.utf8)))
        let activity = #"{"id":"a1","lessonVersionId":"v1","activityKey":"k","position":0,"kind":"text","title":"Text","document":{"schemaVersion":1,"kind":"text"},"estimatedSeconds":null}"#
        state.activities.upsert(try! JSONDecoder.apiDecoder.decode(ContentActivity.self, from: Data(activity.utf8)))
    }

    func testDeleteLessonRemovesItAndSendsNoRefresh() async throws {
        seedTwoLessons()
        api.stub("DELETE", "/api/programs/p1/lessons/l1", json: #"{"success":true}"#)
        try await actions.deleteLesson(programId: "p1", lessonId: "l1")
        XCTAssertEqual(state.lessonsFor(programId: "p1").map(\.id), ["l2"])
        XCTAssertNil(state.activities["a1"])
        XCTAssertNil(state.lessonVersions["v1"])
        XCTAssertTrue(state.activities(forVersion: "v1").isEmpty)
        XCTAssertEqual(api.calls.filter { $0.method == "GET" }.count, 0)
    }

    func testDeleteLessonFailureThrowsAndKeepsTheStores() async {
        seedTwoLessons()
        api.errorToThrow = APIError.serverError("nope")
        do {
            try await actions.deleteLesson(programId: "p1", lessonId: "l1")
            XCTFail("expected a throw")
        } catch {}
        XCTAssertEqual(state.lessonsFor(programId: "p1").map(\.id), ["l1", "l2"])
        XCTAssertNotNil(state.activities["a1"])
    }

    // MARK: - Reorder lessons (lesson-sort D10, D12)

    func testReorderLessonsStoresTheNewPositions() async throws {
        seedTwoLessons()
        api.stub("POST", "/api/programs/p1/reorder-lessons",
                 json: #"{"success":true,"program":"# + programJSON(#","lessons":["# + lessonJSON("l2", day: 1) + "," + lessonJSON("l1", day: 2) + "]") + "}")
        _ = try await actions.reorderLessons(programId: "p1", lessonIds: ["l2", "l1"])
        XCTAssertEqual(api.recordedStatusCalls.last?.body?["lessonOrder"] as? [String], ["l2", "l1"])
        XCTAssertEqual(state.lessonsFor(programId: "p1").map(\.id), ["l2", "l1"])
        XCTAssertEqual(state.lessonsFor(programId: "p1").map(\.position), [1, 2])
        XCTAssertNotNil(state.programs["p1"])
    }

    func testReorderLessonsKeepsA400sStatusAndTheStores() async {
        seedTwoLessons()
        api.errorFor = { _, _ in APIHTTPError(status: 400, message: nil) }
        var caught: Error?
        do { _ = try await actions.reorderLessons(programId: "p1", lessonIds: ["l2", "l1"]) } catch { caught = error }
        XCTAssertEqual((caught as? APIHTTPError)?.status, 400)
        XCTAssertEqual(state.lessonsFor(programId: "p1").map(\.id), ["l1", "l2"])
    }

    // MARK: - Rename lesson (lesson-polish D8)

    private func renamedLessonJSON(_ title: String) -> String {
        lessonJSON("l1", day: 1).replacingOccurrences(of: #""title":"Day 1""#, with: #""title":"\#(title)""#)
    }

    func testUpdateLessonTitleStoresTheReturnedLesson() async throws {
        seedTwoLessons()
        api.stub("PATCH", "/api/programs/p1/lessons/l1", json: #"{"success":true,"lesson":"# + renamedLessonJSON("Grace") + #","media":{}}"#)
        try await actions.updateLessonTitle(programId: "p1", lessonId: "l1", title: "Grace")
        XCTAssertEqual(api.recordedStatusCalls.last?.body?["title"] as? String, "Grace")
        XCTAssertEqual(state.lessonsFor(programId: "p1").map(\.title), ["Grace", "Day 2"])
    }

    func testARenameSurvivesTheNextActivitySave() async throws {
        seedTwoLessons()
        state.lessonVersions.upsert(LessonVersion(id: "v1", lessonId: "l1", enrollmentId: nil, number: 1, status: .draft,
                                                  title: "Day 1", estimatedSeconds: nil, publishedAt: nil))
        api.stub("PATCH", "/api/programs/p1/lessons/l1", json: #"{"success":true,"lesson":"# + renamedLessonJSON("Grace") + #","media":{}}"#)
        try await actions.updateLessonTitle(programId: "p1", lessonId: "l1", title: "Grace")
        state.refreshLessonSummary(versionId: "v1")
        XCTAssertEqual(state.lessons["l1"]?.title, "Grace")
        XCTAssertNotNil(state.activities["a1"])
    }

    func testUpdateLessonTitleKeepsA404sStatusAndTheStores() async {
        seedTwoLessons()
        api.errorFor = { _, _ in APIHTTPError(status: 404, message: nil) }
        var caught: Error?
        do { try await actions.updateLessonTitle(programId: "p1", lessonId: "l1", title: "Grace") } catch { caught = error }
        XCTAssertEqual((caught as? APIHTTPError)?.status, 404)
        XCTAssertEqual(state.lessonsFor(programId: "p1").map(\.title), ["Day 1", "Day 2"])
    }

    func testForgetLessonDropsItAndItsVersions() {
        seedTwoLessons()
        actions.forgetLesson(programId: "p1", lessonId: "l1")
        XCTAssertEqual(state.lessonsFor(programId: "p1").map(\.id), ["l2"])
        XCTAssertNil(state.lessonVersions["v1"])
    }

    // MARK: - List (D15)

    func testTheListKeepsTheNewFields() async throws {
        api.stub("GET", "/api/programs", json: #"{"success":true,"programs":["# + programJSON(#","leaderName":"Nathan","isPrivate":true,"organizationName":"Grace""#) + "]}")
        try await actions.loadPrograms(forceRefresh: true)
        XCTAssertEqual(state.programs["p1"]?.leaderName, "Nathan")
        XCTAssertEqual(state.programs["p1"]?.isPrivate, true)
        XCTAssertEqual(state.programs["p1"]?.organizationName, "Grace")
    }
}
