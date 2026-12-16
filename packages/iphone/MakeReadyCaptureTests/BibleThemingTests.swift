import XCTest
@testable import MakeReady

/// bible-themes D5–D12: applying a Bible theme, Blank slate and the verse-count re-tier write into the document.
final class BibleThemingTests: XCTestCase {
    // MARK: Fixtures

    /// A flow page: a citation and a scripture block (`citationFirst` orders them), John 3:1–`verses` as one passage.
    private func bibleDoc(verses: Int, citationFirst: Bool) -> ActivityDocument {
        let citation: JSONValue = .object([
            "id": .string("c1"), "kind": .string("text"), "role": .string("citation"), "text": .string("John 3"),
            "font": .string("classic"), "weight": .number(400), "size": .number(22), "color": .string("#112233"),
            "alignment": .string("left")])
        let scripture: JSONValue = .object([
            "id": .string("s1"), "kind": .string("scripture"), "text": .string("For God so loved the world"),
            "font": .string("classic"), "weight": .number(400), "size": .number(22), "lineHeight": .number(1.4),
            "color": .string("#445566"), "alignment": .string("left"), "startNumber": .number(1),
            "verseNumbers": .string("gutter"),
            "reference": Self.reference(to: verses)])
        return ActivityDocument(raw: .object([
            "schemaVersion": .number(1), "kind": .string("bible"),
            "background": .object(["color": .string("#FFFFFF")]),
            "content": .object([
                "type": .string("flow"), "verticalAlignment": .string("center"), "padding": .number(20),
                "blocks": .array(citationFirst ? [citation, scripture] : [scripture, citation]),
                "passages": .array([Self.passage(to: verses)])]),
            "actions": .array([]),
            "fallback": .object(["title": .string("John 3"), "body": .string("body")])]))
    }

    private static func reference(to verse: Int) -> JSONValue {
        .object([
            "start": .object(["book": .number(43), "chapter": .number(3), "verse": .number(1)]),
            "end": .object(["book": .number(43), "chapter": .number(3), "verse": .number(Double(verse))]),
            "translation": .string("ESV")])
    }

    private static func passage(to verse: Int) -> JSONValue {
        .object(["bookNumber": .number(43), "chapterStart": .number(3), "verseStart": .number(1),
                 "chapterEnd": .number(3), "verseEnd": .number(Double(verse)), "translation": .string("ESV")])
    }

    private func themeId(_ doc: ActivityDocument) -> String? { doc.themeId }

    private func scripture(_ doc: ActivityDocument) -> FlowBlock { doc.flow!.blocks.first { $0.kind == .scripture }! }

    /// The same page showing John 3:1–`verses`, as the passage picker would leave it.
    private func withPassage(_ doc: ActivityDocument, verses: Int) -> ActivityDocument {
        let index = scripture(doc).rawIndex
        return doc.updating { raw in
            raw[path: ["content", "blocks", .index(index), "reference"]] = Self.reference(to: verses)
            raw[path: ["content", "passages", .index(0)]] = Self.passage(to: verses)
        }
    }

    private func withScriptureSize(_ doc: ActivityDocument, _ size: Double) -> ActivityDocument {
        let index = scripture(doc).rawIndex
        return doc.updating { $0[path: ["content", "blocks", .index(index), "size"]] = .number(size) }
    }

    private func withThemeId(_ doc: ActivityDocument, _ id: String) -> ActivityDocument {
        doc.updating { $0[path: ["theme", "id"]] = .string(id) }
    }

    // MARK: Tests

    func testApplyWritesSavedStylesAndCitationOrder() {
        let doc = BibleTheming.apply(BibleThemeCatalog.theme(id: "redletter")!, to: bibleDoc(verses: 3, citationFirst: true), in: .builtIn)
        let flow = doc.flow!
        XCTAssertEqual(flow.blocks.map(\.kind.rawValue), ["scripture", "text"])   // cite bottom
        XCTAssertEqual(flow.blocks[0].size, 20); XCTAssertEqual(flow.blocks[0].color, "#1B1A17"); XCTAssertEqual(flow.blocks[0].font, "serif")
        XCTAssertEqual(flow.blocks[1].color, "#B91C1C"); XCTAssertEqual(flow.blocks[1].size, 13)
        XCTAssertEqual(themeId(doc), "redletter")
        let top = BibleTheming.apply(BibleThemeCatalog.theme(id: "psalter")!, to: doc, in: .builtIn).flow!
        XCTAssertEqual(top.blocks.map(\.kind.rawValue), ["text", "scripture"])
    }

    func testBlankSlateRestoresDefaultsAndClearsTheme() {
        let themed = BibleTheming.apply(BibleThemeCatalog.theme(id: "chapel")!, to: bibleDoc(verses: 1, citationFirst: true), in: .builtIn)
        let blank = BibleTheming.apply(BibleThemeCatalog.theme(id: "blank")!, to: themed, in: .builtIn)
        let flow = blank.flow!
        XCTAssertNil(themeId(blank))
        XCTAssertEqual(flow.blocks.map(\.kind.rawValue), ["scripture", "text"])
        XCTAssertEqual(flow.blocks[0].font, "serif"); XCTAssertEqual(flow.blocks[0].size, 18); XCTAssertEqual(flow.blocks[0].color, "#111111")
        XCTAssertEqual(flow.blocks[1].font, "sans"); XCTAssertEqual(flow.blocks[1].size, 14); XCTAssertEqual(flow.blocks[1].weight, 700)
        XCTAssertEqual(flow.padding, 32); XCTAssertEqual(flow.verticalAlignment.rawValue, "top")
    }

