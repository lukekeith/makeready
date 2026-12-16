import SwiftUI
import UIKit

/// text-activity D9/D11/D23/D25 and §iphone "Viewer": the viewer's pure mapping. A loaded lesson
/// version, the engine's positions and the hosts' playback become `ActivitiesPlayerScreen.State`.
///
/// The page list is the version's activities in lesson order plus the completion page (D23). Every
/// page is given to the screen; the screen draws only the anchor and its neighbours (01 §2), and the
/// container mounts players only for `mountedPages`.
///
/// Units: the engine works in points; the screen's `inner` and object geometry are in width units,
/// `u = viewportWidth / 440` (02 §4).
enum ActivityViewerMapper {

    /// What the hosts hold that the screen draws: each video page's playback (by lesson index), the
    /// rail's visibility (01 §8) and the rail's capsule morph, −1...1 (C-133 `morphProgress`).
    struct Playback: Equatable {
        struct Video: Equatable {
            /// Seconds.
            var position: Double = 0
            var duration: Double = 0
            var playing = false
            var buffering = false
        }

        var videos: [Int: Video] = [:]
        var railVisible = true
        var morph: Double = 0

        static let idle = Playback()
    }

    /// One page of the stack: an activity, or the completion page that closes every lesson (D23).
    enum Page: Equatable {
        case activity(ContentActivity)
        case end
    }

    /// 02 §4: the reference canvas.
    static let referenceWidth = 440.0
    static let referenceHeight = 956.0

    // MARK: - Pages

    /// The activities in lesson order, then the completion page.
    static func pages(_ payload: LessonVersionPayload) -> [Page] {
        payload.activities.sorted { $0.position < $1.position }.map(Page.activity) + [.end]
    }

    /// §iphone "Viewer" (01 §2): the active page and one neighbour each side.
    static func mountedPages(active: Int, count: Int) -> [Int] {
        guard count > 0 else { return [] }
        let clamped = min(max(active, 0), count - 1)
        return Array(max(0, clamped - 1)...min(count - 1, clamped + 1))
    }

    /// The page an activity id opens on (D22); the first page when it isn't in the version.
    static func pageIndex(of activityId: String, in payload: LessonVersionPayload) -> Int {
        pages(payload).firstIndex { if case .activity(let a) = $0 { return a.id == activityId } else { return false } } ?? 0
    }

    // MARK: - State

    /// The screen's state for one frame. `viewport` is the viewport's width in points (the source of
    /// `u`); the container sets the safe-area insets and the sheet on top.
    static func state(payload: LessonVersionPayload, engine: ViewerEngine, viewport: Double,
                      playback: Playback, catalogue: DesignCatalogue = .builtIn) -> ActivitiesPlayerScreen.State {
        let unit = max(viewport, 1) / referenceWidth
        let pages = pages(payload)
        let last = pages.count - 1
        var s = empty
        s.pageCount = pages.count
        s.anchor = engine.anchor
        // ViewerEngine: past the last page the drag follows the finger without limit; the completion
        // page holds still instead (D23: Close is the way out).
        s.drag = engine.anchor >= last ? min(engine.drag, 0) : engine.drag
        s.overshoot = engine.overshoot
        s.activePage = engine.activePage
        s.morphProgress = playback.morph
        s.thumbFraction = engine.thumbFraction(page: engine.activePage)
        s.railVisible = playback.railVisible
        s.topAction = pages.indices.contains(engine.activePage) ? topAction(pages[engine.activePage]) : "none"

        for (index, page) in pages.enumerated() {
            s.pageIndexes.append(index)
            s.inner.append((engine.inner.indices.contains(index) ? engine.inner[index] : 0) / unit)
            switch page {
            case .end:
                s.pageKinds.append("end")
                s.appendPage(title: payload.version.title ?? "", background: .default, media: payload.media)
                s.pageLineArt.append([])
            case .activity(let activity):
                append(activity, index: index, to: &s, media: payload.media, playback: playback, catalogue: catalogue)
                // line-art-editing D20: every page takes a row, so the arrays stay parallel; the screen draws a text page's
                // and, theme-artwork D8, a Bible page's (its theme's default while `lineArt` is absent, D5).
                s.pageLineArt.append(LineArtMapper.items(for: activity.document, in: catalogue))
            }
        }
        return s
    }

