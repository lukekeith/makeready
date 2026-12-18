import SwiftUI
import UIKit

/// text-activity D26: a lesson rail slide for a canvas kind is the activity's document drawn with C-092 in viewer
/// mode, shrunk to the slide. The page is rendered once per document and put in `Ui2ImageCache` under a synthetic
/// `activity-thumbnail://` key that the program page's slide images carry, so LessonCard draws it like any image.
/// Other kinds keep their poster / thumbnail / empty tile (`StudyProgramHomeMapper.slideImage`).
enum ActivityThumbnail {
    static let scheme = "activity-thumbnail"
    private static let referenceWidth: CGFloat = 440
    private static let referenceHeight: CGFloat = 956

    /// The rail slide's frame, in points: C-079 ActivityScreenshot as LessonCard lays it out — 112 wide,
    /// height from the page's own 440:956 aspect — so the whole page fits exactly, as on the phone.
    static let size = size(width: railWidth)

    /// The rail slide's width, and the lesson preview overlay's page width (lesson-sort D9), in points.
    static let railWidth: CGFloat = 112
    static let pageWidth: CGFloat = 220

    /// The frame for a render `width` points wide, at the page's own aspect.
    static func size(width: CGFloat) -> CGSize {
        CGSize(width: width, height: width * referenceHeight / referenceWidth)
    }

    /// Bumped whenever the render's geometry changes, so slides cached by an earlier render draw again.
    /// 1 = the 33×44 centre crop (C-061); 2 = the whole page at C-079's size; 3 = a `bible` page laid out by D26 (top 956 of a tall one);
    /// 4 = a poll's slide is one solid ground (owner 2026-12-03).
    /// 5 = the new-poll zero state: white-20 icon, arrow below "Tap to edit" (owner 2026-12-03).
    /// 6 = a `youtube` activity's rail chip is its page (D19).
    /// 7 = a flow `bible` page is its block stack (D5).
    /// 8 = a `cover` page is its theme, and its key carries the lesson title and day (lesson-cover D20).
    /// 9 = the zero state of a new poll, write or YouTube is its glyph alone, 128pt, centred (owner 2026-12-12); a cover's
    ///     key carries its resolved date line (cover-designs D20d).
    /// 10 = a themed `text` page draws its theme's decorations and the tier's italic, case and line height, and its key
    ///     carries the theme id (text-themes D20); a themed Bible page re-renders with it (bible-themes F7).
    /// 11 = the six line-art covers draw their drawing through the one layer, and a text page its placed drawings
    ///     (line-art-editing F1).
    /// 12 = Horizon, Halo and Evergreen covers and the ring, cross and quote themes draw their shape as line art, and
    ///     a Bible page its drawings (theme-artwork D18).
    static let renderVersion = 12
    private static let slotWidth: CGFloat = 392

    /// How a rail slide is drawn (poll-activity D19g).
    enum Kind: Equatable {
        /// A canvas-kind document drawn with C-092.
        case canvas
        /// A poll drawn as its poll page: C-163 with its question and answers, or C-162 when empty (owner 2026-12-03:
        /// a filled poll shows the poll itself, no longer the `poll` glyph).
        case poll
        /// A write drawn as its write page: C-166 with its title and description, or C-162 when untitled (D3, D19).
        case write
        /// A YouTube page drawn as C-170 with its cover, title and channel, or the zero state when empty (D10, D19).
        case youtube
        /// A cover drawn as its page: the theme with the lesson's title and day (lesson-cover D20).
        case cover
        /// Everything else: the poster / thumbnail / empty tile.
        case other
    }

    static func kind(for activity: ActivitySummary) -> Kind {
        switch activity.document.renderable {
        case .canvas where ActivityEntry.canvasKinds.contains(activity.kind): return .canvas
        case .flow where activity.kind == "bible": return .canvas   // D5: a flow page is drawn as its stack
        case .poll: return .poll
        case .write: return .write
        case .youtube: return .youtube
        case .cover: return .cover
        default: return .other
        }
    }

