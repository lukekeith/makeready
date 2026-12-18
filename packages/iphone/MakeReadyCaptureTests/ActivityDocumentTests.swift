import XCTest
@testable import MakeReady

final class ActivityDocumentTests: XCTestCase {
    func testASaveKeepsTheStyleTheMarkerAndTheGround() {
        let opened = ActivityDocument.poll(.empty, background: "#2D5A50").updating { raw in
            raw[path: ["style"]] = .object(["ink": .string("#F3EAD6"), "accent": .string("#C9A96A"), "font": .string("classic")])
            raw[path: ["lessonTheme"]] = .string("evergreen")
        }
        var content = PollContent.empty
        content.question = "Where did you notice God this week?"
        let saved = ActivityDocument.poll(content, background: opened.background.color, previous: opened)
        XCTAssertEqual(saved.pageStyle, ActivityPageStyle(ink: "#F3EAD6", accent: "#C9A96A", font: "classic"))
        XCTAssertEqual([saved.lessonTheme, saved.background.color], ["evergreen", "#2D5A50"])
        XCTAssertNil(ActivityDocument.poll(content, background: "#2D5A50", previous: nil).raw[path: ["style"]])
        XCTAssertEqual(ActivityDocument.write(.empty, background: "#1A2E25", previous: opened).pageStyle?.ink, "#F3EAD6")
        XCTAssertEqual(ActivityDocument.youtube(videoId: "abc", startSeconds: 5, previous: opened, background: "#1F3B2F", videoTitle: "T").lessonTheme, "evergreen")
        XCTAssertNil(opened.updating { $0[path: ["style"]] = .object(["ink": .string("#FFFFFF")]) }.pageStyle)
        let pale = ActivityDocument.poll(.empty, background: "#EBE7C6").background
        for kind in ["poll", "write", "youtube"] { XCTAssertEqual(ActivitiesEditorMapper.toolbarTone(forKind: kind, background: pale, in: .builtIn), .dark, kind) }
    }

    func testStoredGroundIsNilWhenTheDocumentStoresNone() {
        XCTAssertEqual(ActivityDocument.poll(.empty, background: "#2D5A50").storedGround, "#2D5A50")
        XCTAssertNil(ActivityDocument(raw: .object(["kind": .string("poll")])).storedGround)
    }

