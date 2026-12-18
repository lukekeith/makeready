//
//  LessonThemeCreation.swift
//  lesson-theme-picker D6, D16, D19, D31, D36, D38, D39, D40 — the one place a page made in a themed lesson takes
//  the theme's piece for its kind, and the themed cover is built.
//
//  Pure over the theme, the stock photos and the catalogue; only `context(lessonId:versionId:)` reads `AppState`.
//

import Foundation

enum LessonThemeCreation {
    typealias Theme = DesignCatalogue.LessonThemeEntry

    /// What a create seam needs to theme a page: the lesson's theme (nil = unthemed, today's pages), the stock photos
    /// it may name and the catalogue its text and Bible entries are read from.
    struct Context {
        var theme: Theme?
        var stock: [StockPhoto]
        var catalogue: DesignCatalogue

        /// D39: a lesson with no theme, or one this catalogue lacks, creates pages as today.
        static let unthemed = Context(theme: nil, stock: [], catalogue: .builtIn)

        func themed(_ document: ActivityDocument, kind: String) -> ActivityDocument {
            LessonThemeCreation.themed(document, kind: kind, theme: theme, stock: stock, in: catalogue)
        }

        /// The cover a lesson starts with: the themed one for a themed lesson, else today's (D38).
        func cover() -> ActivityDocument {
            guard let theme else { return .cover() }
            return LessonThemeCreation.cover(theme: theme, stock: stock, in: catalogue)
        }
    }

    // MARK: Pages

    /// D6: `document` in the theme's look for its `kind`; nil theme, video and unknown kinds come back untouched (D39).
    static func themed(_ document: ActivityDocument, kind: String, theme: Theme?, stock: [StockPhoto],
                       in catalogue: DesignCatalogue) -> ActivityDocument {
        guard let theme else { return document }
        let styled: ActivityDocument
        switch kind {
        case "text": styled = text(document, theme: theme, stock: stock, in: catalogue)
        case "bible": styled = bible(document, theme: theme, stock: stock, in: catalogue)
        case "poll": styled = grounded(document, ground: theme.poll.ground, style: theme.palette)
        case "write": styled = grounded(document, ground: theme.write.ground, style: theme.palette)
        case "youtube": styled = grounded(document, ground: theme.youtube.ground, style: nil)
        default: return document
        }
        return styled.updating { $0[path: ["lessonTheme"]] = .string(theme.id) }
    }

    private static func text(_ document: ActivityDocument, theme: Theme, stock: [StockPhoto],
                             in catalogue: DesignCatalogue) -> ActivityDocument {
        guard let entry = TextTheme.named(theme.text, in: catalogue) else { return document }
        let applied = TextThemeDocument.apply(entry, to: document, stock: stock, in: catalogue)
        // D36: a theme whose photo is not to be had keeps its look on the theme's own shade.
        switch entry.background {
        case .photo, .tint, .window: return withoutPhotoFallback(applied, base: theme.palette.base)
        case .solid, .gradient: return applied
        }
    }

    private static func bible(_ document: ActivityDocument, theme: Theme, stock: [StockPhoto],
                              in catalogue: DesignCatalogue) -> ActivityDocument {
        guard let entry = BibleTheme.named(theme.bible, in: catalogue) else { return document }
        let applied = BibleTheming.apply(entry, to: document, stock: stock, in: catalogue)
        switch entry.background {
        case .photo, .tint: return withoutPhotoFallback(applied, base: theme.palette.base)
        case .solid, .gradient: return applied
        }
    }

    /// D36: a photo ground that came out with no image becomes `{ color: base }`; the theme id stays.
    private static func withoutPhotoFallback(_ document: ActivityDocument, base: String) -> ActivityDocument {
        guard document.raw[path: ["background", "image"]] == nil else { return document }
        return document.updating { $0[path: ["background"]] = .object(["color": .string(base)]) }
    }

    /// Poll, write and YouTube: the kind's ground, and for poll and write the palette as the page's `style` (D24).
    private static func grounded(_ document: ActivityDocument, ground: String, style: Theme.Palette?) -> ActivityDocument {
        document.updating { raw in
            raw[path: ["background"]] = .object(["color": .string(ground)])
            guard let style else { return }
            raw[path: ["style"]] = .object(["ink": .string(style.ink), "accent": .string(style.accent), "font": .string(style.font)])
        }
    }

    // MARK: Cover

    /// D31: the themed cover. The theme's design and marker; a solid design, or a photo not found, is
    /// `{ color: tone ?? base }`; else the image on `#1C1C1E` with the wash `{ tone, 0.78 }`, or the design's own without a tone.
    static func cover(theme: Theme, stock: [StockPhoto], in catalogue: DesignCatalogue) -> ActivityDocument {
        let design = CoverDesign.resolve(id: theme.cover.design, in: catalogue)
        let solid = JSONValue.object(["color": .string(theme.cover.tone ?? theme.palette.base)])
        let photo = theme.cover.stockId.flatMap { id in stock.first { $0.id == id } }
        return ActivityDocument.cover().updating { raw in
            raw[path: ["content", "theme"]] = .string(theme.cover.design)
            raw[path: ["lessonTheme"]] = .string(theme.id)
            guard design.solidColor == nil, let photo else {
                raw[path: ["background"]] = solid
                return
            }
            var background: [String: JSONValue] = [
                "color": .string("#1C1C1E"),
                "image": .object(["mediaId": .string(photo.mediaId), "focal": .object(["x": .number(0.5), "y": .number(0.5)])])
            ]
            if let tone = theme.cover.tone {
                background["wash"] = .object(["color": .string(tone), "opacity": .number(0.78)])
            } else if let wash = design.wash {
                background["wash"] = .object(["color": .string(wash.color), "opacity": .number(wash.opacity)])
            }
            raw[path: ["background"]] = .object(background)
        }
    }

    // MARK: Live context

    /// D40, D36: the lesson's theme as the editor knows it (the version the page is posted to first, then the lesson),
    /// with the stock photos loaded when the theme is known and none are in state. A failed load is console-only: the
    /// page is made without its photo.
    @MainActor
    static func context(lessonId: String, versionId: String) async -> Context {
        let app = AppState.shared
        let catalogue = app.designCatalogue
        guard let id = app.lessonThemeId(forLesson: lessonId, versionId: versionId), let theme = catalogue.lessonTheme(id) else {
            return Context(theme: nil, stock: [], catalogue: catalogue)
        }
        if app.stockPhotos.isEmpty {
            do { try await MediaActions().loadStockPhotos() } catch {
                // Console-only (/ios-error-surface): a background load the leader did not ask for, and the page still gets made.
                app.recordError(error, context: "LessonThemeCreation.context")
            }
        }
        return Context(theme: theme, stock: Array(app.stockPhotos.values), catalogue: catalogue)
    }
}
