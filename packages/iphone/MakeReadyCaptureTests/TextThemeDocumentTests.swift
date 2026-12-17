import XCTest
@testable import MakeReady

/// text-themes D2, D5, D6, D10-D16, D22: a text page takes a theme or Blank slate.
final class TextThemeDocumentTests: XCTestCase {
    private let flat: TextThemeEngine.Measure = { _, _, _, _, _, _ in 40 }

    /// A one-object text page, the shape the editor writes.
    private func textDocument(objectText: String, rotation: Double = 0, scale: Double = 1, x: Double = 220,
                              imageMediaId: String? = nil) -> ActivityDocument {
        var background: [String: JSONValue] = ["color": .string("#000000")]
        if let imageMediaId { background["image"] = .object(["mediaId": .string(imageMediaId)]) }
        let object: JSONValue = .object([
            "id": .string("o1"), "text": .string(objectText), "font": .string("sans"), "weight": .number(400),
            "size": .number(16), "lineHeight": .number(1.2), "color": .string("#FFFFFF"), "alignment": .string("left"),
            "effect": .string("glow"), "animation": .object(["kind": .string("fade")]), "keep": .string("me"),
            "transform": .object(["x": .number(x), "y": .number(300), "width": .number(300), "scale": .number(scale), "rotation": .number(rotation)]),
            "marks": .array([]), "highlights": .array([])
        ])
        return ActivityDocument(raw: .object([
            "schemaVersion": .number(1), "kind": .string("text"), "background": .object(background), "actions": .array([]),
            "content": .object(["type": .string("canvas"), "verticalAnchor": .string("center"), "objects": .array([object])])
        ]))
    }

    private func bibleDocument() -> ActivityDocument {
        ActivityDocument(raw: .object([
            "schemaVersion": .number(1), "kind": .string("bible"), "background": .object(["color": .string("#000000")]),
            "content": .object(["type": .string("flow"), "blocks": .array([]), "passages": .array([])])
        ]))
    }

    private let stock = ["ridge", "river", "lake", "milkyway"].map {
        StockPhoto(id: $0, mediaId: "m-\($0)", url: "https://x/\($0)", thumbnailUrl: nil, width: nil, height: nil)
    }

    /// text-edit-in-place: a text page with no objects, as a new activity starts.
    private func emptyTextDocument() -> ActivityDocument {
        textDocument(objectText: "").updating { $0[path: ["content", "objects"]] = .array([]) }
    }

    func testApplyOnEmptyPageAddsTheThemeBox() {
        let paper = TextTheme.named("paper")!
        let out = TextThemeDocument.apply(paper, to: emptyTextDocument(), stock: stock, measure: flat, in: .builtIn)
        XCTAssertEqual(out.textObjects.count, 1)
        XCTAssertEqual(out.textObjects[0].text, "")
        XCTAssertEqual(out.textObjects[0].font, paper.font)
        XCTAssertEqual(out.textObjects[0].color, paper.ink)
        XCTAssertEqual(out.themeId, "paper")
    }

    func testApplyKeepsObjectCount() {
        let out = TextThemeDocument.apply(TextTheme.named("paper")!, to: textDocument(objectText: "Hi"), stock: stock, measure: flat, in: .builtIn)
        XCTAssertEqual(out.textObjects.count, 1)
        XCTAssertEqual(out.textObjects[0].text, "Hi")
    }

    func testBlankSlateOnEmptyPageAddsOnePlainBox() {
        let out = TextThemeDocument.blankSlate(emptyTextDocument(), measure: flat, in: .builtIn)
        XCTAssertEqual(out.textObjects.count, 1)
        XCTAssertEqual(out.textObjects[0].text, "")
        XCTAssertEqual(out.textObjects[0].font, TextThemeEngine.blankSlate.font)
        XCTAssertNil(out.themeId)
    }

    func testApplyPaper() {
        var doc = textDocument(objectText: "Short", rotation: 14, scale: 1.4, x: 300)
        doc = TextThemeDocument.apply(TextTheme.named("paper")!, to: doc, stock: [], measure: flat, in: .builtIn)
        let o = doc.textObjects[0]
        XCTAssertEqual(doc.themeId, "paper"); XCTAssertEqual(o.font, "serif"); XCTAssertEqual(o.weight, 700)
        XCTAssertEqual(o.transform.x, 220, accuracy: 0.01); XCTAssertEqual(o.transform.rotation, 0); XCTAssertEqual(o.transform.scale, 1)
        XCTAssertEqual(doc.background.color, "#F4EFE3")
        XCTAssertNil(doc.raw[path: ["content", "objects", 0, "effect"]]); XCTAssertNil(doc.raw[path: ["content", "objects", 0, "animation"]])
        XCTAssertEqual(doc.raw[path: ["content", "objects", 0, "keep"]], .string("me"))
    }