    /// The cache key for a canvas-kind or poll activity's thumbnail; "" for any other kind. It changes with the
    /// document, so an edited activity renders again, and with `width` (a `w` query item for any width but the
    /// rail's), so the overlay's 220 pt render never replaces a rail image (lesson-sort D20).
    /// A cover's key also carries `lessonTitle` (`t`), `day` (`d`) and its resolved date line (`l`), so a rename, a re-sort
    /// or a new scheduled date renders it again (D20). A nil `dateLine` is today's, resolved here from the cover itself.
    /// The key also carries `catalogue`'s version (`c`), so a served catalogue that changes how a theme draws renders
    /// every slide again (member-preview D11).
    static func key(in catalogue: DesignCatalogue, for activity: ActivitySummary, width: CGFloat = railWidth,
                    lessonTitle: String? = nil, day: Int? = nil, dateLine: String? = nil) -> String {
        switch kind(for: activity) {
        case .canvas, .poll, .write, .youtube, .cover: break
        case .other: return ""
        }
        var components = URLComponents()
        components.scheme = scheme
        components.host = "slide"
        components.path = "/" + activity.id
        var items = [URLQueryItem(name: "v", value: String(UInt(bitPattern: activity.document.hashValue))),
                     URLQueryItem(name: "r", value: String(renderVersion)),
                     URLQueryItem(name: "c", value: catalogue.version)]
        // D19: the page draws the summary, so a row healed by fill on load (a cover, a title) re-renders.
        if case .youtube = kind(for: activity) {
            items.append(URLQueryItem(name: "cover", value: activity.youtube?.coverUrl ?? ""))
            items.append(URLQueryItem(name: "title", value: activity.youtube?.title ?? ""))
        }
        if case .cover = kind(for: activity) {
            items.append(URLQueryItem(name: "t", value: lessonTitle ?? ""))
            items.append(URLQueryItem(name: "d", value: day.map(String.init) ?? ""))
            items.append(URLQueryItem(name: "l", value: dateLine ?? coverDateLine(activity, day: day, date: Date(), in: catalogue) ?? ""))
        }
        // text-themes D20: the slide draws the theme, so the key names it.
        if let themeId = activity.document.themeId { items.append(URLQueryItem(name: "theme", value: themeId)) }
        if width != railWidth { items.append(URLQueryItem(name: "w", value: String(Int(width)))) }
        components.queryItems = items
        return components.string ?? ""
    }

    /// The date line a cover draws for `day` and `date` — the one resolver (`ActivityViewerMapper.coverState`) — or nil for a
    /// page that is not a cover or whose date line is off.
    static func coverDateLine(_ activity: ActivitySummary, day: Int?, date: Date, in catalogue: DesignCatalogue) -> String? {
        guard case .cover(let content) = activity.document.renderable else { return nil }
        return ActivityViewerMapper.coverState(content, lessonTitle: nil, day: day, date: date, mode: .thumbnail,
                                               catalogue: catalogue).eyebrow
    }

