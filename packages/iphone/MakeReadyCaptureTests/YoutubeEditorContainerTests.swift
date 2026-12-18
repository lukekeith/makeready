import XCTest
@testable import MakeReady

/// youtube-activity Task 12 (D3, D4, D7, D8, D11, D17, D18, D24): `youtube-editor`'s status machine, save and reopen.
@MainActor
final class YoutubeEditorContainerTests: XCTestCase {
    private var script: YouTubeLookupOutcome = .failed
    private var lookups: [String] = []
    private var reported: [Error] = []
    private let actions = YoutubeActionsSpy()

    typealias Lookup = (String, String) async throws -> YouTubeLookupOutcome

    private func model(saved: String, start: Double? = nil, summary: YouTubeSummary? = nil, lookup: Lookup? = nil,
                        marked: Bool = false) -> YoutubeEditorContainer.Model {
        let app = AppState()
        app.lessonVersions.upsert(LessonVersion(id: "v1", lessonId: "l1", enrollmentId: nil, number: 1, status: .draft,
                                                title: nil, estimatedSeconds: nil, publishedAt: nil))
        var document = ActivityDocument.youtube(videoId: saved, startSeconds: start.map { Int($0) }, previous: nil,
                                                background: "#123456", videoTitle: "")
        if marked { document = document.updating { $0[path: ["lessonTheme"]] = .string("evergreen") } }
        app.activities.upsert(ContentActivity(id: "y", lessonVersionId: "v1", activityKey: "k", position: 0, kind: "youtube",
                                              title: "YouTube", document: document, estimatedSeconds: nil, youtube: summary))
        let scripted: Lookup = { [unowned self] url, _ in
            self.lookups.append(url)
            return self.script
        }
        return YoutubeEditorContainer.Model(activityId: "y", app: app, actions: actions, lookup: lookup ?? scripted,
                                            report: { [unowned self] in self.reported.append($0) }, debounce: .zero)
    }

    /// The first lookup suspends on a gate that cancellation does not wake; the test opens it once the second has
    /// applied, so the first answer arrives last and only the `Task.isCancelled` guard keeps it off the screen.
    private func gatedFirstThen(_ second: YouTubeLookupOutcome, first: YouTubeLookupOutcome) -> (lookup: Lookup, release: () -> Void) {
        let gate = LookupGate()
        var calls = 0
        let lookup: Lookup = { _, _ in
            calls += 1
            if calls == 1 {
                await gate.wait()
                return first
            }
            return second
        }
        return (lookup, { gate.open() })
    }

    func testEmptyThenUnparseableThenChecking() async {
        let m = model(saved: "")
        XCTAssertEqual(m.state.status, .empty)
        m.linkChanged("hello"); XCTAssertEqual(m.state.status, .unusable); XCTAssertTrue(lookups.isEmpty)
        m.linkChanged("https://youtu.be/GQI72THyO5I"); XCTAssertEqual(m.state.status, .checking)
        await m.settle(); XCTAssertEqual(lookups, ["https://youtu.be/GQI72THyO5I"])
    }

    func testFoundFillsThePreview() async {
        script = .found(videoId: "GQI72THyO5I", startSeconds: 90, summary: .genesis)
        let m = model(saved: ""); m.linkChanged("https://youtu.be/GQI72THyO5I?t=90"); await m.settle()
        XCTAssertEqual(m.state.status, .found)
        XCTAssertEqual(m.state.title, "Genesis"); XCTAssertEqual(m.state.channel, "BibleProject"); XCTAssertEqual(m.state.duration, "7:43")
        XCTAssertEqual(m.state.startsAt, "Starts at 1:30")
        XCTAssertEqual(m.state.coverURL, "https://img.youtube.com/vi/GQI72THyO5I/hqdefault.jpg")
    }

    func testPreviewTapOpensTheFoundVideoAtItsStart() async {
        let empty = model(saved: "")
        XCTAssertNil(empty.watchURL)
        script = .found(videoId: "GQI72THyO5I", startSeconds: 90, summary: .genesis)
        empty.linkChanged("https://youtu.be/GQI72THyO5I?t=90"); await empty.settle()
        XCTAssertEqual(empty.watchURL?.absoluteString, "https://youtu.be/GQI72THyO5I?t=90")
        empty.remove()
        XCTAssertNil(empty.watchURL)
    }

