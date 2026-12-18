//
//  LessonThemeSheetContainer.swift
//  lesson-theme-picker D1, D4, D27, D41, D47, D48 — hosts the Lesson theme sheet screen: the model, the example pages
//  and the three filter menus. The sheet is handed to the shell's `.ui2OverlayHost()` (never a `.sheet`); creating the
//  lesson is the home container's (`StudyProgramHomeContainer.ThemeSheetFlow`).
//

import SwiftUI

struct LessonThemeSheetContainer: View {
    typealias Screen = LessonThemeSheetScreen<AnyView>

    /// The lessons the program holds (D41's opening mark), read once when the sheet opens.
    let lessons: [Lesson]
    /// Select: the marked theme id, nil for *None* (D4).
    let onSelect: (String?) -> Void
    let onCancel: () -> Void

    @State private var model: LessonThemeSheetModel
    @State private var openMenu: FilterMenu?
    @State private var documents = ExampleDocuments()
    /// How many example photos have landed in `Ui2ImageCache` since the sheet opened: the pages read that cache as
    /// they are built, so each landing builds them again.
    @State private var seededPhotos = 0

    /// The chip a tap opened (D48: the menu is drawn inside the sheet's own layer).
    enum FilterMenu: String { case group, look, tags }

    /// D25: the five groups and four looks in the order a leader reads them.
    static let groups = ["Church year", "Topics", "Scripture", "People", "Moods & places"]
    static let looks = ["light", "dark", "photo", "bright"]

    init(lessons: [Lesson], onSelect: @escaping (String?) -> Void, onCancel: @escaping () -> Void) {
        self.lessons = lessons
        self.onSelect = onSelect
        self.onCancel = onCancel
        _model = State(initialValue: LessonThemeSheetModel(lessons: lessons, catalogue: AppState.shared.designCatalogue))
    }

    var body: some View {
        let app = AppState.shared
        let catalogue = app.designCatalogue
        let stock = Array(app.stockPhotos.values)
        let media = app.mediaMap
        Screen(
            state: Self.screenState(model.state),
            onQuery: { model.query = $0 },
            onChip: { openMenu = FilterMenu(rawValue: $0) },
            onMark: { model.mark($0 == Screen.noneID ? nil : $0) },
            onSelect: { onSelect(model.selectedTheme) },
            onCancel: onCancel,
            onRetry: { Task { await retryCatalogue() } },
            menu: { menuLayer },
            page: { id, kind in
                guard let theme = catalogue.lessonTheme(id) else { return AnyView(EmptyView()) }
                return AnyView(ExamplePageView(document: documents.page(theme: theme, kind: kind, stock: stock, catalogue: catalogue),
                                               kind: kind, catalogue: catalogue, media: media)
                    .id(seededPhotos))
            }
        )
        .task {
            await loadStockPhotos()
            await seedExamplePhotos()
        }
    }

    /// The model's state (drawn with no pages) as this screen's: the same inputs, the page type aside.
    private static func screenState(_ s: LessonThemeSheetModel.Screen.State) -> Screen.State {
        Screen.State(query: s.query, groupLabel: s.groupLabel, lookLabel: s.lookLabel, tagsLabel: s.tagsLabel,
                     rows: s.rows.map { Screen.Row(id: $0.id, title: $0.title, subtitle: $0.subtitle) },
                     markedID: s.markedID, scrollTo: s.scrollTo, loadFailed: s.loadFailed, emptyMessage: s.emptyMessage)
    }

    // MARK: - Menus (D12, D25, D48)

    @ViewBuilder private var menuLayer: some View {
        ZStack {
            if let openMenu {
                // The backdrop every filter menu has (C-036 §4): the blur and dim under the menu, inside the sheet's
                // own layer (D48). The fade is this layer's.
                menu(openMenu)
                    .filterMenuPresentation(isPresented: true, onDismiss: { self.openMenu = nil })
                    .transition(.opacity)
            }
        }
        .animation(openMenu == nil ? Token.Motion.menuFadeOut : Token.Motion.menuFadeIn, value: openMenu)
    }