    /// Renders and caches each canvas-kind activity's thumbnail that is not cached yet, loading its background
    /// image first (a load that is cancelled or fails caches nothing, so a later seed retries). Returns whether any landed.
    /// A cover is drawn with `lessonTitle`, `day` and the lesson's `date` (D20; nil is today), so a pass over one lesson's
    /// activities carries them.
    @MainActor
    static func seed(_ activities: [ActivitySummary], media: [String: MediaMapEntry], width: CGFloat = railWidth,
                     lessonTitle: String? = nil, day: Int? = nil, date: Date? = nil,
                     fetch: UI2ImageLoader.Fetch = UI2ImageLoader.live, cache: Ui2ImageCache? = nil,
                     catalogue: DesignCatalogue? = nil) async -> Bool {
        // nil = the shared cache and the served catalogue, resolved here on the main actor (a default argument is
        // evaluated nonisolated).
        let cache = cache ?? .shared
        let catalogue = catalogue ?? AppState.shared.designCatalogue
        var seeded = false
        for activity in activities {
            let dateLine = coverDateLine(activity, day: day, date: date ?? Date(), in: catalogue)
            guard let url = URL(string: key(in: catalogue, for: activity, width: width, lessonTitle: lessonTitle, day: day, dateLine: dateLine)),
                  cache.image(for: url) == nil else { continue }
            if case .cover(let content) = activity.document.renderable {
                let background = ActivityViewerMapper.coverBackground(activity.document.background, media: media)
                // C-091 reads the ground's picture from the shared cache by URL, so it is loaded into it first.
                // A cover drawn without its picture must not be cached under the key (as a canvas page).
                if let picture = background.image?.imageURL, Ui2ImageCache.shared.image(for: picture) == nil {
                    do {
                        Ui2ImageCache.shared.seed(try await fetch(picture, width == railWidth ? 600 : width * 3), for: picture)
                    } catch {
                        if UI2ImageLoader.isCancellation(error) { return seeded }
                        continue
                    }
                }
                guard let image = renderCover(content, background: background, lessonTitle: lessonTitle, day: day,
                                              date: date ?? Date(), width: width, catalogue: catalogue) else { continue }
                cache.seed(image, for: url)
                seeded = true
                continue
            }
            if case .poll(let content) = activity.document.renderable {
                guard let image = renderPoll(content, ground: activity.document.storedGround, style: activity.document.pageStyle, width: width) else { continue }
                cache.seed(image, for: url)
                seeded = true
                continue
            }
            if case .youtube(let content) = activity.document.renderable {
                let cover = YoutubeActivityMapper.coverURL(videoId: content.youtubeVideoId, summary: activity.youtube)
                if let coverURL = URL(string: cover), !cover.isEmpty {
                    do {
                        cache.seed(try await fetch(coverURL, 600), for: coverURL)
                    } catch {
                        // A page drawn without its cover must not be cached under the key: cancellation ends the
                        // pass; a failed load skips this slide for a later seed (D19).
                        if UI2ImageLoader.isCancellation(error) { return seeded }
                        continue
                    }
                }
                let state = YoutubeActivityMapper.state(videoId: content.youtubeVideoId, summary: activity.youtube,
                                                        activityTitle: activity.title,
                                                        ground: activity.document.storedGround)
                guard let image = renderYouTube(state, width: width) else { continue }
                cache.seed(image, for: url)
                seeded = true
                continue
            }
            if case .write(let content) = activity.document.renderable {
                guard let image = renderWrite(content, ground: activity.document.storedGround, style: activity.document.pageStyle, width: width) else { continue }
                cache.seed(image, for: url)
                seeded = true
                continue
            }
            var backdrop: UIImage?
            if let imageURL = activity.document.background.image.flatMap({ media[$0.mediaId]?.url }).flatMap(URL.init(string:)) {
                do {
                    backdrop = try await fetch(imageURL, width == railWidth ? 600 : width * 3)
                } catch {
                    // A colour-only page must never be cached under the document's key: it would stand in for the
                    // image for the session. Cancellation ends the pass; a failed load skips this one for a later seed.
                    if UI2ImageLoader.isCancellation(error) { return seeded }
                    continue
                }
            }
            guard let image = render(activity.document, backgroundImage: backdrop, width: width, catalogue: catalogue) else { continue }
            cache.seed(image, for: url)
            seeded = true
        }
        return seeded
    }

    /// The poll page at the slide's size, as the editor's poll page draws it (`PollActivityMapper`): C-163 with the
    /// poll's question and answers, or C-162 when it is empty — 440 wide at the top of the 440:956 slide.
    @MainActor
    static func renderPoll(_ content: PollContent, ground: String? = nil, style: ActivityPageStyle? = nil,
                           width: CGFloat = railWidth) -> UIImage? {
        let size = size(width: width)
        let scale = size.width / referenceWidth
        let page = PollActivityScreen(state: PollActivityMapper.state(content, ground: ground, style: style))
            .frame(width: referenceWidth, height: referenceHeight, alignment: .top)
            // Owner 2026-12-03: one solid ground — the poll page paints its 775pt page, so the rest of the 956pt
            // slide takes the same `color-background-alt` instead of showing the card behind it.
            .background(ActivityPageStyle.groundColor(ground))
            .clipped()
            .scaleEffect(scale)
            .frame(width: size.width, height: size.height)
            .clipped()
        let renderer = ImageRenderer(content: page)
        renderer.scale = 3
        return renderer.uiImage
    }