    /// The state before a version has loaded, or when it couldn't (§3 Load failed).
    static func emptyState(loadFailed: Bool) -> ActivitiesPlayerScreen.State {
        var s = empty
        s.loadFailed = loadFailed
        s.railVisible = false
        s.topAction = "none"
        return s
    }

    /// C-134's top action: the document's `chrome.topAction` (02 §2), else 01 §9's per-kind default —
    /// `menu` on video pages, `share` on the rest, none on the completion page.
    static func topAction(_ page: Page) -> String {
        guard case .activity(let activity) = page else { return "none" }
        if case .string(let action)? = activity.document.raw[path: ["chrome", "topAction"]],
           ["share", "menu", "none"].contains(action) {
            return action
        }
        switch activity.document.renderable {
        case .video, .youtube: return "menu"
        default: return "share"
        }
    }

    // MARK: - Media

    /// §Contract: a video document's media row, by the id the document names.
    static func videoEntry(_ video: VideoContent, media: [String: MediaMapEntry]) -> MediaMapEntry? {
        media[video.videoId]
    }

    /// Each video page's stream, by lesson index.
    static func videoSources(_ payload: LessonVersionPayload) -> [Int: URL] {
        var sources: [Int: URL] = [:]
        for (index, page) in pages(payload).enumerated() {
            guard case .activity(let activity) = page, case .video(let video) = activity.document.renderable,
                  let entry = videoEntry(video, media: payload.media),
                  let url = URL(string: entry.playbackUrl ?? entry.url) else { continue }
            sources[index] = url
        }
        return sources
    }

    /// The YouTube page at `index`, if it is one.
    static func youtube(at index: Int, in payload: LessonVersionPayload) -> YouTubeContent? {
        let pages = pages(payload)
        guard pages.indices.contains(index), case .activity(let activity) = pages[index],
              case .youtube(let content) = activity.document.renderable else { return nil }
        return content
    }

    /// poll-activity D19e: the poll page at `index`, if it is one — what the viewer hosts in the screen's `pollPage` slot.
    static func poll(at index: Int, in payload: LessonVersionPayload) -> PollContent? {
        let pages = pages(payload)
        guard pages.indices.contains(index), case .activity(let activity) = pages[index],
              case .poll(let content) = activity.document.renderable else { return nil }
        return content
    }

    /// lesson-cover D3: the cover page at `index`, if it is one — what the viewer hosts in the screen's slot. It is
    /// page 1 because it is position 0; the mapper adds no ordering.
    static func cover(at index: Int, in payload: LessonVersionPayload) -> CoverContent? {
        let pages = pages(payload)
        guard pages.indices.contains(index), case .activity(let activity) = pages[index],
              case .cover(let content) = activity.document.renderable else { return nil }
        return content
    }

    /// The pictures the pages draw as their ground, each once, in page order — the cover's included. C-091 reads them
    /// cache-first and never fetches, so the viewer fetches these (agent walk round 1: a cover opened from the calendar
    /// drew only its wash).
    static func groundImageURLs(_ payload: LessonVersionPayload) -> [String] {
        var seen: Set<String> = []
        return pages(payload).compactMap { page -> String? in
            guard case .activity(let activity) = page, let image = activity.document.background.image,
                  let url = payload.media[image.mediaId]?.url, !url.isEmpty, seen.insert(url).inserted else { return nil }
            return url
        }
    }

    /// lesson-cover D7, D8, D18, D20: C-173's state for a cover — the one date-line resolver. The date line is the cover's
    /// format over `date` (the lesson's scheduled date, else today); the title is
    /// the lesson's own, none when it is blank or "Day n" (`showsTitle`), so the player draws no title line. The
    /// subtitle is the cover's; C-173 hides it in `player` while empty.
    static func coverState(_ content: CoverContent, lessonTitle: String?, day: Int?, date: Date = Date(), mode: CoverPage.Mode,
                           background: ActivityCanvas<AnyView>.Background = .init(color: Token.layoutBackground),
                           catalogue: DesignCatalogue = .builtIn)
        -> CoverPage.State {
        func style(_ style: CoverContent.Style) -> CoverPage.TextStyle {
            .init(font: style.font, color: style.color, size: style.size.map { CGFloat($0) })
        }
        return CoverPage.State(
            theme: content.theme,
            // The proof draws the date line in caps in every design (D8), and no recipe sets the case itself.
            eyebrow: content.dateLine(day: day, date: date, uppercase: true) ?? "",
            eyebrowVisible: content.eyebrowVisible,
            day: day,
            eyebrowIsDay: content.eyebrowFormat == .day,
            title: CoverContent.showsTitle(lessonTitle) ? lessonTitle ?? "" : "",
            subtitle: content.subtitleVisible ? content.subtitleText : "",
            subtitleVisible: content.subtitleVisible,
            eyebrowStyle: style(content.eyebrowStyle),
            titleStyle: style(content.titleStyle),
            subtitleStyle: style(content.subtitleStyle),
            background: background,
            // line-art-editing D14: absent draws the design's default, `[]` none, entries as stored.
            lineArt: LineArtMapper.items(for: content, in: catalogue),
            mode: mode
        )
    }

