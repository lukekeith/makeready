import XCTest
@testable import MakeReady

/// lesson-sort D1-D4, D7-D9, D12, D19, D21: what the Sort lessons page and its overlay show and say.
@MainActor
final class LessonSortContainerTests: XCTestCase {
    /// A lesson with `activities` text activities, positions 1...n; `titled` false leaves it untitled.
    private func lesson(_ id: String, position: Int, activities: Int, titled: Bool = true) -> Lesson {
        let document = ##"{"schemaVersion":1,"kind":"text","background":{"color":"#0E4A4D"},"content":{"type":"canvas","verticalAnchor":"center","objects":[]},"actions":[]}"##
        let stored = (1...max(activities, 1)).filter { $0 <= activities }.map { n in
            ##"{"id":"\##(id)-a\##(n)","activityKey":"\##(id)-k\##(n)","position":\##(n),"kind":"text","title":"T\##(n)","document":\##(document)}"##
        }
        let title = titled ? ##""title":"T-\##(id)","## : ""
        let json = ##"{"id":"\##(id)","position":\##(position),\##(title)"activities":[\##(stored.joined(separator: ","))],"createdAt":"2026-12-01T00:00:00.000Z","updatedAt":"2026-12-01T00:00:00.000Z"}"##
        return try! JSONDecoder.apiDecoder.decode(Lesson.self, from: Data(json.utf8))
    }

    private func makeModel() -> LessonSortModel {
        let all = [lesson("l1", position: 1, activities: 2), lesson("l2", position: 2, activities: 0, titled: false),
                   lesson("l3", position: 3, activities: 3)]
        return LessonSortModel(programId: "p1", lessons: all, ops: .init(load: { _ in all }, reorder: { _, _ in }))
    }

    func testTheGridShowsTheWorkingOrder() async {
        let m = makeModel(); _ = await m.load()
        m.move(from: 2, to: 0)                                  // l3, l1, l2 (empty, untitled)
        let s = LessonSortContainer.screenState(m, media: [:], catalogue: .builtIn, isCached: { _ in true })
        XCTAssertEqual(s.title, "Sort lessons")
        XCTAssertEqual(s.itemIDs, ["l3", "l1", "l2"])
        XCTAssertEqual([s.slotCaptions, s.itemCaptions], [[], []])
        XCTAssertEqual(s.itemLabels, ["T-l3", "T-l1", "Day 3"])
        let first = m.lessons.map { LessonSortModel.pages(of: $0).first }
        XCTAssertEqual(s.itemImages, first.map { $0.map { StudyProgramHomeMapper.slideImage($0, media: [:], in: .builtIn) } ?? "" })
        XCTAssertEqual(s.itemGlyphs, first.map { $0.map { ActivityEntry.slideGlyph(for: $0.kind) } ?? "" })
        XCTAssertEqual([s.saving, s.saveEnabled, s.dragEnabled], [false, true, true])
        XCTAssertEqual(LessonSortContainer.screenState(m, media: [:], catalogue: .builtIn, isCached: { _ in false }).itemImages, ["", "", ""])
    }

    func testTheOverlayShowsTheLessonAndItsBestImages() async throws {
        let m = makeModel(); _ = await m.load()
        let preview = { (m: LessonSortModel, cached: @escaping (String) -> Bool) in LessonSortContainer.previewState(m, media: [:], catalogue: .builtIn, isCached: cached) }
        XCTAssertNil(preview(m, { _ in true }))
        m.openPreview(at: 0); m.showPage(1)
        let pages = LessonSortModel.pages(of: m.lessons[0])
        let rail = pages.map { ActivityThumbnail.key(in: .builtIn, for: $0) }
        let wide = pages.map { ActivityThumbnail.key(in: .builtIn, for: $0, width: ActivityThumbnail.pageWidth) }
        let s = try XCTUnwrap(preview(m, { _ in true }))
        XCTAssertEqual([s.title, s.dayLabel], ["T-l1", "DAY 1"])
        XCTAssertEqual([s.pageImages, s.pageLabels], [wide, pages.map(\.title)])
        XCTAssertEqual(s.pageGlyphs, pages.map { ActivityEntry.slideGlyph(for: $0.kind) })
        XCTAssertEqual(s.pageIndex, 1)
        XCTAssertEqual([s.hasPrevious, s.hasNext], [false, true])
        XCTAssertEqual(preview(m, { rail.contains($0) })?.pageImages, rail)
        XCTAssertEqual(preview(m, { _ in false })?.pageImages, ["", ""])
        m.stepLesson(by: 1)
        let empty = try XCTUnwrap(preview(m, { _ in true }))
        XCTAssertEqual([empty.title, empty.dayLabel], ["", "DAY 2"])
        XCTAssertEqual([empty.pageImages, empty.pageGlyphs, empty.pageLabels], [[], [], []])
        XCTAssertEqual([empty.hasPrevious, empty.hasNext], [true, true])
    }

    func testBannersAndTheirRetry() {
        typealias Page = LessonSortContainer
        XCTAssertEqual(Page.saveBanner(for: .failed), .init(message: "Couldn't save the order", retries: true))
        XCTAssertEqual(Page.saveBanner(for: .changedElsewhere), .init(message: "This program changed. Reopen Sort lessons to try again.", retries: false))
        XCTAssertEqual(Page.loadBanner(for: .failed), .init(message: "Couldn't load the lessons", retries: true))
        XCTAssertEqual(Page.loadBanner(for: .gone), .init(message: "This program is no longer available", retries: false))
        for quiet in [LessonSortModel.SaveOutcome.saved, .cancelled, .signOut, .ignored] { XCTAssertNil(Page.saveBanner(for: quiet)) }
        for quiet in [LessonSortModel.LoadOutcome.loaded, .cancelled, .signOut, .ignored] { XCTAssertNil(Page.loadBanner(for: quiet)) }
    }
}
