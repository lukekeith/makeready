import Foundation

/// activity-preview-edit: every change a leader can make to a flow Bible page, document in, document out — no view,
/// no network. A block is addressed by id in the raw `content.blocks` array and only its own keys are written, so
/// unknown keys, unknown block kinds and unknown content keys survive (D24). A gap index counts the blocks this build
/// shows (`FlowContent.blocks`), not the raw array (D11).
enum BibleFlowEditing {
    /// D20's bounds on a page.
    static let maxBlocks = 40
    static let maxScriptureBlocks = 10
    static let maxPassages = 40

    /// D9 / D10.
    private static let paddingRange = 16.0...64.0
    private static let spacerRange = 8.0...240.0
    private static let scriptureLineHeightRange = 1.0...2.0
    private static let spacerHeight = 48.0

    /// D22's style for a block added without a passage.
    private static let newTextFont = "sans"
    private static let newTextSize = 18.0

    // MARK: Edit one block (D8, D9)

    /// One change to one block's own keys.
    enum BlockEdit {
        case text(String)
        case font(String)
        case weight(Int)
        case size(Double)
        case lineHeight(Double)
        case color(String)
        case alignment(String)
        case verseNumbers(VerseNumbers)
        case spacerHeight(Double)
        case highlights([TextObject.Highlight])
    }

    /// `document` with `edit` written to block `id`. An edit the block's kind does not take changes nothing — in
    /// particular `.text` never reaches a scripture's words (D8).
    static func apply(_ edit: BlockEdit, toBlock id: String, in document: ActivityDocument) -> ActivityDocument {
        guard let block = block(id, in: document) else { return document }
        let patch: (key: String, value: JSONValue)
        switch edit {
        case .spacerHeight(let height):
            guard block.kind == .spacer else { return document }
            patch = ("height", .number(min(max(height, spacerRange.lowerBound), spacerRange.upperBound)))
        case .verseNumbers(let numbers):
            guard block.kind == .scripture else { return document }
            patch = ("verseNumbers", .string(numbers.rawValue))
        case .text(let text):
            guard block.kind == .text else { return document }
            patch = ("text", .string(text))
        case .font(let face):
            guard block.kind != .spacer else { return document }
            patch = ("font", .string(face))
        case .weight(let weight):
            guard block.kind != .spacer else { return document }
            patch = ("weight", .number(Double(weight)))
        case .size(let size):
            guard block.kind != .spacer else { return document }
            patch = ("size", .number(size))
        case .lineHeight(let lineHeight):
            guard block.kind != .spacer else { return document }
            let value = block.kind == .scripture
                ? min(max(lineHeight, scriptureLineHeightRange.lowerBound), scriptureLineHeightRange.upperBound) : lineHeight
            patch = ("lineHeight", .number(value))
        case .color(let color):
            guard block.kind != .spacer else { return document }
            patch = ("color", .string(color))
        case .alignment(let alignment):
            guard block.kind != .spacer else { return document }
            patch = ("alignment", .string(alignment))
        case .highlights(let highlights):
            guard block.kind != .spacer, let json = json(highlights) else { return document }
            patch = ("highlights", json)
        }
        var blocks = rawBlocks(document)
        blocks[block.rawIndex] = patched(blocks[block.rawIndex], [(patch.key, patch.value)])
        return setting(blocks: blocks, in: document)
    }

    /// `document` with block `id`'s highlights exactly as `original` stores them, fields this build does not know and an
    /// absent key included.
    static func restoringHighlights(ofBlock id: String, from original: ActivityDocument, in document: ActivityDocument) -> ActivityDocument {
        guard let source = block(id, in: original), let target = block(id, in: document) else { return document }
        var blocks = rawBlocks(document)
        blocks[target.rawIndex] = patched(blocks[target.rawIndex],
                                          [("highlights", rawBlocks(original)[source.rawIndex][path: ["highlights"]])])
        return setting(blocks: blocks, in: document)
    }

    // MARK: Add, move, remove (D11, D12, D25, D33)

