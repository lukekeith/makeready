//
//  LessonThemeSheetModel.swift
//  MakeReady
//
//  lesson-theme-picker D4, D5, D12, D25, D26, D39, D41, D47: the Lesson theme sheet's state and rules —
//  the opening mark, search, filters and chip labels. No views; the container draws `state`.
//

import Foundation
import SwiftUI
import Observation

@Observable
final class LessonThemeSheetModel {

    typealias Screen = LessonThemeSheetScreen<EmptyView>
    typealias Entry = DesignCatalogue.LessonThemeEntry

    /// One menu section of the Tags chip (D12).
    struct TagSection: Equatable {
        let title: String
        let tags: [String]
    }

    static let emptyMessage = "No themes match. Try another look or group, or clear the search."

    private let catalogue: DesignCatalogue
    private let openingTheme: String?

    var query = ""
    /// Single-select: a group name, nil for any.
    var group: String?
    /// Single-select: a look id, nil for any.
    var look: String?
    /// Any-of.
    var tags: Set<String> = []
    /// The marked theme id, nil = *None*.
    private(set) var selectedTheme: String?

    init(lessons: [Lesson], catalogue: DesignCatalogue) {
        self.catalogue = catalogue
        let opening = Self.openingMark(lessons: lessons, catalogue: catalogue)
        openingTheme = opening
        selectedTheme = opening
    }

    /// D5, D41, D39: the theme of the lesson with the highest position, when the catalogue knows it.
    static func openingMark(lessons: [Lesson], catalogue: DesignCatalogue) -> String? {
        guard let last = lessons.max(by: { $0.position < $1.position }),
              let theme = last.theme, catalogue.lessonTheme(theme) != nil else { return nil }
        return theme
    }

    /// D4: a tap on a row; nil is *None*.
    func mark(_ id: String?) { selectedTheme = id }

    /// The entries shown, in catalogue order (D26): every filter and the search must hold (D25).
    var visible: [Entry] {
        catalogue.lessonThemes.filter { entry in
            (group == nil || entry.group == group)
                && (look == nil || entry.look == look)
                && (tags.isEmpty || !tags.isDisjoint(with: entry.tags.topic + entry.tags.season + entry.tags.use))
                && LessonThemeSearch.matches(entry, query: query)
        }
    }

    /// D12: the tags some theme carries — Topic, Season, Use — each A-Z.
    var tagSections: [TagSection] {
        let themes = catalogue.lessonThemes
        func section(_ title: String, _ pick: (Entry) -> [String]) -> TagSection {
            TagSection(title: title, tags: Array(Set(themes.flatMap(pick))).sorted {
                $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
            })
        }
        return [section("Topic") { $0.tags.topic }, section("Season") { $0.tags.season }, section("Use") { $0.tags.use }]
    }

    /// The screen's inputs (D25, D47).
    var state: Screen.State {
        let rows = visible.map { Screen.Row(id: $0.id, title: $0.name, subtitle: "\($0.group) · \($0.purpose)") }
        let none = catalogue.lessonThemes.isEmpty
        return Screen.State(
            query: query,
            groupLabel: group,
            lookLabel: look?.capitalized,
            tagsLabel: tagsLabel,
            rows: rows,
            markedID: selectedTheme ?? Screen.noneID,
            scrollTo: openingTheme,
            loadFailed: none,
            emptyMessage: rows.isEmpty && !none ? Self.emptyMessage : nil)
    }

    /// The first picked tag in menu order, plus ` +<n-1>` (D25).
    private var tagsLabel: String? {
        guard let first = tagSections.flatMap(\.tags).first(where: tags.contains) else { return nil }
        return tags.count > 1 ? "\(first) +\(tags.count - 1)" : first
    }
}
