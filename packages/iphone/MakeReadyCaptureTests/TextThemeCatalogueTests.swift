import XCTest
@testable import MakeReady

/// text-themes D1, D5, D9, D13: the TextTheme catalogue carries the proof's values × 440/393.
final class TextThemeCatalogueTests: XCTestCase {
    func testCatalogueIsTheProofsTwentyFour() {
        XCTAssertEqual(TextTheme.catalogue.map(\.id), ["paper", "midnight", "sage", "citrus", "coral", "notebook", "chalkboard",
            "blush", "slate", "gallery", "sunday", "indexcard", "summit", "nightwatch", "stillwater", "glass", "meadow",
            "window", "violethour", "deepteal", "wine", "forest", "dawn", "aurora"])
        XCTAssertTrue(TextTheme.catalogue.allSatisfy { [400, 500, 700].contains($0.weight) })
        XCTAssertNil(TextTheme.named("blank")); XCTAssertNil(TextTheme.named("harvest-moon"))
    }

    func testPaperValues() {
        let p = TextTheme.named("paper")!
        XCTAssertEqual(p.font, "serif"); XCTAssertEqual(p.weight, 700); XCTAssertEqual(p.ink, "#2A2620")
        XCTAssertEqual(p.size(.short), 32 * 440 / 393, accuracy: 0.01)
        XCTAssertEqual(p.size(.long), 17 * 440 / 393, accuracy: 0.01)
        XCTAssertEqual(p.alignment(.short), "center"); XCTAssertEqual(p.alignment(.medium), "left")
        XCTAssertEqual(p.zone.minY, 140 * 440 / 393, accuracy: 0.01)
        XCTAssertEqual(p.lineHeight(.short), 1.18); XCTAssertEqual(p.lineHeight(.long), 1.35)
    }

    func testCaseShortTierOnly() {
        XCTAssertEqual(TextTheme.named("sunday")!.textCase(.short), .upper)
        XCTAssertEqual(TextTheme.named("sunday")!.textCase(.medium), .none)
        XCTAssertEqual(TextTheme.named("citrus")!.textCase(.short), .lower)
        XCTAssertTrue(TextTheme.named("wine")!.italic)
    }

    /// text-edit-in-place D6: every theme carries the shared demo line as its placeholder.
    func testEveryThemeHasTheDemoLine() {
        for theme in TextTheme.catalogue {
            XCTAssertEqual(theme.placeholder, "Are you walking with God, or just walking near Him?")
        }
    }

    /// Owner 2026-12-14: a decoration that wraps text grows with the text (Chapel's frame on a long passage).
    func testWrappingDecorationsCoverALongPage() {
        // One band: the page is the screen, so the frame keeps the proof's inset.
        XCTAssertEqual(TextThemeDecorations.span(height: 956, u: 1), 956)
        XCTAssertEqual(TextThemeDecorations.span(height: 400, u: 1), 956)
        // A long passage: the layer is given the whole page, in points at u = 0.5.
        let span = TextThemeDecorations.span(height: 1500, u: 0.5)
        XCTAssertEqual(span, 3000)
        let inset = 100.0 * 440 / 393
        let frame = TextThemeDecorations.frameRect(span: span)
        XCTAssertEqual(frame.minY, inset, accuracy: 0.01)
        XCTAssertEqual(frame.maxY, 3000 - inset, accuracy: 0.01)
        XCTAssertEqual(TextThemeDecorations.span(height: 1500, u: 0), 956)
    }

    /// C-175 §4 (member-preview D11): a theme decodes from a catalogue entry; per-tier values are data.
    func testDecodesPerTierDataFromAnEntry() throws {
        let json = Data(#"{"id":"x","textCase":"upper","lineHeight":1.4,"decorations":[]}"#.utf8)
        let theme = try JSONDecoder().decode(TextTheme.self, from: json)
        XCTAssertEqual(theme.textCase(.short), .upper)
        XCTAssertEqual(theme.lineHeight(.short), 1.4)
        XCTAssertEqual(theme.textCase(.long), .upper)
        XCTAssertEqual(theme.lineHeight(.medium), 1.4)
    }

    /// member-preview D11: a missing or unknown per-tier value falls back to the built-in default for that tier, and
    /// a decoration this build cannot draw is left out.
    func testUnknownValuesFallBack() throws {
        let json = Data(#"{"id":"x","textCase":["shout","lower"],"decorations":[{"kind":"sparkle"},{"kind":"rule"}]}"#.utf8)
        let theme = try JSONDecoder().decode(TextTheme.self, from: json)
        XCTAssertEqual(theme.textCase(.short), .none)
        XCTAssertEqual(theme.textCase(.medium), .lower)
        XCTAssertEqual(theme.textCase(.long), .none)
        XCTAssertEqual(theme.lineHeight(.short), 1.18)
        XCTAssertEqual(theme.lineHeight(.long), 1.35)
        XCTAssertEqual(theme.decorations, [.rule])
    }

    /// member-preview D11: every built-in theme reads back from `DesignCatalogue.builtIn` unchanged.
    func testBuiltInCatalogueRoundTrips() {
        for theme in TextTheme.catalogue {
            XCTAssertEqual(TextTheme.named(theme.id, in: .builtIn), theme, theme.id)
        }
        XCTAssertNil(TextTheme.named("blank", in: .builtIn))
    }
}