    /// The cover's ground as C-091's type — colour, gradient, picture with its focal point, and wash.
    static func coverBackground(_ background: ActivityBackground, media: [String: MediaMapEntry])
        -> ActivityCanvas<AnyView>.Background {
        var ground = ActivityCanvas<AnyView>.Background(color: ActivityThumbnail.color(background.color))
        ground.gradient = ActivityThumbnail.canvasGradient(background.gradient)
        ground.image = background.image.flatMap { image in
            media[image.mediaId].flatMap { URL(string: $0.url) }.map {
                .init(imageURL: $0, focal: CGPoint(x: image.focal?.x ?? 0.5, y: image.focal?.y ?? 0.5))
            }
        }
        ground.wash = background.wash.map { .init(color: ActivityThumbnail.color($0.color), opacity: $0.opacity) }
        return ground
    }

    /// write-activity D16: the write page at `index`, if it is one — what the viewer hosts in the screen's write slot.
    static func write(at index: Int, in payload: LessonVersionPayload) -> WriteContent? {
        let pages = pages(payload)
        guard pages.indices.contains(index), case .activity(let activity) = pages[index],
              case .write(let content) = activity.document.renderable else { return nil }
        return content
    }

    /// Whether the page at `index` is a video page (C-135, whose control row claims its touch).
    static func isVideoPage(_ index: Int, in payload: LessonVersionPayload) -> Bool {
        let pages = pages(payload)
        guard pages.indices.contains(index), case .activity(let activity) = pages[index],
              case .video = activity.document.renderable else { return false }
        return true
    }

    /// The action `id` on the page at `index` (the screen reports only the id).
    static func action(_ id: String, onPage index: Int, in payload: LessonVersionPayload) -> ActivityAction? {
        let pages = pages(payload)
        guard pages.indices.contains(index), case .activity(let activity) = pages[index] else { return nil }
        return activity.document.actions.first { $0.id == id }
    }

    // MARK: - Page heights (02 §4, for the engine)

    /// Each page's height in points on a `size` viewport: a canvas page by its content's
    /// box (`ActivityCanvas.placement`, the screen's own function), every other page the viewport.
    static func pageHeights(_ payload: LessonVersionPayload, size: CGSize, catalogue: DesignCatalogue = .builtIn) -> [Double] {
        let unit = max(size.width, 1) / referenceWidth
        return pages(payload).map { page in
            guard case .activity(let activity) = page else { return Double(size.height) }
            let document = activity.document
            let pinned = document.actions.contains { $0.placement == .pinned }
            let inline = document.actions.filter { $0.placement == .inline }.count
            let extent: ClosedRange<CGFloat>?
            let anchor: ActivityCanvas<AnyView>.VerticalAnchor
            if let stack = BibleScripture.stack(of: document) {
                // D5/D30: a flow page is as tall as its stack above 956; otherwise it is placed as a canvas page, the
                // stack from its first drawn block to its last block, a closing spacer included, and the
                // inline rows its content. The anchor stays `center`.
                if stack.height > Double(referenceHeight) { return max(stack.height * Double(unit), Double(size.height)) }
                let firstDrawn = BibleScripture.stackObjects(of: document).first?.block.id
                let flowExtent = stack.frames.first { $0.id == firstDrawn }.map { first in
                    extentAddingInlineRows(top: CGFloat(first.y), bottom: blocksBottom(stack) ?? CGFloat(first.y),
                                           inlineRows: inline, unit: unit)
                }
                let placed = ActivityCanvas<AnyView>.placement(viewportHeight: size.height, contentExtent: flowExtent,
                                                               verticalAnchor: .center, pinnedAction: pinned, unit: unit)
                return Double(placed.pageHeight * unit)
            }
            switch document.renderable {
            case .canvas(let canvas):
                // D29: the editor's Preview takes the same objects' extent (`objectExtent`) and adds the same rows.
                extent = objectExtent(of: document, in: catalogue).map { extentAddingInlineRows(top: $0.lowerBound, bottom: $0.upperBound, inlineRows: inline, unit: unit) }
                anchor = canvas.verticalAnchor == "top" ? .top : .center
            default:
                return Double(size.height)
            }
            let placed = ActivityCanvas<AnyView>.placement(viewportHeight: size.height, contentExtent: extent,
                                                           verticalAnchor: anchor, pinnedAction: pinned, unit: unit)
            return Double(placed.pageHeight * unit)
        }
    }

