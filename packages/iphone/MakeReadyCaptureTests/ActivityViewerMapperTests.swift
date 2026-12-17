import SwiftUI
import XCTest
@testable import MakeReady

/// The mapping the editor, thumbnails and theme cards share: the cover's state and ground, a canvas page's extent
/// and measuring font. (The native viewer's player-state cases went with the viewer.)
@MainActor
final class ActivityViewerMapperTests: XCTestCase {

    // MARK: Cover (lesson-cover D3, D7, D8, D20)

    func testTheCoverStateResolvesDayAndTitle() {
        let c = CoverContent(theme: .center, eyebrowText: nil, subtitleText: "")
        let s = ActivityViewerMapper.coverState(c, lessonTitle: "DAY 2", day: 2, mode: .player, catalogue: .builtIn)
        XCTAssertEqual(s.eyebrow, "DAY 2"); XCTAssertEqual(s.title, ""); XCTAssertEqual(s.theme, .center)
        XCTAssertEqual(ActivityViewerMapper.coverState(c, lessonTitle: "Grace", day: 2, mode: .player, catalogue: .builtIn).title, "Grace")
    }

    func testTheCoverStateHidesALineWhoseSwitchIsOff() {
        let c = CoverContent(theme: .center, eyebrowText: nil, subtitleText: "Begin here", eyebrowVisible: false, subtitleVisible: false)
        let s = ActivityViewerMapper.coverState(c, lessonTitle: "Grace", day: 2, mode: .player, catalogue: .builtIn)
        XCTAssertEqual(s.eyebrow, ""); XCTAssertEqual(s.subtitle, "")
    }

