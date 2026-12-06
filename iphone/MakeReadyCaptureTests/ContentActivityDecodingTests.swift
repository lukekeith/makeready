import XCTest
@testable import MakeReady

final class ContentActivityDecodingTests: XCTestCase {
    private enum Fixture {
        static let draftPayload = #"""
        {"version":{"id":"v1","lessonId":"l1","enrollmentId":null,"number":2,"status":"DRAFT",
                    "title":"Lesson","estimatedSeconds":90,"publishedAt":null},
         "activities":[
           {"id":"a1","lessonVersionId":"v1","activityKey":"k1","position":0,"kind":"text","title":"Text",
            "document":{"schemaVersion":1,"kind":"text","background":{"color":"#000000"},
                        "content":{"type":"canvas","objects":[]},"actions":[]},"estimatedSeconds":null},
           {"id":"a2","lessonVersionId":"v1","activityKey":"k2","position":1,"kind":"quiz","title":"Quiz",
            "document":{"schemaVersion":1,"kind":"quiz"},"estimatedSeconds":30}],
         "media":{"m1":{"url":"https://cdn.example/m1.jpg","width":800,"height":600,"kind":"image"},
                  "m2":{"url":"https://cdn.example/m2.mp4","kind":"video","playbackUrl":"https://cdn.example/m2.m3u8",
                        "posterUrl":"https://cdn.example/m2.jpg","durationSeconds":12.5,"uploaderName":"Sam"}}}
        """#
        static let publishedVersion = #"""
        {"id":"v9","lessonId":"l1","enrollmentId":"e1","number":3,"status":"PUBLISHED","title":null,
         "estimatedSeconds":null,"publishedAt":"2026-11-07T10:20:30.123Z"}
        """#
    }

    func testLessonVersionPayloadDecodes() throws {
        let p = try JSONDecoder.apiDecoder.decode(LessonVersionPayload.self, from: Data(Fixture.draftPayload.utf8))
        XCTAssertEqual(p.version.status, .draft)
        XCTAssertEqual(p.activities.map(\.activityKey), ["k1", "k2"])
        XCTAssertEqual(p.media["m1"]?.kind, "image")
    }

    func testMediaMapEntryCarriesVideoFields() throws {
        let p = try JSONDecoder.apiDecoder.decode(LessonVersionPayload.self, from: Data(Fixture.draftPayload.utf8))
        XCTAssertEqual(p.media["m2"]?.playbackUrl, "https://cdn.example/m2.m3u8")
        XCTAssertEqual(p.media["m2"]?.durationSeconds, 12.5)
        XCTAssertEqual(p.media["m2"]?.uploaderName, "Sam")
        XCTAssertNil(p.media["m1"]?.posterUrl)
    }

    func testAnUnknownKindDoesNotFailTheLesson() throws {
        let p = try JSONDecoder.apiDecoder.decode(LessonVersionPayload.self, from: Data(Fixture.draftPayload.utf8))
        guard case .fallback = p.activities[1].document.renderable else { return XCTFail("expected fallback") }
        guard case .canvas = p.activities[0].document.renderable else { return XCTFail("expected canvas") }
    }

    func testPublishedVersionWithFractionalSecondsDecodes() throws {
        let v = try JSONDecoder.apiDecoder.decode(LessonVersion.self, from: Data(Fixture.publishedVersion.utf8))
        XCTAssertEqual(v.status, .published)
        XCTAssertEqual(v.enrollmentId, "e1")
        XCTAssertNotNil(v.publishedAt)
    }

    func testResponseCountDecodesOrNil() throws {
        func decodeActivity(responseCount: Int?) throws -> ContentActivity {
            let count = responseCount.map { #","responseCount":\#($0)"# } ?? ""
            let json = #"{"id":"p1","lessonVersionId":"v1","activityKey":"k","position":0,"kind":"poll","title":"Poll","document":{"schemaVersion":1,"kind":"poll"},"estimatedSeconds":null\#(count)}"#
            return try JSONDecoder.apiDecoder.decode(ContentActivity.self, from: Data(json.utf8))
        }
        func decodeSummary(responseCount: Int?) throws -> ActivitySummary {
            let count = responseCount.map { #","responseCount":\#($0)"# } ?? ""
            let json = #"{"id":"p1","activityKey":"k","position":0,"kind":"poll","title":"Poll","document":{"schemaVersion":1,"kind":"poll"}\#(count)}"#
            return try JSONDecoder.apiDecoder.decode(ActivitySummary.self, from: Data(json.utf8))
        }
        XCTAssertEqual(try decodeActivity(responseCount: 14).responseCount, 14)
        XCTAssertNil(try decodeActivity(responseCount: nil).responseCount)
        XCTAssertEqual(try decodeSummary(responseCount: 14).responseCount, 14)
        XCTAssertNil(try decodeSummary(responseCount: nil).responseCount)
    }

    /// youtube-activity D12: `youtube` decodes when filled; absent and null are nil.
    func testSummaryDecodesAndNullIsNil() throws {
        func decodeActivity(kind: String, extra: String) throws -> ContentActivity {
            let json = #"{"id":"y1","lessonVersionId":"v1","activityKey":"k","position":0,"kind":"\#(kind)","title":"YouTube","document":{"schemaVersion":1,"kind":"youtube"},"estimatedSeconds":null\#(extra)}"#
            return try JSONDecoder.apiDecoder.decode(ContentActivity.self, from: Data(json.utf8))
        }
        func decodeSummary(extra: String) throws -> ActivitySummary {
            let json = #"{"id":"y1","activityKey":"k","position":0,"kind":"youtube","title":"YouTube","document":{"schemaVersion":1,"kind":"youtube"}\#(extra)}"#
            return try JSONDecoder.apiDecoder.decode(ActivitySummary.self, from: Data(json.utf8))
        }
        let filled = try decodeActivity(kind: "youtube", extra: #","youtube":{"videoId":"GQI72THyO5I","title":"Genesis","channelTitle":"BibleProject","durationSeconds":463,"coverUrl":"https://cdn/x.jpg","embeddable":true,"privacyStatus":"public"}"#)
        XCTAssertEqual(filled.youtube?.title, "Genesis")
        XCTAssertEqual(filled.youtube?.durationSeconds, 463)
        XCTAssertNil(try decodeActivity(kind: "youtube", extra: #","youtube":null"#).youtube)
        XCTAssertNil(try decodeActivity(kind: "youtube", extra: "").youtube)
        let noCover = try decodeActivity(kind: "youtube", extra: #","youtube":{"videoId":"a","title":"","channelTitle":"","durationSeconds":null,"coverUrl":null,"embeddable":true,"privacyStatus":"public"}"#)
        XCTAssertNil(noCover.youtube?.coverUrl)
        XCTAssertEqual(try decodeSummary(extra: #","youtube":{"videoId":"a","title":"Genesis","channelTitle":"","durationSeconds":null,"coverUrl":null,"embeddable":true,"privacyStatus":"public"}"#).youtube?.title, "Genesis")
        XCTAssertNil(try decodeSummary(extra: #","youtube":null"#).youtube)
    }
}