    /// D29: a canvas document's content extent in wu — its objects' rotated, scaled boxes, without the action
    /// rows — or nil when it has no canvas objects. The player's `pageHeights` and the editor's Preview both start here.
    /// text-themes D13: a themed text page is measured at the drawn tier's style, the one its objects are drawn at.
    static func objectExtent(of document: ActivityDocument, in catalogue: DesignCatalogue = .builtIn) -> ClosedRange<CGFloat>? {
        guard case .canvas(let canvas) = document.renderable else { return nil }
        return contentExtent(objects: objects(canvas: canvas, raw: document.raw), inlineRows: 0, unit: 1,
                             theme: themeMeasure(document, in: catalogue))
    }

    /// What a text theme changes about how its objects lay out, at the tier the page is drawn at (D13): the line
    /// height (a ratio of each object's size), the italic face and the case.
    struct ThemeMeasure: Equatable {
        var lineHeight: CGFloat
        var italic = false
        var textCase = TextTheme.TextCase.none
    }

    /// The page's drawn-tier theme measure; nil for an unthemed page, whose objects' `lineHeight` is ignored (D12).
    static func themeMeasure(_ document: ActivityDocument, in catalogue: DesignCatalogue = .builtIn) -> ThemeMeasure? {
        guard let tier = TextThemeEngine.drawTier(document, in: catalogue),
              let theme = document.themeId.flatMap({ TextTheme.named($0, in: catalogue) }) else { return nil }
        return ThemeMeasure(lineHeight: theme.lineHeight(tier), italic: theme.italic, textCase: theme.textCase(tier))
    }

    /// `ActivitiesPlayerScreen`'s §2 Canvas placement, from measured text: the objects' rotated,
    /// scaled box, then the inline rows. In wu. `theme` is a themed page's; nil measures at the face's natural leading.
    static func contentExtent(objects: [(TextObject, Bool)], inlineRows: Int,
                              unit: CGFloat, theme: ThemeMeasure? = nil) -> ClosedRange<CGFloat>? {
        var top = CGFloat.infinity
        var bottom = -CGFloat.infinity
        for (object, labeled) in objects {
            let radians = object.transform.rotation * .pi / 180
            let width = CGFloat(layoutWidth(object)) * object.transform.scale
            let height = CGFloat(textLayout(object, labeled: labeled, theme: theme).height) * object.transform.scale
            let half = (abs(width * sin(radians)) + abs(height * cos(radians))) / 2
            top = min(top, object.transform.y - half)
            bottom = max(bottom, object.transform.y + half)
        }
        guard top <= bottom else { return nil }
        return extentAddingInlineRows(top: top, bottom: bottom, inlineRows: inlineRows, unit: unit)
    }

    /// D30: the bottom of a flow page's last block, a spacer included, in wu — where its inline rows start. nil when empty.
    private static func blocksBottom(_ stack: BibleScripture.StackLayout) -> CGFloat? {
        stack.frames.last.map { CGFloat($0.y + $0.height) }
    }

    /// A content extent in wu, grown by the inline action rows that follow it.
    private static func extentAddingInlineRows(top: CGFloat, bottom: CGFloat, inlineRows: Int,
                                               unit: CGFloat) -> ClosedRange<CGFloat> {
        var bottom = bottom
        var rowTop = bottom + Layout.inlineGap - Layout.inlineGlyphInset / unit
        for _ in 0..<inlineRows {
            bottom = rowTop + Layout.inlineRowHeight / unit
            rowTop = bottom + Layout.inlinePitch
        }
        return top...bottom
    }

