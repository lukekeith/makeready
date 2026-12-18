import XCTest
@testable import MakeReady

/// text-activity Task 24 (D15, D16): the Text tile creates then swaps to the editor; the other tiles are inert.
@MainActor
final class ActivityNewContainerTests: XCTestCase {

    final class RecordingNavigator: ActivityNewNavigating {
        var replaced: [UI2Destination] = []
        var pushed: [UI2Destination] = []
        var depth = 0
        func push(_ destination: UI2Destination) { pushed.append(destination) }
        func replace(with destination: UI2Destination) { replaced.append(destination) }
    }

    /// lesson-theme-picker D16, D40: a themed lesson's poll is posted in the theme's look, asked for with the version it is posted to.
    func testTheCreateSeamPostsTheThemedPage() async throws {
        let cat = try DesignCatalogueTests.servedCatalogue()
        var posted: ActivityDocument?; var asked: [String] = []
        var actions = ActivityNewContainer.Actions(draftVersionId: { _ in "ver1" }, create: { _, _, _, doc in posted = doc; return "a1" })
        actions.themeContext = { lessonId, versionId in asked = [lessonId, versionId]; return .init(theme: cat.lessonTheme("evergreen"), stock: [], catalogue: cat) }
        await ActivityNewContainer.Model(lessonId: "l1", actions: actions, navigator: RecordingNavigator(), report: { _ in XCTFail("reported") }).selectPoll()
        XCTAssertEqual(asked, ["l1", "ver1"]); XCTAssertEqual([posted?.lessonTheme, posted?.background.color], ["evergreen", "#2D5A50"])
    }

    /// D6: with no theme context the page is posted as today.
    func testAnUnthemedLessonPostsTheStarterAsItIs() async {
        var posted: ActivityDocument?
        let actions = ActivityNewContainer.Actions(draftVersionId: { _ in "ver1" }, create: { _, _, _, doc in posted = doc; return "a1" })
        await ActivityNewContainer.Model(lessonId: "l1", actions: actions, navigator: RecordingNavigator(), report: { _ in XCTFail("reported") }).selectYouTube()
        XCTAssertNil(posted?.lessonTheme)
    }

    private struct Boom: Error {}

    /// youtube-activity D9: every tile is available, YouTube included.
    func testEveryTileIsAvailable() { XCTAssertTrue(ActivityNewContainer.unavailableTypes.isEmpty) }

    /// video-recorder D18: the Video tile draws enabled.
    func testTheVideoTileIsAvailable() {
        XCTAssertFalse(ActivityNewContainer.unavailableTypes.contains(ActivityTypeGrid.ActivityType.video.rawValue))
    }

    /// D18: the tile opens the inline recorder on the lesson's draft; nothing is created yet.
    func testTheVideoTileOpensTheInlineRecorderOnTheDraft() async {
        let nav = RecordingNavigator()
        var during: String?
        var model: ActivityNewContainer.Model!
        let actions = ActivityNewContainer.Actions(
            draftVersionId: { _ in during = model.pendingType; return "ver1" },
            create: { _, _, _, _ in XCTFail("the upload controller creates the activity"); return "" })
        model = ActivityNewContainer.Model(lessonId: "l1", actions: actions, navigator: nav, report: { _ in XCTFail("reported") })
        await model.selectVideo()
        XCTAssertEqual(nav.replaced, [.lessonVideo(lessonId: "l1", versionId: "ver1")])
        XCTAssertEqual(during, "video")
        XCTAssertEqual(model.pendingType, "")
        XCTAssertTrue(UI2Destination.lessonVideo(lessonId: "l1", versionId: "ver1").isFullScreen)
    }

    func testAVideoTileWhoseDraftCannotLoadReportsAndStaysPut() async {
        let nav = RecordingNavigator()
        var reports = 0
        let actions = ActivityNewContainer.Actions(draftVersionId: { _ in throw Boom() }, create: { _, _, _, _ in "" })
        let model = ActivityNewContainer.Model(lessonId: "l1", actions: actions, navigator: nav, report: { _ in reports += 1 })
        await model.selectVideo()
        XCTAssertEqual(reports, 1)
        XCTAssertTrue(nav.replaced.isEmpty)
        XCTAssertEqual(model.pendingType, "")
    }