    func testUnavailableAndFailureCopy() async {
        script = .unavailable(reason: "private")
        let m = model(saved: ""); m.linkChanged("https://youtu.be/FixPrivate1"); await m.settle()
        XCTAssertEqual(m.state.status, .unusable); XCTAssertEqual(m.state.noticeTitle, "We couldn’t find that video")
        script = .failed; m.linkChanged("https://youtu.be/GQI72THyO5I"); await m.settle()
        XCTAssertEqual(m.state.noticeTitle, "Couldn't check the video")
        XCTAssertEqual(m.state.noticeMessage, "Check your connection and try again.")
    }

    func testSupersededLookupShowsNothing() async {
        let gated = gatedFirstThen(.unavailable(reason: "private"), first: .found(videoId: "GQI72THyO5I", startSeconds: nil, summary: .genesis))
        let m = model(saved: "", lookup: gated.lookup)
        m.linkChanged("https://youtu.be/GQI72THyO5I"); m.linkChanged("https://youtu.be/FixPrivate1")
        await m.settle(); XCTAssertEqual(m.state.status, .unusable)
        gated.release(); await m.settleAll()   // the first answer arrives after the second applied
        XCTAssertEqual(m.state.status, .unusable); XCTAssertNotEqual(m.state.title, "Genesis")
    }

    func testSupersededLookupAfterTheRequestStartedShowsNothing() async {
        let gated = gatedFirstThen(.unavailable(reason: "private"), first: .found(videoId: "GQI72THyO5I", startSeconds: nil, summary: .genesis))
        let m = model(saved: "", lookup: gated.lookup)
        m.linkChanged("https://youtu.be/GQI72THyO5I")
        try? await Task.sleep(for: .milliseconds(10))   // the first request is now in flight
        m.linkChanged("https://youtu.be/FixPrivate1"); await m.settle()
        gated.release(); await m.settleAll()
        XCTAssertEqual(m.state.status, .unusable); XCTAssertNotEqual(m.state.title, "Genesis")
    }

    func testSaveWritesTheDocumentAndTitleThenPops() async {
        script = .found(videoId: "GQI72THyO5I", startSeconds: 90, summary: .genesis)
        let m = model(saved: ""); var popped = false; m.pop = { popped = true }
        m.linkChanged("https://youtu.be/GQI72THyO5I?t=90"); await m.settle(); await m.save()
        XCTAssertEqual(actions.saved?.title, "Genesis")
        guard case .youtube(let clip)? = actions.saved?.document.renderable else { return XCTFail() }
        XCTAssertEqual(clip.youtubeVideoId, "GQI72THyO5I"); XCTAssertEqual(clip.startSeconds, 90); XCTAssertTrue(popped)
    }

    func testAYoutubeSaveKeepsTheMarkerAndTheGround() async {
        script = .found(videoId: "GQI72THyO5I", startSeconds: 90, summary: .genesis)
        let m = model(saved: "", marked: true)
        m.linkChanged("https://youtu.be/GQI72THyO5I?t=90"); await m.settle(); await m.save()
        XCTAssertEqual([actions.saved?.document.lessonTheme, actions.saved?.document.background.color], ["evergreen", "#123456"])
    }

    func testSaveFailureReportsAndStays() async {
        actions.saveError = URLError(.notConnectedToInternet)
        script = .found(videoId: "GQI72THyO5I", startSeconds: nil, summary: .genesis)
        let m = model(saved: ""); var popped = false; m.pop = { popped = true }
        m.linkChanged("https://youtu.be/GQI72THyO5I"); await m.settle(); await m.save()
        XCTAssertEqual(reported.count, 1); XCTAssertFalse(popped)
    }

    func testRemoveReturnsToEmptyWithoutSaving() {
        let m = model(saved: "GQI72THyO5I", summary: .genesis)
        let generation = m.screenGeneration
        m.remove()
        XCTAssertEqual(m.state.status, .empty); XCTAssertEqual(m.state.link, ""); XCTAssertGreaterThan(m.screenGeneration, generation)
        XCTAssertNil(actions.saved)
    }

