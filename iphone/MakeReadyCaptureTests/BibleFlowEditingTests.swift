import XCTest
@testable import MakeReady

final class BibleFlowEditingTests: XCTestCase {
    // MARK: Fixtures

    private static let ref16to17: JSONValue = .object([
        "start": .object(["book": .number(43), "chapter": .number(3), "verse": .number(16)]),
        "end": .object(["book": .number(43), "chapter": .number(3), "verse": .number(17)]),
        "translation": .string("ESV")
    ])

    private static func passageJSON(chapter: Double = 3, from: Double, to: Double) -> JSONValue {
        .object(["bookNumber": .number(43), "chapterStart": .number(chapter), "verseStart": .number(from),
                 "chapterEnd": .number(chapter), "verseEnd": .number(to), "translation": .string("ESV")])
    }

    private static func envelope(color: String = "#FFFFFF", blocks: [JSONValue], passages: [JSONValue],
                                 title: String = "John 3:16-17") -> ActivityDocument {
        ActivityDocument(raw: .object([
            "schemaVersion": .number(1), "kind": .string("bible"), "docFuture": .string("kept"),
            "background": .object(["color": .string(color)]),
            "content": .object(["type": .string("flow"), "verticalAlignment": .string("top"), "padding": .number(32),
                                "blocks": .array(blocks), "passages": .array(passages)]),
            "actions": .array([]),
            "fallback": .object(["title": .string(title), "body": .string("body")])
        ]))
    }

    /// citation `c1`, scripture `s1` (John 3:16-17), a block kind this build cannot show `q1`, spacer `g1`.
    private let page = BibleFlowEditingTests.envelope(
        blocks: [
            .object(["id": .string("c1"), "kind": .string("text"), "role": .string("citation"), "text": .string("John 3:16-17"),
                     "font": .string("classic"), "weight": .number(400), "size": .number(18), "color": .string("#112233"),
                     "alignment": .string("left"), "glow": .string("soft")]),
            .object(["id": .string("s1"), "kind": .string("scripture"), "text": .string("For God so loved\nthe world"),
                     "font": .string("classic"), "weight": .number(400), "size": .number(22), "lineHeight": .number(1.4),
                     "color": .string("#445566"), "alignment": .string("left"), "startNumber": .number(16),
                     "verseNumbers": .string("gutter"), "reference": BibleFlowEditingTests.ref16to17]),
            .object(["id": .string("q1"), "kind": .string("quote"), "text": .string("From a newer build")]),
            .object(["id": .string("g1"), "kind": .string("spacer"), "height": .number(48)])
        ],
        passages: [BibleFlowEditingTests.passageJSON(from: 16, to: 17)])

    private func emptyPage(color: String) -> ActivityDocument {
        Self.envelope(color: color, blocks: [], passages: [])
    }

    /// `blocks` blocks of which `scripture` are scripture blocks, each with its own passage; the rest are spacers.
    private func pageOf(blocks: Int, scripture: Int) -> ActivityDocument {
        let items: [JSONValue] = (0..<blocks).map { index in
            guard index < scripture else {
                return .object(["id": .string("g\(index)"), "kind": .string("spacer"), "height": .number(48)])
            }
            let verse = Double(index + 1)
            return .object(["id": .string("s\(index)"), "kind": .string("scripture"), "text": .string("v"),
                            "font": .string("classic"), "weight": .number(400), "size": .number(20), "color": .string("#000000"),
                            "alignment": .string("left"), "startNumber": .number(verse),
                            "reference": .object(["start": .object(["book": .number(43), "chapter": .number(3), "verse": .number(verse)]),
                                                  "end": .object(["book": .number(43), "chapter": .number(3), "verse": .number(verse)]),
                                                  "translation": .string("ESV")])])
        }
        return Self.envelope(blocks: items, passages: (0..<scripture).map { Self.passageJSON(from: Double($0 + 1), to: Double($0 + 1)) })
    }

    private func ids(_ document: ActivityDocument) -> [String] {
        guard case .array(let items)? = document.raw[path: ["content", "blocks"]] else { return [] }
        return items.compactMap { item in
            if case .string(let id)? = item[path: ["id"]] { return id }
            return nil
        }
    }

    private func pick(_ verse: Int, _ text: String, chapter: Int = 1, book: Int = 43, name: String = "John") -> BiblePick {
        BiblePick(passage: BiblePassage(bookNumber: book, chapterStart: chapter, verseStart: verse, chapterEnd: chapter,
                                        verseEnd: verse, startOffset: nil, endOffset: nil, translation: "ESV"),
                  verses: [BibleVerse(verse: verse, text: text)], bookName: name)
    }