    /// A new empty text block at gap `gap` (0 = before the first shown block, the last gap = the array's end), and its id.
    static func insertText(atGap gap: Int, in document: ActivityDocument) -> (document: ActivityDocument, id: String) {
        guard let flow = document.flow else { return (document, "") }
        let shown = flow.blocks
        let position = min(max(gap, 0), shown.count)
        let rawIndex = position < shown.count ? shown[position].rawIndex : rawBlocks(document).count
        return inserting(newTextBlock(in: document, flow: flow), atRawIndex: rawIndex, in: document)
    }

    /// A new empty text block at the end of the page, and its id.
    static func appendText(in document: ActivityDocument) -> (document: ActivityDocument, id: String) {
        guard let flow = document.flow else { return (document, "") }
        return inserting(newTextBlock(in: document, flow: flow), atRawIndex: rawBlocks(document).count, in: document)
    }

    /// A new 48 wu spacer at the end of the page, and its id (D25).
    static func appendSpacer(in document: ActivityDocument) -> (document: ActivityDocument, id: String) {
        guard document.flow != nil else { return (document, "") }
        let spacer: JSONValue = .object([
            "id": .string(newId()), "kind": .string("spacer"), "height": .number(spacerHeight)
        ])
        return inserting(spacer, atRawIndex: rawBlocks(document).count, in: document)
    }

    /// Swaps block `id` with its nearest shown neighbour above (`delta` −1) or below (+1); at either end nothing changes.
    static func move(_ id: String, by delta: Int, in document: ActivityDocument) -> ActivityDocument {
        guard abs(delta) == 1, let flow = document.flow,
              let index = flow.blocks.firstIndex(where: { $0.id == id }),
              flow.blocks.indices.contains(index + delta) else { return document }
        var blocks = rawBlocks(document)
        blocks.swapAt(flow.blocks[index].rawIndex, flow.blocks[index + delta].rawIndex)
        return setting(blocks: blocks, in: document)
    }

    /// `document` without block `id`; a scripture block takes its paired passage with it and leaves its citation (D33).
    static func remove(_ id: String, in document: ActivityDocument) -> ActivityDocument {
        guard let flow = document.flow, let block = block(id, in: document) else { return document }
        var blocks = rawBlocks(document)
        blocks.remove(at: block.rawIndex)
        var passages: [JSONValue]?
        if block.kind == .scripture, let index = rawPassageIndex(ofBlock: id, flow: flow, in: document) {
            var kept = rawPassages(document)
            kept.remove(at: index)
            passages = kept
        }
        return setting(blocks: blocks, passages: passages, in: document)
    }

    // MARK: Page settings (D7, D10)

    static func setPadding(_ padding: Double, in document: ActivityDocument) -> ActivityDocument {
        guard document.flow != nil else { return document }
        let clamped = min(max(padding, paddingRange.lowerBound), paddingRange.upperBound)
        return document.updating { $0[path: ["content", "padding"]] = .number(clamped) }
    }

    static func setVerticalAlignment(_ alignment: TextObject.VerticalAlignment, in document: ActivityDocument) -> ActivityDocument {
        guard document.flow != nil else { return document }
        return document.updating { $0[path: ["content", "verticalAlignment"]] = .string(alignment.rawValue) }
    }

    // MARK: Passages (D6, D22, D33)

    /// A citation text block and its scripture block at the end of the page, and the passage beside the others, styled
    /// like the page's first citation and first scripture block (D22). The citation goes first, or after its scripture
    /// block when `citationAfter` (a `bottom` theme's placement, bible-themes D9).
    static func addVerse(_ pick: BiblePick, citationAfter: Bool = false, in document: ActivityDocument) -> ActivityDocument {
        guard let flow = document.flow else { return document }
        let starting = BibleScripture.startingFlowStyles(verseCount: max(1, pick.passage.verseEnd - pick.passage.verseStart + 1))
        let citation = flow.blocks.first { $0.kind == .text && $0.role == "citation" }.map(BibleScripture.FlowStyle.init) ?? starting.citation
        let scripture = flow.blocks.first { $0.kind == .scripture }.map(BibleScripture.FlowStyle.init) ?? starting.scripture
        let pair = BibleScripture.flowBlocks(for: pick, citation: citation, scripture: scripture)
        let blocks = rawBlocks(document) + (citationAfter ? Array(pair.reversed()) : pair)
        let passages = rawPassages(document) + [passageJSON(pick.passage, overlaying: nil)]
        return setting(blocks: blocks, passages: passages, in: document)
    }

