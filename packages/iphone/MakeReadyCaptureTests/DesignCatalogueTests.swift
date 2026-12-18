import XCTest
@testable import MakeReady

/// member-preview D10, D11, D19, D36: C5 decodes into `AppState.designCatalogue`, cache-first, in its own disk file;
/// offline leaves the built-in catalogue; a value this build can't draw is flagged, not dropped.
@MainActor
final class DesignCatalogueTests: XCTestCase {

    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("design-catalogue-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private var cache: DesignCatalogueCache { DesignCatalogueCache(directory: directory) }

    /// The committed catalogue file, the way C5 serves it: `version` is the hash the ETag carries.
    private static func servedFile(version: String, mutate: (inout [String: Any]) -> Void = { _ in }) throws -> Data {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("server/data/design-catalogue.json")
        var body = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        body["version"] = version
        mutate(&body)
        return try JSONSerialization.data(withJSONObject: body)
    }

    private func stub(json: Data) -> StubAPIClient {
        let api = StubAPIClient()
        api.stub("GET", "/api/design-catalogue", json: String(decoding: json, as: UTF8.self))
        return api
    }

    private func actions(_ api: StubAPIClient, _ state: AppState) -> DesignCatalogueActions {
        DesignCatalogueActions(api: api, state: state, cache: cache, environment: .local)
    }

    func testDecodesC5AndReplacesBuiltIn() async throws {
        let s = AppState()
        await actions(stub(json: try Self.servedFile(version: "abc")), s).load()
        XCTAssertEqual(s.designCatalogue.version, "abc")
        XCTAssertEqual(try cache.read(environment: .local)?.version, "abc")
        XCTAssertEqual(s.designCatalogue.textThemes.count, 24)
    }

    func testOfflineFallsBackToBuiltIn() async {
        let api = StubAPIClient()
        api.errorToThrow = URLError(.notConnectedToInternet)
        let s = AppState()
        await actions(api, s).load()
        XCTAssertEqual(s.designCatalogue.textThemes.map(\.id), DesignCatalogue.builtIn.textThemes.map(\.id))
        XCTAssertEqual(s.designCatalogue.version, DesignCatalogue.builtInVersion)
        XCTAssertNil(s.activeSurfacedError, "no top banner for a background load")
        XCTAssertEqual(api.ifNoneMatchSent, [nil])
    }

    func test304KeepsCachedCopy() async throws {
        var v1 = DesignCatalogue.builtIn
        v1.version = "v1"
        try cache.write(v1, environment: .local)
        let api = StubAPIClient()
        api.stub("GET", "/api/design-catalogue", status: 304, json: "")
        let s = AppState()
        await actions(api, s).load()
        XCTAssertEqual(s.designCatalogue.version, "v1")
        XCTAssertEqual(try cache.read(environment: .local)?.version, "v1")
        XCTAssertEqual(api.ifNoneMatchSent, ["\"v1\""])
    }

    func testCachedCopyIsInStateWhenTheRequestFails() async throws {
        var v1 = DesignCatalogue.builtIn
        v1.version = "v1"
        try cache.write(v1, environment: .local)
        let api = StubAPIClient()
        api.errorToThrow = URLError(.notConnectedToInternet)
        let s = AppState()
        await actions(api, s).load()
        XCTAssertEqual(s.designCatalogue.version, "v1")
    }

    func testServed200ReplacesTheCachedCopyOnDisk() async throws {
        var v1 = DesignCatalogue.builtIn
        v1.version = "v1"
        try cache.write(v1, environment: .local)
        let s = AppState()
        await actions(stub(json: try Self.servedFile(version: "v2")), s).load()
        XCTAssertEqual(s.designCatalogue.version, "v2")
        XCTAssertEqual(try cache.read(environment: .local)?.version, "v2")
    }

    func testCacheIsPerEnvironment() throws {
        try cache.write(DesignCatalogue.builtIn, environment: .local)
        XCTAssertNil(try cache.read(environment: .production))
    }

    func testCacheSurvivesPersistedStateVersionBump() throws {
        var v1 = DesignCatalogue.builtIn
        v1.version = "v1"
        try cache.write(v1, environment: .local)
        // A state file of another schema version is discarded whole by `StatePersistence.load()`.
        let stateFile = directory.appendingPathComponent("app_state_local.json")
        try Data(#"{"schemaVersion":\#(PersistedState.currentSchemaVersion - 1)}"#.utf8).write(to: stateFile)
        XCTAssertNil(StatePersistence(fileURL: stateFile).load())
        XCTAssertFalse(FileManager.default.fileExists(atPath: stateFile.path))
        XCTAssertEqual(try cache.read(environment: .local)?.version, "v1")
    }

    func testUnknownDecorationIsNotDrawable() throws {
        let data = try Self.servedFile(version: "abc") { body in
            var themes = body["textThemes"] as? [[String: Any]] ?? []
            var added = themes[0]
            added["id"] = "t-new"
            added["decorations"] = [["kind": "sparkle"]]
            themes.append(added)
            body["textThemes"] = themes
        }
        let c = try JSONDecoder().decode(DesignCatalogue.self, from: data)
        XCTAssertFalse(c.textThemes.first { $0.id == "t-new" }!.drawable)
        XCTAssertEqual(c.textThemes.count, 25, "an unknown value still decodes")
        XCTAssertEqual(c.drawableTextThemes.count, 24, "and is left out of a picker")
    }

    func testUnknownBibleVerseCiteBackgroundAndLineArtAreNotDrawable() throws {
        let data = try Self.servedFile(version: "abc") { body in
            var themes = body["bibleThemes"] as? [[String: Any]] ?? []
            func variant(_ id: String, _ change: (inout [String: Any]) -> Void) {
                var t = themes[0]
                t["id"] = id
                change(&t)
                themes.append(t)
            }
            variant("verse") { $0["verse"] = "confetti" }
            variant("cite") { $0["cite"] = "floating" }
            variant("bg") { $0["background"] = ["kind": "video"] }
            variant("art") { t in
                var art = (themes.first { $0["lineArt"] is [String: Any] }?["lineArt"] as? [String: Any]) ?? [:]
                art["artKey"] = "no-such-drawing"
                t["lineArt"] = art
            }
            body["bibleThemes"] = themes
        }
        let c = try JSONDecoder().decode(DesignCatalogue.self, from: data)
        for id in ["verse", "cite", "bg", "art"] {
            XCTAssertFalse(c.bibleThemes.first { $0.id == id }!.drawable, id)
        }
        XCTAssertEqual(c.drawableBibleThemes.count, 24)
    }

    func testUnknownCoverFamilyIsNotDrawable() throws {
        let data = try Self.servedFile(version: "abc") { body in
            var designs = body["coverDesigns"] as? [[String: Any]] ?? []
            var added = designs[0]
            added["id"] = "hologram"
            added["family"] = "hologram"
            designs.append(added)
            body["coverDesigns"] = designs
        }
        let c = try JSONDecoder().decode(DesignCatalogue.self, from: data)
        XCTAssertFalse(c.coverDesigns.first { $0.id == "hologram" }!.drawable)
        XCTAssertEqual(c.drawableCoverDesigns.count, 34)
    }

    /// The committed file and today's Swift catalogues describe the same set, and this build draws all of it.
    func testBuiltInMatchesTheServedFileAndEveryEntryIsDrawable() throws {
        let served = try JSONDecoder().decode(DesignCatalogue.self, from: Self.servedFile(version: "abc"))
        XCTAssertEqual(served.textThemes.map(\.id), DesignCatalogue.builtIn.textThemes.map(\.id))
        XCTAssertEqual(served.coverDesigns.map(\.id), DesignCatalogue.builtIn.coverDesigns.map(\.id))
        XCTAssertEqual(served.bibleThemes.map(\.id), DesignCatalogue.builtIn.bibleThemes.map(\.id).filter { $0 != "blank" })
        XCTAssertEqual(served.drawableTextThemes.count, served.textThemes.count)
        XCTAssertEqual(served.drawableBibleThemes.count, served.bibleThemes.count)
        XCTAssertEqual(served.drawableCoverDesigns.count, served.coverDesigns.count)
        XCTAssertEqual(DesignCatalogue.builtIn.drawableTextThemes.count, DesignCatalogue.builtIn.textThemes.count)
        XCTAssertEqual(DesignCatalogue.builtIn.drawableBibleThemes.count, DesignCatalogue.builtIn.bibleThemes.count)
        XCTAssertEqual(DesignCatalogue.builtIn.drawableCoverDesigns.count, DesignCatalogue.builtIn.coverDesigns.count)
        for (builtIn, file) in zip(DesignCatalogue.builtIn.textThemes, served.textThemes) {
            XCTAssertEqual(builtIn.ink, file.ink, builtIn.id)
            XCTAssertEqual(builtIn.lineArt?.artKey, file.lineArt?.artKey, builtIn.id)
        }
    }

    /// Nothing but this ties the hand-copied `CoverDesign.of` literals to the served file: every design, field by field
    /// (boxes within a hundredth of a unit, since the literals are rounded to two places).
    func testEveryBuiltInCoverDesignMatchesTheServedFile() throws {
        let served = try Self.servedCatalogue()
        let builtIn = DesignCatalogue.builtIn
        XCTAssertEqual(builtIn.drawableCoverDesigns.count, 34)
        func assertSame(_ a: DesignCatalogue.Drawing?, _ b: DesignCatalogue.Drawing?, _ label: String) {
            XCTAssertEqual(a?.artKey, b?.artKey, label)
            XCTAssertEqual(a?.color, b?.color, label)
            XCTAssertEqual(a?.tones, b?.tones, label)
            XCTAssertEqual(a?.rotation ?? 0, b?.rotation ?? 0, accuracy: 0.01, label)
            XCTAssertEqual(a?.x ?? 0, b?.x ?? 0, accuracy: 0.01, label)
            XCTAssertEqual(a?.y ?? 0, b?.y ?? 0, accuracy: 0.01, label)
            XCTAssertEqual(a?.width ?? 0, b?.width ?? 0, accuracy: 0.01, label)
        }
        for file in served.coverDesigns {
            let mine = try XCTUnwrap(builtIn.coverDesigns.first { $0.id == file.id }, file.id)
            XCTAssertEqual(mine.family, file.family, file.id)
            XCTAssertEqual(mine.solidColor, file.solidColor, file.id)
            XCTAssertEqual(mine.wash, file.wash, file.id)
            XCTAssertEqual(mine.starterStockId, file.starterStockId, file.id)
            XCTAssertEqual(mine.baseColor, file.baseColor, file.id)
            XCTAssertEqual(mine.eyebrow, file.eyebrow, file.id)
            XCTAssertEqual(mine.title, file.title, file.id)
            XCTAssertEqual(mine.subtitle, file.subtitle, file.id)
            XCTAssertEqual(mine.block, file.block, file.id)
            assertSame(mine.lineArt, file.lineArt, file.id)
            XCTAssertEqual(mine.lineArtMore?.count, file.lineArtMore?.count, file.id)
            for (a, b) in zip(mine.lineArtMore ?? [], file.lineArtMore ?? []) { assertSame(a, b, file.id) }
        }
    }

    func testCatalogueRoundTripsThroughTheCacheFile() throws {
        let served = try JSONDecoder().decode(DesignCatalogue.self, from: Self.servedFile(version: "abc"))
        try cache.write(served, environment: .staging)
        XCTAssertEqual(try cache.read(environment: .staging), served)
    }

    /// The server's committed catalogue, decoded.
    static func servedCatalogue() throws -> DesignCatalogue {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../server/data/design-catalogue.json")
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        object["version"] = "test"
        return try JSONDecoder().decode(DesignCatalogue.self, from: JSONSerialization.data(withJSONObject: object))
    }

    /// lesson-theme-picker D17, D21, D32, D33.
    func testTheServedCatalogueDecodesItsLessonLists() throws {
        let catalogue = try Self.servedCatalogue()
        XCTAssertEqual([catalogue.lessonThemes.count, catalogue.lessonTextThemes.count, catalogue.lessonBibleThemes.count], [100, 100, 100])
        let evergreen = try XCTUnwrap(catalogue.lessonTheme("evergreen"))
        XCTAssertEqual([evergreen.name, evergreen.group, evergreen.look, evergreen.purpose], ["Evergreen", "Church year", "dark", "Advent, steady faith, Psalm 1"])
        XCTAssertEqual([evergreen.cover.design, evergreen.cover.stockId, evergreen.cover.tone], ["evergreen", "river", nil])
        XCTAssertEqual([evergreen.text, evergreen.bible, evergreen.poll.ground, evergreen.write.ground, evergreen.youtube.ground],
                       ["lt-evergreen", "lt-evergreen", "#2D5A50", "#1A2E25", "#1F3B2F"])
        XCTAssertEqual(catalogue.drawableCoverDesigns.count, 34)
        let shepherd = try XCTUnwrap(catalogue.coverDesigns.first { $0.id == "shepherd" })
        XCTAssertEqual(shepherd.block?.top, 400); XCTAssertEqual(shepherd.block?.align, "left"); XCTAssertEqual(shepherd.block?.right, 120)
        XCTAssertEqual(shepherd.lineArtMore?.map(\.artKey), ["hills"])
        XCTAssertNil(catalogue.coverDesigns.first { $0.id == "northstar" }?.block)
    }

    /// D17, D39, D46.
    func testAnLtIdIsFoundPerKindAndAnOldShapeDoesNotDecode() throws {
        let catalogue = try Self.servedCatalogue()
        XCTAssertEqual(TextTheme.named("lt-evergreen", in: catalogue)?.id, "lt-evergreen")
        XCTAssertEqual(BibleTheme.named("lt-evergreen", in: catalogue)?.id, "lt-evergreen")
        let old = #"{"version":"v","textThemes":[],"bibleThemes":[],"coverDesigns":[]}"#
        XCTAssertThrowsError(try JSONDecoder().decode(DesignCatalogue.self, from: Data(old.utf8)))
    }

    /// lesson-theme-picker D40: the calendar's scheduled-version read carries `lessonTheme` too, and `apply` records it.
    func testAScheduledVersionReadRecordsItsLessonsTheme() async throws {
        let state = AppState()
        let api = StubAPIClient()
        let version = #"{"id":"v9","lessonId":"l1","enrollmentId":"e1","number":2,"status":"PUBLISHED","title":null,"estimatedSeconds":0,"publishedAt":null}"#
        api.stub("GET", "/api/scheduled-lessons/s1/version",
                 json: #"{"version":"# + version + #","activities":[],"media":{},"lessonTheme":"evergreen","locked":false}"#)
        let opened = try await EnrollmentActions(api: api, state: state).openScheduledLessonVersion(scheduleId: "s1")
        XCTAssertEqual(opened.id, "v9")
        XCTAssertEqual(state.versionLessonThemes["v9"], "evergreen")
        XCTAssertEqual(state.lessonThemeId(forLesson: "l1", versionId: "v9"), "evergreen")
    }

    /// lesson-theme-picker D40, D46.
    func testAVersionReadRecordsItsLessonsThemeAndAnOldCacheIsDeleted() async throws {
        let state = AppState()
        let api = StubAPIClient()
        let version = #"{"id":"v1","lessonId":"l1","enrollmentId":null,"number":1,"status":"DRAFT","title":null,"estimatedSeconds":0,"publishedAt":null}"#
        api.stub("GET", "/api/lesson-versions/v1", json: #"{"version":"# + version + #","activities":[],"media":{},"lessonTheme":"evergreen"}"#)
        try await ActivityActions(api: api, state: state).loadVersion(id: "v1")
        XCTAssertEqual(state.lessonThemeId(forLesson: "l1", versionId: "v1"), "evergreen")
        state.lessons.upsert(.fixture(id: "l2", position: 1, theme: "garden"))
        XCTAssertEqual(state.lessonThemeId(forLesson: "l2", versionId: nil), "garden")
        api.stub("GET", "/api/lesson-versions/v1", json: #"{"version":"# + version + #","activities":[],"media":{}}"#)
        try await ActivityActions(api: api, state: state).loadVersion(id: "v1")
        XCTAssertNil(state.versionLessonThemes["v1"])
        let file = directory.appendingPathComponent("design_catalogue_Local.json")
        try Data(#"{"version":"etag-1","textThemes":[],"bibleThemes":[],"coverDesigns":[]}"#.utf8).write(to: file)
        XCTAssertNil(try cache.read(environment: .local)); XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }
}

extension Lesson {
    /// A lesson for tests: only what a test names.
    static func fixture(id: String, position: Int, theme: String? = nil) -> Lesson {
        Lesson(id: id, position: position, theme: theme)
    }
}
