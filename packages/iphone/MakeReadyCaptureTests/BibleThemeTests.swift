import XCTest
@testable import MakeReady

/// The two raw-JSON flow pages the tier tests count verses on (bible-themes D8).
private enum BibleThemeFixture {
    case twoPassages(verses: [(Int, Int)])
    case unpairedScripture

    var json: String {
        switch self {
        case .twoPassages(let verses):
            let blocks = verses.indices.map { index in
                let (start, end) = verses[index]
                return ##"{"id":"s\##(index)","kind":"scripture","text":"verse","font":"serif","weight":400,"size":18,"color":"#111111","alignment":"left","reference":{"start":{"book":19,"chapter":23,"verse":\##(start)},"end":{"book":19,"chapter":23,"verse":\##(end)},"translation":"ESV"}}"##
            }
            let passages = verses.map { start, end in
                ##"{"bookNumber":19,"chapterStart":23,"verseStart":\##(start),"chapterEnd":23,"verseEnd":\##(end),"translation":"ESV"}"##
            }
            return ##"{"type":"flow","verticalAlignment":"top","padding":32,"blocks":[\##(blocks.joined(separator: ","))],"passages":[\##(passages.joined(separator: ","))]}"##
        case .unpairedScripture:
            return ##"{"type":"flow","verticalAlignment":"top","padding":32,"blocks":[{"id":"s0","kind":"scripture","text":"verse","font":"serif","weight":400,"size":18,"color":"#111111","alignment":"left"}],"passages":[]}"##
        }
    }
}

private extension FlowContent {
    init(fixture: BibleThemeFixture) {
        let value = try! JSONDecoder().decode(JSONValue.self, from: Data(fixture.json.utf8)) // swiftlint:disable:this force_try
        self = FlowContent(json: value)!
    }
}

final class BibleThemeTests: XCTestCase {
    func testCatalogueHasTheTwentyFiveIdsInOrder() {
        XCTAssertEqual(BibleThemeCatalog.all.map(\.id), ["blank", "parchment", "psalter", "redletter", "chapel", "lamp", "stone", "indigo", "monostudy", "highlighter", "blueprint", "editorial", "ember", "sky", "scroll", "nightpsalm", "stillwaters", "hillside", "summitpanel", "tintviolet", "tintteal", "tintwine", "tintforest", "morning", "minimal"])
        XCTAssertNil(BibleThemeCatalog.theme(id: "unknown-theme"))
        let p = BibleThemeCatalog.theme(id: "psalter")!
        XCTAssertEqual(p.sizes, [32, 21, 17]); XCTAssertEqual(p.verse, .margin); XCTAssertEqual(p.cite, .top); XCTAssertEqual(p.accent, "#8A6D3B")
    }

    func testTierBoundaries() {
        XCTAssertEqual([1, 2, 5, 6, 8, 9, 40].map(BibleTier.of(verseCount:)), [.short, .medium, .medium, .long, .long, .passage, .passage])
    }

    func testPassageTierIsLongMinusOneFloor14() {
        XCTAssertEqual(BibleTier.resolve(BibleThemeCatalog.theme(id: "psalter")!, tier: .passage).scriptureSize, 16)
        XCTAssertEqual(BibleTier.resolve(BibleThemeCatalog.theme(id: "monostudy")!, tier: .passage).scriptureSize, 14)
        XCTAssertEqual(BibleTier.resolve(BibleThemeCatalog.theme(id: "hillside")!, tier: .passage).scriptureSize, 14)
        let r = BibleTier.resolve(BibleThemeCatalog.theme(id: "psalter")!, tier: .passage)
        XCTAssertEqual(r.verticalAlignment, "top"); XCTAssertTrue(BibleTier.style(BibleThemeCatalog.theme(id: "psalter")!, tier: .passage).scrolls)
        XCTAssertFalse(BibleTier.style(BibleThemeCatalog.theme(id: "psalter")!, tier: .long).scrolls)
    }

    func testVerseCountSumsEveryPassage() {
        let flow = FlowContent(fixture: .twoPassages(verses: [(1, 4), (5, 8)]))
        XCTAssertEqual(BibleTier.verseCount(in: flow), 8)
        XCTAssertEqual(BibleTier.of(verseCount: BibleTier.verseCount(in: flow)), .long)
        XCTAssertEqual(BibleTier.verseCount(in: FlowContent(fixture: .unpairedScripture)), 1)
    }