    /// The passage scripture block `id` holds, rebuilt as a pick so highlights can re-anchor against it. Only each verse's
    /// length and position matter there, so the first verse is padded back to its canonical offset.
    static func pick(ofBlock id: String, in document: ActivityDocument) -> BiblePick? {
        guard let flow = document.flow, let block = flow.blocks.first(where: { $0.id == id && $0.kind == .scripture }),
              let index = flow.passageIndex(ofBlock: id) else { return nil }
        let passage = flow.passages[index]
        let lines = block.text.components(separatedBy: "\n")
        guard passage.chapterStart == passage.chapterEnd, lines.count == passage.verseEnd - passage.verseStart + 1 else { return nil }
        let verses = lines.enumerated().map { offset, line in
            let pad = offset == 0 ? String(repeating: " ", count: passage.startOffset ?? 0) : ""
            return BibleVerse(verse: passage.verseStart + offset, text: pad + line)
        }
        return BiblePick(passage: passage, verses: verses, bookName: BibleBookCatalog.book(passage.bookNumber)?.name ?? "")
    }

    /// Scripture block `id` holding `pick`: its `text`, `reference`, `startNumber` and `highlights`, its passage entry
    /// replaced in place, and its paired citation — above it or, after a `bottom` theme or Blank slate, below it
    /// (bible-themes D9) — rewritten only while it still reads the old reference (D33).
    static func replacePassage(ofBlock id: String, with pick: BiblePick, highlights: [TextObject.Highlight],
                               in document: ActivityDocument) -> ActivityDocument {
        guard let flow = document.flow, let position = flow.blocks.firstIndex(where: { $0.id == id && $0.kind == .scripture }),
              let highlightsJSON = json(highlights) else { return document }
        let block = flow.blocks[position]
        var blocks = rawBlocks(document)
        blocks[block.rawIndex] = patched(blocks[block.rawIndex], [
            ("text", .string(BibleScripture.scriptureText(of: pick))),
            ("reference", BibleScripture.referenceJSON(for: pick.passage)),
            ("startNumber", .number(Double(pick.passage.verseStart))),
            ("highlights", highlightsJSON)
        ])
        var passages = rawPassages(document)
        let passageIndex = rawPassageIndex(ofBlock: id, flow: flow, in: document)
        if let passageIndex {
            passages[passageIndex] = passageJSON(pick.passage, overlaying: passages[passageIndex])
        }
        if let cite = pairedCitation(ofScriptureAt: position, in: flow.blocks),
           let old = flow.passageIndex(ofBlock: id).map({ flow.passages[$0] }) {
            let citation = flow.blocks[cite]
            let oldReference = BibleScripture.title(for: old, bookName: BibleBookCatalog.book(old.bookNumber)?.name ?? "")
            if citation.text == oldReference {
                blocks[citation.rawIndex] = patched(blocks[citation.rawIndex], [
                    ("text", .string(BibleScripture.title(for: pick.passage, bookName: pick.bookName)))
                ])
            }
        }
        return setting(blocks: blocks, passages: passageIndex == nil ? nil : passages, in: document)
    }

    /// bible-themes D9: the citation paired with the scripture block at `position`, paired as `BibleTheming` orders them —
    /// each scripture block in turn claims the unclaimed `citation` text block directly before it, else directly after.
    private static func pairedCitation(ofScriptureAt position: Int, in blocks: [FlowBlock]) -> Int? {
        var claimed = Set<Int>()
        for (index, block) in blocks.enumerated() where block.kind == .scripture {
            let found = [index - 1, index + 1].first { neighbour in
                blocks.indices.contains(neighbour) && !claimed.contains(neighbour)
                    && blocks[neighbour].kind == .text && blocks[neighbour].role == "citation"
            }
            if index == position { return found }
            if let found { claimed.insert(found) }
        }
        return nil
    }