    @ViewBuilder private func menu(_ which: FilterMenu) -> some View {
        switch which {
        case .group:
            FilterMenuOverlay(
                options: Self.groups.map { FilterMenuOverlay.Option(id: $0, label: $0) },
                selectionMode: .single, selectedIDs: model.group.map { [$0] } ?? [],
                onClose: { openMenu = nil },
                onSave: { model.group = $0.first; openMenu = nil })
        case .look:
            FilterMenuOverlay(
                options: Self.looks.map { FilterMenuOverlay.Option(id: $0, label: $0.capitalized) },
                selectionMode: .single, selectedIDs: model.look.map { [$0] } ?? [],
                onClose: { openMenu = nil },
                onSave: { model.look = $0.first; openMenu = nil })
        case .tags:
            FilterMenuOverlay(
                sections: model.tagSections.map { section in
                    FilterMenuOverlay.Section(title: section.title,
                                              options: section.tags.map { FilterMenuOverlay.Option(id: $0, label: $0) })
                },
                selectedIDs: model.tags,
                onClose: { openMenu = nil },
                onSave: { model.tags = $0; openMenu = nil })
        }
    }

    // MARK: - Loads (D36, D47)

    /// D47: Retry on the load-failed row — the catalogue again, then the model over what arrived.
    @MainActor
    private func retryCatalogue() async {
        await DesignCatalogueActions().load()
        model = LessonThemeSheetModel(lessons: lessons, catalogue: AppState.shared.designCatalogue)
    }

    /// D36: the photos a theme's cover and text pages name; a failed load leaves those pages on the theme's own shade
    /// (console-only: nobody asked for it).
    @MainActor
    private func loadStockPhotos() async {
        let app = AppState.shared
        guard app.stockPhotos.isEmpty, !app.designCatalogue.lessonThemes.isEmpty else { return }
        do { try await MediaActions().loadStockPhotos() } catch {
            app.recordError(error, context: "LessonThemeSheetContainer.loadStockPhotos")
        }
    }

    /// D36: the pages draw a photo only from `Ui2ImageCache`, so the photos the example pages name are put there —
    /// one at a time, each redrawing the pages as it lands. A photo that will not load leaves its pages on the
    /// theme's own shade (recorded, console-only).
    @MainActor
    private func seedExamplePhotos() async {
        let app = AppState.shared
        let urls = Self.examplePhotoURLs(themes: app.designCatalogue.lessonThemes, stock: Array(app.stockPhotos.values),
                                         catalogue: app.designCatalogue)
        for url in urls {
            guard !Task.isCancelled else { return }
            if await UI2ImageLoader.seed([url], context: "LessonThemeSheetContainer") { seededPhotos += 1 }
        }
    }
}

// MARK: - Example pages (D27)

extension LessonThemeSheetContainer {
    /// The poll the proof draws, its second answer selected.
    static let pollQuestion = "Where did you notice God this week?"
    static let pollAnswers = ["At work", "At home", "With friends"]
    static let pollSelected = 1
    /// The write the proof draws.
    static let writeTitle = "What is one step you can take this week?"
    static let writeDescription = "Write a sentence or two."

    /// The document the example page of `kind` (`cover`, `text`, `bible`, `poll`, `write`) draws for `theme`: the page a
    /// new lesson in that theme would start with, made by the same helper (D6) over the proof's sample words.
    static func examplePage(theme: LessonThemeCreation.Theme, kind: String, stock: [StockPhoto],
                            catalogue: DesignCatalogue) -> ActivityDocument {
        let themed = { (document: ActivityDocument) in
            LessonThemeCreation.themed(document, kind: kind, theme: theme, stock: stock, in: catalogue)
        }
        switch kind {
        case "text":
            return themed(ActivitiesEditorContainer.textThemeCardPage(ActivityNewContainer.textDocument(title: "Text"), catalogue: catalogue))
        case "bible":
            return themed(BibleScripture.document(for: sampleBiblePick, background: nil))
        case "poll":
            let options = pollAnswers.enumerated().map { PollContent.PollOption(id: "option-\($0.offset)", label: $0.element) }
            return themed(.poll(PollContent(question: pollQuestion, options: options), background: ActivityBackground.default.color))
        case "write":
            return themed(.write(WriteContent(title: writeTitle, description: writeDescription), background: ActivityBackground.default.color))
        default:
            return LessonThemeCreation.cover(theme: theme, stock: stock, in: catalogue)
        }
    }

