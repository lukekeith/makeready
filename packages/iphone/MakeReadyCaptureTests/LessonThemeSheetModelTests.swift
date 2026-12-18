import SwiftUI
import XCTest
@testable import MakeReady

/// lesson-theme-picker D4, D5, D12, D25, D26, D39, D41, D47: the Lesson theme sheet's opening mark, search and filters.
@MainActor
final class LessonThemeSheetModelTests: XCTestCase {
    private func lesson(_ position: Int, _ theme: String?) -> Lesson { .fixture(id: "l\(position)", position: position, theme: theme) }

    func testTheSheetOpensOnTheLastLessonsTheme() throws {
        let cat = try DesignCatalogueTests.servedCatalogue()
        let mark = { (lessons: [Lesson]) in LessonThemeSheetModel.openingMark(lessons: lessons, catalogue: cat) }
        XCTAssertEqual(mark([lesson(2, "evergreen"), lesson(1, "garden")]), "evergreen")
        XCTAssertNil(mark([lesson(1, "evergreen"), lesson(2, nil)])); XCTAssertNil(mark([])); XCTAssertNil(mark([lesson(1, "retired-theme")]))
        let model = LessonThemeSheetModel(lessons: [lesson(3, "evergreen")], catalogue: cat)
        XCTAssertEqual([model.selectedTheme, model.state.markedID, model.state.scrollTo], ["evergreen", "evergreen", "evergreen"])
        XCTAssertEqual(LessonThemeSheetModel(lessons: [], catalogue: cat).state.markedID, LessonThemeSheetScreen<EmptyView>.noneID)
        XCTAssertTrue(LessonThemeSheetModel(lessons: [], catalogue: .builtIn).state.loadFailed)
    }

    func testSearchAndFiltersNarrowAndTheMarkSurvives() throws {
        let cat = try DesignCatalogueTests.servedCatalogue()
        let model = LessonThemeSheetModel(lessons: [], catalogue: cat)
        XCTAssertEqual(model.visible.count, 100); XCTAssertEqual(model.visible.prefix(2).map(\.id), ["morning-prayer", "evergreen"])
        model.query = "  EASTER "; model.group = "Church year"
        // Search matches every tag, Season included (D25): Ascension carries the season tag easter.
        let churchEaster = Set(["easter-morning", "empty-tomb", "ascension"])
        XCTAssertEqual(model.visible.map(\.id), cat.lessonThemes.map(\.id).filter { churchEaster.contains($0) }); XCTAssertEqual(model.state.groupLabel, "Church year")
        model.mark("evergreen"); model.query = "zzzz"
        XCTAssertTrue(model.visible.isEmpty); XCTAssertEqual(model.selectedTheme, "evergreen")
        XCTAssertEqual(model.state.emptyMessage, "No themes match. Try another look or group, or clear the search.")
        model.query = ""; model.group = nil; model.tags = ["easter", "communion"]
        let has = { (tag: String) in cat.lessonThemes.filter { ($0.tags.topic + $0.tags.season + $0.tags.use).contains(tag) }.map(\.id) }
        XCTAssertEqual(Set(model.visible.map(\.id)), Set(has("easter") + has("communion")))
        XCTAssertEqual(model.state.tagsLabel, "easter +1")           // Season comes before Use in the menu
        model.look = "dark"
        XCTAssertTrue(model.visible.allSatisfy { $0.look == "dark" }); XCTAssertEqual(model.state.lookLabel, "Dark")
        model.mark(nil)
        XCTAssertNil(model.selectedTheme); XCTAssertEqual(model.tagSections.map(\.tags.count), [46, 12, 21])
        let evergreen = try XCTUnwrap(cat.lessonTheme("evergreen"))
        for query in ["évergrëen", "psalm 1", "advent", "church"] { XCTAssertTrue(LessonThemeSearch.matches(evergreen, query: query), query) }
        XCTAssertTrue(LessonThemeSearch.matches(try XCTUnwrap(cat.lessonThemes.first { $0.tags.use.contains("communion") }), query: "Eucharist"))
    }

    /// D25: search matches every tag a theme carries. A season tag that no name, group, "for" line, Topic or Use
    /// tag spells out is still found by typing it.
    func testASeasonOnlyTagIsMatchedByText() throws {
        let cat = try DesignCatalogueTests.servedCatalogue()
        func spelledElsewhere(_ entry: DesignCatalogue.LessonThemeEntry, _ season: String) -> Bool {
            ([entry.name, entry.group, entry.purpose] + entry.tags.topic + entry.tags.use)
                .contains { LessonThemeSearch.normalised($0).contains(LessonThemeSearch.normalised(season)) }
        }
        let found = cat.lessonThemes.lazy.compactMap { entry in
            entry.tags.season.first { !spelledElsewhere(entry, $0) }.map { (entry, $0) }
        }.first
        let (entry, season) = try XCTUnwrap(found)
        XCTAssertTrue(LessonThemeSearch.matches(entry, query: season), "\(entry.id): \(season)")
    }
}