    /// editor-cancel-save: the header reads "Save" only when the found video is not the stored one.
    func testChangedIsFalseForTheStoredVideo() {
        let m = model(saved: "GQI72THyO5I", summary: .genesis)
        XCTAssertEqual(m.state.status, .found); XCTAssertFalse(m.state.changed)
        let stored = ActivityDocument.youtube(videoId: "GQI72THyO5I", startSeconds: 90, previous: nil, background: "#123456", videoTitle: "")
        XCTAssertFalse(YoutubeEditorContainer.Model.differs(videoId: "GQI72THyO5I", startSeconds: 90, from: stored))
        XCTAssertTrue(YoutubeEditorContainer.Model.differs(videoId: "GQI72THyO5I", startSeconds: nil, from: stored))
        XCTAssertTrue(YoutubeEditorContainer.Model.differs(videoId: "dQw4w9WgXcQ", startSeconds: 90, from: stored))
        XCTAssertTrue(YoutubeEditorContainer.Model.differs(videoId: "GQI72THyO5I", startSeconds: nil, from: nil))
    }

    func testReopenSeedsFromSummaryOrLooksUp() async {
        let filled = model(saved: "GQI72THyO5I", start: 90, summary: .genesis)
        XCTAssertEqual(filled.state.status, .found); XCTAssertEqual(filled.state.link, "https://youtu.be/GQI72THyO5I?t=90"); XCTAssertTrue(lookups.isEmpty)
        let legacy = model(saved: "G-2e9mMf7E8", summary: nil)
        XCTAssertEqual(legacy.state.status, .checking); await legacy.settle()
        XCTAssertEqual(lookups, ["https://youtu.be/G-2e9mMf7E8"])
    }

    func testLinkParsingCoversTheFivePatternsAndStartForms() {
        for url in ["https://www.youtube.com/watch?v=GQI72THyO5I", "https://youtu.be/GQI72THyO5I", "https://youtube.com/embed/GQI72THyO5I",
                    "https://youtube.com/v/GQI72THyO5I", "https://youtube.com/shorts/GQI72THyO5I"] {
            XCTAssertEqual(YouTubeLink.videoId(from: url), "GQI72THyO5I", url)
        }
        XCTAssertNil(YouTubeLink.videoId(from: "hello"))
        XCTAssertEqual(YouTubeLink.startSeconds(from: "https://youtu.be/GQI72THyO5I?t=90"), 90)
        XCTAssertEqual(YouTubeLink.startSeconds(from: "https://youtu.be/GQI72THyO5I?t=1m30s"), 90)
        XCTAssertEqual(YouTubeLink.startSeconds(from: "https://www.youtube.com/watch?v=GQI72THyO5I&start=45"), 45)
        XCTAssertNil(YouTubeLink.startSeconds(from: "https://youtu.be/GQI72THyO5I"))
    }

    func testYoutubeEditorIsFullScreen() { XCTAssertTrue(UI2Destination.youtubeEditor(activityId: "a").isFullScreen) }
}

/// Holds a lookup until the test opens it. Unlike a sleep or a stream it ignores cancellation, as a request in flight does.
private final class LookupGate {
    private var continuation: CheckedContinuation<Void, Never>?
    private var isOpen = false

    func wait() async {
        if isOpen { return }
        await withCheckedContinuation { continuation = $0 }
    }

    func open() {
        isOpen = true
        continuation?.resume()
        continuation = nil
    }
}

private extension YouTubeSummary {
    static let genesis = YouTubeSummary(videoId: "GQI72THyO5I", title: "Genesis", channelTitle: "BibleProject", durationSeconds: 463,
                                        coverUrl: nil, embeddable: true, privacyStatus: "public")
}

/// The editor's Actions, scripted: `save` throws `saveError` when set, else records the call.
@MainActor
private final class YoutubeActionsSpy: ActivityActionsProtocol {
    var saveError: Error?
    private(set) var versionReloads: [String] = []
    private(set) var saved: (title: String?, document: ActivityDocument)?

    func reloadDraft(lessonId: String) async throws -> [ContentActivity] { [] }

    func reloadVersion(id: String) async throws -> [ContentActivity] {
        versionReloads.append(id)
        return []
    }

    func save(activityId: String, title: String?, document: ActivityDocument) async throws {
        if let saveError { throw saveError }
        saved = (title, document)
    }

    func delete(activityId: String) async throws {}
}