    // MARK: Limits (D20)

    /// Whether the Add controls are open. Blocks this build cannot show count.
    static func limits(of document: ActivityDocument) -> (canAddBlock: Bool, canAddVerse: Bool) {
        let blocks = rawBlocks(document)
        let scripture = blocks.filter { if case .string("scripture")? = $0[path: ["kind"]] { return true } else { return false } }.count
        let passages = rawPassages(document).count
        return (blocks.count < maxBlocks,
                blocks.count + 2 <= maxBlocks && scripture < maxScriptureBlocks && passages < maxPassages)
    }

    // MARK: Title (D34)

    /// `new` with its `fallback.title` settled, and the activity title to save (nil = leave it): each follows the first
    /// scripture block's reference only while it equals the reference `old` had. When `old` has no scripture block (its
    /// passage was deleted), a stored title that reads as a reference in the picker's format counts as that reference;
    /// any other title stays. With no scripture block in `new` both stay.
    static func followingTitle(from old: ActivityDocument, to new: ActivityDocument,
                               title: String) -> (document: ActivityDocument, title: String?) {
        guard let newReference = firstReference(in: new) else { return (new, nil) }
        let oldReference = firstReference(in: old)
        let storedFallback: String?
        if case .string(let current)? = new.raw[path: ["fallback", "title"]] { storedFallback = current } else { storedFallback = nil }
        func follows(_ stored: String?) -> Bool {
            guard let stored else { return false }
            if let oldReference { return stored == oldReference }
            return readsAsReference(stored)
        }
        if let oldReference, oldReference == newReference { return (new, nil) }
        var settled = new
        if follows(storedFallback), storedFallback != newReference {
            settled = new.updating { $0[path: ["fallback", "title"]] = .string(newReference) }
        }
        return (settled, follows(title) && title != newReference ? newReference : nil)
    }

    /// Whether `text` is what `BibleScripture.title(for:bookName:)` writes: a catalog book name (numbered and multi-word
    /// names included), then chapter:verse or one of its range forms (`16`, `16a`, `16-18`, `16b-18a`, `3:16 – 4:2`,
    /// or the end naming another book).
    static func readsAsReference(_ text: String) -> Bool {
        let place = #"\d+:\d+[ab]?"#
        let tail = #"\d+(?::\d+)?[ab]?"#
        let names = (1...66).compactMap { BibleBookCatalog.book($0)?.name }
        func strippingBook(_ value: String) -> String? {
            names.filter { value.hasPrefix($0 + " ") }.max { $0.count < $1.count }.map { String(value.dropFirst($0.count + 1)) }
        }
        guard let rest = strippingBook(text) else { return false }
        func matches(_ value: String, _ pattern: String) -> Bool {
            value.range(of: "^" + pattern + "$", options: .regularExpression) != nil
        }
        if matches(rest, place) || matches(rest, place + "-" + tail) { return true }
        let parts = rest.components(separatedBy: " – ")
        guard parts.count == 2, matches(parts[0], place) else { return false }
        return matches(parts[1], tail) || (strippingBook(parts[1]).map { matches($0, tail) } ?? false)
    }

    /// The first scripture block's reference as the picker writes it, its book named by `BibleBookCatalog`.
    private static func firstReference(in document: ActivityDocument) -> String? {
        guard let flow = document.flow, let block = flow.blocks.first(where: { $0.kind == .scripture }) else { return nil }
        let passage: BiblePassage
        if let reference = block.reference {
            passage = BiblePassage(
                bookNumber: reference.start.book, chapterStart: reference.start.chapter, verseStart: reference.start.verse,
                chapterEnd: reference.end.chapter, verseEnd: reference.end.verse, startOffset: reference.start.offset,
                endOffset: reference.end.offset, translation: reference.translation)
        } else if let index = flow.passageIndex(ofBlock: block.id) {
            passage = flow.passages[index]
        } else {
            return nil
        }
        guard let book = BibleBookCatalog.book(passage.bookNumber) else { return nil }
        return BibleScripture.title(for: passage, bookName: book.name)
    }

    // MARK: Raw JSON

