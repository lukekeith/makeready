import XCTest
@testable import MakeReady

/// D20: only the overlay's nearby pages keep their 220 pt renders in the cache; rail images are never removed.
@MainActor
final class LessonPageImagesTests: XCTestCase {
    private func summary(_ name: String) -> ActivitySummary {
        let id = "\(name)-\(Self.run)"
        let json = ##"{"id":"\##(id)","activityKey":"k","position":0,"kind":"text","title":"T","document":{"schemaVersion":1,"kind":"text","background":{"color":"#0E4A4D"},"content":{"type":"canvas","verticalAnchor":"center","objects":[{"id":"o1","text":"Hello","font":"serif","weight":700,"size":26,"color":"#FFFFFF","alignment":"center","transform":{"x":220,"y":478,"width":392,"scale":1,"rotation":0}}]},"actions":[]}}"##
        return try! JSONDecoder.apiDecoder.decode(ActivitySummary.self, from: Data(json.utf8))
    }

    private static let run = UUID().uuidString

    private func cached(_ activity: ActivitySummary) -> Bool {
        let key = ActivityThumbnail.key(in: .builtIn, for: activity, width: ActivityThumbnail.pageWidth)
        return URL(string: key).flatMap { Ui2ImageCache.shared.image(for: $0) } != nil
    }

    func testOnlyTheShownPagesStay() async {
        let a = summary("a"), b = summary("b"), c = summary("c"), images = LessonPageImages()
        var landed = 0
        _ = await ActivityThumbnail.seed([a], media: [:])
        await images.show([a, b], media: [:], catalogue: .builtIn, onLanded: { landed += 1 })
        XCTAssertEqual([cached(a), cached(b), cached(c)], [true, true, false])
        XCTAssertEqual(landed, 2)
        await images.show([b, c], media: [:], catalogue: .builtIn, onLanded: { landed += 1 })
        XCTAssertEqual([cached(a), cached(b), cached(c)], [false, true, true])
        XCTAssertEqual(landed, 3)
        images.clear()
        XCTAssertEqual([cached(a), cached(b), cached(c)], [false, false, false])
        XCTAssertNotNil(Ui2ImageCache.shared.image(for: URL(string: ActivityThumbnail.key(in: .builtIn, for: a))!))
    }

    func testAPageDrawnAfterClosingIsDropped() async {
        let a = summary("late"), images = LessonPageImages()
        await images.show([a], media: [:], catalogue: .builtIn, seed: { activity in
            let landed = await ActivityThumbnail.seed([activity], media: [:], width: ActivityThumbnail.pageWidth)
            images.clear()
            return landed
        }, onLanded: { XCTFail("landed after closing") })
        XCTAssertFalse(cached(a))
    }

    /// Important 2: a seed that never suspends must not draw every page in one main-actor block.
    func testPagesDrawOneAtATimeWithTheMainActorFreeBetween() async {
        let a = summary("y1"), b = summary("y2"), c = summary("y3"), images = LessonPageImages()
        var ranBetween = [Bool]()
        var otherWork = false
        let other = Task { @MainActor in otherWork = true }
        await images.show([a, b, c], media: [:], catalogue: .builtIn, seed: { _ in
            ranBetween.append(otherWork)
            otherWork = false
            Task { @MainActor in otherWork = true }
            return false
        }, onLanded: {})
        await other.value
        XCTAssertEqual(ranBetween, [true, true, true], "other main-actor work runs before every page")
    }

    /// A cancelled show draws no further page, and what it drew is not left out of `wanted`.
    func testCancellingStopsTheRemainingPages() async {
        let a = summary("c1"), b = summary("c2"), c = summary("c3"), images = LessonPageImages()
        var drawn = [String]()
        var task: Task<Void, Never>?
        task = Task { @MainActor in
            await images.show([a, b, c], media: [:], catalogue: .builtIn, seed: { activity in
                drawn.append(activity.id)
                task?.cancel()
                return false
            }, onLanded: {})
        }
        await task?.value
        XCTAssertEqual(drawn, [a.id])
    }
}