    /// member-preview D12: a canvas document's lines (all its text objects') and content height in points at a viewport
    /// `width` — the objects' rotated, scaled boxes from the topmost edge to the bottommost, no inline rows. What
    /// `render-fixtures.json` pins for both renderers.
    static func measure(document: ActivityDocument, width: CGFloat,
                        catalogue: DesignCatalogue = .builtIn) -> (lines: Int, height: Double) {
        guard case .canvas(let canvas) = document.renderable else { return (0, 0) }
        let unit = Double(max(width, 1) / referenceWidth)
        let measured = objects(canvas: canvas, raw: document.raw)
        let theme = themeMeasure(document, in: catalogue)
        let lines = measured.reduce(0) { $0 + textLayout($1.0, labeled: $1.1, theme: theme).lines }
        let extent = contentExtent(objects: measured, inlineRows: 0, unit: 1, theme: theme)
        return (lines, extent.map { Double($0.upperBound - $0.lowerBound) * unit } ?? 0)
    }

    /// One object's line count and text height in wu, laid out as C-092 draws it (D12): wrapped at its layout width
    /// (a label box takes 8 / 4 wu padding), the face's natural line height unrounded, and line spacing — a themed
    /// page's `lineHeight × size` less the natural line, never below zero — between lines only: none above the first
    /// line or below the last. No tracking; an unthemed object's stored `lineHeight` is ignored.
    static func textLayout(_ object: TextObject, labeled: Bool, theme: ThemeMeasure? = nil) -> (lines: Int, height: Double) {
        let font = uiFont(key: object.font, weight: ActivitiesEditorMapper.weightName(object.weight), size: object.size,
                          italic: theme?.italic ?? false)
        let width = max(1, layoutWidth(object) - (labeled ? 2 * Layout.labelPaddingX : 0))
        var text = object.text.isEmpty ? " " : object.text
        switch theme?.textCase {
        case .upper: text = text.uppercased()
        case .lower: text = text.lowercased()
        default: break
        }
        let typesetter = CTTypesetterCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        var lines = 0, start = 0
        while start < (text as NSString).length {
            let length = CTTypesetterSuggestLineBreak(typesetter, start, width)
            guard length > 0 else { break }
            start += length
            lines += 1
        }
        lines = max(lines, 1)
        // The face's natural line height, unrounded; line spacing only between lines.
        let natural = Double(CTFontGetAscent(font) + CTFontGetDescent(font) + CTFontGetLeading(font))
        let gap = theme.map { max(Double($0.lineHeight) * object.size - natural, 0) } ?? 0
        let height = Double(lines) * natural + Double(lines - 1) * gap
        return (lines, height + (labeled ? 2 * Layout.labelPaddingY : 0))
    }

    /// The face C-092 draws a font key and weight (400 · 500 · 700) in, for measuring a page-laid-out scripture.
    static func measuringFont(key: String, weight: Int, size: Double) -> UIFont {
        uiFont(key: key, weight: ActivitiesEditorMapper.weightName(weight), size: size)
    }

    // MARK: - Internals

    /// `ActivitiesPlayerScreen` §2's flagged literals that the page height depends on, in wu unless
    /// marked (the screen keeps its own copies private).
    private enum Layout {
        static let slotWidth: Double = 392
        static let inlineGap: CGFloat = 58
        /// Points.
        static let inlineGlyphInset: CGFloat = 10
        static let inlineRowHeight: CGFloat = 44
        static let inlinePitch: CGFloat = 24
        /// C-092 §2 Label: box padding 8 / 4 wu.
        static let labelPaddingX: Double = 8
        static let labelPaddingY: Double = 4
    }

