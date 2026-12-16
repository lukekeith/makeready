import SwiftUI
import XCTest
@testable import MakeReady

final class BibleStackLayoutTests: XCTestCase {
    // MARK: Fixtures

    /// A flow page of spacers, whose heights are exact.
    private func spacers(_ heights: [Double], align: String, padding: Double = 32,
                         pinned: Int = 0, inline: Int = 0) -> ActivityDocument {
        let blocks = heights.enumerated().map { index, height -> JSONValue in
            .object(["id": .string("g\(index)"), "kind": .string("spacer"), "height": .number(height)])
        }
        var actions: [JSONValue] = []
        for (count, placement) in [(pinned, "pinned"), (inline, "inline")] {
            for index in 0..<count {
                actions.append(.object(["id": .string("\(placement)\(index)"), "kind": .string("write"),
                                        "label": .string("Reflect"), "placement": .string(placement), "payload": .object([:])]))
            }
        }
        return ActivityDocument(raw: .object([
            "schemaVersion": .number(1), "kind": .string("bible"), "background": .object(["color": .string("#000000")]),
            "content": .object(["type": .string("flow"), "verticalAlignment": .string(align), "padding": .number(padding),
                                "blocks": .array(blocks), "passages": .array([])]),
            "actions": .array(actions)
        ]))
    }

    // MARK: Placement (D7, D30)

    func testTheStackPlacesBlocksFromTheClearBand() {
        func tops(_ d: ActivityDocument) -> [Double] { BibleScripture.stack(of: d)!.frames.map(\.y) }
        XCTAssertEqual(tops(spacers([100, 40], align: "top")), [139, 255])
        XCTAssertEqual(tops(spacers([100, 40], align: "center")), [411, 527])      // slack 544
        XCTAssertEqual(tops(spacers([100, 40], align: "bottom")), [683, 799])
        XCTAssertEqual(tops(spacers([100, 40], align: "bottom", pinned: 1)), [637, 753])
        XCTAssertEqual(tops(spacers([100, 40], align: "bottom", inline: 1)), [591, 707])
        let frame = BibleScripture.stack(of: spacers([100], align: "top", padding: 64))!.frames[0]
        XCTAssertEqual([frame.x, frame.y, frame.width], [64, 171, 312])
    }

    func testALongStackGrowsThePageAndHasNoSlack() {
        let long = BibleScripture.stack(of: spacers([240, 240, 240, 240], align: "bottom"))!
        XCTAssertEqual([long.height, long.frames[0].y], [1264, 139])
        XCTAssertEqual(BibleScripture.stack(of: spacers([], align: "center"))!.height, 956)
    }

    func testTheContentBottomFollowsTheShift() {
        let stack = BibleScripture.stack(of: spacers([100, 40], align: "bottom"))!
        XCTAssertEqual(stack.contentBottom, 839)    // 295 + slack 544
        XCTAssertEqual(stack.frames.map(\.height), [100, 40])
        XCTAssertEqual(stack.frames.map(\.id), ["g0", "g1"])
    }

    func testAPageThatIsNotAFlowHasNoStack() {
        XCTAssertNil(BibleScripture.stack(of: ActivityDocument(raw: .null)))
    }

    // MARK: Estimated against drawn heights (D30, F8)

    private static let faces = ["display", "sans", "serif", "mono", "classic"]
    private static let sizes: [Double] = [14, 16, 18, 20, 22, 24, 26, 28, 32, 40]
    private static let sentences = [
        "Grace upon grace.",
        "For God so loved the world, that he gave his only begotten Son, that whosoever believeth in him should not perish.",
        "The Lord is my shepherd; I shall not want. He maketh me to lie down in green pastures.",
        "In the beginning was the Word, and the Word was with God, and the Word was God.",
        "Be still, and know that I am God."
    ]

    /// 20 blocks across the five faces: text and scripture, gutter · hidden · inline numbers, nil and set line heights.
    static var twentyBlocks: ActivityDocument {
        let numbers = ["gutter", "hidden", "inline"]
        let blocks: [JSONValue] = (0..<20).map { n in
            let scripture = n % 2 == 1
            var block: [String: JSONValue] = [
                "id": .string("b\(n)"), "kind": .string(scripture ? "scripture" : "text"),
                "font": .string(faces[n % faces.count]), "weight": .number([400, 500, 700][n % 3]),
                "size": .number(sizes[n % sizes.count]), "color": .string("#FFFFFF"), "alignment": .string("left")
            ]
            if n % 3 != 0 { block["lineHeight"] = .number([1.2, 1.4, 1.6, 2.0][n % 4]) }
            if scripture {
                let verses = (0..<(1 + n % 3)).map { sentences[($0 + n) % sentences.count] }
                block["text"] = .string(verses.joined(separator: "\n"))
                block["startNumber"] = .number(Double(1 + n % 9))
                block["verseNumbers"] = .string(numbers[(n / 2) % 3])
            } else {
                block["text"] = .string(sentences[n % sentences.count])
            }
            return .object(block)
        }
        return ActivityDocument(raw: .object([
            "schemaVersion": .number(1), "kind": .string("bible"), "background": .object(["color": .string("#000000")]),
            "content": .object(["type": .string("flow"), "verticalAlignment": .string("top"), "padding": .number(32),
                                "blocks": .array(blocks), "passages": .array([])]),
            "actions": .array([])
        ]))
    }

    /// The block drawn by the viewer, page-laid-out at `width` (the player's and thumbnail's path).
    @MainActor
    private func drawnHeight(_ block: FlowBlock, width: Double) -> Double {
        let faces: [String: CanvasTextObject.Font] = ["display": .display, "sans": .sans, "serif": .serif, "mono": .mono, "classic": .classic]
        let scripture = block.kind == .scripture
        let view = CanvasTextObject(
            text: block.text, mode: .viewer, font: faces[block.font] ?? .sans,
            weight: block.weight == 700 ? .bold : block.weight == 500 ? .medium : .regular,
            size: CGFloat(block.size), lineHeight: block.lineHeight.map { CGFloat($0) }, color: .white, alignment: .left,
            listStyle: scripture ? .bibleVerse : .none, startNumber: block.startNumber ?? 1,
            verseNumbers: CanvasTextObject.VerseNumbers(rawValue: block.verseNumbers),
            pageLaidOut: true, editing: false)
        let host = UIHostingController(rootView: view)
        return Double(host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height)
    }

    @MainActor
    func testEstimatedHeightsMatchDrawnHeightsOverTwentyBlocks() {
        let doc = Self.twentyBlocks
        let frames = BibleScripture.stack(of: doc)!.frames
        let drawn = doc.flow!.blocks.map { drawnHeight($0, width: 376) }
        XCTAssertEqual(frames.count, 20)
        for (frame, height) in zip(frames, drawn) { XCTAssertEqual(frame.height, height, accuracy: 2, frame.id) }
        XCTAssertEqual(frames.map(\.height).reduce(0, +), drawn.reduce(0, +), accuracy: 12)
    }
}

private extension CanvasTextObject.VerseNumbers {
    init(rawValue: VerseNumbers) {
        switch rawValue {
        case .gutter: self = .gutter
        case .hidden: self = .hidden
        case .inline: self = .inline
        }
    }
}