    func testTheBibleTileIsAvailable() {
        XCTAssertFalse(ActivityNewContainer.unavailableTypes.contains(ActivityTypeGrid.ActivityType.bibleVerse.rawValue))
    }

    /// D15: the tile pushes Books with a new-activity flow that returns to this page's depth; nothing is created.
    func testTheBibleTilePushesBooksWithAFlowAndCreatesNothing() async {
        let nav = RecordingNavigator()
        nav.depth = 4
        var creates = 0
        let actions = ActivityNewContainer.Actions(draftVersionId: { _ in "draft" }, create: { _, _, _, _ in creates += 1; return "n" })
        let model = ActivityNewContainer.Model(lessonId: "l1", actions: actions, navigator: nav)
        model.afterActivityId = "a1"
        model.selectBible()
        guard case .bibleBooks(let flowId)? = nav.pushed.first else { return XCTFail("no Books push") }
        let flow = AppState.shared.biblePickFlows[flowId]
        XCTAssertEqual(flow?.caller, .newActivity(lessonId: "l1", afterActivityId: "a1"))
        XCTAssertEqual(flow?.returnDepth, 4)
        XCTAssertEqual(creates, 0)
        AppState.shared.endBiblePickFlow(flowId)
    }

    /// D15: Back from Books ends the flow and creates nothing; the tile still works afterwards. A live flow still
    /// ignores a second tap.
    func testBackFromBooksLeavesTheBibleTileWorking() {
        let nav = RecordingNavigator()
        let actions = ActivityNewContainer.Actions(draftVersionId: { _ in "draft" }, create: { _, _, _, _ in "n" })
        let model = ActivityNewContainer.Model(lessonId: "l1", actions: actions, navigator: nav)
        model.selectBible()
        model.selectBible()
        XCTAssertEqual(nav.pushed.count, 1, "a live flow ignores the second tap")
        guard case .bibleBooks(let first)? = nav.pushed.first else { return XCTFail("no Books push") }
        AppState.shared.endBiblePickFlow(first)   // Back from Books (BibleBooksContainer.onDisappear)
        model.selectBible()
        XCTAssertEqual(nav.pushed.count, 2)
        guard case .bibleBooks(let second)? = nav.pushed.last else { return XCTFail("no second Books push") }
        XCTAssertNotEqual(first, second)
        XCTAssertNotNil(AppState.shared.biblePickFlows[second])
        AppState.shared.endBiblePickFlow(second)
    }

    /// D15 (text-activity-v2 D37): the page's placeholder chip is last, so a pick from the page is appended there.
    func testAPagePickIsAppendedAtThePlaceholderSlot() async {
        let version = "v-page-\(UUID().uuidString)"
        let app = AppState.shared
        for (position, id) in ["a", "b"].enumerated() {
            app.activities.upsert(ContentActivity(id: "\(version)-\(id)", lessonVersionId: version, activityKey: "k-\(id)",
                                                  position: position, kind: "text", title: "Text",
                                                  document: ActivityNewContainer.textDocument(title: "Text"), estimatedSeconds: nil))
        }
        defer { app.activities.removeMany(["\(version)-a", "\(version)-b"]) }
        var log: [String] = []
        let actions = ActivityNewContainer.Actions(
            draftVersionId: { _ in version },
            create: { _, _, _, _ in log.append("POST"); return "b1" },
            reorder: { _, ids in log.append("PATCH " + ids.joined(separator: ",")) })
        let nav = RecordingNavigator()
        let model = ActivityNewContainer.Model(lessonId: "l1", actions: actions, navigator: nav)
        let pick = BiblePick(
            passage: BiblePassage(bookNumber: 43, chapterStart: 3, verseStart: 16, chapterEnd: 3, verseEnd: 16,
                                  startOffset: nil, endOffset: nil, translation: "KJV"),
            verses: [BibleVerse(verse: 16, text: "For God so loved the world.")], bookName: "John")
        await model.createBible(pick: pick)
        XCTAssertEqual(log, ["POST"], "appended last by the server; nothing moves it first")
        XCTAssertEqual(nav.replaced, [.activitiesEditor(activityId: "b1")])
    }