    private static let empty = ActivitiesPlayerScreen.State(
        pageCount: 0, anchor: 0, drag: 0, activePage: 0, morphProgress: 0, thumbFraction: nil,
        railVisible: true, topAction: "share", topInset: 0, bottomInset: 0,
        pageIndexes: [], pageKinds: [], inner: [], pageColorHexes: [], pageImageURLs: [],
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

    private static func append(_ activity: ContentActivity, index: Int, to s: inout ActivitiesPlayerScreen.State,
                               media: [String: MediaMapEntry], playback: Playback,
                               catalogue: DesignCatalogue) {
        let document = activity.document
        switch document.renderable {
        case .canvas(let canvas):
            s.pageKinds.append("canvas")
            // text-themes D20, D10, D13: a themed text page carries its id and drawn tier (none for an unknown id), and
            // its objects the tier's line height; it is drawn as stored, never re-resolved.
            let themeId = ActivitiesEditorMapper.isThemedTextPage(document) ? document.themeId : nil
            let tier = TextThemeEngine.drawTier(document, in: catalogue)
            s.appendPage(background: document.background, media: media, verticalAnchor: canvas.verticalAnchor,
                         height: referenceHeight, themeId: themeId ?? "", themeTier: tier?.rawValue ?? "")
            let lineHeight = TextThemeEngine.drawLineHeight(document, in: catalogue)
            for (object, raw) in zip(canvas.objects, rawObjects(document.raw)) {
                s.appendObject(object, raw: raw, page: index, themeLineHeight: lineHeight)
            }
        case .write:
            // write-activity D16: the screen draws the page's ground; the container hosts the write itself in its write slot.
            s.pageKinds.append("write")
            s.appendPage(background: document.background, media: media)
        case .video(let video):
            s.pageKinds.append("video")
            s.appendPage(background: document.background, media: media)
            s.setVideo(video, entry: videoEntry(video, media: media), media: media,
                       playback: playback.videos[index], at: index)
        case .youtube:
            s.pageKinds.append("youtube")
            s.appendPage(background: document.background, media: media)
        case .poll:
            // D19e: the screen draws the page's ground; the container hosts the poll itself in its `pollPage` slot.
            s.pageKinds.append("poll")
            s.appendPage(background: document.background, media: media)
        case .cover:
            // lesson-cover D3: the screen has no cover kind, so the cover takes the `poll` page's slot: the page's
            // ground, and the container's C-173 (`ActivityViewerContainer.Model.coverPage`) filling it.
            s.pageKinds.append("poll")
            s.appendPage(background: document.background, media: media)
        case .fallback(let title, let body):
            s.pageKinds.append("fallback")
            s.appendPage(title: title, body: body, background: document.background, media: media)
        case .flow:
            // D5/D30: the stack's text and scripture blocks, each placed by the page; the anchor stays `center`.
            s.pageKinds.append("bible")
            let stack = BibleScripture.stack(of: document)
            // bible-themes D3, D7: the page's theme at its tier; nil (saved styles only) for an id this build doesn't know.
            s.appendPage(background: document.background, media: media, verticalAnchor: "center",
                         height: stack?.height ?? referenceHeight, contentBottom: stack.flatMap(blocksBottom),
                         flowTheme: ActivitiesEditorMapper.flowTheme(for: document, in: catalogue),
                         verticalAlignment: document.flow?.verticalAlignment.rawValue ?? "")
            // bible-themes D9 (activities-editor §61.1): each block's role, and whether a spacer sits directly before it,
            // so the player pairs citations as the editor does.
            let blocks = document.flow?.blocks ?? []
            for drawn in BibleScripture.stackObjects(of: document) {
                let position = blocks.firstIndex { $0.id == drawn.block.id } ?? 0
                s.appendObject(drawn.object, raw: .null, page: index, pageLaidOut: true, block: drawn.block,
                               spacerBefore: position > 0 && blocks[position - 1].kind == .spacer)
            }
        }
        for action in document.actions {
            s.actionPages.append(index)
            s.actionIDs.append(action.id)
            s.actionKinds.append(action.kind.rawValue)
            s.actionLabels.append(action.label)
            s.actionPlacements.append(action.placement.rawValue)
            s.actionValues.append(payloadString(action, "url"))
        }
    }

    private static func objects(canvas: CanvasContent, raw: JSONValue) -> [(TextObject, Bool)] {
        let raws = rawObjects(raw)
        return canvas.objects.enumerated().map { index, object in
            (object, raws.indices.contains(index) ? label(raws[index]) : false)
        }
    }

    private static func rawObjects(_ raw: JSONValue) -> [JSONValue] {
        if case .array(let items)? = raw[path: ["content", "objects"]] { return items }
        return []
    }

    private static func label(_ raw: JSONValue?) -> Bool {
        if case .string(let label)? = raw?[path: ["label"]] { return label != "none" }
        return false
    }

    private static func layoutWidth(_ object: TextObject) -> Double {
        object.transform.width > 0 ? object.transform.width : Layout.slotWidth
    }

    static func payloadString(_ action: ActivityAction, _ key: String) -> String {
        if case .string(let text)? = action.payload?[path: [.key(key)]] { return text }
        return ""
    }

    /// The face C-092 draws a font key in (D18), as a UIFont for measuring. Asking C-092 for a face
    /// first registers the bundled families.
    private static func uiFont(key: String, weight: String, size: Double, italic: Bool = false) -> UIFont {
        _ = CanvasTextObject.Font.sans.face(weight: .regular, size: 1)
        let base: String
        switch weight {
        case "regular": base = "Regular"
        case "medium": base = "Medium"
        default: base = "Bold"
        }
        // The static families name their italics "Italic", "MediumItalic", "BoldItalic".
        let style = italic ? (base == "Regular" ? "Italic" : "\(base)Italic") : base
        let size = CGFloat(size)
        switch key {
        case "display": return UIFont(name: "Poppins-\(style)", size: size) ?? .systemFont(ofSize: size)
        case "classic": return UIFont(name: "PlayfairDisplay-\(style)", size: size) ?? .systemFont(ofSize: size)   // bible-activity-defaults D9
        case "mono": return UIFont(name: "CourierPrime-\(base == "Medium" ? (italic ? "Italic" : "Regular") : style)", size: size) ?? .systemFont(ofSize: size)
        case "serif":
            let wght: Double = style == "Regular" ? 400 : style == "Medium" ? 500 : 700
            let descriptor = UIFontDescriptor(fontAttributes: [
                .name: italic ? "SourceSerif4Variable-Italic" : "SourceSerif4Variable-Roman",
                UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [0x7767_6874: wght]
            ])
            return UIFont(descriptor: descriptor, size: size)
        default: return UIFont(name: "Inter-\(style)", size: size) ?? .systemFont(ofSize: size)
        }
    }
}

// MARK: - Building the parallel arrays

private extension ActivitiesPlayerScreen.State {
    mutating func appendPage(title: String = "", body: String = "", background: ActivityBackground,
                             media: [String: MediaMapEntry], verticalAnchor: String = "center", placeholder: String = "",
                             height: Double = ActivityViewerMapper.referenceHeight, contentBottom: CGFloat? = nil,
                             themeId: String = "", themeTier: String = "", flowTheme: FlowThemeStyle? = nil,
                             verticalAlignment: String = "") {
        pageHeights.append(height)
        pageFlowThemes.append(flowTheme)
        pageVerticalAlignments.append(verticalAlignment)
        pageThemeIds.append(themeId)
        pageThemeTiers.append(themeTier)
        pageContentBottoms.append(contentBottom)
        pageColorHexes.append(background.color)
        pageGradients.append(ActivityThumbnail.canvasGradient(background.gradient))
        pageImageURLs.append(background.image.flatMap { media[$0.mediaId]?.url } ?? "")
        pageImageFocalXs.append(background.image?.focal?.x ?? 0.5)
        pageImageFocalYs.append(background.image?.focal?.y ?? 0.5)
        pageWashHexes.append(background.wash?.color ?? "")
        pageWashOpacities.append(background.wash?.opacity ?? 0)
        pageVerticalAnchors.append(verticalAnchor)
        pageTitles.append(title)
        pageBodies.append(body)
        pagePlaceholders.append(placeholder)
        pageCaptionLines.append([])
        pagePresenterNames.append("")
        pagePresenterImageURLs.append("")
        pagePresenterInitials.append("")
        pageReferences.append("")
        pageRemainingTimes.append("")
        pageProgresses.append(0)
        pagePlaying.append(false)
        pageBuffering.append(false)
    }