    func testPhotoThemeKeepsOwnImage() {
        let doc = textDocument(objectText: "Hi", imageMediaId: "leader-photo")
        let out = TextThemeDocument.apply(TextTheme.named("summit")!, to: doc, stock: stock, measure: flat, in: .builtIn)
        XCTAssertEqual(out.background.image?.mediaId, "leader-photo"); XCTAssertEqual(out.background.wash?.opacity, 0.45)
        XCTAssertEqual(out.background.wash?.color, "#000000")
    }

    func testPhotoThemeSetsStarterOverAStockImage() {
        let doc = textDocument(objectText: "Hi", imageMediaId: "m-river")
        XCTAssertTrue(TextThemeDocument.isStockImage(doc, stock: stock))
        let out = TextThemeDocument.apply(TextTheme.named("summit")!, to: doc, stock: stock, measure: flat, in: .builtIn)
        XCTAssertEqual(out.background.image?.mediaId, "m-ridge")
    }

    func testMeadowHasNoWash() {
        let out = TextThemeDocument.apply(TextTheme.named("meadow")!, to: textDocument(objectText: "Hi"), stock: stock, measure: flat, in: .builtIn)
        XCTAssertNil(out.background.wash); XCTAssertEqual(out.background.color, "#13261A")
    }

    func testTintWritesWash() {
        let out = TextThemeDocument.apply(TextTheme.named("violethour")!, to: textDocument(objectText: "Hi"), stock: stock, measure: flat, in: .builtIn)
        XCTAssertEqual(out.background.wash?.color, "#34228C"); XCTAssertEqual(out.background.wash?.opacity, 0.80)
        XCTAssertEqual(out.background.image?.mediaId, "m-ridge")
    }

    func testWindowWritesItsGroundAndLake() {
        let out = TextThemeDocument.apply(TextTheme.named("window")!, to: textDocument(objectText: "Hi"), stock: stock, measure: flat, in: .builtIn)
        XCTAssertEqual(out.background.color, "#EFE7DA"); XCTAssertEqual(out.background.image?.mediaId, "m-lake")
    }

    func testAuroraGradient() {
        let out = TextThemeDocument.apply(TextTheme.named("aurora")!, to: textDocument(objectText: "Hi"), stock: [], measure: flat, in: .builtIn)
        XCTAssertEqual(out.background.gradient?.base, "#0B1026"); XCTAssertEqual(out.background.gradient?.blobs.count, 2)
        XCTAssertNil(out.background.image)
    }

    func testBlankSlate() {
        var doc = TextThemeDocument.apply(TextTheme.named("coral")!, to: textDocument(objectText: "Hi"), stock: [], measure: flat, in: .builtIn)
        doc.textObjects[0].themeOverrides = ["size"]
        doc = TextThemeDocument.blankSlate(doc, in: .builtIn)
        let o = doc.textObjects[0]
        XCTAssertNil(doc.themeId); XCTAssertNil(doc.raw[path: ["theme"]])
        XCTAssertEqual(o.font, "sans"); XCTAssertEqual(o.weight, 400); XCTAssertEqual(o.size, 20.2, accuracy: 0.01)
        XCTAssertEqual(o.color, "#111111"); XCTAssertEqual(o.alignment, "left")
        XCTAssertEqual(o.transform.x, 220); XCTAssertEqual(o.transform.width, 392); XCTAssertEqual(o.transform.y, 478)
        XCTAssertEqual(doc.background.color, "#FFFFFF"); XCTAssertNil(doc.background.gradient); XCTAssertTrue(o.themeOverrides.isEmpty)
    }

    func testReresolveWritesTheResolvedStyles() {
        var doc = TextThemeDocument.apply(TextTheme.named("paper")!, to: textDocument(objectText: "Short"), stock: [], measure: flat, in: .builtIn)
        doc.textObjects[0].themeOverrides = ["color"]
        doc.textObjects[0].color = "#FF0000"
        doc.textObjects[0].text = String(repeating: "a", count: 400)
        let out = TextThemeDocument.reresolve(doc, measure: flat, in: .builtIn)
        XCTAssertEqual(out.textObjects[0].color, "#FF0000"); XCTAssertEqual(out.textObjects[0].alignment, "left")
        XCTAssertEqual(out.raw[path: ["content", "verticalAnchor"]], .string("top"))
    }

