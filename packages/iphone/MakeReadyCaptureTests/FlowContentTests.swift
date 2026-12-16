import XCTest
@testable import MakeReady

final class FlowContentTests: XCTestCase {
    private enum Fixture {
        /// text, an unknown `quote` block, a scripture, a spacer of 96, then the same scripture again (its passage listed twice).
        static let flowWithFutureBlock = #"""
        {"schemaVersion":1,"kind":"bible","futureField":"kept","background":{"color":"#112233"},
         "content":{"type":"flow","verticalAlignment":"center","padding":40,"futureContent":true,"blocks":[
           {"id":"t1","kind":"text","text":"Grace","font":"serif","weight":400,"size":20,"color":"#FFFFFF","alignment":"left","glow":"soft"},
           {"id":"q1","kind":"quote","text":"From a newer build","size":20},
           {"id":"s1","kind":"scripture","text":"For God so loved the world","font":"serif","weight":400,"size":18,"color":"#FFFFFF",
            "alignment":"left","startNumber":16,"reference":{"start":{"book":43,"chapter":3,"verse":16},"end":{"book":43,"chapter":3,"verse":16},"translation":"ESV"}},
           {"id":"g1","kind":"spacer","height":96},
           {"id":"s2","kind":"scripture","text":"For God so loved the world","font":"serif","weight":400,"size":18,"color":"#FFFFFF",
            "alignment":"left","startNumber":16,"reference":{"start":{"book":43,"chapter":3,"verse":16},"end":{"book":43,"chapter":3,"verse":16},"translation":"ESV"}}],
          "passages":[
           {"bookNumber":43,"chapterStart":3,"verseStart":16,"chapterEnd":3,"verseEnd":16,"translation":"ESV"},
           {"bookNumber":43,"chapterStart":3,"verseStart":16,"chapterEnd":3,"verseEnd":16,"translation":"ESV"}]},
         "actions":[]}
        """#
        /// An id-less block and a block with no style at all.
        static let flowWithBareBlocks = #"""
        {"schemaVersion":1,"kind":"bible","background":{"color":"#000000"},
         "content":{"type":"flow","verticalAlignment":"top","padding":32,"blocks":[
           {"kind":"text","text":"no id","size":20},
           {"id":"bare","kind":"text","text":"bare"}],"passages":[]},"actions":[]}
        """#
    }

    private func decode(_ json: String) throws -> ActivityDocument {
        try JSONDecoder().decode(ActivityDocument.self, from: Data(json.utf8))
    }

    // MARK: Shared conversion cases (D18)

    struct SharedCase: Decodable {
        let name: String
        let input: JSONValue
        let expected: JSONValue
    }

    static func sharedCases() throws -> [SharedCase] {
        let iphone = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let file = iphone.deletingLastPathComponent().appendingPathComponent("server/test/fixtures/bible-flow-conversion-cases.json")
        return try JSONDecoder().decode([SharedCase].self, from: Data(contentsOf: file))
    }

    func testEverySharedCaseConvertsAsTheServerDoes() throws {
        for c in try Self.sharedCases() {
            XCTAssertEqual(BibleFlowConversion.flow(from: c.input), c.expected, c.name)
            XCTAssertEqual(BibleFlowConversion.flow(from: c.expected), c.expected, c.name)
        }
    }

    func testAnUndecodableReferenceCountsAsNone() throws {
        let input: JSONValue = try JSONDecoder().decode(JSONValue.self, from: Data(#"""
        {"schemaVersion":1,"kind":"bible","background":{"color":"#000000"},"content":{"type":"canvas","verticalAnchor":"center",
         "objects":[{"id":"v","role":"scripture","text":"verse","font":"serif","weight":400,"color":"#FFFFFF","alignment":"left","size":18,
          "reference":{"start":"John 3:16"},"transform":{"x":220,"y":300,"width":392,"scale":1,"rotation":0}}],"passages":[]},"actions":[]}
        """#.utf8))
        let block = BibleFlowConversion.flow(from: input)[path: ["content", "blocks", 0]]
        XCTAssertEqual(block?[path: ["kind"]], .string("text"))
        XCTAssertEqual(block?[path: ["role"]], .string("body"))
    }

    // MARK: Decoding (D24)

    func testFlowDecodesSkipsUnknownBlocksAndKeepsTheRawJSON() throws {
        let doc = try decode(Fixture.flowWithFutureBlock)
        let flow = try XCTUnwrap(doc.flow)
        XCTAssertEqual(flow.blocks.map(\.kind), [.text, .scripture, .spacer, .scripture])
        XCTAssertEqual(flow.blocks.map(\.rawIndex), [0, 2, 3, 4])
        XCTAssertEqual(flow.blocks[1].verseNumbers, .inline)
        XCTAssertEqual(flow.blocks[2].height, 96)
        XCTAssertEqual([flow.passageIndex(ofBlock: "s1"), flow.passageIndex(ofBlock: "s2")], [0, 1])
        XCTAssertNil(flow.passageIndex(ofBlock: "t1"))
        let back = try JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(doc))
        XCTAssertEqual(back, try JSONDecoder().decode(JSONValue.self, from: Data(Fixture.flowWithFutureBlock.utf8)))
    }

    func testFlowReadsItsPageSettingsAndStyle() throws {
        let flow = try XCTUnwrap(try decode(Fixture.flowWithFutureBlock).flow)
        XCTAssertEqual(flow.verticalAlignment, .center)
        XCTAssertEqual(flow.padding, 40)
        XCTAssertEqual(flow.passages.count, 2)
        XCTAssertEqual(flow.blocks[0].font, "serif")
        XCTAssertEqual(flow.blocks[0].size, 20)
        XCTAssertNil(flow.blocks[0].lineHeight, "an absent lineHeight stays nil (D24)")
        XCTAssertEqual(flow.blocks[1].startNumber, 16)
        XCTAssertEqual(flow.blocks[1].reference?.translation, "ESV")
    }

    func testABlockWithoutAnIdIsSkippedAndAnUnstyledBlockTakesTheDefaults() throws {
        let flow = try XCTUnwrap(try decode(Fixture.flowWithBareBlocks).flow)
        XCTAssertEqual(flow.blocks.map(\.id), ["bare"])
        XCTAssertEqual(flow.blocks.map(\.rawIndex), [1])
        XCTAssertEqual([flow.blocks[0].font, flow.blocks[0].color, flow.blocks[0].alignment], ["sans", "#FFFFFF", "left"])
        XCTAssertEqual(flow.blocks[0].weight, 400)
    }

    func testACanvasBibleDocumentIsReadAndWrittenAsFlow() throws {
        let shared = try XCTUnwrap(try Self.sharedCases().first { $0.name == "owner example" })
        let doc = try JSONDecoder().decode(ActivityDocument.self, from: JSONEncoder().encode(shared.input))
        XCTAssertEqual(doc.flow?.blocks.count, 3)
        XCTAssertTrue(doc.textObjects.isEmpty)
        XCTAssertEqual(try JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(doc)), shared.expected)
    }
}