    /// C-135's row for the page just appended. §Contract: the presenter is the document's, else the
    /// video's uploader; there is no Follow button (C-135 draws none).
    mutating func setVideo(_ video: VideoContent, entry: MediaMapEntry?, media: [String: MediaMapEntry],
                           playback: ActivityViewerMapper.Playback.Video?, at index: Int) {
        let position = pageIndexes.count - 1
        let documentName = video.presenter?.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let name = documentName.isEmpty ? entry?.uploaderName ?? "" : documentName
        pagePresenterNames[position] = name
        pagePresenterImageURLs[position] = video.presenter?.avatarMediaId.flatMap { media[$0]?.url } ?? ""
        pagePresenterInitials[position] = name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
        pageReferences[position] = video.presenter?.subtitle ?? ""
        let duration = (playback?.duration ?? 0) > 0 ? playback?.duration ?? 0 : entry?.durationSeconds ?? 0
        let elapsed = playback?.position ?? 0
        pageRemainingTimes[position] = duration > 0 ? Self.clock(max(0, duration - elapsed)) : ""
        pageProgresses[position] = duration > 0 ? min(1, max(0, elapsed / duration)) : 0
        pagePlaying[position] = playback?.playing ?? false
        pageBuffering[position] = playback?.buffering ?? false
    }