    /// The write page at the slide's size, as the editor's write page draws it (`WriteActivityMapper`): C-166 with the
    /// write's title and description, or C-162 when untitled — on one solid ground, as `renderPoll` (D3, D19).
    @MainActor
    static func renderWrite(_ content: WriteContent, ground: String? = nil, style: ActivityPageStyle? = nil,
                            width: CGFloat = railWidth) -> UIImage? {
        let size = size(width: width)
        let scale = size.width / referenceWidth
        let page = WriteActivityScreen(state: WriteActivityMapper.state(content, ground: ground, style: style))
            .frame(width: referenceWidth, height: referenceHeight, alignment: .top)
            .background(ActivityPageStyle.groundColor(ground))
            .clipped()
            .scaleEffect(scale)
            .frame(width: size.width, height: size.height)
            .clipped()
        let renderer = ImageRenderer(content: page)
        renderer.scale = 3
        return renderer.uiImage
    }

    /// The cover at the slide's size, as the player draws it but in `thumbnail` mode (a blank title shows its
    /// placeholder): C-173 with the lesson's title and day (D8, D20), scaled from the 440:956 page.
    @MainActor
    static func renderCover(_ content: CoverContent, background: ActivityCanvas<AnyView>.Background,
                            lessonTitle: String?, day: Int?, date: Date = Date(), width: CGFloat = railWidth,
                            catalogue: DesignCatalogue? = nil) -> UIImage? {
        // nil = the served catalogue, resolved here on the main actor (a default argument is evaluated nonisolated).
        let catalogue = catalogue ?? AppState.shared.designCatalogue
        let size = size(width: width)
        let scale = size.width / referenceWidth
        let state = ActivityViewerMapper.coverState(content, lessonTitle: lessonTitle, day: day, date: date, mode: .thumbnail,
                                                    background: background, catalogue: catalogue)
        let page = CoverPage(state: state, design: CoverDesign.resolve(id: content.theme.rawValue, in: catalogue))
            .frame(width: referenceWidth, height: referenceHeight)
            .clipped()
            .scaleEffect(scale)
            .frame(width: size.width, height: size.height)
            .clipped()
        let renderer = ImageRenderer(content: page)
        renderer.scale = 3
        return renderer.uiImage
    }

    /// The lesson a cover is drawn for: its title and its 1-based position, the day (D20); nil for a lesson
    /// `AppState` doesn't hold — the day is never invented.
    @MainActor
    static func lessonContext(_ lessonId: String) -> (title: String?, day: Int?) {
        let lesson = AppState.shared.lessons[lessonId]
        return (lesson?.title, lesson?.position)
    }

    /// The YouTube page at the slide's size, as the lesson editor draws it (`YoutubeActivityMapper`): C-170 with the
    /// cover, title and channel, or its zero state — on one solid ground, as `renderWrite` (D19).
    @MainActor
    static func renderYouTube(_ state: YoutubeActivityScreen.State, width: CGFloat = railWidth) -> UIImage? {
        let size = size(width: width)
        let scale = size.width / referenceWidth
        let page = YoutubeActivityScreen(state: state)
            .frame(width: referenceWidth, height: referenceHeight, alignment: .top)
            .background(ActivityPageStyle.groundColor(state.ground))
            .clipped()
            .scaleEffect(scale)
            .frame(width: size.width, height: size.height)
            .clipped()
        let renderer = ImageRenderer(content: page)
        renderer.scale = 3
        return renderer.uiImage
    }