    func testBlankSlateResetsLineHeightToTheThemes() {
        let themed = BibleTheming.apply(BibleThemeCatalog.theme(id: "chapel")!, to: bibleDoc(verses: 3, citationFirst: true), in: .builtIn)
        let blank = BibleTheming.apply(BibleThemeCatalog.theme(id: "blank")!, to: themed, in: .builtIn)
        XCTAssertEqual(scripture(blank).lineHeight, 1.35)
    }

    func testShortTierStoresNoQuotesNoItalicsHiddenNumbers() {
        let source = bibleDoc(verses: 1, citationFirst: true)
        let doc = BibleTheming.apply(BibleThemeCatalog.theme(id: "chapel")!, to: source, in: .builtIn)
        let s = doc.flow!.blocks.first { $0.kind == .scripture }!
        XCTAssertEqual(s.text, source.flow!.blocks.first { $0.kind == .scripture }!.text)
        XCTAssertEqual(s.verseNumbers, .hidden); XCTAssertTrue(s.marks.isEmpty)
        XCTAssertEqual(BibleTheming.apply(BibleThemeCatalog.theme(id: "chapel")!, to: doc, in: .builtIn), doc)
    }

    func testRetierFollowsPassageButKeepsSizeOverride() {
        let one = BibleTheming.apply(BibleThemeCatalog.theme(id: "psalter")!, to: bibleDoc(verses: 1, citationFirst: true), in: .builtIn)
        let three = BibleTheming.retier(withPassage(one, verses: 3), from: one, in: .builtIn)
        XCTAssertEqual(scripture(three).size, 21); XCTAssertEqual(scripture(three).verseNumbers, .gutter)
        let overridden = withScriptureSize(three, 24)
        let fourteen = BibleTheming.retier(withPassage(overridden, verses: 14), from: overridden, in: .builtIn)
        XCTAssertEqual(scripture(fourteen).size, 24)
        XCTAssertEqual(fourteen.flow!.verticalAlignment.rawValue, "top")
    }

    func testUnknownIdIsLeftAlone() {
        let doc = withThemeId(bibleDoc(verses: 2, citationFirst: true), "future-theme")
        XCTAssertNil(BibleTheming.theme(of: doc, in: .builtIn))
        let moved = withPassage(doc, verses: 9)
        XCTAssertEqual(BibleTheming.retier(moved, from: doc, in: .builtIn), moved)
    }

    func testRetierKeepsALeadersAlignment() {
        let one = BibleTheming.apply(BibleThemeCatalog.theme(id: "psalter")!, to: bibleDoc(verses: 1, citationFirst: true), in: .builtIn)
        let index = scripture(one).rawIndex
        let aligned = one.updating { $0[path: ["content", "blocks", .index(index), "alignment"]] = .string("right") }
        let moved = BibleTheming.retier(withPassage(aligned, verses: 14), from: aligned, in: .builtIn)
        XCTAssertEqual(scripture(moved).alignment, "right")
    }

    /// Final review 1: the server's envelope requires `background.image.focal`, so a photo and a tint theme's starter
    /// carries the centre, as a picked image does.
    func testPhotoAndTintThemesWriteTheStarterWithAFocalPoint() {
        let stock = ["milkyway", "ridge"].map {
            StockPhoto(id: $0, mediaId: "m-\($0)", url: "https://x/\($0)", thumbnailUrl: nil, width: nil, height: nil)
        }
        for (id, mediaId) in [("nightpsalm", "m-milkyway"), ("tintviolet", "m-ridge")] {
            let doc = BibleTheming.apply(BibleThemeCatalog.theme(id: id)!, to: bibleDoc(verses: 3, citationFirst: true), stock: stock, in: .builtIn)
            XCTAssertEqual(doc.raw[path: ["background", "image", "mediaId"]], .string(mediaId), id)
            XCTAssertEqual(doc.raw[path: ["background", "image", "focal"]], .object(["x": .number(0.5), "y": .number(0.5)]), id)
        }
    }

    /// agent walk round 1: the server takes only 400/500/700 (activity-document.ts `fontWeight`), so a 600 theme
    /// (Indigo, Violet) must store a snapped weight or the save fails.
    func testEveryThemeStoresAWeightTheServerAccepts() {
        for theme in BibleThemeCatalog.all {
            let doc = BibleTheming.apply(theme, to: bibleDoc(verses: 3, citationFirst: true), in: .builtIn)
            for block in doc.flow!.blocks where block.kind != .spacer {
                XCTAssertTrue([400, 500, 700].contains(block.weight), "\(theme.id): \(block.weight)")
            }
        }
        let violet = BibleTheming.apply(BibleThemeCatalog.theme(id: "tintviolet")!, to: bibleDoc(verses: 3, citationFirst: true), in: .builtIn)
        XCTAssertEqual(scripture(violet).weight, 700)
    }

    func testEveryCatalogueGradientParses() {
        for theme in BibleThemeCatalog.all {
            if case .gradient(let css) = theme.background {
                XCTAssertNotNil(BibleTheming.blobGradient(fromLinear: css), theme.id)
            }
        }
    }
}
