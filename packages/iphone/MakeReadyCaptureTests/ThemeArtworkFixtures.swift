import Foundation
import XCTest
@testable import MakeReady

/// theme-artwork: the placements, drawings and pages its tests share.
enum ThemeArtworkFixture {
    static let ringPath = "M206,106 A100,100 0 1 0 6,106 A100,100 0 1 0 206,106 Z"

    /// Deep teal's default drawing as the resolver hands it over (id `design`): the library's ring at 0.6, in the
    /// theme's accent, in the box that lays it where the theme paints its ring today (D7).
    static let ring = LineArtPlacement(
        id: "design", artKey: "ring", name: "Ring", kind: "object", w: 212, h: 212,
        strokes: [LineArtStroke(d: ringPath, tone: nil, opacity: 0.6, dash: nil, fill: nil)],
        color: "#FFCF8B", tones: nil, x: 428.8, y: 235.11, width: 353.66, rotation: 0)

    /// Forest's default drawing (id `design`): the plain cross on its square box.
    static let cross = LineArtPlacement(
        id: "design", artKey: "plaincross", name: "Plain cross", kind: "object", w: 212, h: 212,
        strokes: [LineArtStroke(d: "M106,6 L106,206", tone: nil, opacity: nil, dash: nil, fill: nil),
                  LineArtStroke(d: "M41,69 L171,69", tone: nil, opacity: nil, dash: nil, fill: nil)],
        color: "#E8D9A8", tones: nil, x: 220, y: 139.95, width: 47.47, rotation: 0)

    /// A library drawing a leader places.
    static let dove = LineArtDrawing(key: "dove", name: "Dove", kind: "object", w: 169.7, h: 212, tags: ["peace", "prayer"],
                                     strokes: [LineArtStroke(d: "M0,0 L1,1", tone: 2, opacity: 0.5, dash: nil, fill: nil)])

    /// An entry the leader owns: no mark.
    static func own(_ key: String, _ id: String, x: Double = 220, y: Double = 300, width: Double = 200) -> LineArtPlacement {
        LineArtPlacement(id: id, artKey: key, name: key, kind: "object", w: 212, h: 212,
                         strokes: [LineArtStroke(d: ringPath, tone: nil, opacity: nil, dash: nil, fill: nil)],
                         color: "#FFFFFF", tones: nil, x: x, y: y, width: width, rotation: 0)
    }

    /// `placement` as a theme's untouched default, stored under `id`.
    static func marked(_ placement: LineArtPlacement, _ id: String, by theme: String) -> LineArtPlacement {
        var entry = placement
        entry.id = id
        entry.fromTheme = theme
        return entry
    }

    /// A default drawing's box: present, centred at (`x`, `y`) and `width` wide, in wu, within 0.05.
    static func assertBox(_ item: LineArtLayer.Item?, x: Double, y: Double, width: Double,
                          file: StaticString = #filePath, line: UInt = #line) {
        guard let item else { return XCTFail("no item", file: file, line: line) }
        XCTAssertEqual(Double(item.center.x), x, accuracy: 0.05, "centre x", file: file, line: line)
        XCTAssertEqual(Double(item.center.y), y, accuracy: 0.05, "centre y", file: file, line: line)
        XCTAssertEqual(Double(item.width), width, accuracy: 0.05, "width", file: file, line: line)
    }

    /// A Deep teal text page whose `content.lineArt` is `entries` (nil = absent).
    static func page(_ entries: [LineArtPlacement]?) -> ActivityDocument {
        var document = ActivityDocumentFixture.text(objectText: "Hi", themeId: "deepteal")
        document.lineArt = entries
        return document
    }

    /// An unthemed flow Bible page: a citation and a scripture block, John 3:1–`verses` as one passage.
    static func bible(verses: Int = 3) -> ActivityDocument {
        let citation: JSONValue = .object([
            "id": .string("c1"), "kind": .string("text"), "role": .string("citation"), "text": .string("John 3"),
            "font": .string("classic"), "weight": .number(400), "size": .number(22), "color": .string("#112233"),
            "alignment": .string("left")])
        let scripture: JSONValue = .object([
            "id": .string("s1"), "kind": .string("scripture"), "text": .string("For God so loved the world"),
            "font": .string("classic"), "weight": .number(400), "size": .number(22), "lineHeight": .number(1.4),
            "color": .string("#445566"), "alignment": .string("left"), "startNumber": .number(1),
            "verseNumbers": .string("gutter"),
            "reference": .object([
                "start": .object(["book": .number(43), "chapter": .number(3), "verse": .number(1)]),
                "end": .object(["book": .number(43), "chapter": .number(3), "verse": .number(Double(verses))]),
                "translation": .string("ESV")])])
        return ActivityDocument(raw: .object([
            "schemaVersion": .number(1), "kind": .string("bible"),
            "background": .object(["color": .string("#FFFFFF")]),
            "content": .object([
                "type": .string("flow"), "verticalAlignment": .string("center"), "padding": .number(20),
                "blocks": .array([citation, scripture]),
                "passages": .array([.object([
                    "bookNumber": .number(43), "chapterStart": .number(3), "verseStart": .number(1),
                    "chapterEnd": .number(3), "verseEnd": .number(Double(verses)), "translation": .string("ESV")])])]),
            "actions": .array([]),
            "fallback": .object(["title": .string("John 3"), "body": .string("body")])]))
    }
}