    func testTheCoverStateFormatsTheDateLineFromItsDate() {
        let date = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 3, day: 1).date!
        let c = CoverContent(theme: .center, eyebrowText: nil, subtitleText: "", eyebrowFormat: .monthDay)
        XCTAssertEqual(ActivityViewerMapper.coverState(c, lessonTitle: "G", day: 2, date: date, mode: .player, catalogue: .builtIn).eyebrow, "MAR 1")
    }

    private func decodeCover(_ content: String) throws -> CoverContent {
        let json = ##"{"schemaVersion":1,"kind":"cover","background":{"color":"#1C1C1E"},"actions":[],"fallback":{"title":"x","body":"y"},"content":\##(content)}"##
        let document = try JSONDecoder().decode(ActivityDocument.self, from: Data(json.utf8))
        guard case .cover(let c) = document.renderable else { throw NSError(domain: "not a cover", code: 0) }
        return c
    }

    /// D18: the scheduled date beats today, and the format reaches the state.
    func testCoverStateResolvesScheduledDate() throws {
        let content = try decodeCover(#"{"type":"cover","theme":"middle","eyebrow":{"format":"monthDay"},"title":{},"subtitle":{"text":""}}"#)
        let june5 = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 6, day: 5).date!
        let state = ActivityViewerMapper.coverState(content, lessonTitle: "Grace", day: 2, date: june5, mode: .player, catalogue: .builtIn)
        XCTAssertEqual(state.eyebrow.uppercased(), "JUN 5")
        XCTAssertTrue(state.eyebrowVisible)
        XCTAssertEqual(state.day, 2)
        XCTAssertFalse(state.eyebrowIsDay)
    }

    /// D7: a switched-off text is hidden by its flag.
    func testCoverStateHidesSwitchedOffTexts() throws {
        let content = try decodeCover(#"{"type":"cover","theme":"middle","eyebrow":{"visible":false},"title":{},"subtitle":{"text":"s","visible":false}}"#)
        let state = ActivityViewerMapper.coverState(content, lessonTitle: "Grace", day: 2, date: Date(), mode: .player, catalogue: .builtIn)
        XCTAssertFalse(state.eyebrowVisible); XCTAssertFalse(state.subtitleVisible)
    }

    func testTheCoverStateCarriesTypedTextStylesAndMode() {
        let c = CoverContent(theme: .numeral, eyebrowText: "WEEK ONE", subtitleText: "Begin here",
                             eyebrowStyle: .init(font: "serif", color: "#FF0000"), titleStyle: .init(color: "#00FF00"))
        let s = ActivityViewerMapper.coverState(c, lessonTitle: "Grace", day: 4, mode: .thumbnail, catalogue: .builtIn)
        XCTAssertEqual(s.eyebrow, "DAY 4"); XCTAssertEqual(s.subtitle, "Begin here")
        XCTAssertEqual(s.eyebrowStyle.font, "serif"); XCTAssertEqual(s.eyebrowStyle.color, "#FF0000")
        XCTAssertEqual(s.titleStyle.color, "#00FF00"); XCTAssertNil(s.subtitleStyle.font)
        XCTAssertEqual(s.mode, .thumbnail)
    }

    func testTheCoverBackgroundCarriesColourImageAndWash() {
        let json = ##"{"color":"#0E4A4D","image":{"mediaId":"m1","focal":{"x":0.2,"y":0.8}},"wash":{"color":"#000000","opacity":0.4}}"##
        let background = try! JSONDecoder.apiDecoder.decode(ActivityBackground.self, from: Data(json.utf8))
        let media = ["m1": MediaMapEntry(url: "https://cdn/m1.jpg", width: nil, height: nil, kind: "image",
                                         playbackUrl: nil, posterUrl: nil, durationSeconds: nil, uploaderName: nil)]
        let b = ActivityViewerMapper.coverBackground(background, media: media)
        XCTAssertEqual(b.image?.imageURL.absoluteString, "https://cdn/m1.jpg")
        XCTAssertEqual(b.image?.focal, CGPoint(x: 0.2, y: 0.8))
        XCTAssertEqual(b.wash?.opacity, 0.4)
        XCTAssertNil(ActivityViewerMapper.coverBackground(background, media: [:]).image)
    }

    /// activity-preview-edit D29: the objects' own extent, without the action rows; nil for a page with no canvas objects.
    func testObjectExtentIsTheCanvasObjectsBoxWithoutActionRows() {
        let empty = ActivityNewContainer.textDocument(title: "Text")
        XCTAssertNil(ActivityViewerMapper.objectExtent(of: empty, in: .builtIn))
        let one = ActivitiesEditorMapper.appendObject(to: empty, centerY: 400, in: .builtIn).document
        let extent = ActivityViewerMapper.objectExtent(of: one, in: .builtIn)
        XCTAssertNotNil(extent)
        XCTAssertEqual(extent.map { ($0.lowerBound + $0.upperBound) / 2 }, 400)
        XCTAssertNil(ActivityViewerMapper.objectExtent(of: Self.flowDoc, in: .builtIn))
    }

    // MARK: Flow pages (D5, D30, D35)

    static let v16 = "For God so loved the world, that he gave his only begotten Son."

    private static func flowDocument(_ blocks: [JSONValue], actions: [JSONValue] = []) -> ActivityDocument {
        ActivityDocument(raw: .object([
            "schemaVersion": .number(1), "kind": .string("bible"), "background": .object(["color": .string("#000000")]),
            "content": .object(["type": .string("flow"), "verticalAlignment": .string("top"), "padding": .number(32),
                                "blocks": .array(blocks), "passages": .array([])]),
            "actions": .array(actions)
        ]))
    }

    private static func textBlock(_ id: String, _ text: String, role: String) -> JSONValue {
        .object(["id": .string(id), "kind": .string("text"), "role": .string(role), "text": .string(text),
                 "font": .string("serif"), "weight": .number(400), "size": .number(20), "color": .string("#FFFFFF"),
                 "alignment": .string("left")])
    }

    /// Citation, scripture (gutter, from verse 16, one highlight), a 48 spacer, then a note.
    static let flowDoc: ActivityDocument = flowDocument([
        textBlock("c1", "John 3:16", role: "citation"),
        .object(["id": .string("s1"), "kind": .string("scripture"), "text": .string(v16), "font": .string("serif"),
                 "weight": .number(400), "size": .number(22), "color": .string("#FFFFFF"), "alignment": .string("left"),
                 "startNumber": .number(16), "verseNumbers": .string("gutter"),
                 "highlights": .array([.object(["id": .string("h1"), "start": .number(4), "end": .number(7)])])]),
        .object(["id": .string("g1"), "kind": .string("spacer"), "height": .number(48)]),
        textBlock("n1", "A thought", role: "body")
    ])

    /// bible-activity-defaults D9: `classic` measures in the bundled Playfair Display, not the system fallback.
    func testTheClassicFaceIsPlayfairDisplay() {
        XCTAssertEqual(ActivityViewerMapper.measuringFont(key: "classic", weight: 400, size: 18).familyName, "Playfair Display")
    }

    /// D13: a long themed page is measured at the line height it is drawn at (1.35), so its extent covers its last
    /// lines; the same page unthemed keeps the natural leading. Slate's face (Inter) has a natural line under
    /// 1.35 × size, so C-092 opens a gap between its lines.
    func testALongThemedPageIsMeasuredAtTheThemesLineHeight() {
        XCTAssertGreaterThan(Self.span(Self.longPage(themeId: "slate", font: "sans")),
                             Self.span(Self.longPage(themeId: nil, font: "sans")))
    }

    /// D13: Paper's face (Source Serif 4) has a natural line taller than 1.35 × size, so C-092's gap is zero and the
    /// page measures — and draws — at its natural leading.
    func testAFaceTallerThanTheThemesLineMeasuresAtItsNaturalLeading() {
        XCTAssertEqual(Self.span(Self.longPage(themeId: "paper", font: "serif")), Self.span(Self.longPage(themeId: nil, font: "serif")))
    }

    private static func longPage(themeId: String?, font: String) -> ActivityDocument {
        ActivityDocumentFixture.text(objectText: String(repeating: "word ", count: 90), themeId: themeId, verticalAnchor: "top")
            .updating { $0[path: ["content", "objects", .index(0), "font"]] = .string(font) }
    }

    // MARK: The scripture stack the thumbnail and the editor draw from

    func testTheDrawableBlocksAreTheStacksTextAndScriptureInOrder() {
        let drawn = BibleScripture.stackObjects(of: Self.flowDoc)
        let frames = BibleScripture.stack(of: Self.flowDoc)!.frames
        XCTAssertEqual(drawn.map(\.block.id), ["c1", "s1", "n1"], "the spacer draws nothing")
        XCTAssertEqual(drawn.map(\.object.listStyle), [nil, "bibleVerse", nil])
        XCTAssertEqual(drawn[1].object.transform.x, 220)
        XCTAssertEqual(drawn[1].object.transform.width, frames[1].width)
        XCTAssertEqual(drawn[1].object.transform.y, frames[1].y + frames[1].height / 2, accuracy: 0.01)
        XCTAssertEqual([drawn[1].object.transform.scale, drawn[1].object.transform.rotation], [1, 0])
        XCTAssertTrue(BibleScripture.stackObjects(of: ActivityDocument(raw: .null)).isEmpty)
    }

    private static func aligned(_ doc: ActivityDocument, _ value: String) -> ActivityDocument {
        doc.updating { $0[path: ["content", "verticalAlignment"]] = .string(value) }
    }

    /// D7: centre moves a short stack down the page, but a stack taller than 956 has no slack and reads top.
    func testCenterMovesAShortStackButNotATallOne() {
        func top(_ doc: ActivityDocument) -> Double { BibleScripture.stack(of: doc)!.frames[0].y }
        XCTAssertGreaterThan(top(Self.aligned(BibleEditorTests.bibleDoc, "center")), top(BibleEditorTests.bibleDoc))
        XCTAssertEqual(top(Self.aligned(BibleEditorTests.john3AllDoc, "center")), top(BibleEditorTests.john3AllDoc))
    }

    /// D7: the thumbnail places an aligned stack where the layout does; bottom leaves the 85 inset and the padding.
    func testBottomAndCenterPlaceTheThumbnailBlocks() {
        for value in ["center", "bottom"] {
            let doc = Self.aligned(BibleEditorTests.bibleDoc, value)
            let centres = BibleScripture.stack(of: doc)!.frames.map { $0.y + $0.height / 2 }
            XCTAssertEqual(ActivityThumbnail.objects(for: doc, in: .builtIn).map { Double($0.transform.position.y) }, centres, value)
        }
        let last = BibleScripture.stack(of: Self.aligned(BibleEditorTests.bibleDoc, "bottom"))!.frames.last!
        XCTAssertEqual(last.y + last.height, 956 - 85 - 32, accuracy: 0.5)
    }

    private static func span(_ doc: ActivityDocument) -> CGFloat {
        ActivityViewerMapper.objectExtent(of: doc, in: .builtIn).map { $0.upperBound - $0.lowerBound } ?? 0
    }
}