    private var john1v3: BiblePick { pick(3, "All things were made by him.") }
    private var john3v18: BiblePick { pick(18, "Whoever believes in him is not condemned.", chapter: 3) }
    private var two: ActivityDocument { BibleFlowEditing.addVerse(john1v3, in: page) }

    // MARK: Tests

    func testInsertAndMoveStepOverBlocksThisBuildCannotShow() {
        let first = BibleFlowEditing.insertText(atGap: 0, in: page)
        XCTAssertEqual(ids(first.document).first, first.id)
        let last = BibleFlowEditing.insertText(atGap: 3, in: page)
        XCTAssertEqual(ids(last.document).last, last.id)
        XCTAssertEqual(ids(BibleFlowEditing.move("g1", by: -1, in: page)), ["c1", "g1", "q1", "s1"])
        XCTAssertEqual(BibleFlowEditing.move("c1", by: -1, in: page), page)
        XCTAssertEqual(BibleFlowEditing.move("g1", by: 1, in: page), page)
    }

    func testANewTextBlockMatchesThePage() {
        let added = BibleFlowEditing.appendText(in: page)
        let block = added.document.flow!.blocks.last!
        XCTAssertEqual([block.font, block.alignment, block.color, block.role], ["sans", "left", page.flow!.blocks[1].color, "body"])
        XCTAssertEqual([Double(block.weight), block.size], [400, 18])
        XCTAssertEqual(BibleFlowEditing.appendText(in: emptyPage(color: "#101010")).document.flow!.blocks[0].color, "#FFFFFF")
        XCTAssertEqual(BibleFlowEditing.appendSpacer(in: page).document.flow!.blocks.last!.height, 48)
    }

    func testAddVerseAppendsACitationAndItsScripture() {
        let doc = BibleFlowEditing.addVerse(john1v3, in: page)
        let added = Array(doc.flow!.blocks.suffix(2)), old = page.flow!.blocks
        XCTAssertEqual(added.map(\.text), ["John 1:3", "All things were made by him."])
        XCTAssertEqual(added.map(\.size), [old[0].size, old[1].size])
        XCTAssertEqual(added[1].verseNumbers, .hidden)
        XCTAssertEqual(added[1].startNumber, 3)
        XCTAssertEqual(doc.passages.count, 2)
        XCTAssertEqual(doc.flow!.passageIndex(ofBlock: added[1].id), 1)
    }

    func testBlockEditsPatchOnlyTheirOwnKeys() {
        XCTAssertEqual(BibleFlowEditing.apply(.text("changed"), toBlock: "s1", in: page), page)
        let edited = BibleFlowEditing.apply(.alignment("center"), toBlock: "c1", in: page)
        XCTAssertEqual(edited.flow!.blocks[0].alignment, "center")
        XCTAssertEqual(edited.raw[path: ["content", "blocks", .index(0), "glow"]], .string("soft"))
        XCTAssertEqual(BibleFlowEditing.apply(.spacerHeight(400), toBlock: "g1", in: page).flow!.blocks[2].height, 240)
        XCTAssertEqual(BibleFlowEditing.setPadding(4, in: page).flow!.padding, 16)
    }

    func testRemoveAndReplaceActOnOnePassage() {
        let highlight = TextObject.Highlight(id: "h1", start: 0, end: 7, noteMarkdown: nil)
        let removed = BibleFlowEditing.remove("s1", in: two)
        XCTAssertEqual(removed.passages.map(\.chapterStart), [1])
        XCTAssertEqual(removed.flow!.blocks[0].id, "c1")
        let changed = BibleFlowEditing.replacePassage(ofBlock: "s1", with: john3v18, highlights: [], in: two)
        XCTAssertEqual(changed.flow!.blocks[0].text, "John 3:18")
        XCTAssertEqual(changed.passages.map(\.verseStart), [18, 3])
        let swapped = BibleFlowEditing.replacePassage(ofBlock: "s1", with: john3v18, highlights: [highlight], in: two)
        let scripture = swapped.flow!.blocks[1]
        XCTAssertEqual(scripture.text, "Whoever believes in him is not condemned.")
        XCTAssertEqual(scripture.startNumber, 18)
        XCTAssertEqual(scripture.reference?.start.verse, 18)
        XCTAssertEqual(scripture.highlights, [highlight])
        XCTAssertEqual(changed.flow!.blocks[1].highlights, [])
        let own = BibleFlowEditing.apply(.text("My heading"), toBlock: "c1", in: two)
        XCTAssertEqual(BibleFlowEditing.replacePassage(ofBlock: "s1", with: john3v18, highlights: [], in: own).flow!.blocks[0].text, "My heading")
    }