    /// The document's whole page, scaled to the slide — the slide has the page's aspect, so nothing is cropped.
    @MainActor
    static func render(_ document: ActivityDocument, backgroundImage: UIImage?, width: CGFloat = railWidth,
                       catalogue: DesignCatalogue? = nil) -> UIImage? {
        guard drawsAsCanvas(document) else { return nil }
        // nil = the served catalogue, resolved here on the main actor (a default argument is evaluated nonisolated).
        let catalogue = catalogue ?? AppState.shared.designCatalogue
        let size = size(width: width)
        let scale = size.width / referenceWidth
        // D30: a tall `bible` page is drawn whole and the slide shows its top 440 x 956.
        let height = max(referenceHeight, CGFloat(BibleScripture.stack(of: document)?.height ?? 0))
        let page = Page(background: document.background, backgroundImage: backgroundImage, objects: objects(for: document, in: catalogue),
                        height: height, theme: textTheme(of: document, in: catalogue),
                        flow: flowThemeLayout(of: document, in: catalogue),
                        lineArt: LineArtMapper.items(for: document, in: catalogue))
            .frame(width: referenceWidth, height: referenceHeight, alignment: .top)
            .clipped()
            .scaleEffect(scale)
            .frame(width: size.width, height: size.height)
            .clipped()
        let renderer = ImageRenderer(content: page)
        renderer.scale = 3   // the phone's screen scale; 336×730 px for a 112pt slide
        return renderer.uiImage
    }

    /// F13: the page's text objects as C-092 draws them in viewer mode — `listStyle`, `startNumber` and highlights kept,
    /// exactly as the player maps them. `reference` is never passed (D10: the citation object is the scripture's only
    /// citation line), and the reference text object is drawn from its own transform (D34). Empty for any document that is not a canvas.
    static func objects(for document: ActivityDocument, in catalogue: DesignCatalogue) -> [CanvasTextObject] {
        // D5/D30: a flow page's blocks sit where the stack puts them, each at its own leading.
        if document.flow != nil {
            return BibleScripture.stackObjects(of: document).map { Page.canvasObject($0.object, pageLaidOut: true, block: $0.block) }
        }
        guard case .canvas = document.renderable else { return [] }
        // text-themes D13: a themed text page's objects take the tier's italic, case and line height.
        let style = textTheme(of: document, in: catalogue).map { CanvasTextObject.ThemeStyle(theme: $0.theme, tier: $0.tier) }
        return document.textObjects.map { Page.canvasObject($0, pageLaidOut: false, theme: style) }
    }

    /// text-themes D20: the theme a canvas `text` page is drawn with, at its drawn tier, and the stacked text's height
    /// for C-176's card panel; nil for an unthemed page or an id this build doesn't know (D10: drawn as stored).
    private static func textTheme(of document: ActivityDocument, in catalogue: DesignCatalogue) -> Page.Theme? {
        guard let theme = document.themeId.flatMap({ TextTheme.named($0, in: catalogue) }),
              let tier = TextThemeEngine.drawTier(document, in: catalogue) else { return nil }
        let extent = ActivityViewerMapper.objectExtent(of: document, in: catalogue)
        return Page.Theme(theme: theme, tier: tier, contentHeight: extent.map { $0.upperBound - $0.lowerBound } ?? 0)
    }

    /// bible-themes F7: the Bible theme a flow page's slide is drawn with, at its verse count's tier — the editor's and the
    /// player's one resolver; nil for an unthemed page, an id this build doesn't know (drawn as stored) or a non-flow document.
    static func flowThemeStyle(of document: ActivityDocument, in catalogue: DesignCatalogue) -> FlowThemeStyle? {
        document.flow == nil ? nil : ActivitiesEditorMapper.flowTheme(for: document, in: catalogue)
    }

    /// bible-themes D9 (activities-editor §61.1): the citations of a flow page's citation / scripture pairs, paired by block
    /// kind and role with the spacers in place (as the editor and the player pair them), by position among the drawn
    /// objects (`BibleScripture.stackObjects`, which skips spacers).
    static func flowCitationPositions(of document: ActivityDocument) -> [Int] {
        guard let flow = document.flow else { return [] }
        var positions: [Int: Int] = [:]
        for (index, block) in flow.blocks.enumerated() where block.kind != .spacer { positions[index] = positions.count }
        return FlowThemeStyle.citationIndexes(blocks: flow.blocks.map { (kind: $0.kind.rawValue, role: $0.role) })
            .compactMap { positions[$0] }
    }