    /// One C-092 object, its marks and highlights (UTF-16 offsets, passed as stored — 02 §3).
    /// A flow page's block (D35) is handed in as `block`: its own leading, nil when absent, and no inset.
    /// text-themes D13: an object on a themed text page takes the tier's `themeLineHeight`.
    mutating func appendObject(_ object: TextObject, raw: JSONValue, page: Int, pageLaidOut: Bool = false,
                               block: FlowBlock? = nil, themeLineHeight: CGFloat? = nil, spacerBefore: Bool = false) {
        let index = objectTexts.count
        // bible-themes D9: a flow block's stored role ("" = none; the scripture object's own role is not the block's).
        objectRoles.append(block?.role ?? "")
        objectSpacersBefore.append(spacerBefore)
        func string(_ key: String, _ fallback: String) -> String {
            if case .string(let value)? = raw[path: [.key(key)]] { return value }
            return fallback
        }
        objectPages.append(page)
        objectPageLaidOut.append(pageLaidOut)
        // D26/D27/D28: the player lays a page-laid-out passage out the way the editor does; other objects keep today's drawing.
        if let block {
            objectLineHeights.append(block.lineHeight.map { CGFloat($0) })
        } else if let themeLineHeight {
            objectLineHeights.append(themeLineHeight)
        } else {
            objectLineHeights.append(pageLaidOut ? CGFloat(object.lineHeight) : nil)
        }
        switch pageLaidOut ? object.verseNumbers : nil {
        case .gutter?: objectVerseNumbers.append(.gutter)
        case .hidden?: objectVerseNumbers.append(.hidden)
        default: objectVerseNumbers.append(.inline)
        }
        objectInsets.append(pageLaidOut && block == nil ? object.inset.map { CGFloat($0) } : nil)
        objectTexts.append(object.text)
        objectFonts.append(ActivitiesEditorMapper.fontKey(object.font))
        objectColors.append(object.color)
        objectWeights.append(ActivitiesEditorMapper.weightName(object.weight))
        objectSizes.append(object.size)
        objectAlignments.append(object.alignment)
        objectLabels.append(string("label", "none"))
        objectListStyles.append(string("listStyle", object.listStyle ?? "none"))
        if case .number(let start)? = raw[path: ["startNumber"]] { objectStartNumbers.append(Int(start)) } else { objectStartNumbers.append(object.startNumber ?? 1) }
        if case .string(let kind)? = raw[path: ["animation", "kind"]] { objectAnimations.append(kind) } else { objectAnimations.append("none") }
        objectAnimationLoops.append(raw[path: ["animation", "loop"]] == .bool(true))
        objectEffects.append(string("effect", "none"))
        objectXs.append(object.transform.x)
        objectYs.append(object.transform.y)
        objectScales.append(object.transform.scale)
        objectRotations.append(object.transform.rotation)
        objectWidths.append(object.transform.width)
        for mark in object.marks {
            markObjects.append(index)
            markStarts.append(mark.start)
            markEnds.append(mark.end)
            markKinds.append(mark.kind)
            markHrefs.append(mark.href ?? "")
        }
        for highlight in object.highlights {
            highlightObjects.append(index)
            highlightStarts.append(highlight.start)
            highlightEnds.append(highlight.end)
        }
    }

    /// C-135's remaining time, `m:ss`.
    static func clock(_ seconds: Double) -> String {
        let total = Int(seconds.rounded(.up))
        return "\(total / 60):" + (total % 60 < 10 ? "0" : "") + "\(total % 60)"
    }
}
