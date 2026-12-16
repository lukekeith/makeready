import XCTest
@testable import MakeReady

/// activity-sort D4, D6, D10, D19, D20: what the Sort activities page shows and says.
@MainActor
final class ActivitySortContainerTests: XCTestCase {
    private func activity(_ id: String, key: String, position: Int) -> ContentActivity {
        ContentActivity(id: id, lessonVersionId: "draft", activityKey: key, position: position, kind: "text",
                        title: "T-\(id)", document: ActivityNewContainer.textDocument(title: id), estimatedSeconds: nil)
    }

    private func summary(_ id: String, key: String, position: Int) -> ActivitySummary {
        ActivitySummary(id: id, activityKey: key, position: position, kind: "text", title: "T-\(id)",
                        document: ActivityNewContainer.textDocument(title: id))
    }

    private func makeModel() -> ActivitySortModel {
        let draft = [activity("a", key: "ka", position: 0), activity("b", key: "kb", position: 1), activity("c", key: "kc", position: 2)]
        let ops = ActivitySortModel.Ops(draftActivities: { _ in draft }, reorder: { _, _ in })
        return ActivitySortModel(lessonId: "l1",
                                 rows: [summary("pa", key: "ka", position: 0), summary("pb", key: "kb", position: 1), summary("pc", key: "kc", position: 2)],
                                 ops: ops)
    }

    func testScreenStateFollowsTheWorkingOrder() async {
        let m = makeModel(); _ = await m.load()
        m.move(from: 2, to: 0)
        let s = ActivitySortContainer.screenState(m, media: [:], catalogue: .builtIn, isCached: { _ in true })
        XCTAssertEqual(s.itemIDs, ["kc", "ka", "kb"])
        XCTAssertEqual(s.itemLabels, ["T-c", "T-a", "T-b"])
        XCTAssertEqual(s.itemImages, m.rows.map { StudyProgramHomeMapper.slideImage($0, media: [:], in: .builtIn) })
        XCTAssertEqual(s.itemGlyphs, m.rows.map { ActivityEntry.slideGlyph(for: $0.kind) })
        XCTAssertEqual([s.saving, s.saveEnabled, s.dragEnabled], [false, true, true])
    }

    func testAPreviewKeepsItsImageUntilTheDraftsIsDrawn() async {
        let m = makeModel()
        let opening = m.rows.map { StudyProgramHomeMapper.slideImage($0, media: [:], in: .builtIn) }
        _ = await m.load()
        let drafts = m.rows.map { StudyProgramHomeMapper.slideImage($0, media: [:], in: .builtIn) }
        XCTAssertNotEqual(opening, drafts)
        XCTAssertEqual(ActivitySortContainer.screenState(m, media: [:], catalogue: .builtIn, isCached: { opening.contains($0) }).itemImages, opening)
        XCTAssertEqual(ActivitySortContainer.screenState(m, media: [:], catalogue: .builtIn, isCached: { _ in true }).itemImages, drafts)
        XCTAssertEqual(ActivitySortContainer.screenState(m, media: [:], catalogue: .builtIn, isCached: { _ in false }).itemImages, ["", "", ""])
    }

    func testBannersAndTheirRetry() {
        let failed = ActivitySortContainer.saveBanner(for: .failed)
        XCTAssertEqual(failed?.message, "Couldn't save the order")
        XCTAssertEqual(failed?.retries, true)
        let changed = ActivitySortContainer.saveBanner(for: .changedElsewhere)
        XCTAssertEqual(changed?.message, "This lesson changed. Reopen Sort activities to try again.")
        XCTAssertEqual(changed?.retries, false)
        for quiet in [ActivitySortModel.SaveOutcome.saved, .cancelled, .signOut, .ignored] {
            XCTAssertNil(ActivitySortContainer.saveBanner(for: quiet))
        }
        XCTAssertEqual(ActivitySortContainer.loadBanner(for: .failed)?.message, "Couldn't load the activities")
        XCTAssertEqual(ActivitySortContainer.loadBanner(for: .failed)?.retries, true)
        XCTAssertEqual(ActivitySortContainer.loadBanner(for: .gone)?.message, "Couldn't load the activities")
        XCTAssertEqual(ActivitySortContainer.loadBanner(for: .gone)?.retries, false)
        XCTAssertNil(ActivitySortContainer.loadBanner(for: .cancelled))
    }
}
