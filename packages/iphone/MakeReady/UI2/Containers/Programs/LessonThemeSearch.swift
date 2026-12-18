//
//  LessonThemeSearch.swift
//  MakeReady
//
//  lesson-theme-picker D25: what the Lesson theme sheet's search matches. Pure; no views.
//

import Foundation

enum LessonThemeSearch {

    /// Typed word -> tags. Copied from `synonyms` in `docs/features/lesson-themes/theme-tags.json`
    /// (62 entries); the served catalogue carries no synonyms, so the app holds them.
    static let synonyms: [String: [String]] = [
        "children": ["kids"],
        "child": ["kids"],
        "family": ["kids"],
        "students": ["youth"],
        "teens": ["youth"],
        "teenagers": ["youth"],
        "lord's supper": ["communion"],
        "lords supper": ["communion"],
        "eucharist": ["communion"],
        "bread": ["communion"],
        "wine": ["communion"],
        "good friday": ["holy week", "the cross"],
        "palm sunday": ["holy week"],
        "resurrection": ["easter"],
        "nativity": ["christmas"],
        "xmas": ["christmas"],
        "spirit": ["holy spirit"],
        "jesus": ["gospels", "words of jesus"],
        "psalm": ["psalms"],
        "ocean": ["sea"],
        "beach": ["sea"],
        "lake": ["water"],
        "river": ["water"],
        "galaxy": ["stars", "night sky"],
        "night": ["night sky", "stars"],
        "black": ["dark background"],
        "white": ["light background", "black and white"],
        "peaceful": ["calm", "peace"],
        "fun": ["playful", "joyful"],
        "serious": ["reverent"],
        "thankful": ["gratitude", "thanksgiving"],
        "thanks": ["gratitude", "thanksgiving"],
        "fall": ["autumn"],
        "harvest": ["fruitfulness", "thanksgiving"],
        "rainbow": ["rainbow", "promises"],
        "noah": ["promises", "genesis"],
        "moses": ["exodus"],
        "notes": ["teaching", "journaling"],
        "study": ["bible study"],
        "questions": ["discussion"],
        "quote": ["quote", "single verse"],
        "verse": ["single verse", "memory verse"],
        "purple": ["purple"],
        "violet": ["purple"],
        "navy": ["blue"],
        "beige": ["cream"],
        "orange": ["orange"],
        "rust": ["orange", "brown"],
        "mountain": ["mountains"],
        "desert": ["desert"],
        "storm": ["trust", "endurance"],
        "anxiety": ["peace", "trust", "rest"],
        "fear": ["courage", "trust"],
        "grief": ["lament", "hope"],
        "loss": ["lament", "hope"],
        "suffering": ["endurance", "lament", "hope"],
        "forgiveness": ["grace", "salvation", "the cross"],
        "mission trip": ["mission", "outreach"],
        "evangelism": ["witness", "outreach"],
        "vbs": ["kids", "summer"],
        "camp": ["camp"],
        "retreat": ["retreat"],
    ]

    /// Trimmed, lower-cased and accent-free: how a query and the words it meets are compared.
    static func normalised(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    /// Whether the entry answers the query: the query is contained in its name, group, `purpose` or a Topic or
    /// Use tag, or contains a synonym key one of whose tags the entry carries (Season included). Season tags are
    /// not matched as text: "easter" must not bring in Ascension, which is only in the Easter season (its
    /// season shows through the theme's name and `purpose`). An empty query matches everything.
    static func matches(_ entry: DesignCatalogue.LessonThemeEntry, query: String) -> Bool {
        let needle = normalised(query)
        if needle.isEmpty { return true }
        let tags = entry.tags.topic + entry.tags.season + entry.tags.use
        let words = [entry.name, entry.group, entry.purpose] + entry.tags.topic + entry.tags.use
        if words.contains(where: { normalised($0).contains(needle) }) { return true }
        let carried = Set(tags.map(normalised))
        return synonyms.contains { key, mapped in
            needle.contains(normalised(key)) && mapped.contains { carried.contains(normalised($0)) }
        }
    }
}
