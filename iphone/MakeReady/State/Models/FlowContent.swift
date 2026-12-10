//
//  FlowContent.swift
//  MakeReady
//
//  A `bible` document's flow page (activity-preview-edit §Contract): blocks stacked top to bottom, each a
//  `text`, a `scripture` or a `spacer`, over one padding and one vertical alignment. Reads are lenient like
//  `TextObject`'s: a block of a kind this build doesn't know, or with no `id`, is skipped here and stays in
//  `ActivityDocument.raw`, so a save keeps it (D24).
//

import Foundation

/// One block of a flow page. `rawIndex` is its place in the raw `content.blocks` array, which still holds the blocks
/// this build skipped.
struct FlowBlock: Hashable, Identifiable {
    enum Kind: String, Hashable {
        case text, scripture, spacer
    }

    var id: String
    var kind: Kind
    var rawIndex: Int
    /// Text blocks: eyebrow · heading · body · citation · prayer.
    var role: String?
    var text: String
    var font: String
    var weight: Int
    var size: Double
    /// nil = the face's natural leading (D24: an absent `lineHeight` is never written in).
    var lineHeight: Double?
    var tracking: Double?
    var color: String
    var alignment: String
    /// Scripture blocks.
    var startNumber: Int?
    /// A scripture block's passage. A malformed `reference` reads as nil; the raw JSON still holds it.
    var reference: ScriptureReference?
    /// Spacer blocks: 8–240 wu.
    var height: Double?
    var marks: [TextObject.Mark]
    var highlights: [TextObject.Highlight]
    /// The `verseNumbers` the block carries; nil = absent.
    var writtenVerseNumbers: VerseNumbers?

    /// Absent draws as `inline`, as it does for every document before D27.
    var verseNumbers: VerseNumbers { writtenVerseNumbers ?? .inline }

    /// The spacer height a block with none reads as (D9's default).
    static let defaultSpacerHeight = 48.0

    /// nil for an unknown kind or a missing `id`.
    init?(json: JSONValue, rawIndex: Int) {
        guard case .object(let fields) = json,
              case .string(let id)? = fields["id"],
              case .string(let kindName)? = fields["kind"],
              let kind = Kind(rawValue: kindName) else { return nil }
        func string(_ key: String) -> String? {
            if case .string(let value)? = fields[key] { return value }
            return nil
        }
        func number(_ key: String) -> Double? {
            if case .number(let value)? = fields[key] { return value }
            return nil
        }
        self.id = id
        self.kind = kind
        self.rawIndex = rawIndex
        role = string("role")
        text = string("text") ?? ""
        font = string("font") ?? "sans"
        weight = number("weight").map { Int($0) } ?? 400
        size = number("size") ?? 16
        lineHeight = number("lineHeight")
        tracking = number("tracking")
        color = string("color") ?? "#FFFFFF"
        alignment = string("alignment") ?? "left"
        startNumber = number("startNumber").map { Int($0) }
        reference = fields["reference"].flatMap { Self.decode(ScriptureReference.self, $0) }
        height = kind == .spacer ? (number("height") ?? Self.defaultSpacerHeight) : nil
        marks = fields["marks"].flatMap { Self.decode([TextObject.Mark].self, $0) } ?? []
        highlights = fields["highlights"].flatMap { Self.decode([TextObject.Highlight].self, $0) } ?? []
        writtenVerseNumbers = string("verseNumbers").flatMap { VerseNumbers(rawValue: $0) }
    }

    static func decode<T: Decodable>(_ type: T.Type, _ value: JSONValue) -> T? {
        guard let data = try? JSONEncoder().encode(value) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}

/// A `bible` document's `content` when `type` is `flow`.
struct FlowContent: Hashable {
    var verticalAlignment: TextObject.VerticalAlignment
    /// 16–64 wu on every edge of the stack (D10); 32 when the document has none.
    var padding: Double
    /// The blocks this build reads, in page order.
    var blocks: [FlowBlock]
    /// `content.passages`, skipping any entry missing a required int (D22).
    var passages: [BiblePassage]
    /// Each scripture block's passage, by block id (D20).
    private var pairing: [String: Int]

    static let defaultPadding = 32.0

    init?(json: JSONValue) {
        guard case .object(let content) = json, case .string("flow")? = content["type"] else { return nil }
        if case .string(let name)? = content["verticalAlignment"] {
            verticalAlignment = TextObject.VerticalAlignment(rawValue: name) ?? .top
        } else {
            verticalAlignment = .top
        }
        if case .number(let value)? = content["padding"] { padding = value } else { padding = Self.defaultPadding }
        if case .array(let items)? = content["blocks"] {
            blocks = items.enumerated().compactMap { FlowBlock(json: $0.element, rawIndex: $0.offset) }
        } else {
            blocks = []
        }
        if case .array(let items)? = content["passages"] {
            passages = items.compactMap { FlowBlock.decode(BiblePassage.self, $0) }
        } else {
            passages = []
        }
        pairing = Self.pair(blocks, with: passages)
    }

    /// The index in `passages` of the passage this scripture block shows: the first unclaimed passage matching its
    /// `reference`, so one passage may appear in two blocks when it is listed twice (D20). nil for any other block.
    func passageIndex(ofBlock id: String) -> Int? { pairing[id] }

    private static func pair(_ blocks: [FlowBlock], with passages: [BiblePassage]) -> [String: Int] {
        var claimed = Set<Int>()
        var paired: [String: Int] = [:]
        for block in blocks where block.kind == .scripture {
            guard let reference = block.reference,
                  let index = passages.indices.first(where: { !claimed.contains($0) && matches(passages[$0], reference) }) else { continue }
            claimed.insert(index)
            if paired[block.id] == nil { paired[block.id] = index }
        }
        return paired
    }

    /// The server's `passageMatchesReference`.
    private static func matches(_ passage: BiblePassage, _ reference: ScriptureReference) -> Bool {
        passage.bookNumber == reference.start.book && passage.bookNumber == reference.end.book
            && passage.chapterStart == reference.start.chapter && passage.chapterEnd == reference.end.chapter
            && passage.verseStart == reference.start.verse && passage.verseEnd == reference.end.verse
            && passage.startOffset == reference.start.offset && passage.endOffset == reference.end.offset
            && passage.translation == reference.translation
    }
}