    func testTheLimitsCloseTheAddControls() {
        func can(_ b: Int, _ s: Int) -> [Bool] { let l = BibleFlowEditing.limits(of: pageOf(blocks: b, scripture: s)); return [l.canAddBlock, l.canAddVerse] }
        XCTAssertEqual(can(38, 1), [true, true])
        XCTAssertEqual(can(39, 1), [true, false])
        XCTAssertEqual(can(40, 1), [false, false])
        XCTAssertEqual(can(20, 10), [true, false])
    }

    func testTheTitleFollowsTheFirstPassageUntilTheLeaderTypesOne() {
        let changed = BibleFlowEditing.replacePassage(ofBlock: "s1", with: john3v18, highlights: [], in: page)
        let followed = BibleFlowEditing.followingTitle(from: page, to: changed, title: "John 3:16-17")
        XCTAssertEqual(followed.title, "John 3:18")
        XCTAssertEqual(followed.document.raw[path: ["fallback", "title"]], .string("John 3:18"))
        XCTAssertNil(BibleFlowEditing.followingTitle(from: page, to: changed, title: "Grace").title)
        XCTAssertNil(BibleFlowEditing.followingTitle(from: page, to: BibleFlowEditing.remove("s1", in: page), title: "John 3:16-17").title)
    }

    func testATitleThatReadsAsAReferenceFollowsOntoAPageThatHadNoPassage() {
        let bare = BibleFlowEditing.remove("s1", in: page)
        let added = BibleFlowEditing.replacePassage(ofBlock: "s1", with: john3v18, highlights: [], in: page)
        let followed = BibleFlowEditing.followingTitle(from: bare, to: added, title: "John 3:16-17")
        XCTAssertEqual(followed.title, "John 3:18")
        for kept in ["Reading", "Grace", "John", "Meeting 3:16"] {
            XCTAssertNil(BibleFlowEditing.followingTitle(from: bare, to: added, title: kept).title, kept)
        }
    }

    func testWhatReadsAsAReference() {
        for yes in ["John 3:16", "John 3:16a", "1 John 3:16-18", "Song of Solomon 2:1", "John 3:16b-18a",
                    "John 3:16 \u{2013} 4:2", "Acts 28:30 \u{2013} Romans 1:2"] {
            XCTAssertTrue(BibleFlowEditing.readsAsReference(yes), yes)
        }
        for no in ["Reading", "Grace", "John", "John 3", "Meeting 3:16", "3:16", "John 3:16 extra", ""] {
            XCTAssertFalse(BibleFlowEditing.readsAsReference(no), no)
        }
    }

    func testANewPageIsACitationOverItsScripture() {
        let doc = BibleScripture.document(for: BibleScriptureTests.pick16to17, background: nil), flow = doc.flow!
        XCTAssertEqual(flow.blocks.map(\.kind), [.text, .scripture])
        XCTAssertEqual([flow.blocks[0].role, flow.blocks[0].text], ["citation", "John 3:16-17"])
        XCTAssertEqual(flow.blocks.map(\.size), [18, 22])
        XCTAssertEqual(flow.blocks.map(\.font), ["classic", "classic"])
        XCTAssertEqual(flow.blocks[1].verseNumbers, .gutter)
        XCTAssertEqual([flow.padding, Double(doc.passages.count)], [32, 1])
        XCTAssertEqual(flow.verticalAlignment, .top)
        XCTAssertEqual(doc.background.color, "#FFFFFF")
    }

    // MARK: Beyond the brief's assertions — raw positions (Task 7)

    func testAPassageThisBuildCannotReadKeepsItsPlaceWhenAnotherIsEdited() {
        let broken: JSONValue = .object(["bookNumber": .string("John")])
        let doc = Self.envelope(blocks: [page.raw[path: ["content", "blocks", .index(1)]]!],
                                passages: [broken, Self.passageJSON(from: 16, to: 17)])
        let changed = BibleFlowEditing.replacePassage(ofBlock: "s1", with: john3v18, highlights: [], in: doc)
        XCTAssertEqual(changed.raw[path: ["content", "passages", .index(0)]], broken)
        XCTAssertEqual(changed.passages.map(\.verseStart), [18])
        let removed = BibleFlowEditing.remove("s1", in: doc)
        XCTAssertEqual(removed.raw[path: ["content", "passages"]], .array([broken]))
    }
}