    /// D14/D15: a picked passage is created and the first part opens in the editor.
    func testAPickCreatesTheActivityAndOpensIt() async {
        let nav = RecordingNavigator()
        var created: ActivityDocument?
        let actions = ActivityNewContainer.Actions(draftVersionId: { _ in "draft" }, create: { _, kind, _, document in
            XCTAssertEqual(kind, "bible"); created = document; return "b1" })
        let model = ActivityNewContainer.Model(lessonId: "l1", actions: actions, navigator: nav)
        let pick = BiblePick(
            passage: BiblePassage(bookNumber: 43, chapterStart: 3, verseStart: 16, chapterEnd: 3, verseEnd: 16,
                                  startOffset: nil, endOffset: nil, translation: "KJV"),
            verses: [BibleVerse(verse: 16, text: "For God so loved the world.")], bookName: "John")
        await model.createBible(pick: pick)
        XCTAssertEqual(nav.replaced, [.activitiesEditor(activityId: "b1")])
        // activity-preview-edit D21, D26: the page is a flow, and it opens in Preview (only a new text opens in Edit).
        XCTAssertEqual(created?.flow?.blocks.map(\.kind), [.text, .scripture])
        XCTAssertFalse(NewTextActivity.shared.take("b1"))
    }

    /// D14: a failed save surfaces the banner with a Retry that resumes, never re-POSTing a created part.
    func testAFailedBibleSaveOffersARetryThatResumes() async {
        var posts = 0, failNext = true
        var retry: (() -> Void)?
        let actions = ActivityNewContainer.Actions(draftVersionId: { _ in "draft" }, create: { _, _, _, _ in
            if failNext { failNext = false; throw BibleSaveTests.Stub.Down() }
            posts += 1; return "b1" })
        let nav = RecordingNavigator()
        let model = ActivityNewContainer.Model(lessonId: "l1", actions: actions, navigator: nav,
                                               reportBible: { _, r in retry = r })
        let pick = BiblePick(
            passage: BiblePassage(bookNumber: 43, chapterStart: 3, verseStart: 16, chapterEnd: 3, verseEnd: 16,
                                  startOffset: nil, endOffset: nil, translation: "KJV"),
            verses: [BibleVerse(verse: 16, text: "For God so loved the world.")], bookName: "John")
        await model.createBible(pick: pick)
        XCTAssertNotNil(retry)
        XCTAssertTrue(nav.replaced.isEmpty)
        await model.retryBible()
        XCTAssertEqual(posts, 1)
        XCTAssertEqual(nav.replaced, [.activitiesEditor(activityId: "b1")])
    }

    func testTextTileCreatesThenOpensTheEditor() async {
        let nav = RecordingNavigator()
        let model = ActivityNewContainer.Model(lessonId: "l1", actions: .stub(createdId: "new1"), navigator: nav)
        await model.selectText()
        XCTAssertEqual(nav.replaced, [.activitiesEditor(activityId: "new1")])
        XCTAssertFalse(model.isCreating)
    }

    /// activity-preview-edit D26: a created text activity is noted for the editor, before it opens; other kinds are not.
    func testACreatedTextActivityIsNotedForTheEditorAndAPollIsNot() async {
        let model = ActivityNewContainer.Model(lessonId: "l1", actions: .stub(createdId: "noted-text"), navigator: RecordingNavigator())
        await model.selectText()
        XCTAssertTrue(NewTextActivity.shared.take("noted-text"))
        XCTAssertFalse(NewTextActivity.shared.take("noted-text"), "taken once")
        let poll = ActivityNewContainer.Model(lessonId: "l1", actions: .stub(createdId: "noted-poll"), navigator: RecordingNavigator())
        await poll.selectPoll()
        XCTAssertFalse(NewTextActivity.shared.take("noted-poll"))
    }

    /// D16: the create is on the lesson's draft, titled "Text", with the starter document.
    func testCreateTargetsTheDraftWithTheStarterDocument() async {
        var seen: (version: String, title: String, kind: String, document: ActivityDocument)?
        let actions = ActivityNewContainer.Actions(
            draftVersionId: { lessonId in "draft-of-\(lessonId)" },
            create: { version, kind, title, document in seen = (version, title, kind, document); return "n" })
        let model = ActivityNewContainer.Model(lessonId: "l1", actions: actions, navigator: RecordingNavigator())
        await model.selectText()
        XCTAssertEqual(seen?.version, "draft-of-l1")
        XCTAssertEqual(seen?.kind, "text")
        XCTAssertEqual(seen?.title, "Text")
        XCTAssertEqual(seen?.document.raw[path: ["kind"]], .string("text"))
        XCTAssertNotNil(seen?.document.background.gradient)
    }

