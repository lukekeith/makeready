import XCTest
@testable import MakeReady

/// line-art-editing D18, D27: the library loads once per session into `AppState.lineArt` with a plain GET,
/// a failure is recorded without the top banner, and the session's end empties it.
@MainActor
final class LineArtActionsTests: XCTestCase {
    override func setUp() {
        super.setUp()
        StatePersistence.shared.clear()
    }

    override func tearDown() {
        StatePersistence.shared.clear()
        super.tearDown()
    }

    private enum Scripted {
        case success(String)
        case failure(Error)
    }

    /// `LineArtActions` over the scripted API double: the one scripted answer to `GET /api/line-art`.
    private func makeActions(responses: [Scripted]) -> (LineArtActions, AppState, StubAPIClient) {
        let api = StubAPIClient()
        switch responses.first {
        case .success(let json): api.stub("GET", "/api/line-art", json: json)
        case .failure(let error): api.errorToThrow = error
        case nil: break
        }
        let state = AppState()
        return (LineArtActions(api: api, state: state), state, api)
    }

    func testLoadStoresTheLibraryInServerOrderAndLoadsOnce() async {
        let (actions, state, api) = makeActions(responses: [.success(#"{"success":true,"art":[{"key":"b","name":"B","kind":"edge","w":212,"h":50,"tags":[],"strokes":[{"d":"M0,0"}]},{"key":"a","name":"A","kind":"object","w":212,"h":212,"tags":["x"],"strokes":[{"d":"M1,1"}]}]}"#)])
        let first = await actions.loadLibrary(), second = await actions.loadLibrary()
        XCTAssertTrue(first && second)
        XCTAssertEqual(state.lineArt.map(\.key), ["b", "a"])
        XCTAssertEqual(api.calls.map(\.endpoint), ["/api/line-art"])
        state.clearAllData()
        XCTAssertTrue(state.lineArt.isEmpty)   // D27: cleared with the session
    }

    func testAFailedLoadIsRecordedWithoutTheBanner() async {
        let (actions, state, _) = makeActions(responses: [.failure(URLError(.notConnectedToInternet))])
        let ok = await actions.loadLibrary()
        XCTAssertFalse(ok); XCTAssertTrue(state.lineArt.isEmpty)
        XCTAssertEqual(state.errors.last?.surface, false)
    }
}