    private static func newId() -> String { UUID().uuidString.lowercased() }

    private static func block(_ id: String, in document: ActivityDocument) -> FlowBlock? {
        document.flow?.blocks.first { $0.id == id }
    }

    private static func rawBlocks(_ document: ActivityDocument) -> [JSONValue] {
        if case .array(let items)? = document.raw[path: ["content", "blocks"]] { return items }
        return []
    }

    private static func rawPassages(_ document: ActivityDocument) -> [JSONValue] {
        if case .array(let items)? = document.raw[path: ["content", "passages"]] { return items }
        return []
    }

    /// Where block `id`'s passage sits in the RAW `content.passages`: `FlowContent.passageIndex` counts only the entries
    /// this build can read, and the ones it cannot must keep their place.
    private static func rawPassageIndex(ofBlock id: String, flow: FlowContent, in document: ActivityDocument) -> Int? {
        guard let decoded = flow.passageIndex(ofBlock: id) else { return nil }
        let readable = rawPassages(document).indices.filter { FlowBlock.decode(BiblePassage.self, rawPassages(document)[$0]) != nil }
        return readable.indices.contains(decoded) ? readable[decoded] : nil
    }

    private static func setting(blocks: [JSONValue], passages: [JSONValue]? = nil, in document: ActivityDocument) -> ActivityDocument {
        document.updating { raw in
            raw[path: ["content", "blocks"]] = .array(blocks)
            if let passages { raw[path: ["content", "passages"]] = .array(passages) }
        }
    }

    private static func inserting(_ block: JSONValue, atRawIndex index: Int,
                                  in document: ActivityDocument) -> (document: ActivityDocument, id: String) {
        var blocks = rawBlocks(document)
        blocks.insert(block, at: min(index, blocks.count))
        var id = ""
        if case .string(let value)? = block[path: ["id"]] { id = value }
        return (setting(blocks: blocks, in: document), id)
    }

    /// `object` with `fields` written; a nil value removes its key. Every other key is kept.
    private static func patched(_ object: JSONValue, _ fields: [(String, JSONValue?)]) -> JSONValue {
        guard case .object(var keys) = object else { return object }
        for (key, value) in fields {
            if let value { keys[key] = value } else { keys.removeValue(forKey: key) }
        }
        return .object(keys)
    }

    /// A passage as an entry of `content.passages`, over the entry already there so keys this build does not know survive.
    private static func passageJSON(_ passage: BiblePassage, overlaying existing: JSONValue?) -> JSONValue {
        patched(existing ?? .object([:]), [
            ("bookNumber", .number(Double(passage.bookNumber))),
            ("chapterStart", .number(Double(passage.chapterStart))),
            ("verseStart", .number(Double(passage.verseStart))),
            ("chapterEnd", .number(Double(passage.chapterEnd))),
            ("verseEnd", .number(Double(passage.verseEnd))),
            ("startOffset", passage.startOffset.map { .number(Double($0)) }),
            ("endOffset", passage.endOffset.map { .number(Double($0)) }),
            ("translation", passage.translation.map { .string($0) })
        ])
    }

    private static func json<T: Encodable>(_ value: T) -> JSONValue? {
        guard let data = try? JSONEncoder().encode(value) else { return nil }
        return try? JSONDecoder().decode(JSONValue.self, from: data)
    }

    /// D22: face `sans`, weight 400, size 18, `left`; the colour of the first scripture block, else the first text
    /// block, else black on a light page and white on a dark one.
    private static func newTextBlock(in document: ActivityDocument, flow: FlowContent) -> JSONValue {
        let color = flow.blocks.first { $0.kind == .scripture }?.color
            ?? flow.blocks.first { $0.kind == .text }?.color
            ?? (ActivitiesEditorMapper.isLight(document.background.color) ? "#000000" : "#FFFFFF")
        return .object([
            "id": .string(newId()), "kind": .string("text"), "role": .string("body"), "text": .string(""),
            "font": .string(newTextFont), "weight": .number(400), "size": .number(newTextSize),
            "color": .string(color), "alignment": .string("left"),
            "marks": .array([]), "highlights": .array([])
        ])
    }
}