    func testUnknownIdUntouched() {
        var doc = textDocument(objectText: String(repeating: "a", count: 400)); doc.themeId = "harvest-moon"
        XCTAssertEqual(TextThemeDocument.reresolve(doc, measure: flat, in: .builtIn), doc)
    }

    func testBiblePageUnaffected() {
        let bible = bibleDocument()
        XCTAssertEqual(TextThemeDocument.reresolve(bible, measure: flat, in: .builtIn), bible)
    }

    /// A text page with several canvas objects, each carrying overrides.
    private func multiDocument(_ texts: [String]) -> ActivityDocument {
        let objects: [JSONValue] = texts.enumerated().map { index, text in
            .object([
                "id": .string("o\(index)"), "text": .string(text), "font": .string("sans"), "weight": .number(400),
                "size": .number(16), "lineHeight": .number(1.2), "color": .string("#FFFFFF"), "alignment": .string("left"),
                "themeOverrides": .array([.string("size"), .string("color")]),
                "transform": .object(["x": .number(100), "y": .number(100), "width": .number(300), "scale": .number(1), "rotation": .number(0)]),
                "marks": .array([]), "highlights": .array([])
            ])
        }
        return ActivityDocument(raw: .object([
            "schemaVersion": .number(1), "kind": .string("text"), "background": .object(["color": .string("#000000")]), "actions": .array([]),
            "content": .object(["type": .string("canvas"), "verticalAnchor": .string("top"), "objects": .array(objects)])
        ]))
    }

    func testBlankSlateStacksSeveralObjects() {
        let out = TextThemeDocument.blankSlate(multiDocument(["a", "b", "c"]), measure: flat, in: .builtIn)
        let gap = 12 * TextTheme.wu(1)
        let ys = out.textObjects.map { CGFloat($0.transform.y) }
        XCTAssertEqual(ys[1] - ys[0], 40 + gap, accuracy: 0.01); XCTAssertEqual(ys[2] - ys[1], 40 + gap, accuracy: 0.01)
        XCTAssertEqual((ys[0] + ys[2]) / 2, 478, accuracy: 0.01)
        for o in out.textObjects {
            XCTAssertTrue(o.themeOverrides.isEmpty); XCTAssertEqual(o.transform.x, 220); XCTAssertEqual(o.transform.width, 392)
        }
    }

    func testApplyClearsThemeOverrides() {
        let seeded = multiDocument(["a", "b"])
        XCTAssertEqual(seeded.textObjects[0].themeOverrides, ["size", "color"])
        let out = TextThemeDocument.apply(TextTheme.named("paper")!, to: seeded, stock: [], measure: flat, in: .builtIn)
        XCTAssertTrue(out.textObjects.allSatisfy { $0.themeOverrides.isEmpty })
        XCTAssertNil(out.raw[path: ["content", "objects", 0, "themeOverrides"]])
    }

    func testReresolvePinsAnOverriddenSizeAndRewritesTheRest() {
        var doc = TextThemeDocument.apply(TextTheme.named("paper")!, to: textDocument(objectText: "Short"), stock: [], measure: flat, in: .builtIn)
        doc.textObjects[0].text = String(repeating: "a", count: 400)
        doc.textObjects[0].font = "mono"; doc.textObjects[0].size = 33; doc.textObjects[0].themeOverrides = ["size"]
        let pinned = TextThemeDocument.reresolve(doc, measure: flat, in: .builtIn).textObjects[0]
        XCTAssertEqual(pinned.size, 33); XCTAssertEqual(pinned.font, "serif")
        doc.textObjects[0].themeOverrides = []
        let free = TextThemeDocument.reresolve(doc, measure: flat, in: .builtIn).textObjects[0]
        XCTAssertNotEqual(free.size, 33); XCTAssertEqual(free.font, "serif")
    }

    func testCanvasBibleKindUnaffected() {
        var raw = textDocument(objectText: "Hi").raw
        raw[path: ["kind"]] = .string("bible")
        let bible = ActivityDocument(raw: raw)
        var themed = bible; themed.themeId = "paper"
        XCTAssertEqual(TextThemeDocument.apply(TextTheme.named("paper")!, to: bible, stock: [], measure: flat, in: .builtIn), bible)
        XCTAssertEqual(TextThemeDocument.blankSlate(bible, measure: flat, in: .builtIn), bible)
        XCTAssertEqual(TextThemeDocument.reresolve(themed, measure: flat, in: .builtIn), themed)
    }
}
