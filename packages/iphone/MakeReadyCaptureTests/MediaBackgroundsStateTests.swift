import XCTest
@testable import MakeReady

/// theme-backgrounds D16/D24: the item decodes the collection fields, AppState keeps Backgrounds in
/// their own store (never `mediaLibrary`), and `loadBackgrounds` pages by `nextCursor`.
@MainActor
final class MediaBackgroundsStateTests: XCTestCase {
    private let base = "/api/media/browse?collection=backgrounds&limit=200"

    override func setUp() {
        super.setUp()
        StatePersistence.shared.clear()
    }

    override func tearDown() {
        StatePersistence.shared.clear()
        super.tearDown()
    }

    private func itemJSON(_ id: String, extra: String = "") -> String {
        #"{"id":"\#(id)","title":"\#(id)","url":"https://img/\#(id).jpeg","type":"photo","uploadStatus":"ready","tags":[],"usageCount":0,"createdAt":"2026-10-01T12:00:00.000Z","updatedAt":"2026-10-01T12:00:00.000Z"\#(extra)}"#
    }

    private func decode(_ json: String) throws -> MediaLibraryItem {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let string = try decoder.singleValueContainer().decode(String.self)
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            guard let date = formatter.date(from: string) else {
                throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: string))
            }
            return date
        }
        return try decoder.decode(MediaLibraryItem.self, from: Data(json.utf8))
    }

    /// A minimal item with the keys of `extra` (a JSON object, or "" for none) spliced in.
    private func decodeItem(_ extra: String) throws -> MediaLibraryItem {
        let inner = extra.dropFirst().dropLast()
        return try decode(itemJSON("x", extra: inner.isEmpty ? "" : "," + inner))
    }

    private func item(_ id: String, collection: String? = nil) throws -> MediaLibraryItem {
        let extra = collection.map { #","collection":"\#($0)""# } ?? ""
        return try decode(itemJSON(id, extra: extra))
    }

    private func page(_ ids: [String], next: String?) -> String {
        let cursor = next.map { #""\#($0)""# } ?? "null"
        return #"{"success":true,"data":[\#(ids.map { itemJSON($0, extra: #","collection":"backgrounds""#) }.joined(separator: ","))],"hasMore":\#(next != nil),"nextCursor":\#(cursor)}"#
    }

    func testItemDecodesCollectionFieldsAndTheirAbsence() throws {
        let with = try decodeItem(#"{"collection":"backgrounds","collectionKey":"01-alpenglow"}"#)
        XCTAssertEqual(with.collection, "backgrounds"); XCTAssertEqual(with.collectionKey, "01-alpenglow")
        let without = try decodeItem("")
        XCTAssertNil(without.collection); XCTAssertNil(without.collectionKey)
    }

    func testBackgroundsEndpoint() {
        XCTAssertEqual(MediaActions.backgroundsEndpoint(cursor: nil), "/api/media/browse?collection=backgrounds&limit=200")
        XCTAssertTrue(MediaActions.backgroundsEndpoint(cursor: "abc").hasSuffix("&cursor=abc"))
    }

    func testMediaItemResolvesFromEitherStoreAndSignOutClears() throws {
        let state = AppState.shared
        state.backgrounds.replaceAll([try item("bg1", collection: "backgrounds")]); state.backgroundIds = ["bg1"]
        XCTAssertEqual(state.mediaItem(id: "bg1")?.id, "bg1")
        XCTAssertNil(state.mediaLibrary["bg1"])
        state.clearAllData()
        XCTAssertTrue(state.backgrounds.all.isEmpty); XCTAssertEqual(state.backgroundIds, [])
    }

    func testLoadBackgroundsPagesInServerOrderAndNeverTouchesTheLibrary() async {
        let state = AppState(); state.organizationId = "o1"
        let api = StubAPIClient()
        api.stub("GET", base, json: page(["b", "a"], next: "c1"))
        api.stub("GET", base + "&cursor=c1", json: page(["c"], next: nil))
        let outcome = await MediaActions(api: api, state: state).loadBackgrounds()
        XCTAssertEqual(outcome, .completed)
        XCTAssertEqual(state.backgroundIds, ["b", "a", "c"])
        XCTAssertEqual(state.backgrounds.count, 3)
        XCTAssertTrue(state.mediaLibrary.all.isEmpty)
    }

    func testLoadBackgroundsFailureKeepsWhatWasThere() async throws {
        let state = AppState(); state.organizationId = "o1"
        state.backgrounds.replaceAll([try item("old")]); state.backgroundIds = ["old"]
        let api = StubAPIClient()
        api.stub("GET", base, json: page(["new1"], next: "c1"))
        api.stub("GET", base + "&cursor=c1", status: 500, json: #"{"success":false,"error":"boom"}"#)
        let outcome = await MediaActions(api: api, state: state).loadBackgrounds()
        XCTAssertEqual(outcome, .failed)
        XCTAssertEqual(state.backgroundIds, ["old"])
        XCTAssertNotNil(state.backgrounds["old"])
    }
}