    /// The photos the example pages of `themes` draw — each theme's cover, text and Bible page background — as the
    /// stock photos' URLs, each once, in the themes' order.
    static func examplePhotoURLs(themes: [LessonThemeCreation.Theme], stock: [StockPhoto],
                                 catalogue: DesignCatalogue) -> [String] {
        let urlByMedia = Dictionary(stock.map { ($0.mediaId, $0.url) }, uniquingKeysWith: { first, _ in first })
        var urls: [String] = []
        for theme in themes {
            for kind in ["cover", "text", "bible"] {
                let page = examplePage(theme: theme, kind: kind, stock: stock, catalogue: catalogue)
                guard let url = page.background.image.flatMap({ urlByMedia[$0.mediaId] }), !url.isEmpty,
                      !urls.contains(url) else { continue }
                urls.append(url)
            }
        }
        return urls
    }

    /// Psalm 23:1-3 — three verses, the proof's "medium" Bible page.
    private static let sampleBiblePick = BiblePick(
        passage: BiblePassage(bookNumber: 19, chapterStart: 23, verseStart: 1, chapterEnd: 23, verseEnd: 3,
                              startOffset: nil, endOffset: nil, translation: nil),
        verses: [
            BibleVerse(verse: 1, text: "The Lord is my shepherd; I shall not want."),
            BibleVerse(verse: 2, text: "He makes me lie down in green pastures. He leads me beside still waters."),
            BibleVerse(verse: 3, text: "He restores my soul. He leads me in paths of righteousness for his name's sake.")
        ],
        bookName: "Psalm")

    /// The documents drawn so far, by theme and kind — a row's pages are built once while it is on screen, not on every
    /// keystroke of the search. Keyed by the photos held too: a photo landing redraws the pages that name it.
    final class ExampleDocuments {
        private var built: [String: ActivityDocument] = [:]

        func page(theme: LessonThemeCreation.Theme, kind: String, stock: [StockPhoto],
                  catalogue: DesignCatalogue) -> ActivityDocument {
            let key = "\(theme.id)|\(kind)|\(stock.count)|\(catalogue.version)"
            if let held = built[key] { return held }
            let document = LessonThemeSheetContainer.examplePage(theme: theme, kind: kind, stock: stock, catalogue: catalogue)
            built[key] = document
            return document
        }
    }

    /// One example page, drawn by the view that draws that kind of page, at the page's 440 × 956 and scaled to the
    /// cell it is given (100 × 217).
    struct ExamplePageView: View {
        let document: ActivityDocument
        let kind: String
        let catalogue: DesignCatalogue
        let media: [String: MediaMapEntry]

        private static let pageWidth: CGFloat = 440
        private static let pageHeight: CGFloat = 956

        var body: some View {
            switch kind {
            case "text": TextThemeCard(state: textState)
            case "bible": FlowThemeCard(state: bibleState)
            default:
                GeometryReader { proxy in
                    fixedPage
                        .frame(width: Self.pageWidth, height: Self.pageHeight)
                        .clipped()
                        .scaleEffect(proxy.size.width / Self.pageWidth, anchor: .topLeading)
                        .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                        .clipped()
                        .allowsHitTesting(false)
                }
            }
        }