    /// D16: the tile is disabled while the request is in flight.
    func testTheTileIsDisabledWhileTheRequestIsInFlight() async {
        var duringCreate: Bool?
        var model: ActivityNewContainer.Model!
        let actions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "v" },
            create: { _, _, _, _ in duringCreate = model.isCreating; return "n" })
        model = ActivityNewContainer.Model(lessonId: "l1", actions: actions, navigator: RecordingNavigator())
        await model.selectText()
        XCTAssertEqual(duringCreate, true)
    }

    /// A second tap while creating makes no second request.
    func testASecondTapWhileCreatingIsIgnored() async {
        var creates = 0
        var model: ActivityNewContainer.Model!
        let actions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "v" },
            create: { _, _, _, _ in creates += 1; await model.selectText(); return "n" })
        model = ActivityNewContainer.Model(lessonId: "l1", actions: actions, navigator: RecordingNavigator())
        await model.selectText()
        XCTAssertEqual(creates, 1)
    }

    /// A create failure surfaces the banner and leaves the tile enabled, with no navigation.
    func testACreateFailureSurfacesTheBannerAndLeavesTheTileEnabled() async {
        let nav = RecordingNavigator()
        var reported = 0
        let model = ActivityNewContainer.Model(lessonId: "l1", actions: .stub(failing: Boom()), navigator: nav,
                                               report: { _ in reported += 1 })
        await model.selectText()
        XCTAssertEqual(reported, 1)
        XCTAssertTrue(nav.replaced.isEmpty)
        XCTAssertFalse(model.isCreating)
        XCTAssertEqual(model.pendingType, "")
    }

    /// D46: the cached draft was frozen by a publish made elsewhere; the tile reloads the draft and posts once more.
    func testANotDraftCreateReloadsTheDraftAndPostsOnceMore() async {
        let nav = RecordingNavigator()
        var versions: [String] = []
        let actions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "stale" },
            reloadDraftVersionId: { _ in "fresh" },
            create: { version, _, _, _ in
                versions.append(version)
                if version == "stale" { throw ActivityActionsError.notDraft }
                return "new1"
            })
        let model = ActivityNewContainer.Model(lessonId: "l1", actions: actions, navigator: nav, report: { _ in XCTFail("reported") })
        await model.selectText()
        XCTAssertEqual(versions, ["stale", "fresh"])
        XCTAssertEqual(nav.replaced, [.activitiesEditor(activityId: "new1")])
    }

    /// poll-activity D8, D9: the Poll tile creates kind `poll`, titled "Poll", with the empty document, then opens it.
    func testSelectPollCreatesAnEmptyPollAndOpensIt() async {
        let nav = RecordingNavigator()
        var created: (kind: String, title: String, document: ActivityDocument)?
        var during: String?
        var model: ActivityNewContainer.Model!
        let actions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "v" },
            create: { _, kind, title, document in
                during = model.pendingType
                created = (kind, title, document)
                return "p1"
            })
        model = ActivityNewContainer.Model(lessonId: "L", actions: actions, navigator: nav, report: { _ in XCTFail("reported") })
        await model.selectPoll()
        XCTAssertEqual(created?.kind, "poll")
        XCTAssertEqual(created?.title, "Poll")
        guard let document = created?.document, case .poll(let p) = document.renderable else { return XCTFail("not a poll") }
        XCTAssertTrue(p.isEmpty)
        XCTAssertTrue(p.responseRequired)
        XCTAssertTrue(p.showResults)
        XCTAssertFalse(p.multiple)
        XCTAssertEqual(during, "poll")
        XCTAssertEqual(model.pendingType, "")
        XCTAssertEqual(nav.replaced, [.activitiesEditor(activityId: "p1")])
        XCTAssertEqual(nav.pushed, [.pollEditor(activityId: "p1")])  // owner 2026-12-03: straight into poll-editor
    }

    /// D8: a frozen cached draft reloads and posts once more, as the Text tile does.
    func testSelectPollRetriesOnceOnNotDraft() async {
        var versions: [String] = []
        var reloads = 0
        let actions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "stale" },
            reloadDraftVersionId: { _ in reloads += 1; return "fresh" },
            create: { version, _, _, _ in
                versions.append(version)
                if version == "stale" { throw ActivityActionsError.notDraft }
                return "p1"
            })
        let model = ActivityNewContainer.Model(lessonId: "L", actions: actions, navigator: RecordingNavigator(),
                                               report: { _ in XCTFail("reported") })
        await model.selectPoll()
        XCTAssertEqual(versions, ["stale", "fresh"])
        XCTAssertEqual(reloads, 1)
    }

    /// D8: a failure surfaces the banner, and the tile stays enabled.
    func testAFailedPollCreateReportsAndStaysPut() async {
        let nav = RecordingNavigator()
        var reported = 0
        let model = ActivityNewContainer.Model(lessonId: "l1", actions: .stub(failing: Boom()), navigator: nav,
                                               report: { _ in reported += 1 })
        await model.selectPoll()
        XCTAssertEqual(reported, 1)
        XCTAssertTrue(nav.replaced.isEmpty)
        XCTAssertEqual(model.pendingType, "")
    }

    /// write-activity D4, D8: the Write tile creates kind `write`, titled "Write", with the empty document, then opens `write-editor`.
    func testSelectWriteCreatesAnEmptyWriteAndOpensTheEditor() async {
        let nav = RecordingNavigator()
        var created: (kind: String, title: String, document: ActivityDocument)?
        var during: String?
        var model: ActivityNewContainer.Model!
        let actions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "v" },
            create: { _, kind, title, document in
                during = model.pendingType
                created = (kind, title, document)
                return "w1"
            })
        model = ActivityNewContainer.Model(lessonId: "L", actions: actions, navigator: nav, report: { _ in XCTFail("reported") })
        await model.selectWrite()
        XCTAssertEqual(created?.kind, "write")
        XCTAssertEqual(created?.title, "Write")
        guard let document = created?.document, case .write(let w) = document.renderable else { return XCTFail("not a write") }
        XCTAssertTrue(w.isEmpty)
        XCTAssertTrue(w.responseRequired)
        XCTAssertEqual(during, "write")
        XCTAssertEqual(model.pendingType, "")
        XCTAssertEqual(nav.replaced, [.activitiesEditor(activityId: "w1")])
        XCTAssertEqual(nav.pushed, [.writeEditor(activityId: "w1")])
    }

    /// youtube-activity D9, D11: the YouTube tile creates kind `youtube`, titled "YouTube", with the empty document,
    /// replaces with the editor page and pushes `youtube-editor` (Back lands on the YouTube page).
    func testYouTubeTileCreatesAndOpensTheEditor() async {
        let nav = RecordingNavigator()
        var created: (kind: String, title: String, document: ActivityDocument)?
        var during: String?
        var model: ActivityNewContainer.Model!
        let actions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "v" },
            create: { _, kind, title, document in
                during = model.pendingType
                created = (kind, title, document)
                return "y1"
            })
        model = ActivityNewContainer.Model(lessonId: "L", actions: actions, navigator: nav, report: { _ in XCTFail("reported") })
        XCTAssertTrue(ActivityNewContainer.unavailableTypes.isEmpty)
        await model.selectYouTube()
        XCTAssertEqual(created?.kind, "youtube")
        XCTAssertEqual(created?.title, "YouTube")
        guard case .youtube(let clip)? = created?.document.renderable else { return XCTFail("not a youtube") }
        XCTAssertEqual(clip.youtubeVideoId, "")
        XCTAssertEqual(during, "youtube")
        XCTAssertEqual(model.pendingType, "")
        XCTAssertEqual(nav.replaced, [.activitiesEditor(activityId: "y1")])
        XCTAssertEqual(nav.pushed, [.youtubeEditor(activityId: "y1")])
    }

    /// D9: a frozen cached draft reloads and posts once more (the shared create path).
    func testYouTubeTileRetriesOnceOnNotDraft() async {
        var versions: [String] = []
        let actions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "stale" },
            reloadDraftVersionId: { _ in "fresh" },
            create: { version, _, _, _ in
                versions.append(version)
                if version == "stale" { throw ActivityActionsError.notDraft }
                return "y1"
            })
        let model = ActivityNewContainer.Model(lessonId: "L", actions: actions, navigator: RecordingNavigator(),
                                               report: { _ in XCTFail("reported") })
        await model.selectYouTube()
        XCTAssertEqual(versions, ["stale", "fresh"])
    }

    /// D9: a double tap on YouTube creates one activity.
    func testYouTubeDoubleTapCreatesOnce() async {
        var createCalls = 0
        let actions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "v" },
            create: { _, _, _, _ in
                createCalls += 1
                try await Task.sleep(for: .milliseconds(50))
                return "y1"
            })
        let model = ActivityNewContainer.Model(lessonId: "L", actions: actions, navigator: RecordingNavigator(),
                                               report: { _ in XCTFail("reported") })
        async let a: Void = model.selectYouTube()
        async let b: Void = model.selectYouTube()
        _ = await (a, b)
        XCTAssertEqual(createCalls, 1)
    }

    /// D4: a frozen cached draft reloads and posts once more, as the Poll tile does.
    func testSelectWriteRetriesOnceOnNotDraft() async {
        var versions: [String] = []
        let actions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "stale" },
            reloadDraftVersionId: { _ in "fresh" },
            create: { version, _, _, _ in
                versions.append(version)
                if version == "stale" { throw ActivityActionsError.notDraft }
                return "w1"
            })
        let model = ActivityNewContainer.Model(lessonId: "L", actions: actions, navigator: RecordingNavigator(),
                                               report: { _ in XCTFail("reported") })
        await model.selectWrite()
        XCTAssertEqual(versions, ["stale", "fresh"])
    }

    /// D21: a double tap on Write, and a Text tap meanwhile, create one activity.
    func testDoubleTapCreatesOneWrite() async {
        var createCalls = 0
        let actions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "v" },
            create: { _, _, _, _ in
                createCalls += 1
                try await Task.sleep(for: .milliseconds(50))
                return "w1"
            })
        let model = ActivityNewContainer.Model(lessonId: "L", actions: actions, navigator: RecordingNavigator(),
                                               report: { _ in XCTFail("reported") })
        async let a: Void = model.selectWrite()
        async let b: Void = model.selectWrite()
        async let c: Void = model.selectText()
        _ = await (a, b, c)
        XCTAssertEqual(createCalls, 1)
    }

    /// D21: a Write create in flight blocks the Poll, Bible and Video tiles too.
    func testAWriteInFlightBlocksTheOtherTiles() async {
        var createCalls = 0
        let actions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "v" },
            create: { _, _, _, _ in
                createCalls += 1
                try await Task.sleep(for: .milliseconds(50))
                return "w1"
            })
        let nav = RecordingNavigator()
        let model = ActivityNewContainer.Model(lessonId: "L", actions: actions, navigator: nav, report: { _ in XCTFail("reported") })
        async let a: Void = model.selectWrite()
        async let b: Void = model.selectPoll()
        async let c: Void = model.selectVideo()
        _ = await (a, b, c)
        XCTAssertEqual(createCalls, 1)
        XCTAssertFalse(nav.replaced.contains { if case .lessonVideo = $0 { return true } else { return false } })
    }

    /// D19f: Poll is available and its kind opens the editor.
    func testPollIsAvailableAndOpenable() {
        XCTAssertFalse(ActivityNewContainer.unavailableTypes.contains("poll"))
        XCTAssertTrue(ActivityEntry.isOpenable("poll"))
    }

    func testThePendingTypeNamesTheTextTileWhileCreating() async {
        var during: String?
        var model: ActivityNewContainer.Model!
        let actions = ActivityNewContainer.Actions(
            draftVersionId: { _ in "v" },
            create: { _, _, _, _ in during = model.pendingType; return "n" })
        model = ActivityNewContainer.Model(lessonId: "l1", actions: actions, navigator: RecordingNavigator())
        await model.selectText()
        XCTAssertEqual(during, "text")
    }

    /// D16: empty canvas on a generated gradient (text-activity-v2 D5), a share chrome and 02 §2's fallback.
    func testTheStarterDocumentIsAnEmptyTextCanvas() {
        let doc = ActivityNewContainer.textDocument(title: "Text")
        XCTAssertEqual(doc.raw[path: ["schemaVersion"]], .number(1))
        XCTAssertEqual(doc.raw[path: ["kind"]], .string("text"))
        XCTAssertEqual(doc.raw[path: ["chrome", "topAction"]], .string("share"))
        XCTAssertEqual(doc.raw[path: ["content", "type"]], .string("canvas"))
        XCTAssertEqual(doc.raw[path: ["content", "objects"]], .array([]))
        XCTAssertEqual(doc.raw[path: ["actions"]], .array([]))
        XCTAssertEqual(doc.raw[path: ["fallback", "body"]], .string(ActivityDocument.fallbackBody))
        guard case .canvas(let canvas) = doc.renderable else { return XCTFail("not a canvas") }
        XCTAssertTrue(canvas.objects.isEmpty)
    }

    /// The picker's state names the unavailable tiles and the pending one.
    func testTheMapperCarriesUnavailableAndPendingTypes() {
        let s = ActivityNewMapper.state(lesson: nil, catalogue: .builtIn, pendingType: "text")
        XCTAssertEqual(s.pendingType, "text")
        XCTAssertEqual(Set(s.unavailableTypes), Set(ActivityNewContainer.unavailableTypes))
    }

    /// text-activity-v2 D5/D17: the starter's background is a blob gradient whose base is the page colour.
    func testTheStarterCarriesABlobGradient() throws {
        var rng = SeededRandom(seed: 1)
        let doc = ActivityNewContainer.textDocument(title: "T", palette: nil, rng: &rng)
        let gradient = try XCTUnwrap(doc.background.gradient)
        XCTAssertEqual(gradient.style, "blobs")
        XCTAssertEqual(gradient.blobs.count, 4)
        XCTAssertEqual(doc.background.color, gradient.base)
        XCTAssertNotEqual(doc.background.color.uppercased(), "#FFFFFF")
    }

    /// text-activity-v2 D3: the same seed gives the same starter.
    func testASeededStarterIsDeterministic() {
        var a = SeededRandom(seed: 9), b = SeededRandom(seed: 9)
        XCTAssertEqual(ActivityNewContainer.textDocument(title: "T", palette: nil, rng: &a),
                       ActivityNewContainer.textDocument(title: "T", palette: nil, rng: &b))
    }


    // MARK: calendar-lesson-edit D16 — an editor pinned to one version

    func testPinnedActionsAnswerThePinWhateverTheLessonsDraftIs() async throws {
        AppState.shared.lessons.upsert(Lesson(id: "pin-l", position: 1, draftVersionId: "program-draft"))
        defer { AppState.shared.lessons.remove("pin-l") }
        let id = try await ActivityNewContainer.Actions.pinned(to: "own").draftVersionId("pin-l")
        XCTAssertEqual(id, "own")
    }

    func testThePinnedBibleTileOutlinesItsOwnVersionsPassages() {
        let app = AppState.shared, nav = RecordingNavigator()
        app.activities.upsert(ContentActivity(id: "pin-b", lessonVersionId: "own", activityKey: "k", position: 0, kind: "bible", title: "John", document: BibleEditorTests.bibleDoc, estimatedSeconds: nil))
        defer { app.activities.remove("pin-b") }
        let model = ActivityNewContainer.Model(lessonId: "pin-l", actions: .pinned(to: "own"), navigator: nav)
        model.selectBible()
        guard case .bibleBooks(let flowId)? = nav.pushed.first else { return XCTFail("no Books push") }
        defer { app.endBiblePickFlow(flowId) }
        XCTAssertEqual(app.biblePickFlows[flowId]?.used, BibleScripture.used(in: app.activities(forVersion: "own")))
        XCTAssertFalse(app.biblePickFlows[flowId]?.used.isEmpty ?? true)
    }
}

extension ActivityNewContainer.Actions {
    static func stub(createdId: String) -> Self {
        Self(draftVersionId: { _ in "draft" }, reloadDraftVersionId: { _ in "draft" }, create: { _, _, _, _ in createdId })
    }

    static func stub(failing error: Error) -> Self {
        Self(draftVersionId: { _ in "draft" }, reloadDraftVersionId: { _ in "draft" }, create: { _, _, _, _ in throw error })
    }

}
