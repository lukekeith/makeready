import XCTest
@testable import MakeReady

/// lesson-theme-picker D43, D44: poll, write and YouTube pages draw a stored ground and (poll, write) a style;
/// with neither they draw as today.
final class ActivityPageStyleTests: XCTestCase {
    private static let evergreen = ActivityPageStyle(ink: "#F3EAD6", accent: "#C9A96A", font: "classic")

    /// A player state with no pages, as the capture fixture's base builds one.
    private func player(kinds: [String], grounds: [String?] = [], styles: [ActivityPageStyle?] = []) -> ActivitiesPlayerScreen.State {
        var state = ActivitiesPlayerScreen.State(
            pageCount: kinds.count, anchor: 0, drag: 0, activePage: 0, morphProgress: 0, thumbFraction: nil,
            railVisible: true, topAction: "share", topInset: 59, bottomInset: 34,
            pageIndexes: Array(kinds.indices), pageKinds: kinds, inner: [], pageColorHexes: [], pageImageURLs: [],
            pageImageFocalXs: [], pageImageFocalYs: [], pageWashHexes: [], pageWashOpacities: [],
            pageVerticalAnchors: [], pageTitles: [], pageBodies: [], pagePlaceholders: [],
            pageCaptionLines: [], pagePresenterNames: [], pagePresenterImageURLs: [], pagePresenterInitials: [],
            pageReferences: [], pageRemainingTimes: [], pageProgresses: [], pagePlaying: [], pageBuffering: [],
            objectPages: [], objectTexts: [], objectFonts: [], objectColors: [], objectWeights: [], objectSizes: [],
            objectAlignments: [], objectLabels: [], objectListStyles: [], objectStartNumbers: [],
            objectAnimations: [], objectAnimationLoops: [], objectEffects: [], objectXs: [], objectYs: [],
            objectScales: [], objectRotations: [], objectWidths: [], objectHeights: [],
            markObjects: [], markStarts: [], markEnds: [], markKinds: [], markHrefs: [],
            highlightObjects: [], highlightStarts: [], highlightEnds: [],
            actionPages: [], actionIDs: [], actionKinds: [], actionLabels: [], actionPlacements: [], actionValues: [],
            sheetKind: "", sheetTitle: "", sheetBodyText: "", sheetPrompt: "", animationStart: nil
        )
        state.pageGrounds = grounds
        state.pageStyles = styles
        return state
    }

    func testToneFollowsTheGroundAndStatesDefaultToTodaysLook() {
        XCTAssertEqual(ActivityPageStyle.tone(onGround: "#DCEEF2"), .dark)
        XCTAssertEqual(ActivityPageStyle.tone(onGround: "#1F3B2F"), .light)
        XCTAssertEqual(ActivityPageStyle.tone(onGround: "not a colour"), .light)
        var poll = PollActivityScreen.State(question: "Q", description: "", choice: "one", answers: ["A", "B"])
        XCTAssertNil(poll.ground); XCTAssertNil(poll.style)
        poll.ground = "#2D5A50"; poll.style = ActivityPageStyle(ink: "#F3EAD6", accent: "#C9A96A", font: "classic")
        XCTAssertEqual(poll.style, ActivityPageStyle(ink: "#F3EAD6", accent: "#C9A96A", font: "classic"))
    }

    func testWriteAndYoutubeStatesDefaultToNoGroundAndNoStyle() {
        let write = WriteActivityScreen.State(title: "T", description: "")
        XCTAssertNil(write.ground); XCTAssertNil(write.style)
        let youtube = YoutubeActivityScreen.State(title: "T", channel: "C", duration: "1:00", coverURL: "")
        XCTAssertNil(youtube.ground)
    }

    func testPlayerLookupsAreNilByDefaultAndReturnTheSetValue() {
        let kinds = ["poll", "write", "youtube", "canvas"]
        let bare = player(kinds: kinds)
        for index in kinds.indices {
            XCTAssertNil(bare.ground(forPage: index)); XCTAssertNil(bare.style(forPage: index))
            XCTAssertNil(bare.youtubeTone(forPage: index))
        }
        let set = player(kinds: kinds, grounds: ["#2D5A50", "#1A2E25", "#DCEEF2", nil],
                         styles: [Self.evergreen, Self.evergreen, nil, nil])
        XCTAssertEqual(set.ground(forPage: 0), "#2D5A50")
        XCTAssertEqual(set.style(forPage: 1), Self.evergreen)
        XCTAssertEqual(set.ground(forPage: 2), "#DCEEF2")
        XCTAssertNil(set.style(forPage: 2))
        XCTAssertEqual(set.youtubeTone(forPage: 2), .dark)
        XCTAssertNil(set.youtubeTone(forPage: 0))
        XCTAssertNil(set.ground(forPage: 3))
    }
}