    /// What a themed flow page's slide draws besides its blocks: the style, the panel's content rect and the citations, found
    /// as the player finds them (`flowCitationPositions`), each block at its stack frame.
    private static func flowThemeLayout(of document: ActivityDocument, in catalogue: DesignCatalogue) -> Page.Flow? {
        guard let style = flowThemeStyle(of: document, in: catalogue), let stack = BibleScripture.stack(of: document) else { return nil }
        let drawn = BibleScripture.stackObjects(of: document)
        let frames = Dictionary(uniqueKeysWithValues: stack.frames.map { ($0.id, $0) })
        let rects = drawn.compactMap { frames[$0.block.id] }
            .map { CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height) }
        let citations = flowCitationPositions(of: document)
        let band = style.citePlacement == .band ? citations.first : nil
        return Page.Flow(style: style, content: rects.first.map { rects.dropFirst().reduce($0) { $0.union($1) } },
                         citations: Set(citations), band: band, bandText: band.map { drawn[$0].object.text })
    }

    /// A canvas document or a flow page: what the slide draws with C-092.
    private static func drawsAsCanvas(_ document: ActivityDocument) -> Bool {
        switch document.renderable {
        case .canvas, .flow: return true
        default: return false
        }
    }

    /// text-activity-v2 D1/D14: the document's gradient as C-091's type — nil when absent or hidden,
    /// so every renderer (editor, viewer, thumbnail) draws exactly the visible gradient.
    static func canvasGradient(_ gradient: ActivityBackground.Gradient?) -> ActivityCanvasGradient? {
        guard let gradient, !gradient.hidden else { return nil }
        return ActivityCanvasGradient(
            base: color(gradient.base),
            hidden: false,
            blobs: gradient.blobs.map { .init(x: $0.x, y: $0.y, r: $0.r, color: color($0.color)) }
        )
    }

    /// Whether the thumbnail draws a gradient layer for this background.
    static func drawsGradient(for background: ActivityBackground) -> Bool {
        canvasGradient(background.gradient) != nil
    }

    /// A colour is the leader's data, read from its `#RRGGBB` (data, not style); anything else is white.
    static func color(_ hex: String) -> Color {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6, let rgb = UInt32(digits, radix: 16) else { return .white }
        return Color(red: Double((rgb >> 16) & 0xFF) / 255, green: Double((rgb >> 8) & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255)
    }

    private struct Page: View {
        /// text-themes D8: the theme whose decorations the slide draws under its text.
        struct Theme {
            let theme: TextTheme
            let tier: TextTheme.Tier
            let contentHeight: CGFloat
        }

        let background: ActivityBackground
        let backgroundImage: UIImage?
        let objects: [CanvasTextObject]
        let height: CGFloat
        var theme: Theme?
        var flow: Flow?
        /// line-art-editing D7, D20: the page's drawings, between the theme's decorations and the texts.
        var lineArt: [LineArtLayer.Item] = []

        /// bible-themes F7: a themed flow page's style, panel content, and which drawn objects are citations.
        struct Flow {
            let style: FlowThemeStyle
            let content: CGRect?
            let citations: Set<Int>
            let band: Int?
            let bandText: String?
        }

        var body: some View {
            ZStack(alignment: .topLeading) {
                ActivityThumbnail.color(background.color)
                if let gradient = ActivityThumbnail.canvasGradient(background.gradient) {
                    ActivityBlobGradient(gradient: gradient,
                                         pageSize: CGSize(width: ActivityThumbnail.referenceWidth, height: height))
                }
                if let backgroundImage {
                    Image(uiImage: backgroundImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: ActivityThumbnail.referenceWidth, height: height)
                        .clipped()
                }
                if let wash = background.wash {
                    ActivityThumbnail.color(wash.color).opacity(wash.opacity)
                }
                if let theme {
                    TextThemeDecorations(theme: theme.theme, tier: theme.tier, contentHeight: theme.contentHeight)
                        .frame(width: ActivityThumbnail.referenceWidth, height: height, alignment: .topLeading)
                }
                if let flow {
                    FlowThemeLayers(style: flow.style, pageHeight: max(height, ActivityThumbnail.referenceHeight),
                                    content: flow.style.panel == nil ? nil : flow.content, bandCitation: flow.bandText)
                }
                if !lineArt.isEmpty {
                    LineArtLayer(items: lineArt)
                        .frame(width: ActivityThumbnail.referenceWidth, height: height, alignment: .topLeading)
                }
                ForEach(Array(objects.enumerated()), id: \.offset) { position, object in
                    drawn(object, at: position)
                        .frame(width: object.transform.width)
                        .position(object.transform.position)
                }
            }
            .environment(\.flowThemeStyle, flow?.style)
            .frame(width: ActivityThumbnail.referenceWidth, height: height, alignment: .topLeading)
        }

        /// The object as C-092 draws it, or, on a themed Bible page, its citation in the theme's style (the band's own is
        /// drawn by the layers, so it takes its place with nothing).
        @ViewBuilder
        private func drawn(_ object: CanvasTextObject, at position: Int) -> some View {
            if let flow, flow.citations.contains(position) {
                if position == flow.band {
                    Color.clear.frame(height: 1)
                } else {
                    // §61.2 (D10): the block's stored font, size and colour.
                    FlowThemeCitation(text: object.text, style: flow.style, alignment: Self.alignmentKey(object.alignment),
                                      font: object.font, size: object.size, color: object.color)
                }
            } else {
                object
            }
        }

        private static func alignmentKey(_ alignment: CanvasTextObject.Alignment) -> String {
            switch alignment {
            case .left: return "left"
            case .right: return "right"
            case .center: return "center"
            }
        }

        /// `block` is a flow page's block: its own leading (nil when absent, for text as for scripture).
        static func canvasObject(_ object: TextObject, pageLaidOut: Bool = false, block: FlowBlock? = nil,
                                 theme: CanvasTextObject.ThemeStyle? = nil) -> CanvasTextObject {
            let lineHeight: CGFloat? = block.map { $0.lineHeight.map { CGFloat($0) } }
                ?? (pageLaidOut && object.role == "scripture" ? CGFloat(object.lineHeight) : nil)
            return CanvasTextObject(
                text: object.text, mode: .viewer, font: font(object.font), weight: weight(object.weight),
                size: CGFloat(object.size), lineHeight: lineHeight, theme: theme,
                color: ActivityThumbnail.color(object.color), alignment: alignment(object.alignment),
                listStyle: listStyle(object.listStyle), startNumber: object.startNumber ?? 1,
                verseNumbers: verseNumbers(object.verseNumbers), marks: marks(object.marks),
                transform: .init(position: CGPoint(x: object.transform.x, y: object.transform.y),
                                 scale: CGFloat(object.transform.scale), rotation: .degrees(object.transform.rotation),
                                 width: CGFloat(object.transform.width)),
                pageLaidOut: pageLaidOut,
                editing: false,
                highlights: object.highlights.map { .init(start: $0.start, end: $0.end, note: $0.noteMarkdown) }
            )
        }

        static func listStyle(_ key: String?) -> CanvasTextObject.ListStyle {
            switch key {
            case "bullet": return .bullet
            case "numbered": return .numbered
            case "bibleVerse": return .bibleVerse
            default: return .none
            }
        }

        static func verseNumbers(_ mode: VerseNumbers?) -> CanvasTextObject.VerseNumbers {
            switch mode {
            case .gutter: return .gutter
            case .hidden: return .hidden
            default: return .inline
            }
        }

        // 02 §3/§6: the document's keys, never platform names.
        static func font(_ key: String) -> CanvasTextObject.Font {
            switch key {
            case "display": return .display
            case "serif": return .serif
            case "classic": return .classic
            case "mono": return .mono
            default: return .sans
            }
        }

        static func weight(_ value: Int) -> CanvasTextObject.Weight {
            switch value {
            case ..<450: return .regular
            case ..<600: return .medium
            default: return .bold
            }
        }

        static func alignment(_ key: String) -> CanvasTextObject.Alignment {
            switch key {
            case "left": return .left
            case "right": return .right
            default: return .center
            }
        }

        static func marks(_ marks: [TextObject.Mark]) -> [CanvasTextObject.Mark] {
            marks.compactMap { mark in
                switch mark.kind {
                case "bold": return .init(start: mark.start, end: mark.end, kind: .bold)
                case "italic": return .init(start: mark.start, end: mark.end, kind: .italic)
                case "link": return mark.href.map { .init(start: mark.start, end: mark.end, kind: .link(href: $0)) }
                default: return nil
                }
            }
        }
    }
}
