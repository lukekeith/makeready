import SwiftUI
import XCTest
@testable import MakeReady

/// text-activity Task 27 (D9, D11, D23, D25, §iphone "Viewer", §Contract): the viewer's pure mapping
/// from a loaded lesson version and the engine to `ActivitiesPlayerScreen.State`.
@MainActor
final class ActivityViewerMapperTests: XCTestCase {

    /// D23: the page list is the activities, in lesson order, plus the completion page; an unknown
    /// kind takes a page and shows `fallback` (D11).
    func testPagesAreActivitiesPlusTheEndPage() {
        let s = ActivityViewerMapper.state(payload: .fixture(kinds: ["text", "video", "quiz"]), engine: .fixture(pages: 4), viewport: 440, playback: .idle, catalogue: .builtIn)
        XCTAssertEqual(s.pageKinds, ["canvas", "video", "fallback", "end"])
    }

    /// R6/P5: the bounce is its own state field; `drag` stays the pager's, so a neighbour never slides in and the
    /// last page's clamp holds.
    func testBounceOvershootPassesThroughAndLeavesDragAlone() {
        var engine = ViewerEngine.fixture(pages: 3)
        engine.overshoot = 20
        let s = ActivityViewerMapper.state(payload: .fixture(kinds: ["text", "text"]), engine: engine, viewport: 440, playback: .idle, catalogue: .builtIn)
        XCTAssertEqual(s.overshoot, 20)
        XCTAssertEqual(s.drag, 0)
        engine.anchor = 2
        engine.drag = 30
        let last = ActivityViewerMapper.state(payload: .fixture(kinds: ["text", "text"]), engine: engine, viewport: 440, playback: .idle, catalogue: .builtIn)
        XCTAssertEqual(last.drag, 0)
        XCTAssertEqual(last.overshoot, 20)
    }

    /// poll-activity D19e: a poll is its own page kind, not the fallback an unknown kind takes.
    func testViewerRendersPoll() {
        let s = ActivityViewerMapper.state(payload: .fixture(kinds: ["poll"]), engine: .fixture(pages: 2), viewport: 440, playback: .idle, catalogue: .builtIn)
        XCTAssertEqual(s.pageKinds, ["poll", "end"])
    }

    /// D19e: the container hosts the poll's own content on its page (index 1 here), so a viewer that still
    /// drew the fallback has nothing to host; no other page, and no non-poll activity, is a poll.
    func testViewerHostsThePollContentOnItsPage() {
        let payload = LessonVersionPayload.fixture(kinds: ["text", "poll"])
        XCTAssertEqual(ActivityViewerMapper.poll(at: 1, in: payload)?.question, "Which?")
        XCTAssertEqual(ActivityViewerMapper.poll(at: 1, in: payload).map(PollActivityMapper.state)?.answers, ["A", "B"])
        XCTAssertNil(ActivityViewerMapper.poll(at: 0, in: payload))
        XCTAssertNil(ActivityViewerMapper.poll(at: 2, in: payload))
        XCTAssertEqual(ActivityViewerMapper.state(payload: payload, engine: .fixture(pages: 3), viewport: 440, playback: .idle, catalogue: .builtIn).pageTitles[1], "")
    }

    /// write-activity D16: the container hosts the write page at its own index only; an index that is
    /// not a write page is `EmptyView`.
    func testWritePageIsHostedAtItsIndexOnly() {
        let payload = LessonVersionPayload.fixture(kinds: ["text", "write"])
        let app = AppState.shared
        app.lessonVersions.upsert(payload.version)
        payload.activities.forEach { app.activities.upsert($0) }
        defer {
            payload.activities.forEach { _ = app.activities.remove($0.id) }
            _ = app.lessonVersions.remove(payload.version.id)
        }
        let model = ActivityViewerContainer.Model(lessonVersionId: payload.version.id, activityId: "a0")
        XCTAssertTrue(model.hasWritePage(at: 1))
        XCTAssertFalse(model.hasWritePage(at: 0))
        XCTAssertFalse(model.hasWritePage(at: 2))
    }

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

    func testACoverIsTheFirstPage() {
        let payload = LessonVersionPayload.fixture(kinds: ["cover", "text"])
        guard case .activity(let first)? = ActivityViewerMapper.pages(payload).first,
              case .cover = first.document.renderable else { return XCTFail("cover not first") }
    }

