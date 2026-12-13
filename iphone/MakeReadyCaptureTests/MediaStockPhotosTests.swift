import XCTest
@testable import MakeReady

/// cover-designs D4/D11: the stock photos load into AppState and the media map; a failure throws so
/// the container decides the surface.
@MainActor
final class MediaStockPhotosTests: XCTestCase {
    private var state: AppState!
    private var api: StubAPIClient!

    override func setUp() {
        super.setUp()
        StatePersistence.shared.clear()
        state = AppState()
        api = StubAPIClient()
    }

    override func tearDown() {
        StatePersistence.shared.clear()
        super.tearDown()
    }

    func testLoadStockPhotosWritesStateAndMediaMap() async throws {
        api.stub("GET", "/api/media/stock", json: #"{"success":true,"stock":[{"id":"river","mediaId":"m-r","url":"https://img/r.jpeg","thumbnailUrl":null,"width":2400,"height":1600}]}"#)
        try await MediaActions(api: api, state: state).loadStockPhotos()
        XCTAssertEqual(state.stockPhotos["river"]?.mediaId, "m-r")
        XCTAssertEqual(state.mediaMap["m-r"]?.url, "https://img/r.jpeg")
    }

    func testLoadStockPhotosThrowsOnFailure() async {
        api.stub("GET", "/api/media/stock", status: 500, json: #"{"success":false}"#)
        do { try await MediaActions(api: api, state: state).loadStockPhotos(); XCTFail("expected a throw") } catch {}
        XCTAssertTrue(state.stockPhotos.isEmpty)
    }
}
