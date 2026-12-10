//
//  BibleFlowConversion.swift
//  MakeReady
//
//  D18: the conversion of a canvas Bible document to a flow one — the Swift port of the server's
//  `canvasBibleToFlow` (server/src/services/bible-flow.ts). Pure and deterministic; both are tested against
//  server/test/fixtures/bible-flow-conversion-cases.json.
//

import Foundation

enum BibleFlowConversion {
    /// The y the Bible page places a locked scripture object at, by its vertical alignment (rule 2).
    private static let topLockedKey = 143.0
    private static let lockedKeys: [String: Double] = ["top": topLockedKey, "center": 507, "bottom": 871]
    private static let defaultPadding = 32.0
    private static let dropped: Set<String> = ["transform", "animation", "effect", "label", "listStyle", "inset", "verticalAlignment"]
    private static let textOnlyDropped: Set<String> = ["reference", "startNumber", "verseNumbers"]

    private struct Entry {
        let fields: [String: JSONValue]
        let index: Int
        let locked: Bool
        let key: Double
        let x: Double
    }

    /// A new flow document for a canvas Bible one; any other document is returned as it came.
    static func flow(from document: JSONValue) -> JSONValue {
        guard case .object(var envelope) = document,
              case .string("bible")? = envelope["kind"],
              case .object(var content)? = envelope["content"],
              case .string("canvas")? = content["type"],
              case .array(let objects)? = content["objects"] else { return document }

        let ordered = objects.enumerated().compactMap { entry(for: $0.element, index: $0.offset) }
            .sorted { a, b in
                if a.key != b.key { return a.key < b.key }
                if a.x != b.x { return a.x < b.x }
                return a.index < b.index
            }
        let source = ordered.first { $0.locked } ?? ordered.first { $0.fields["role"] == .string("scripture") }
        var blocks = ordered.map(block)
        makeIdsUnique(&blocks)

        for key in ["objects", "verticalAnchor"] { content[key] = nil }
        content["type"] = .string("flow")
        content["verticalAlignment"] = source?.fields["verticalAlignment"] ?? .string("top")
        content["padding"] = source?.fields["inset"] ?? .number(defaultPadding)
        content["blocks"] = .array(blocks.map(JSONValue.object))
        content["passages"] = content["passages"] ?? .array([])
        envelope["content"] = .object(content)
        return .object(envelope)
    }

    /// Rule 1 drops an object with no text; rule 2's key is the stored y, or the alignment's fixed y for a locked scripture.
    private static func entry(for object: JSONValue, index: Int) -> Entry? {
        guard case .object(let fields) = object, case .string(let text)? = fields["text"],
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let locked = isLocked(fields)
        var alignment = "top"
        if case .string(let name)? = fields["verticalAlignment"] { alignment = name }
        let transform = fields["transform"]
        let y = number(transform?[path: ["y"]]) ?? 0
        return Entry(fields: fields, index: index, locked: locked,
                     key: locked ? (lockedKeys[alignment] ?? topLockedKey) : y,
                     x: number(transform?[path: ["x"]]) ?? 0)
    }

    /// A `role: scripture` object with a `reference` the document's own types can read.
    private static func isLocked(_ fields: [String: JSONValue]) -> Bool {
        guard fields["role"] == .string("scripture"), let reference = fields["reference"] else { return false }
        return FlowBlock.decode(ScriptureReference.self, reference) != nil
    }

    private static func number(_ value: JSONValue?) -> Double? {
        if case .number(let number)? = value { return number }
        return nil
    }

    /// Rules 3-5.
    private static func block(for entry: Entry) -> [String: JSONValue] {
        let drop = entry.locked ? dropped.union(["role"]) : dropped.union(textOnlyDropped)
        var block = entry.fields.filter { !drop.contains($0.key) }
        block["kind"] = .string(entry.locked ? "scripture" : "text")
        guard !entry.locked else { return block }
        if block["role"] == .string("scripture") { block["role"] = .string("body") }
        if let size = number(entry.fields["size"]) {
            let scale = number(entry.fields["transform"]?[path: ["scale"]]) ?? 1
            block["size"] = .number((size * scale * 100).rounded(.toNearestOrAwayFromZero) / 100)
        }
        return block
    }

    /// Rule 6: a repeated id gets the lowest suffix (-2, -3…) not yet emitted.
    private static func makeIdsUnique(_ blocks: inout [[String: JSONValue]]) {
        var emitted = Set<String>()
        for index in blocks.indices {
            guard case .string(let original)? = blocks[index]["id"] else { continue }
            var id = original
            var suffix = 2
            while emitted.contains(id) {
                id = "\(original)-\(suffix)"
                suffix += 1
            }
            blocks[index]["id"] = .string(id)
            emitted.insert(id)
        }
    }
}
