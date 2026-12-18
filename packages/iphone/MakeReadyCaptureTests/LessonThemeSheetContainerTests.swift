import SwiftUI
import XCTest
@testable import MakeReady

/// lesson-theme-picker D27: the example pages the Lesson theme sheet draws for a row.
@MainActor
final class LessonThemeSheetContainerTests: XCTestCase {
    func testTheCardLabelsAndTheExamplePages() throws {
        let cat = try DesignCatalogueTests.servedCatalogue(); let theme = try XCTUnwrap(cat.lessonTheme("evergreen"))
        let page = { (kind: String) in LessonThemeSheetContainer.examplePage(theme: theme, kind: kind, stock: [], catalogue: cat) }
        XCTAssertEqual([page("poll").background.color, page("write").background.color], ["#2D5A50", "#1A2E25"])
        XCTAssertEqual(page("poll").raw[path: ["content", "prompt", "text"]], .string("Where did you notice God this week?"))
        XCTAssertEqual(page("write").raw[path: ["content", "prompt", "text"]], .string("What is one step you can take this week?"))
        XCTAssertEqual(page("write").raw[path: ["content", "description", "text"]], .string("Write a sentence or two."))
        XCTAssertEqual(page("cover").lessonTheme, "evergreen"); XCTAssertEqual(page("text").themeId, theme.text)
        XCTAssertEqual(page("bible").themeId, theme.bible)
    }

    /// D36 (agent walk round 1): a photo theme's example pages name their stock photo, so the sheet can load it.
    func testTheExamplePhotosAreThePhotoThemesStockPhotos() throws {
        let cat = try DesignCatalogueTests.servedCatalogue()
        let theme = try XCTUnwrap(cat.lessonTheme("still-waters"))
        let stockId = try XCTUnwrap(theme.cover.stockId)
        let stock = [StockPhoto(id: stockId, mediaId: "media-1", url: "https://example.test/photo.jpg",
                                thumbnailUrl: nil, width: 1200, height: 1800)]
        let urls = { (themes: [LessonThemeCreation.Theme], stock: [StockPhoto]) in
            LessonThemeSheetContainer.examplePhotoURLs(themes: themes, stock: stock, catalogue: cat)
        }
        XCTAssertEqual(urls([theme], stock), ["https://example.test/photo.jpg"])
        XCTAssertEqual(urls([theme, theme], stock), ["https://example.test/photo.jpg"], "each photo once")
        XCTAssertEqual(urls([theme], []), [], "no stock loaded: nothing to load")
        let plain = try XCTUnwrap(cat.lessonTheme("evergreen"))
        XCTAssertEqual(urls([plain], []), [])
    }
}