    /// The cover is hosted at its own index only, and reads its day from the lesson in `AppState`.
    func testTheCoverPageIsHostedAtItsIndexOnly() {
        let payload = LessonVersionPayload.fixture(kinds: ["cover", "text"])
        let app = AppState.shared
        app.lessonVersions.upsert(payload.version)
        payload.activities.forEach { app.activities.upsert($0) }
        defer {
            payload.activities.forEach { _ = app.activities.remove($0.id) }
            _ = app.lessonVersions.remove(payload.version.id)
        }
        let model = ActivityViewerContainer.Model(lessonVersionId: payload.version.id, activityId: "a0")
        XCTAssertTrue(model.hasCoverPage(at: 0))
        XCTAssertFalse(model.hasCoverPage(at: 1))
        XCTAssertNotNil(ActivityViewerMapper.cover(at: 0, in: payload))
        XCTAssertNil(ActivityViewerMapper.cover(at: 1, in: payload))
    }

    /// The day is never invented: a lesson that `AppState` doesn't hold has none (F11).
    func testTheDayIsTheLessonsPositionOrNothing() {
        let lesson = try! JSONDecoder.apiDecoder.decode(Lesson.self, from: Data(
            ##"{"id":"lday","position":3,"activities":[],"createdAt":"2026-12-01T00:00:00Z","updatedAt":"2026-12-01T00:00:00Z"}"##.utf8))
        AppState.shared.lessons.upsert(lesson)
        defer { _ = AppState.shared.lessons.remove("lday") }
        XCTAssertEqual(ActivityViewerContainer.Model.day(ofLesson: "lday"), 3)
        XCTAssertNil(ActivityViewerContainer.Model.day(ofLesson: "not-in-app-state"))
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

    /// Agent walk round 1: the player reads page grounds cache-first, so the viewer must fetch each page's picture —
    /// the cover's included — or a version opened cold (calendar Preview) draws only the wash.
    func testTheViewerFetchesEveryPagesGroundPictureOnce() {
        let image: JSONValue = .object(["mediaId": .string("m1")])
        let cover = ContentActivity(id: "a0", lessonVersionId: "v1", activityKey: "k0", position: 0, kind: "cover", title: "Cover",
                                    document: ActivityDocument.cover().updating { $0[path: ["background", "image"]] = image },
                                    estimatedSeconds: nil)
        let base = LessonVersionPayload.activity(1, kind: "text", content: .object(["objects": .array([])]))
        let text = ContentActivity(id: "a1", lessonVersionId: "v1", activityKey: "k1", position: 1, kind: "text", title: "text",
                                   document: base.document.updating { $0[path: ["background", "image"]] = image },
                                   estimatedSeconds: nil)
        let plain = LessonVersionPayload.activity(2, kind: "text", content: .object(["objects": .array([])]))
        let media = ["m1": MediaMapEntry(url: "https://cdn/m1.jpg", width: nil, height: nil, kind: "image",
                                         playbackUrl: nil, posterUrl: nil, durationSeconds: nil, uploaderName: nil)]
        XCTAssertEqual(ActivityViewerMapper.groundImageURLs(.payload([cover, text, plain], media: media)), ["https://cdn/m1.jpg"])
        XCTAssertEqual(ActivityViewerMapper.groundImageURLs(.payload([cover, text, plain], media: [:])), [])
    }

    /// §iphone "Viewer": the active page and one neighbour each side are mounted.
    func testOnlyActiveAndNeighboursMount() {
        XCTAssertEqual(ActivityViewerMapper.mountedPages(active: 3, count: 8), [2, 3, 4])
        XCTAssertEqual(ActivityViewerMapper.mountedPages(active: 0, count: 8), [0, 1])
        XCTAssertEqual(ActivityViewerMapper.mountedPages(active: 7, count: 8), [6, 7])
    }

    /// §Contract: with no `presenter` in the document, the presenter row is the video's uploader.
    func testPresenterFallsBackToUploader() {
        let s = ActivityViewerMapper.state(payload: .fixtureVideo(presenter: nil, uploaderName: "Ana Ruiz"), engine: .fixture(pages: 2), viewport: 440, playback: .idle, catalogue: .builtIn)
        XCTAssertEqual(s.pagePresenterNames.first, "Ana Ruiz")
    }

    /// write-activity D16: a `write` page is its own hosted page — the screen draws only the ground, the
    /// container hosts the content in the write slot; the page is the viewport tall, as a poll page is.
    func testViewerWritePageIsHosted() {
        let payload = LessonVersionPayload.fixture(kinds: ["write"])
        let s = ActivityViewerMapper.state(payload: payload, engine: .fixture(pages: 2), viewport: 440, playback: .idle, catalogue: .builtIn)
        XCTAssertEqual(s.pageKinds.first, "write")
        XCTAssertEqual(s.objectPages, [])
        XCTAssertEqual(s.pagePlaceholders.first, "")
        XCTAssertEqual(s.sheetKind, "")
        XCTAssertEqual(ActivityViewerMapper.write(at: 0, in: payload)?.title, "What stood out?")
        XCTAssertNil(ActivityViewerMapper.write(at: 1, in: payload))
        XCTAssertEqual(ActivityViewerMapper.pageHeights(payload, size: CGSize(width: 440, height: 956), catalogue: .builtIn).first, 956)
    }

    /// write-activity D16: a legacy `textObject` write is hosted as the write page too, its prompt text as the title.
    func testLegacyWriteIsHostedInTheViewer() throws {
        let legacy = try JSONDecoder().decode(ActivityDocument.self, from: Data(ActivitiesEditorMapperTests.legacyWriteJSON.utf8))
        let activity = ContentActivity(id: "a0", lessonVersionId: "v1", activityKey: "k0", position: 0, kind: "write",
                                       title: "Write", document: legacy, estimatedSeconds: nil)
        let payload = LessonVersionPayload.payload([activity], media: [:])
        XCTAssertEqual(ActivityViewerMapper.state(payload: payload, engine: .fixture(pages: 2), viewport: 440, playback: .idle, catalogue: .builtIn).pageKinds, ["write", "end"])
        XCTAssertEqual(ActivityViewerMapper.write(at: 0, in: payload)?.title, "Title\nHelp")
    }

    /// Agent walk round 1 (Close under the status bar): the viewer ignores the safe area, so its proxy reads 0;
    /// the window's insets win, edge by edge, and with no window the proxy's stand.
    func testViewerInsetsTakeTheWindowsWhenTheProxyReadsZero() {
        let insets = ActivityViewerContainer.viewerInsets(proxy: EdgeInsets(),
                                                          window: UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0))
        XCTAssertEqual(insets.top, 62)
        XCTAssertEqual(insets.bottom, 34)
        let proxyOnly = ActivityViewerContainer.viewerInsets(proxy: EdgeInsets(top: 59, leading: 0, bottom: 34, trailing: 0),
                                                             window: nil)
        XCTAssertEqual(proxyOnly.top, 59)
    }

    /// A D10-shaped scripture page: numbered from 16, one highlight, and the `reference` the object quotes.
    private static let bibleDoc: ActivityDocument = {
        let json = ##"{"schemaVersion":1,"kind":"bible","background":{"color":"#0E4A4D"},"content":{"type":"canvas","verticalAnchor":"top","objects":[{"id":"s1","role":"scripture","text":"For God so loved the world\nthat he gave his only begotten Son","font":"serif","weight":400,"size":18,"color":"#FFFFFF","alignment":"left","listStyle":"bibleVerse","startNumber":16,"reference":{"start":{"book":43,"chapter":3,"verse":16},"end":{"book":43,"chapter":3,"verse":17},"translation":"ENGKJV"},"highlights":[{"id":"h1","start":4,"end":7}],"transform":{"x":220,"y":200,"width":376,"scale":1,"rotation":0}}]},"actions":[]}"##
        return try! JSONDecoder.apiDecoder.decode(ActivityDocument.self, from: Data(json.utf8))
    }()

    /// D10: the player maps a scripture object with its verse numbers and highlights but WITHOUT a `reference`
    /// channel — the state has no per-object reference, so C-092 draws no second citation line.
    func testThePlayerNeverDrawsTheScriptureReference() {
        let a = ContentActivity(id: "a0", lessonVersionId: "v1", activityKey: "k0", position: 0, kind: "bible",
                                title: "T", document: Self.bibleDoc, estimatedSeconds: nil)
        let s = ActivityViewerMapper.state(payload: .payload([a], media: [:]), engine: .fixture(pages: 2),
                                           viewport: 440, playback: .idle, catalogue: .builtIn)
        XCTAssertEqual(s.objectListStyles, ["bibleVerse"])
        XCTAssertEqual(s.objectStartNumbers, [16])
        XCTAssertEqual(s.highlightObjects, [0])
        XCTAssertTrue(s.pageReferences.allSatisfy { $0.isEmpty }, "the scripture's reference must not reach the page's reference line")
    }

    /// D29: a whole chapter's page is taller than the screen.
    func testAWholeChapterPageIsTallerThanTheScreen() {
        XCTAssertGreaterThan(BibleScripture.stack(of: BibleEditorTests.john3AllDoc)?.height ?? 0, 956)
        XCTAssertEqual(BibleScripture.stack(of: BibleEditorTests.bibleDoc)?.height, 956)
        XCTAssertNil(BibleScripture.stack(of: ActivityNewContainer.textDocument(title: "T")))
    }

    /// D26/D29/D30: the player gets a `bible` page with its height, laid-out flags and the page's own placement.
    func testThePlayerMapsATallBiblePage() {
        let a = ContentActivity(id: "a0", lessonVersionId: "v1", activityKey: "k0", position: 0, kind: "bible",
                                title: "T", document: BibleEditorTests.john3AllDoc, estimatedSeconds: nil)
        let s = ActivityViewerMapper.state(payload: .payload([a], media: [:]), engine: .fixture(pages: 2),
                                           viewport: 440, playback: .idle, catalogue: .builtIn)
        XCTAssertEqual(s.pageKinds, ["bible", "end"])
        XCTAssertGreaterThan(s.pageHeights[0], 956)
        XCTAssertEqual(s.pageHeights[1], 956)
        XCTAssertEqual(s.objectPageLaidOut, [true, true], "the page places every block (D5)")
        XCTAssertEqual(s.objectXs, [220, 220])
        let stack = BibleScripture.stack(of: BibleEditorTests.john3AllDoc)!
        XCTAssertEqual(s.objectYs.map { Double($0) }, stack.frames.map { $0.y + $0.height / 2 }, "the reference, then the passage below it")
        XCTAssertEqual(Double(s.pageHeights[0]), stack.height)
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

    /// Eight 240 spacers: a stack well over 956.
    static let tallFlowDoc: ActivityDocument = flowDocument((0..<8).map {
        .object(["id": .string("g\($0)"), "kind": .string("spacer"), "height": .number(240)])
    })

    private func payload(_ document: ActivityDocument) -> LessonVersionPayload {
        .payload([ContentActivity(id: "a0", lessonVersionId: "v1", activityKey: "k0", position: 0, kind: "bible",
                                  title: "T", document: document, estimatedSeconds: nil)], media: [:])
    }

    private func state(for document: ActivityDocument) -> ActivitiesPlayerScreen.State {
        ActivityViewerMapper.state(payload: payload(document), engine: .fixture(pages: 2), viewport: 440, playback: .idle, catalogue: .builtIn)
    }

    /// D5, D30, D35: a flow page is a `bible` page whose blocks are drawn where the stack puts them.
    func testAFlowPageDrawsItsBlocksAsThePagePlacesThem() {
        let s = state(for: Self.flowDoc)
        let frames = BibleScripture.stack(of: Self.flowDoc)!.frames
        XCTAssertEqual(s.pageKinds, ["bible", "end"])
        XCTAssertEqual(s.objectTexts, ["John 3:16", Self.v16, "A thought"])
        XCTAssertEqual(s.objectPageLaidOut, [true, true, true])
        XCTAssertEqual(s.objectListStyles, ["none", "bibleVerse", "none"])
        XCTAssertEqual(s.objectVerseNumbers[1], .gutter)
        XCTAssertEqual(s.objectStartNumbers[1], 16)
        XCTAssertEqual(s.objectYs[2], frames[3].y + frames[3].height / 2, accuracy: 0.01)
        XCTAssertEqual(s.highlightObjects, [1])
    }

    func testAFlowPageHandsEachBlockItsOwnLeadingAndTheStackWidth() {
        let s = state(for: Self.flowDoc)
        let frames = BibleScripture.stack(of: Self.flowDoc)!.frames
        XCTAssertEqual(s.objectLineHeights.count, 3)
        XCTAssertTrue(s.objectLineHeights.allSatisfy { $0 == nil }, "a block with no lineHeight passes nil")
        XCTAssertEqual(s.objectWidths, [frames[0].width, frames[1].width, frames[3].width])
        XCTAssertEqual(s.objectXs, [220, 220, 220])
    }

    /// D35: highlights and marks go through on a text block too.
    func testAFlowTextBlockKeepsItsHighlights() {
        var note = Self.textBlock("n1", "A thought", role: "body")
        if case .object(var fields) = note {
            fields["highlights"] = .array([.object(["id": .string("h2"), "start": .number(0), "end": .number(1)])])
            fields["marks"] = .array([.object(["start": .number(0), "end": .number(1), "kind": .string("bold")])])
            fields["lineHeight"] = .number(1.5)
            note = .object(fields)
        }
        let s = state(for: Self.flowDocument([note]))
        XCTAssertEqual(s.highlightObjects, [0])
        XCTAssertEqual(s.markObjects, [0])
        XCTAssertEqual(s.objectLineHeights, [1.5])
    }

    /// D30: actions are appended to a flow page as to any page.
    func testAFlowPageCarriesItsActions() {
        let action = JSONValue.object(["id": .string("x1"), "kind": .string("write"), "label": .string("Reflect"),
                                       "placement": .string("inline"), "payload": .object([:])])
        let s = state(for: Self.flowDocument([Self.textBlock("n1", "A thought", role: "body")], actions: [action]))
        XCTAssertEqual(s.actionIDs, ["x1"])
        XCTAssertEqual(s.actionPages, [0])
    }

    /// D1, D30: a closing spacer pushes the inline action down in the player, and the page grows to hold it.
    func testAClosingSpacerPushesTheInlineActionDown() throws {
        let action = JSONValue.object(["id": .string("x1"), "kind": .string("write"), "label": .string("Reflect"),
                                       "placement": .string("inline"), "payload": .object([:])])
        let spacers = ["g1", "g2"].map {
            JSONValue.object(["id": .string($0), "kind": .string("spacer"), "height": .number(240)])
        }
        let document = Self.flowDocument([Self.textBlock("n1", "A thought", role: "body")] + spacers, actions: [action])
        let stack = try XCTUnwrap(BibleScripture.stack(of: document))
        XCTAssertEqual(stack.height, 956, "a short stack, placed like a canvas page")
        let last = try XCTUnwrap(stack.frames.last)
        let bottom = last.y + last.height

        let s = state(for: document)
        XCTAssertEqual(s.pageContentBottoms.count, 2)
        XCTAssertEqual(Double(try XCTUnwrap(s.pageContentBottoms.first ?? nil)), bottom, accuracy: 0.01)
        XCTAssertNil(try XCTUnwrap(s.pageContentBottoms.last), "only a flow page states its bottom")

        // A 375 × 667 screen cannot hold the stack and its row: first block at 107 wu, the row 58 wu (less the
        // glyph's 10 pt) under the spacer and 44 pt tall, then 85 wu.
        let unit = 375.0 / 440
        let rowBottom = bottom + 58 + (44 - 10) / unit
        let height = (107 + rowBottom - stack.frames[0].y + 85) * unit
        XCTAssertGreaterThan(height, 667)
        let heights = ActivityViewerMapper.pageHeights(payload(document), size: CGSize(width: 375, height: 667), catalogue: .builtIn)
        XCTAssertEqual(heights[0], height, accuracy: 0.01)
    }

    func testALongFlowPageIsAsTallAsItsStack() {   // tallFlowDoc's stack is over 956
        let height = BibleScripture.stack(of: Self.tallFlowDoc)!.height
        XCTAssertGreaterThan(height, 956)
        XCTAssertEqual(ActivityViewerMapper.pageHeights(payload(Self.tallFlowDoc), size: CGSize(width: 440, height: 956), catalogue: .builtIn)[0], height, accuracy: 0.01)
    }

    func testAShortFlowPageIsPlacedAsACanvasPage() {
        let heights = ActivityViewerMapper.pageHeights(payload(Self.flowDoc), size: CGSize(width: 440, height: 956), catalogue: .builtIn)
        XCTAssertEqual(heights[0], 956, accuracy: 0.01)
    }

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

    /// D26/D27/D28: the player is handed the scripture's line height, verse-number mode and padding, so it draws the
    /// passage the way the editor and the thumbnail do; the citation carries its own (no verse numbers).
    func testThePlayerGetsTheScriptureLayoutInputs() {
        let a = ContentActivity(id: "a0", lessonVersionId: "v1", activityKey: "k0", position: 0, kind: "bible",
                                title: "T", document: BibleEditorTests.bibleDoc, estimatedSeconds: nil)
        let s = ActivityViewerMapper.state(payload: .payload([a], media: [:]), engine: .fixture(pages: 2),
                                           viewport: 440, playback: .idle, catalogue: .builtIn)
        XCTAssertEqual(s.objectVerseNumbers.last, .gutter)
        XCTAssertEqual(s.objectLineHeights, [1.4, 1.4])
        XCTAssertEqual(s.objectWidths, [376, 376], "the page's padding is in the block's width (D10)")
        XCTAssertEqual(s.objectLineHeights.count, s.objectTexts.count)
        XCTAssertEqual(s.objectInsets.count, s.objectTexts.count)
    }

    /// D30: the engine scrolls inside a tall page — its height in points is the layout's, scaled to the viewport.
    func testTheEngineSeesATallPageAsTall() {
        let a = ContentActivity(id: "a0", lessonVersionId: "v1", activityKey: "k0", position: 0, kind: "bible",
                                title: "T", document: BibleEditorTests.john3AllDoc, estimatedSeconds: nil)
        let heights = ActivityViewerMapper.pageHeights(.payload([a], media: [:]), size: CGSize(width: 440, height: 956), catalogue: .builtIn)
        XCTAssertEqual(heights[0], BibleScripture.stack(of: BibleEditorTests.john3AllDoc)?.height ?? 0, accuracy: 0.5)
        XCTAssertEqual(heights[1], 956)
    }

    /// D30: a short Bible page is exactly the viewport (no in-page scroll to swallow the first paging swipe).
    func testAShortBiblePageIsTheViewportTall() {
        let a = ContentActivity(id: "a0", lessonVersionId: "v1", activityKey: "k0", position: 0, kind: "bible",
                                title: "T", document: BibleEditorTests.bibleDoc, estimatedSeconds: nil)
        let heights = ActivityViewerMapper.pageHeights(.payload([a], media: [:]), size: CGSize(width: 393, height: 852), catalogue: .builtIn)
        XCTAssertEqual(heights[0], 852, accuracy: 0.5)
    }

    /// text-activity-v2 D1/D14: a visible gradient reaches the page's background; a hidden one doesn't.
    func testAVisibleGradientReachesThePage() {
        var rng = SeededRandom(seed: 11)
        let doc = ActivityNewContainer.textDocument(title: "T", palette: nil, rng: &rng)
        func gradients(_ document: ActivityDocument) -> [ActivityCanvasGradient?] {
            let a = ContentActivity(id: "a0", lessonVersionId: "v1", activityKey: "k0", position: 0, kind: "text",
                                    title: "T", document: document, estimatedSeconds: nil)
            return ActivityViewerMapper.state(payload: .payload([a], media: [:]), engine: .fixture(pages: 2),
                                              viewport: 440, playback: .idle, catalogue: .builtIn).pageGradients
        }
        XCTAssertEqual(gradients(doc).first??.blobs.count, 4)
        XCTAssertNil(gradients(ActivitiesEditorMapper.choosingColour("#123456", in: doc)).first ?? nil)
    }

    // MARK: D7 — vertical alignment

    private static func aligned(_ doc: ActivityDocument, _ value: String) -> ActivityDocument {
        doc.updating { $0[path: ["content", "verticalAlignment"]] = .string(value) }
    }

    /// D7: centre moves a short stack down the page, but a stack taller than 956 has no slack and reads top.
    func testCenterMovesAShortStackButNotATallOne() {
        func top(_ doc: ActivityDocument) -> Double { BibleScripture.stack(of: doc)!.frames[0].y }
        XCTAssertGreaterThan(top(Self.aligned(BibleEditorTests.bibleDoc, "center")), top(BibleEditorTests.bibleDoc))
        XCTAssertEqual(top(Self.aligned(BibleEditorTests.john3AllDoc, "center")), top(BibleEditorTests.john3AllDoc))
    }

    /// D7, D30: the player and the thumbnail place an aligned stack alike; bottom leaves the 85 inset and the padding.
    func testBottomAndCenterPlaceThePlayerAndThumbnailBlocks() {
        for value in ["center", "bottom"] {
            let doc = Self.aligned(BibleEditorTests.bibleDoc, value)
            let centres = BibleScripture.stack(of: doc)!.frames.map { $0.y + $0.height / 2 }
            XCTAssertEqual(state(for: doc).objectYs.map { Double($0) }, centres, value)
            XCTAssertEqual(ActivityThumbnail.objects(for: doc, in: .builtIn).map { Double($0.transform.position.y) }, centres, value)
        }
        let last = BibleScripture.stack(of: Self.aligned(BibleEditorTests.bibleDoc, "bottom"))!.frames.last!
        XCTAssertEqual(last.y + last.height, 956 - 85 - 32, accuracy: 0.5)
    }

    /// bible-activity-defaults D9: `classic` measures in the bundled Playfair Display, not the system fallback.
    func testTheClassicFaceIsPlayfairDisplay() {
        XCTAssertEqual(ActivityViewerMapper.measuringFont(key: "classic", weight: 400, size: 18).familyName, "Playfair Display")
    }

    // MARK: text-themes D13, D20: a themed page in the player
    /// D13: the player passes the tier's line height on a themed page only.
    func testPlayerLineHeight() {
        let themed = ActivityViewerMapper.page(ActivityDocumentFixture.text(objectText: "Short", themeId: "paper"))
        XCTAssertEqual(themed.objects[0].lineHeight, 1.18); XCTAssertEqual(themed.themeId, "paper")
        let plain = ActivityViewerMapper.page(ActivityDocumentFixture.text(objectText: "Short"))
        XCTAssertNil(plain.themeId)
    }

    /// D20: the page carries the drawn tier — the stored `top` anchor draws long.
    func testThePlayerPageCarriesTheDrawnTier() {
        let top = ActivityViewerMapper.page(ActivityDocumentFixture.text(objectText: "Short", themeId: "paper", verticalAnchor: "top"))
        XCTAssertEqual(top.themeTier, "long"); XCTAssertEqual(top.objects[0].lineHeight, 1.35)
        XCTAssertEqual(ActivityViewerMapper.page(ActivityDocumentFixture.text(objectText: "Short", themeId: "paper")).themeTier, "short")
    }

    /// D13: a long themed page is measured at the line height it is drawn at (1.35), so its extent — and the
    /// player's page height — covers its last lines; the same page unthemed keeps the natural leading. Slate's face
    /// (Inter) has a natural line under 1.35 × size, so C-092 opens a gap between its lines.
    func testALongThemedPageIsMeasuredAtTheThemesLineHeight() {
        let themed = Self.longPage(themeId: "slate", font: "sans")
        let plain = Self.longPage(themeId: nil, font: "sans")
        XCTAssertGreaterThan(Self.span(themed), Self.span(plain))
        let size = CGSize(width: 440, height: 300)
        XCTAssertGreaterThan(ActivityViewerMapper.pageHeights(Self.payload(themed), size: size, catalogue: .builtIn)[0],
                             ActivityViewerMapper.pageHeights(Self.payload(plain), size: size, catalogue: .builtIn)[0])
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

    private static func span(_ doc: ActivityDocument) -> CGFloat {
        ActivityViewerMapper.objectExtent(of: doc, in: .builtIn).map { $0.upperBound - $0.lowerBound } ?? 0
    }

    private static func payload(_ doc: ActivityDocument) -> LessonVersionPayload {
        let activity = ContentActivity(id: "a0", lessonVersionId: "v1", activityKey: "k0", position: 0, kind: "text",
                                       title: "T", document: doc, estimatedSeconds: nil)
        return LessonVersionPayload(
            version: LessonVersion(id: "v1", lessonId: "l1", enrollmentId: nil, number: 1, status: .draft,
                                   title: "Day 1", estimatedSeconds: nil, publishedAt: nil),
            activities: [activity], media: [:])
    }

    /// D10: an unknown id is carried, with no tier and the object's own line height.
    func testAnUnknownIdDrawsNoThemeStyle() {
        let unknown = ActivityViewerMapper.page(ActivityDocumentFixture.text(objectText: "Short", themeId: "harvest-moon"))
        XCTAssertEqual(unknown.themeId, "harvest-moon"); XCTAssertEqual(unknown.themeTier, "")
        XCTAssertNil(unknown.objects[0].lineHeight)
    }

    /// The other pages (here the completion page) carry no theme, so the arrays stay parallel to the pages.
    func testThemeArraysStayParallelToThePages() {
        let s = ActivityViewerMapper.playerState(ActivityDocumentFixture.text(objectText: "Short", themeId: "paper"))
        XCTAssertEqual(s.pageThemeIds, ["paper", ""]); XCTAssertEqual(s.pageThemeTiers, ["short", ""])
    }
}

extension ActivityViewerMapper {
    /// Test-only: the first page of a one-activity lesson, as the player state carries it.
    struct TestPage {
        struct Object { let lineHeight: CGFloat? }
        let themeId: String?
        /// The raw tier string ("" = none).
        let themeTier: String
        let objects: [Object]
    }

    static func playerState(_ doc: ActivityDocument) -> ActivitiesPlayerScreen.State {
        let activity = ContentActivity(id: "a0", lessonVersionId: "v1", activityKey: "k0", position: 0, kind: "text",
                                       title: "T", document: doc, estimatedSeconds: nil)
        let payload = LessonVersionPayload(
            version: LessonVersion(id: "v1", lessonId: "l1", enrollmentId: nil, number: 1, status: .draft,
                                   title: "Day 1", estimatedSeconds: nil, publishedAt: nil),
            activities: [activity], media: [:])
        return state(payload: payload, engine: ViewerEngine(viewportHeight: 956, pageHeights: [956, 956]),
                     viewport: 440, playback: .idle, catalogue: .builtIn)
    }

    static func page(_ doc: ActivityDocument) -> TestPage {
        let s = playerState(doc)
        let id = s.pageThemeIds.first ?? ""
        return TestPage(
            themeId: id.isEmpty ? nil : id,
            themeTier: s.pageThemeTiers.first ?? "",
            objects: s.objectTexts.indices.filter { s.objectPages[$0] == 0 }.map { .init(lineHeight: s.objectLineHeights[$0]) })
    }
}

// MARK: - Fixtures

private extension LessonVersionPayload {
    /// One activity per kind, in order, on a draft titled "Day 1".
    static func fixture(kinds: [String]) -> LessonVersionPayload {
        payload(kinds.enumerated().map { index, kind in activity(index, kind: kind, content: content(for: kind)) }, media: [:])
    }

    /// One video page whose document names no presenter; the video's media row names its uploader.
    static func fixtureVideo(presenter: String?, uploaderName: String) -> LessonVersionPayload {
        var content: [String: JSONValue] = ["type": .string("video"), "videoId": .string("vid1")]
        if let presenter { content["presenter"] = .object(["name": .string(presenter)]) }
        let entry = MediaMapEntry(url: "https://stream.example/vid1.m3u8", width: nil, height: nil, kind: "video",
                                  playbackUrl: "https://stream.example/vid1.m3u8", posterUrl: nil,
                                  durationSeconds: 120, uploaderName: uploaderName)
        return payload([activity(0, kind: "video", content: .object(content))], media: ["vid1": entry])
    }

    static func payload(_ activities: [ContentActivity], media: [String: MediaMapEntry]) -> LessonVersionPayload {
        LessonVersionPayload(
            version: LessonVersion(id: "v1", lessonId: "l1", enrollmentId: nil, number: 1, status: .draft,
                                   title: "Day 1", estimatedSeconds: nil, publishedAt: nil),
            activities: activities,
            media: media
        )
    }

    static func activity(_ index: Int, kind: String, content: JSONValue) -> ContentActivity {
        let document = ActivityDocument(raw: .object([
            "schemaVersion": .number(1),
            "kind": .string(kind),
            "background": .object(["color": .string("#0E4A4D")]),
            "content": content,
            "actions": .array([])
        ]))
        return ContentActivity(id: "a\(index)", lessonVersionId: "v1", activityKey: "k\(index)", position: index,
                               kind: kind, title: kind, document: document, estimatedSeconds: nil)
    }

    static func textObject(_ text: String) -> JSONValue {
        .object([
            "id": .string("o1"), "text": .string(text), "font": .string("sans"), "weight": .number(700),
            "size": .number(28), "color": .string("#FFFFFF"), "alignment": .string("center"),
            "transform": .object(["x": .number(220), "y": .number(400), "width": .number(392),
                                  "scale": .number(1), "rotation": .number(0)])
        ])
    }

    static func content(for kind: String) -> JSONValue {
        switch kind {
        case "text":
            return .object(["type": .string("canvas"), "verticalAnchor": .string("center"),
                            "objects": .array([textObject("Hello")])])
        case "video":
            return .object(["type": .string("video"), "videoId": .string("vid1")])
        case "write":
            return .object(["type": .string("write"), "prompt": .object(["text": .string("What stood out?")])])
        case "poll":
            return .object(["type": .string("poll"), "prompt": .object(["text": .string("Which?")]),
                            "options": .array([.object(["id": .string("a"), "label": .string("A")]),
                                               .object(["id": .string("b"), "label": .string("B")])])])
        case "cover":
            return .object(["type": .string("cover"), "theme": .string("middle"), "eyebrow": .object(["text": .null]),
                            "title": .object([:]), "subtitle": .object(["text": .string("")])])
        default:
            return .object(["type": .string(kind)])
        }
    }
}

private extension ViewerEngine {
    /// `pages` viewport-tall pages on the 956 pt reference viewport, resting on the first.
    static func fixture(pages: Int) -> ViewerEngine {
        ViewerEngine(viewportHeight: 956, pageHeights: Array(repeating: 956, count: pages))
    }
}