        @ViewBuilder private var fixedPage: some View {
            switch kind {
            case "poll":
                var state = PollActivityMapper.state(ActivitiesEditorContainer.pollContent(of: document),
                                                     ground: document.storedGround, style: document.pageStyle)
                let _ = state.selectedIndex = LessonThemeSheetContainer.pollSelected
                PollActivityScreen(state: state)
                    .frame(width: Self.pageWidth, height: Self.pageHeight, alignment: .top)
                    .background(ActivityPageStyle.groundColor(document.storedGround))
            case "write":
                WriteActivityScreen(state: WriteActivityMapper.state(ActivitiesEditorContainer.writeContent(of: document),
                                                                     ground: document.storedGround, style: document.pageStyle))
                    .frame(width: Self.pageWidth, height: Self.pageHeight, alignment: .top)
                    .background(ActivityPageStyle.groundColor(document.storedGround))
            default:
                cover
            }
        }

        @ViewBuilder private var cover: some View {
            if case .cover(let content) = document.renderable {
                // A blank title shows the design's placeholder (thumbnail mode); the day is the first.
                CoverPage(state: ActivityViewerMapper.coverState(
                              content, lessonTitle: nil, day: 1, mode: .thumbnail,
                              background: ActivityViewerMapper.coverBackground(document.background, media: media), catalogue: catalogue),
                          design: CoverDesign.resolve(id: content.theme.rawValue, in: catalogue))
            } else {
                ThemeCardSkeleton()
            }
        }

        /// The text page as its theme draws it: the document is already themed, so it is drawn as it stands.
        private var textState: TextThemeCard.State {
            let page = TextThemeCard.cardPage(document)
            let theme = document.themeId.flatMap { TextTheme.named($0, in: catalogue) }
            let tier = theme.map {
                TextThemeEngine.resolve(theme: $0, texts: page.textObjects.map(\.text), overrides: [], current: []).tier
            } ?? .short
            return TextThemeCard.State(
                document: page, background: ActivityViewerMapper.coverBackground(page.background, media: media),
                themeId: theme?.id, tier: tier,
                verticalAnchor: page.raw[path: ["content", "verticalAnchor"]] == .string("top") ? .top : .center,
                contentExtent: ActivityViewerMapper.objectExtent(of: page, in: catalogue),
                lineArt: LineArtMapper.items(for: page, in: catalogue), catalogue: catalogue)
        }

        private var bibleState: FlowThemeCard.State {
            let page = FlowThemeCard.cardPage(document)
            return FlowThemeCard.State(
                document: page, background: ActivityViewerMapper.coverBackground(page.background, media: media),
                style: ActivitiesEditorMapper.flowTheme(for: page, in: catalogue),
                lineArt: LineArtMapper.items(for: page, in: catalogue), catalogue: catalogue)
        }
    }
}

// MARK: - Presenting (D48)

extension View {
    /// Hands the Lesson theme sheet to the shell's `.ui2OverlayHost()` while `isPresented`; outside a host (previews,
    /// capture) it overlays the view in place. The host owns the slide in and out. `generation` changes on every open, so
    /// each opening builds its own model (D41).
    func lessonThemeSheet(isPresented: Bool, generation: Int, lessons: @autoclosure () -> [Lesson],
                          onSelect: @escaping (String?) -> Void, onCancel: @escaping () -> Void) -> some View {
        modifier(LessonThemeSheetPresentation(
            sheet: isPresented ? AnyView(LessonThemeSheetContainer(lessons: lessons(), onSelect: onSelect, onCancel: onCancel).id(generation)) : nil))
    }
}

private struct LessonThemeSheetPresentation: ViewModifier {
    let sheet: AnyView?
    @Environment(\.ui2HostsOverlays) private var hosted

    func body(content: Content) -> some View {
        if hosted {
            content.hostedOverlay(sheet.map {
                UI2HostedOverlay(view: $0, transition: .move(edge: .bottom).combined(with: .opacity))
            })
        } else {
            content.overlay { if let sheet { sheet } }
        }
    }
}
