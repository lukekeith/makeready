import XCTest
@testable import MakeReady

/// bible-verse-picker Task 13 (D14, D29): the ordered, resumable save of a passage - one activity, never split.
@MainActor
final class BibleSaveTests: XCTestCase {

    /// Records each request as the server would see it; created ids are p1, p2, ...
    final class Stub {
        var log: [String] = []
        /// Each PUT's title and document.
        var titles: [String?] = []
        var documents: [ActivityDocument] = []
        var failAt: Int?
        /// What the failing step throws.
        var failure: Error = Down()
        /// Runs while a PUT is under way.
        var onUpdate: @MainActor () async -> Void = {}
        private var calls = 0
        private var created = 0
        struct Down: Error {}

        func step() throws {
            defer { calls += 1 }
            if calls == failAt { throw failure }
        }

        var actions: ActivityNewContainer.Actions {
            ActivityNewContainer.Actions(
                draftVersionId: { _ in "v" },
                create: { [self] _, _, _, _ in
                    try step(); log.append("POST"); created += 1; return "p\(created)"
                },
                reorder: { [self] _, ids in try step(); log.append("PATCH " + ids.joined(separator: ",")) },
                update: { [self] id, title, document in
                    try step()
                    await onUpdate()
                    log.append("PUT \(id)"); titles.append(title); documents.append(document)
                })
        }
    }

    private let stub = Stub()

    private static func pick(_ verse: Int) -> BiblePick {
        BiblePick(
            passage: BiblePassage(bookNumber: 43, chapterStart: 3, verseStart: verse, chapterEnd: 3, verseEnd: verse,
                                  startOffset: nil, endOffset: nil, translation: "KJV"),
            verses: [BibleVerse(verse: verse, text: "text \(verse)")], bookName: "John")
    }
    static var planAfterA: BibleSave.Plan { BibleSave.plan(new: pick(1), version: "v", existing: ["a", "b"], after: "a") }

    /// lesson-theme-picker D6, D16: a themed context makes the new passage's document carry the theme (the plan stays pure).
    func testAThemedContextMakesThePassageCarryTheLessonTheme() throws {
        let cat = try DesignCatalogueTests.servedCatalogue()
        let context = LessonThemeCreation.Context(theme: cat.lessonTheme("evergreen"), stock: [], catalogue: cat)
        let plan = BibleSave.plan(new: Self.pick(1), version: "v", existing: [], after: nil, context: context)
        XCTAssertEqual(plan.posts.first?.lessonTheme, "evergreen")
        XCTAssertEqual(plan.posts.first?.themeId, "lt-evergreen")
        XCTAssertNil(BibleSave.plan(new: Self.pick(1), version: "v", existing: [], after: nil).posts.first?.lessonTheme)
    }

    /// D29: a whole chapter is one activity, never split.
    func testAWholeChapterIsOneActivity() async {
        _ = await BibleSave.run(BibleSave.plan(new: BibleScriptureTests.john3All, version: "v", existing: ["a", "b"], after: "a"), actions: stub.actions, from: 0)
        XCTAssertEqual(stub.log, ["POST", "PATCH a,p1,b"])
    }

    /// D15: a change PUTs the original only - no POST, no reorder - with the finished document and title it was given;
    /// nil leaves the stored title alone (activity-preview-edit D34).
    func testAChangePutsTheOriginalOnly() async {
        let document = BibleScripture.document(for: Self.pick(1), background: nil)
        for title in ["John 3:1", nil] {
            _ = await BibleSave.run(BibleSave.plan(change: "a", document: document, title: title, version: "v"), actions: stub.actions, from: 0)
        }
        XCTAssertEqual(stub.log, ["PUT a", "PUT a"])
        XCTAssertEqual(stub.titles, ["John 3:1", nil])
        XCTAssertEqual(stub.documents, [document, document])
    }

    /// A stopped run resumes from the failed request and never re-POSTs the created activity.
    func testRetryResumesFromTheFailedStepAndOrdersWithTheCreatedId() async {
        stub.failAt = 1
        guard case .failure(let f) = await BibleSave.run(Self.planAfterA, actions: stub.actions, from: 0) else { return XCTFail() }
        XCTAssertEqual(f.step, 1); stub.failAt = nil
        _ = await BibleSave.run(Self.planAfterA, actions: stub.actions, from: f.step, created: f.created)
        XCTAssertEqual(stub.log, ["POST", "PATCH a,p1,b"])
    }

    /// D15: with no insert point (the New Activity page) the parts take the placeholder slot at the end, where the
    /// server appends them, so no reorder is sent.
    func testANewPassageWithNoInsertPointGoesLastWithoutAReorder() async {
        let plan = BibleSave.plan(new: Self.pick(1), version: "v", existing: ["a", "b"], after: nil)
        XCTAssertNil(plan.order)
        _ = await BibleSave.run(plan, actions: stub.actions, from: 0)
        XCTAssertEqual(stub.log, ["POST"])
    }

    /// Inserting after the last activity is the same append.
    func testANewPassageAfterTheLastActivitySendsNoReorder() {
        XCTAssertNil(BibleSave.plan(new: Self.pick(1), version: "v", existing: ["a", "b"], after: "b").order)
    }

    func testAPartDocumentIsABibleDocumentTitledByItsCitation() {
        let plan = BibleSave.plan(new: Self.pick(1), version: "v", existing: [], after: nil)
        XCTAssertEqual(plan.posts[0].raw[path: ["kind"]], .string("bible"))
        XCTAssertEqual(BibleSave.title(of: plan.posts[0]), "John 3:1")
    }
}