    private enum Fixture {
        static let quiz = #"""
        {"schemaVersion":1,"kind":"quiz","background":{"color":"#000000"},"content":{"type":"quiz"},"actions":[]}
        """#
        static let textSchemaV2 = #"""
        {"schemaVersion":2,"kind":"text","background":{"color":"#000000"},
         "content":{"type":"canvas","objects":[]},"actions":[],
         "fallback":{"title":"Newer page","body":"Please update."}}
        """#
        static let textMissingObjects = #"""
        {"schemaVersion":1,"kind":"text","background":{"color":"#000000"},
         "content":{"type":"canvas","verticalAnchor":"center"},"actions":[]}
        """#
        static let textWithFutureFields = #"""
        {"schemaVersion":1,"kind":"text","futureField":"kept","background":{"color":"#0E4A4D"},
         "content":{"type":"canvas","verticalAnchor":"center","objects":[
           {"id":"o1","text":"Hello","font":"serif","weight":700,"size":26,"lineHeight":1.25,
            "color":"#FFFFFF","alignment":"left","glow":"soft",
            "transform":{"x":220,"y":478,"width":392,"scale":1,"rotation":0}}]},
         "actions":[]}
        """#
        static let textWithUnknownAction = #"""
        {"schemaVersion":1,"kind":"text","background":{"color":"#0E4A4D"},
         "content":{"type":"canvas","objects":[]},
         "actions":[{"id":"a1","kind":"openUrl","label":"Open","placement":"inline","payload":{"url":"https://x.org"}},
                    {"id":"a2","kind":"teleport","label":"Beam","placement":"pinned"}]}
        """#
    }

    private func decode(_ json: String) throws -> ActivityDocument {
        try JSONDecoder().decode(ActivityDocument.self, from: Data(json.utf8))
    }

    // MARK: Theme (text-themes D2, D11)

    func testThemeAccessorsRoundTrip() throws {
        var doc = try decode(Fixture.textWithFutureFields); doc.themeId = "paper"; doc.textObjects[0].themeOverrides = ["color"]
        let back = try JSONDecoder().decode(ActivityDocument.self, from: JSONEncoder().encode(doc))
        XCTAssertEqual(back.themeId, "paper"); XCTAssertEqual(back.textObjects[0].themeOverrides, ["color"])
        XCTAssertEqual(back.raw[path: ["content", "objects", 0, "glow"]], .string("soft")); XCTAssertEqual(back.raw[path: ["futureField"]], .string("kept"))
        doc.themeId = nil; XCTAssertNil(doc.raw[path: ["theme"]])
    }

    // MARK: Cover (lesson-cover D2, D7, D8, D13, D18)

    func testACoverDecodesWithItsThemeAndTexts() throws {
        let doc = try decode(##"{"schemaVersion":1,"kind":"cover","background":{"color":"#1C1C1E"},"actions":[],"chrome":{"topAction":"none"},"fallback":{"title":"x","body":"y"},"content":{"type":"cover","theme":"bottom","eyebrow":{"text":null},"title":{"font":"serif"},"subtitle":{"text":"Grace","color":"#FF0000"}}}"##)
        guard case .cover(let c) = doc.renderable else { return XCTFail("not a cover") }
        XCTAssertEqual(c.theme, .band); XCTAssertNil(c.eyebrowText); XCTAssertEqual(c.subtitleText, "Grace")
        XCTAssertEqual(c.titleStyle.font, "serif"); XCTAssertEqual(c.subtitleStyle.color, "#FF0000")
    }

    func testAMalformedCoverFallsBack() throws {
        let doc = try decode(##"{"schemaVersion":1,"kind":"cover","background":{"color":"#1C1C1E"},"actions":[],"fallback":{"title":"x","body":"y"},"content":{"type":"cover","theme":7}}"##)
        guard case .fallback = doc.renderable else { return XCTFail("not a fallback") }
    }

    func testAnUnknownCoverIdDecodesAsACoverKeepingItsRawValue() throws {
        let doc = try decode(##"{"schemaVersion":1,"kind":"cover","background":{"color":"#1C1C1E"},"actions":[],"fallback":{"title":"x","body":"y"},"content":{"type":"cover","theme":"lighthouse"}}"##)
        guard case .cover(let c) = doc.renderable else { return XCTFail("not a cover") }
        XCTAssertEqual(c.theme.rawValue, "lighthouse")
    }

    func testATitleOfDayNIsNotShown() {
        XCTAssertFalse(CoverContent.showsTitle(nil)); XCTAssertFalse(CoverContent.showsTitle("  "))
        XCTAssertFalse(CoverContent.showsTitle("Day 4")); XCTAssertTrue(CoverContent.showsTitle("Grace"))
    }

    private func decodeCover(_ content: String) throws -> CoverContent {
        let json = ##"{"schemaVersion":1,"kind":"cover","background":{"color":"#1C1C1E"},"actions":[],"fallback":{"title":"x","body":"y"},"content":\##(content)}"##
        guard case .cover(let c) = try decode(json).renderable else { throw NSError(domain: "not a cover", code: 0) }
        return c
    }

    func testLegacyThemesReadAsNewDesigns() throws {
        XCTAssertEqual(try decodeCover(#"{"type":"cover","theme":"top","eyebrow":{"text":"W1"},"title":{},"subtitle":{"text":""}}"#).theme, .numeral)
        XCTAssertEqual(try decodeCover(#"{"type":"cover","theme":"bottom","eyebrow":{},"title":{},"subtitle":{"text":""}}"#).theme, .band)
        // D22 (Task 13): an unknown id is kept, not thrown.
        XCTAssertEqual(try decodeCover(#"{"type":"cover","theme":"left","eyebrow":{},"title":{},"subtitle":{"text":""}}"#).theme.rawValue, "left")
    }

    func testSwitchesAndFormatDefault() throws {
        let c = try decodeCover(#"{"type":"cover","theme":"halo","eyebrow":{},"title":{},"subtitle":{"text":""}}"#)
        XCTAssertTrue(c.eyebrowVisible); XCTAssertTrue(c.subtitleVisible); XCTAssertEqual(c.eyebrowFormat, .day)
        let off = try decodeCover(#"{"type":"cover","theme":"halo","eyebrow":{"visible":false,"format":"year"},"title":{},"subtitle":{"text":"","visible":false}}"#)
        XCTAssertFalse(off.eyebrowVisible); XCTAssertFalse(off.subtitleVisible); XCTAssertEqual(off.eyebrowFormat, .year)
        let unknown = try decodeCover(#"{"type":"cover","theme":"halo","eyebrow":{"format":"fortnight"},"title":{},"subtitle":{"text":""}}"#)
        XCTAssertEqual(unknown.eyebrowFormat, .day)
    }

    func testNewCoverShape() {
        let raw = ActivityDocument.cover().raw
        XCTAssertEqual(raw[path: ["content", "theme"]], .string("middle"))
        XCTAssertEqual(raw[path: ["content", "eyebrow"]], .object(["visible": .bool(true), "format": .string("day")]))
        XCTAssertEqual(raw[path: ["content", "subtitle", "visible"]], .bool(true))
        XCTAssertEqual(raw[path: ["background"]], .object(["color": .string("#1C1C1E")]))
    }

    func testANewCoverHasTheSpecDefaults() {
        let raw = ActivityDocument.cover().raw
        XCTAssertEqual(raw[path: ["kind"]], .string("cover"))
        XCTAssertEqual(raw[path: ["background", "color"]], .string("#1C1C1E"))
        XCTAssertNil(raw[path: ["content", "eyebrow", "text"]])
        XCTAssertEqual(raw[path: ["content", "subtitle", "text"]], .string(""))
        XCTAssertEqual(ActivityDocument.coverTitle, "Cover sheet")
        XCTAssertTrue(ActivityEntry.isOpenable("cover"))
    }

    func testUnknownKindHigherVersionAndMalformedAllFallBack() throws {
        for json in [Fixture.quiz, Fixture.textSchemaV2, Fixture.textMissingObjects] {
            let doc = try JSONDecoder().decode(ActivityDocument.self, from: Data(json.utf8))
            guard case .fallback(let title, _) = doc.renderable else { return XCTFail("expected fallback for \(json.prefix(40))") }
            XCTAssertFalse(title.isEmpty)
        }
    }

    func testFallbackUsesTheDocumentsOwnCopyElseTheDefaults() throws {
        guard case .fallback(let title, let body) = try decode(Fixture.textSchemaV2).renderable else { return XCTFail("expected fallback") }
        XCTAssertEqual(title, "Newer page")
        XCTAssertEqual(body, "Please update.")
        guard case .fallback(let defaultTitle, let defaultBody) = try decode(Fixture.quiz).renderable else { return XCTFail("expected fallback") }
        XCTAssertEqual(defaultTitle, "A new activity")
        XCTAssertEqual(defaultBody, "Update the app to see this.")
    }

    func testKnownTextDocumentIsACanvas() throws {
        guard case .canvas(let canvas) = try decode(Fixture.textWithFutureFields).renderable else { return XCTFail("expected canvas") }
        XCTAssertEqual(canvas.objects.map(\.text), ["Hello"])
        XCTAssertEqual(canvas.objects.first?.font, "serif")
        XCTAssertEqual(canvas.objects.first?.transform.width, 392)
    }

    func testUnknownFieldsSurviveAnEditAndSave() throws {
        let doc = try JSONDecoder().decode(ActivityDocument.self, from: Data(Fixture.textWithFutureFields.utf8))
        let edited = doc.updating { $0[path: ["content", "objects", 0, "text"]] = .string("Edited") }
        let out = try JSONSerialization.jsonObject(with: JSONEncoder().encode(edited)) as! [String: Any]
        XCTAssertEqual(out["futureField"] as? String, "kept")
        XCTAssertEqual(((out["content"] as! [String: Any])["objects"] as! [[String: Any]])[0]["glow"] as? String, "soft")
        guard case .canvas(let canvas) = edited.renderable else { return XCTFail("expected canvas") }
        XCTAssertEqual(canvas.objects.first?.text, "Edited")
    }

    func testUnknownActionKindDecodesAndIsSkipped() throws {
        let doc = try decode(Fixture.textWithUnknownAction)
        XCTAssertEqual(doc.actions.map(\.id), ["a1"])
        let out = try JSONSerialization.jsonObject(with: JSONEncoder().encode(doc)) as! [String: Any]
        XCTAssertEqual((out["actions"] as! [[String: Any]]).count, 2)
    }

    // MARK: - activity-preview-edit D24: a canvas Bible page reads as flow

    private func bible(version: Int = 1, objects: String) -> String {
        #"{"schemaVersion":\#(version),"kind":"bible","content":{"type":"canvas","objects":\#(objects)},"actions":[]}"#
    }
    private static let oneObject = #"[{"id":"o1","text":"Grace","transform":{"x":220,"y":100,"width":376,"scale":1,"rotation":0}}]"#

    /// Objects this build can't read, or a newer schema, stay the fallback page, byte for byte.
    func testABiblePageThisBuildCannotReadStaysTheFallbackPage() throws {
        for json in [bible(objects: #"[{"id":"o1","text":"No transform"}]"#), bible(version: 2, objects: Self.oneObject)] {
            let doc = try decode(json)
            guard case .fallback = doc.renderable else { return XCTFail("expected fallback for \(json)") }
            XCTAssertEqual(doc.raw, try JSONDecoder().decode(JSONValue.self, from: Data(json.utf8)))
            XCTAssertFalse(ActivitiesEditorMapper.isEditable(doc))
        }
    }

    func testABibleCanvasBecomesFlowAndATextCanvasDoesNot() throws {
        let page = try decode(bible(objects: Self.oneObject))
        XCTAssertEqual(page.flow?.blocks.map(\.text), ["Grace"])
        XCTAssertTrue(ActivitiesEditorMapper.isEditable(page))
        XCTAssertNil(try decode(Fixture.textWithFutureFields).flow)
    }

    func testUTF16OffsetsAfterEmoji() {
        let obj = TextObject.fixture(text: "🙏 Pray now")
        let range = obj.utf16Range(start: 3, end: 8)!
        XCTAssertEqual(String(obj.text[range]), "Pray ")
    }

    func testUTF16RangeRejectsOutOfBoundsAndSplitSurrogates() {
        let obj = TextObject.fixture(text: "🙏 Pray now")
        XCTAssertNil(obj.utf16Range(start: 3, end: 99))
        XCTAssertNil(obj.utf16Range(start: 1, end: 3))
    }

    // MARK: - text-activity-v2: background.gradient

    private func background(_ json: String) throws -> ActivityDocument {
        try decode(#"{"schemaVersion":1,"kind":"text","background":"# + json +
                   #","content":{"type":"canvas","objects":[]},"actions":[]}"#)
    }

    func testAGradientDecodes() throws {
        let doc = try background(##"{"color":"#1B1F4A","gradient":{"style":"blobs","base":"#1B1F4A","blobs":[{"x":0.2,"y":1.4,"r":0.6,"color":"#3B4BA8"}]}}"##)
        XCTAssertEqual(doc.background.gradient?.base, "#1B1F4A")
        XCTAssertEqual(doc.background.gradient?.blobs.first?.y, 1.4)
        XCTAssertEqual(doc.background.gradient?.hidden, false)
    }

    func testAnUnknownStyleIsIgnoredAndReEncodedUnchanged() throws {
        let doc = try background(##"{"color":"#1B1F4A","gradient":{"style":"mesh","points":[1,2]}}"##)
        XCTAssertNil(doc.background.gradient)
        XCTAssertEqual(doc.background.color, "#1B1F4A")
        let reencoded = try JSONDecoder().decode(ActivityDocument.self, from: JSONEncoder().encode(doc))
        XCTAssertEqual(reencoded.raw, doc.raw)
        XCTAssertEqual(reencoded.raw[path: ["background", "gradient", "style"]], .string("mesh"))
    }

    func testAMalformedGradientKeepsTheRestOfTheBackground() throws {
        let doc = try background(##"{"color":"#224466","gradient":"nope","wash":{"color":"#000000","opacity":0.4}}"##)
        XCTAssertEqual(doc.background.color, "#224466")
        XCTAssertEqual(doc.background.wash?.opacity, 0.4)
        XCTAssertNil(doc.background.gradient)
    }

    func testAGradientWritesBackAsJSON() throws {
        let gradient = ActivityBackground.Gradient(base: "#1B1F4A", hidden: true,
                                                   blobs: [.init(x: 0.1, y: 0.2, r: 0.5, color: "#3B4BA8")])
        let doc = ActivityDocument(raw: .object(["background": .object(["color": .string("#1B1F4A"), "gradient": gradient.jsonValue])]))
        XCTAssertEqual(doc.background.gradient, gradient)
    }

    // MARK: - Write (write-activity D8, D9, D10)

    func testWriteDecodesNewShapeWithDefaults() throws {
        let json = ##"{"schemaVersion":1,"kind":"write","background":{"color":"#0E4A4D"},"chrome":{"topAction":"none"},"fallback":{"title":"Write","body":"T"},"content":{"type":"write","prompt":{"text":"T"}}}"##
        let doc = try JSONDecoder().decode(ActivityDocument.self, from: Data(json.utf8))
        guard case .write(let w) = doc.renderable else { return XCTFail("not a write") }
        XCTAssertEqual(w.title, "T"); XCTAssertEqual(w.description, ""); XCTAssertTrue(w.responseRequired)
    }

    func testLegacyWritePromptReadsItsText() throws {
        let json = ##"{"schemaVersion":1,"kind":"write","background":{"color":"#FFFFFF"},"chrome":{"topAction":"none"},"fallback":{"title":"Write","body":""},"content":{"type":"write","prompt":{"id":"p","text":"Title\nHelp","transform":{"x":0,"y":0,"width":300,"rotation":0},"font":{"family":"Inter","size":28,"weight":700,"color":"#000000"}},"placeholder":"Type here"}}"##
        let doc = try JSONDecoder().decode(ActivityDocument.self, from: Data(json.utf8))
        guard case .write(let w) = doc.renderable else { return XCTFail("not a write") }
        XCTAssertEqual(w.title, "Title\nHelp"); XCTAssertEqual(w.placeholder, "Type here"); XCTAssertTrue(w.responseRequired)
    }

    func testWriteBuilderWritesTheD8Envelope() throws {
        let doc = ActivityDocument.write(WriteContent(title: "T", description: "", responseRequired: false), background: "#123456")
        let back = try JSONDecoder().decode(ActivityDocument.self, from: JSONEncoder().encode(doc))
        guard case .write(let w) = back.renderable else { return XCTFail() }
        XCTAssertEqual(w.title, "T"); XCTAssertFalse(w.responseRequired)
        XCTAssertNil(doc.raw[path: ["content", "description"]])
        XCTAssertNil(doc.raw[path: ["content", "prompt", "font"]])
        XCTAssertEqual(doc.raw[path: ["fallback", "title"]], .string("Write"))
        XCTAssertEqual(doc.raw[path: ["fallback", "body"]], .string("T"))
        XCTAssertTrue(WriteContent.empty.isEmpty); XCTAssertTrue(WriteContent.empty.responseRequired)
    }

    // MARK: - Poll (poll-activity D13, D19a)

    func testPollDecodesWithDefaults() throws {
        let json = ##"{"schemaVersion":1,"kind":"poll","background":{"color":"#0E4A4D"},"chrome":{"topAction":"none"},"fallback":{"title":"Poll","body":""},"content":{"type":"poll","prompt":{"text":"Q"},"options":[{"id":"a","label":"A"}]}}"##
        let doc = try JSONDecoder().decode(ActivityDocument.self, from: Data(json.utf8))
        guard case .poll(let p) = doc.renderable else { return XCTFail("not a poll") }
        XCTAssertEqual(p.question, "Q"); XCTAssertEqual(p.options.map(\.label), ["A"])
        XCTAssertFalse(p.multiple); XCTAssertTrue(p.responseRequired); XCTAssertTrue(p.showResults); XCTAssertEqual(p.description, "")
    }

    func testEmptyPollRoundTrips() throws {
        let doc = ActivityDocument.poll(.empty, background: "#0E4A4D")
        let back = try JSONDecoder().decode(ActivityDocument.self, from: JSONEncoder().encode(doc))
        guard case .poll(let p) = back.renderable else { return XCTFail() }
        XCTAssertTrue(p.isEmpty); XCTAssertTrue(p.showResults); XCTAssertTrue(p.responseRequired)
    }

    func testPollBuilderWritesTheD13EnvelopeAndOmitsAnEmptyDescription() {
        let doc = ActivityDocument.poll(.empty, background: "#0E4A4D")
        XCTAssertEqual(doc.raw[path: ["kind"]], .string("poll"))
        XCTAssertEqual(doc.raw[path: ["background", "color"]], .string("#0E4A4D"))
        XCTAssertEqual(doc.raw[path: ["chrome", "topAction"]], .string("none"))
        XCTAssertEqual(doc.raw[path: ["fallback", "title"]], .string("Poll"))
        XCTAssertEqual(doc.raw[path: ["fallback", "body"]], .string(""))
        XCTAssertEqual(doc.raw[path: ["content", "prompt", "text"]], .string(""))
        XCTAssertEqual(doc.raw[path: ["content", "options"]], .array([]))
        XCTAssertEqual(doc.raw[path: ["content", "multiple"]], .bool(false))
        XCTAssertNil(doc.raw[path: ["content", "description"]])
    }

    func testPollBuilderWritesDescriptionAndQuestionFallback() {
        let content = PollContent(question: "Q?", description: "More", options: [.init(id: "a", label: "A")],
                                  multiple: true, responseRequired: false, showResults: false)
        let doc = ActivityDocument.poll(content, background: "#000000")
        XCTAssertEqual(doc.raw[path: ["content", "description", "text"]], .string("More"))
        XCTAssertEqual(doc.raw[path: ["fallback", "body"]], .string("Q?"))
        XCTAssertEqual(doc.raw[path: ["content", "options"]], .array([.object(["id": .string("a"), "label": .string("A")])]))
        guard case .poll(let back) = doc.renderable else { return XCTFail("not a poll") }
        XCTAssertEqual(back, content)
    }

    func testPollKeepsUnknownFieldsInRaw() throws {
        let json = ##"{"schemaVersion":1,"kind":"poll","futureField":"kept","background":{"color":"#000000"},"content":{"type":"poll","prompt":{"text":"Q"},"options":[],"extra":1}}"##
        let doc = try JSONDecoder().decode(ActivityDocument.self, from: Data(json.utf8))
        XCTAssertEqual(doc.raw[path: ["futureField"]], .string("kept"))
        XCTAssertEqual(doc.raw[path: ["content", "extra"]], .number(1))
    }

    /// youtube-activity D11, F17: the builder writes the envelope and keeps a stored `endSeconds`.
    func testYoutubeDocumentKeepsEndSeconds() {
        let previous = ActivityDocument.youtube(videoId: "GQI72THyO5I", startSeconds: nil, previous: nil, background: "#000000", videoTitle: "")
            .updating { if case .object(var o) = $0, case .object(var c)? = o["content"] { c["endSeconds"] = .number(120); o["content"] = .object(c); $0 = .object(o) } }
        let doc = ActivityDocument.youtube(videoId: "GQI72THyO5I", startSeconds: 90, previous: previous, background: "#000000", videoTitle: "Genesis")
        guard case .youtube(let clip) = doc.renderable else { return XCTFail("not youtube") }
        XCTAssertEqual(clip.startSeconds, 90)
        XCTAssertEqual(clip.endSeconds, 120)
        XCTAssertEqual(doc.raw[path: [.key("fallback"), .key("body")]], .string("Genesis"))
        XCTAssertEqual(doc.raw[path: [.key("fallback"), .key("title")]], .string("YouTube"))
        XCTAssertEqual(doc.raw[path: [.key("chrome"), .key("topAction")]], .string("none"))
    }

    func testEmptyYoutubeDocumentOmitsStartAndEnd() {
        let doc = ActivityDocument.youtube(videoId: "", startSeconds: nil, previous: nil, background: "#000000", videoTitle: "")
        guard case .youtube(let clip) = doc.renderable else { return XCTFail("not youtube") }
        XCTAssertEqual(clip.youtubeVideoId, "")
        XCTAssertNil(clip.startSeconds)
        XCTAssertNil(clip.endSeconds)
        XCTAssertNil(doc.raw[path: [.key("content"), .key("startSeconds")]])
    }
}

extension TextObject {
    static func fixture(text: String) -> TextObject {
        TextObject(id: "o1", text: text, font: "sans", weight: 400, size: 16, lineHeight: 1.2, color: "#FFFFFF",
                   alignment: "left", transform: .init(x: 220, y: 478, width: 392, scale: 1, rotation: 0),
                   marks: [], highlights: [])
    }
}