    func testStoredVerseNumbersMapping() {
        func stored(_ id: String, _ tier: BibleTier) -> VerseNumbers { BibleTier.resolve(BibleThemeCatalog.theme(id: id)!, tier: tier).storedVerseNumbers }
        XCTAssertEqual(stored("redletter", .medium), .inline)   // super
        XCTAssertEqual(stored("psalter", .medium), .gutter)     // margin
        XCTAssertEqual(stored("minimal", .medium), .hidden)     // none
        XCTAssertEqual(stored("parchment", .medium), .inline)   // lines
        XCTAssertEqual(stored("highlighter", .medium), .inline) // pill
        XCTAssertEqual(stored("psalter", .short), .hidden)
    }

    func testShortTierQuotesAndResolvedValues() {
        let lamp = BibleThemeCatalog.theme(id: "lamp")!
        XCTAssertTrue(BibleTier.style(lamp, tier: .short).quoteMarks)
        XCTAssertEqual(BibleTier.style(lamp, tier: .short).verseStyle, .none)
        XCTAssertFalse(BibleTier.style(lamp, tier: .medium).quoteMarks)
        XCTAssertFalse(BibleTier.style(BibleThemeCatalog.theme(id: "blank")!, tier: .short).quoteMarks)
        let r = BibleTier.resolve(lamp, tier: .short)
        XCTAssertEqual(r.scriptureSize, 30); XCTAssertEqual(r.lineHeight, 1.18); XCTAssertEqual(r.verticalAlignment, "center"); XCTAssertEqual(r.citationSize, 13)
        XCTAssertEqual(BibleTier.resolve(BibleThemeCatalog.theme(id: "monostudy")!, tier: .long).padding, 44)
        XCTAssertEqual(BibleTier.resolve(BibleThemeCatalog.theme(id: "blank")!, tier: .medium).padding, 32)
        XCTAssertEqual(BibleTier.resolve(BibleThemeCatalog.theme(id: "blank")!, tier: .medium).citationSize, 14)
        XCTAssertEqual(BibleTier.style(BibleThemeCatalog.theme(id: "sky")!, tier: .medium).badgeInk, "#DCECF7")
        XCTAssertEqual(BibleTier.style(BibleThemeCatalog.theme(id: "highlighter")!, tier: .medium).badgeInk, "#16181D")
    }

    func testPaddingIsClampedToSixteenThroughSixtyFour() {
        func padded(_ pad: Double) -> Double {
            let theme = BibleTheme(
                id: "padtest", name: "Pad test", family: "Solid", background: .solid("#FFFFFF"), ink: "#111111",
                accent: "#111111", font: "serif", sizes: [18, 18, 18], verse: .plain, cite: .bottom, pad: pad)
            return BibleTier.resolve(theme, tier: .medium).padding
        }
        XCTAssertEqual(padded(100), 64)
        XCTAssertEqual(padded(4), 16)
        XCTAssertEqual(padded(40), 40)
    }

    /// Final review 6 (D1): the proof's `zoneStyle()` × 440/393 — Scroll's band zone starts below the band (ledger ruling:
    /// 190 + 22, not 160), Summit panel's inside its split, Chapel's frame insets every side; Blank slate has none.
    func testZoneFollowsTheProofsZoneStyle() {
        func assertZone(_ id: String, top: CGFloat, bottom: CGFloat, left: CGFloat, right: CGFloat, line: UInt = #line) {
            guard let zone = BibleTier.style(BibleThemeCatalog.theme(id: id)!, tier: .medium).zone else {
                return XCTFail("\(id) has no zone", line: line)
            }
            XCTAssertEqual(zone.top, FlowThemeStyle.wu(top), accuracy: 0.001, id, line: line)
            XCTAssertEqual(zone.bottom, FlowThemeStyle.wu(bottom), accuracy: 0.001, id, line: line)
            XCTAssertEqual(zone.left, FlowThemeStyle.wu(left), accuracy: 0.001, id, line: line)
            XCTAssertEqual(zone.right, FlowThemeStyle.wu(right), accuracy: 0.001, id, line: line)
        }
        assertZone("scroll", top: 212, bottom: 112, left: 28, right: 28)
        assertZone("summitpanel", top: 852 * 0.42 + 30, bottom: 112, left: 28, right: 28)
        assertZone("chapel", top: 126, bottom: 126, left: 40, right: 40)
        assertZone("psalter", top: 140, bottom: 112, left: 28, right: 28)
        assertZone("tintforest", top: 160, bottom: 112, left: 28, right: 28)
        assertZone("monostudy", top: 118, bottom: 112, left: 44, right: 28)
        XCTAssertNil(BibleTier.style(BibleThemeCatalog.theme(id: "blank")!, tier: .medium).zone)
    }

    func testBlankSlateShortTierKeepsVerseNumbersInline() {
        let blank = BibleThemeCatalog.theme(id: "blank")!
        XCTAssertEqual(BibleTier.resolve(blank, tier: .short).storedVerseNumbers, .inline)
        XCTAssertEqual(BibleTier.style(blank, tier: .short).verseStyle, .plain)
    }
}
