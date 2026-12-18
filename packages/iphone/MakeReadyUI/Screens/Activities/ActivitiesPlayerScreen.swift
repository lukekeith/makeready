//
//  ActivitiesPlayerScreen.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from screen activities-player in d2m (§2 layout, §3 states, §4 components).
//  §5 endpoints, cited only — this view calls none: GET /api/lesson-versions/:id
//  (API-GAP: specified by docs/features/text-activity/SPEC.md §Contract, not yet on the server).
//  PREVIEW ONLY: referenced by no app screen, route, tab, flag or navigation case.
//

import SwiftUI

/// Activity viewer — the leader's stitched lesson stack (§1): every activity of a lesson as one
/// full-screen page, stacked in lesson order with no gap, under a fixed rail and chrome.
///
/// Pure (§3, R-01, R-04, R-19): the screen holds no position. The engine in
/// `MakeReady/UI2/Viewer` passes `anchor`, `drag`, `inner[]`, the active page and the rail values
/// every frame, and the screen draws them. No gesture and no ScrollView of its own (D69): only a
/// control that claims its touch by 01 §5 takes one.
///
/// §2 Units: page content is in width units, `u = viewportWidth / 440`; C-091 scales its page by
/// `u`. C-133, C-134, C-135, C-136, C-137 and C-138 are fixed points by their own contracts; C-139
/// takes `u` as its `unit`.
///
/// Composed only of §4's C-133 ActivityRail, C-134 ViewerChrome, C-135 VideoPage, C-136
/// ViewerEndPage, C-137 ActionSheetPreview, C-138 InlineActionRow, C-139 PinnedActionPill, C-091
/// ActivityCanvas (viewer mode) and C-092 CanvasTextObject (viewer mode). The `write` and `poll`
/// pages host container-supplied views (§2 Write page, Poll page).
/// Standalone: `identifiedFrom` is null, so no D7 template applies.
struct ActivitiesPlayerScreen: View {

    /// One §3 state's inputs (§5 "Screen input, by value"). Every §3 state is reachable by these
    /// alone. Per-page values are parallel arrays over `pageIndexes`; objects and actions name
    /// their page by its position in those arrays. A short array takes the default.
    struct State {
        // MARK: The stack (01 §4)

        /// Pages in the lesson (C-133 `pageCount`; "Activity n of N").
        var pageCount: Int
        /// The lesson index of the page the stack rests on or drags away from.
        var anchor: Int
        /// Points; positive moves toward the next page. 0 at rest.
        var drag: Double
        /// R6/P5: the long-page bounce, in points. Positive moves the anchor page up (toward the next page), as `drag`
        /// does; only the anchor page moves, as one piece with its pinned action. `drag` stays 0 during a bounce.
        var overshoot: Double = 0
        /// C-133 `activePage` — the page on the viewport's midline; C-133 `morphProgress`.
        var activePage: Int
        var morphProgress: Double
        /// C-133 `thumbFraction` — `inner / maxInner` on the active page; nil = a solid capsule.
        var thumbFraction: Double?
        /// C-133 `visible` — held by the host per 01 §8; the screen applies no delay.
        var railVisible: Bool
        /// C-134 `topAction` from the active page's `chrome.topAction`: `share` · `menu` · `none`.
        var topAction: String
        /// The host's safe-area insets (C-134 `topInset`; C-135, C-136, C-137 `bottomInset`).
        var topInset: CGFloat
        var bottomInset: CGFloat

        // MARK: Pages (02 §2, §8)

        /// Each given page's lesson index. Only the anchor and its neighbours are drawn (01 §2).
        var pageIndexes: [Int]
        /// `canvas` · `video` · `youtube` · `write` · `poll` · `end` · `fallback` (§2 Page types).
        var pageKinds: [String]
        /// Each page's own scroll, wu: C-091 `scrollOffset` (D69). 0 on a page that does not scroll.
        var inner: [Double]
        /// §3 Tall pages: each page's height in wu; a missing entry is 956 (the reference height),
        /// today's short page. Above 956 the ground fills the whole height and `maxInner = pageHeight − V`.
        var pageHeights: [Double] = []
        /// §3 Tall pages: per page, the bottom in wu of everything the page lays out — a closing
        /// spacer included, which draws nothing. The inline rows start below it, or below the
        /// lowest object when that is lower. nil or a missing entry is the lowest object alone.
        var pageContentBottoms: [CGFloat?] = []
        /// `background` (02 §5): colour #rrggbb, image URL ("" = none), focal 0–1, wash #rrggbb
        /// ("" = none) and its opacity. `motion` is not carried: C-091 never draws it (deviation 9).
        var pageColorHexes: [String]
        var pageImageURLs: [String]
        var pageImageFocalXs: [Double]
        var pageImageFocalYs: [Double]
        var pageWashHexes: [String]
        var pageWashOpacities: [Double]
        /// `background.gradient` (text-activity-v2 D1, D12): each page's blob gradient, C-091's
        /// type, passed through uninterpreted. nil (or past the end) = no gradient, today's look.
        var pageGradients: [ActivityCanvas<AnyView>.Background.Gradient?] = []
        /// §59 (text-themes D20): each page's `theme.id` and the tier the app chose — `short` ·
        /// `medium` · `long`. "" (or past the end) = none, today's look; an unknown id draws nothing.
        var pageThemeIds: [String] = []
        var pageThemeTiers: [String] = []
        /// activities-editor §64 (line-art-editing D7, D20): each text page's placed drawings, drawn
        /// by C-091 with C-179 LineArtLayer between the theme's decorations and the texts, exactly as
        /// the editor's Preview draws them; nothing is tappable. Empty (or past the end) = none.
        /// activities-editor §65.11: a Bible page's too, drawn inside its content (see `canvasContent`).
        var pageLineArt: [[LineArtLayer.Item]] = []
        /// activities-editor §60 (bible-themes D4): each Bible page's render-only theme, drawn the
        /// same way as the editor draws it. nil (or past the end) = none, today's page exactly.
        var pageFlowThemes: [FlowThemeStyle?] = []
        /// §61.3 (D1): each Bible page's stored `content.verticalAlignment` — a themed page with a
        /// zone centres its stack in the zone on `center` (short, medium), else starts it at the
        /// zone's top (long, passage). "" (or past the end) = the top.
        var pageVerticalAlignments: [String] = []
        /// §5 Page ground and style (lesson-theme-picker D29, D44): each `poll`, `write` or `youtube`
        /// page's stored ground, a hex, passed through uninterpreted to the views those pages host.
        /// nil (or past the end) = today's ground — the page's background colour on `poll` and
        /// `write`, `color-black-100` on `youtube`.
        var pageGrounds: [String?] = []
        /// §5: each `poll` or `write` page's stored style, passed through to the same hosted
        /// views. nil (or past the end) = none, today's page exactly.
        var pageStyles: [ActivityPageStyle?] = []
        /// `content.verticalAnchor`: `center` · `top`.
        var pageVerticalAnchors: [String]
        /// `end`: the lesson title. `fallback`: `fallback.title`.
        var pageTitles: [String]
        /// `fallback`: `fallback.body`.
        var pageBodies: [String]
        /// `write`: `content.placeholder`. Carried for the container; the screen draws no field of
        /// its own on a `write` page (§2 Write page, write-activity D15 (b)).
        var pagePlaceholders: [String]
        /// `video` (C-135 §4): the current cue's lines, presenter, reference, remaining time,
        /// position 0–1, playing and buffering.
        var pageCaptionLines: [[String]]
        var pagePresenterNames: [String]
        var pagePresenterImageURLs: [String]
        var pagePresenterInitials: [String]
        var pageReferences: [String]
        var pageRemainingTimes: [String]
        var pageProgresses: [Double]
        var pagePlaying: [Bool]
        var pageBuffering: [Bool]

        // MARK: Text objects (02 §3) — every C-092, `mode=viewer`

        /// The page each object is on (a position in `pageIndexes`).
        var objectPages: [Int]
        var objectTexts: [String]
        /// Font key (02 §6): `display` · `sans` · `serif` · `mono`; unknown is `sans`.
        var objectFonts: [String]
        /// #rrggbb.
        var objectColors: [String]
        /// `regular` · `medium` · `bold`.
        var objectWeights: [String]
        /// Size in wu.
        var objectSizes: [Double]
        /// `left` · `center` · `right`.
        var objectAlignments: [String]
        /// `none` · `solidDark` · `solidLight`.
        var objectLabels: [String]
        /// `none` · `bullet` · `numbered` · `bibleVerse`, and the first number.
        var objectListStyles: [String]
        var objectStartNumbers: [Int]
        /// `none` · `typewriter` · `pop` · `jump`, and whether it loops; `none` · `sparkle` ·
        /// `neon` · `shimmer` · `pixel`.
        var objectAnimations: [String]
        var objectAnimationLoops: [Bool]
        var objectEffects: [String]
        /// `transform`: centre in wu, scale, rotation in degrees, layout width in wu.
        var objectXs: [Double]
        var objectYs: [Double]
        var objectScales: [Double]
        var objectRotations: [Double]
        var objectWidths: [Double]
        /// Each object's measured height in wu, seeding `contentExtent`: a capture renders in one
        /// layout pass, before the screen's own measurement lands. Live, the measurement wins.
        var objectHeights: [Double]
        /// §3 Tall pages: per object, C-092 `pageLaidOut` (the editor's `objectPageLaidOut`); a
        /// missing or false entry renders as today.
        var objectPageLaidOut: [Bool] = []
        /// §3 Bible layout (bible-verse-picker D26–D28): per object, C-092 `lineHeight` as a
        /// multiple of the size; nil or a missing entry is natural leading.
        var objectLineHeights: [CGFloat?] = []
        /// §3 Bible layout: per object, C-092 `verseNumbers`; a missing entry is `.inline`.
        var objectVerseNumbers: [CanvasTextObject.VerseNumbers] = []
        /// §3 Bible layout: per object, the inset from each page edge in wu — the object's frame
        /// is the reference width less twice it (the editor's `bibleInset`); nil or a missing
        /// entry is today's frame.
        var objectInsets: [CGFloat?] = []
        /// activities-editor §61.1 (bible-themes D9): each object's stored block `role` —
        /// `citation` marks a citation; "" (or past the end) = none.
        var objectRoles: [String] = []
        /// §61.1: a spacer block sits directly before this object on its page, so the pairing sees
        /// the spacers the editor sees. false (or past the end) = none.
        var objectSpacersBefore: [Bool] = []
        /// `marks` (02 §3), UTF-16 offsets: object index, range, `bold` · `italic` · `link`, href.
        var markObjects: [Int]
        var markStarts: [Int]
        var markEnds: [Int]
        var markKinds: [String]
        var markHrefs: [String]
        /// `highlights` (02 §3): object index and UTF-16 range.
        var highlightObjects: [Int]
        var highlightStarts: [Int]
        var highlightEnds: [Int]

        // MARK: Actions (02 §7, D70)

        /// The page each action is on, its id, kind (`addToPrayerList` · `write` · `openUrl` ·
        /// `nextLesson`), label, placement (`inline` · `pinned`) and value (`openUrl`'s URL).
        var actionPages: [Int]
        var actionIDs: [String]
        var actionKinds: [String]
        var actionLabels: [String]
        var actionPlacements: [String]
        var actionValues: [String]

        // MARK: The sheet (01 §10)

        /// C-137 `kind` — `addToPrayerList` · `write`; "" = no sheet. Then its draft.
        var sheetKind: String
        var sheetTitle: String
        var sheetBodyText: String
        var sheetPrompt: String

        /// C-092 `animationStart` for the active page: the host's date, nil at rest (§3).
        var animationStart: Date?

        /// §3 Load failed: the container could not load the activity — the header and close only
        /// (C-134 `close`, no top action), no pages, no rail; `onLoadFailed`, then `onClose` after 2 s.
        var loadFailed: Bool = false
    }

    let state: State
    /// member-preview D11: the design catalogue the canvases read their text theme from; the served one
    /// from the host, the built-in one by default.
    let catalogue: DesignCatalogue
    /// §2 `video`: the host's player in C-135's slot, per lesson index.
    let videoSlot: (Int) -> AnyView
    /// §2 `youtube`: the host's YouTube player in the page's slot, per lesson index.
    let youtubeSlot: (Int) -> AnyView
    /// §2 Poll page (SPEC D19e): the container-supplied view on a `poll` page, per lesson index.
    let pollPage: (Int) -> AnyView
    /// §2 Write page (write-activity D15 (b)): the container-supplied view on a `write` page, per
    /// lesson index.
    let writePage: (Int) -> AnyView
    /// §3 Taps (R-03): C-134 or C-136 Close.
    let onClose: () -> Void
    /// OQ-004: shown per the document, inert in this build.
    let onShare: () -> Void
    let onMenu: () -> Void
    /// An `addToPrayerList` or `write` action: its id. The host sets `sheet`.
    let onOpenSheet: (String) -> Void
    /// An `openUrl` action (OQ-005): its URL.
    let onOpenURL: (String) -> Void
    /// A link mark in C-092: its href.
    let onOpenLink: (String) -> Void
    /// C-135's callbacks, by lesson index.
    let onVideoProgressChange: (Int, Double) -> Void
    let onVideoScrubbingChange: (Int, Bool) -> Void
    let onVideoPlayingChange: (Int, Bool) -> Void
    /// C-137's close and draft edits; the host discards the draft on close (§3 Sheet).
    let onCloseSheet: () -> Void
    let onSheetTitleChange: (String) -> Void
    let onSheetBodyTextChange: (String) -> Void
    /// §3 Load failed: the container raises the error banner with this message.
    let onLoadFailed: (String) -> Void

    // §2 Canvas placement: "the screen measures the objects' rotated, scaled box" — C-091
    // `contentExtent`, measured per object index. Ephemeral layout feedback (R-31).
    @SwiftUI.State private var measuredHeights: [Int: CGFloat] = [:]

    init<PollPage: View, WritePage: View>(
        state: State,
        catalogue: DesignCatalogue = .builtIn,
        videoSlot: @escaping (Int) -> AnyView = { _ in Self.slotStandIn },
        youtubeSlot: @escaping (Int) -> AnyView = { _ in Self.slotStandIn },
        onClose: @escaping () -> Void = {},
        onShare: @escaping () -> Void = {},
        onMenu: @escaping () -> Void = {},
        onOpenSheet: @escaping (String) -> Void = { _ in },
        onOpenURL: @escaping (String) -> Void = { _ in },
        onOpenLink: @escaping (String) -> Void = { _ in },
        onVideoProgressChange: @escaping (Int, Double) -> Void = { _, _ in },
        onVideoScrubbingChange: @escaping (Int, Bool) -> Void = { _, _ in },
        onVideoPlayingChange: @escaping (Int, Bool) -> Void = { _, _ in },
        onCloseSheet: @escaping () -> Void = {},
        onSheetTitleChange: @escaping (String) -> Void = { _ in },
        onSheetBodyTextChange: @escaping (String) -> Void = { _ in },
        onLoadFailed: @escaping (String) -> Void = { _ in },
        @ViewBuilder pollPage: @escaping (Int) -> PollPage = { _ in EmptyView() },
        @ViewBuilder writePage: @escaping (Int) -> WritePage = { _ in EmptyView() }
    ) {
        self.state = state
        self.catalogue = catalogue
        self.videoSlot = videoSlot
        self.youtubeSlot = youtubeSlot
        self.onClose = onClose
        self.onShare = onShare
        self.onMenu = onMenu
        self.onOpenSheet = onOpenSheet
        self.onOpenURL = onOpenURL
        self.onOpenLink = onOpenLink
        self.onVideoProgressChange = onVideoProgressChange
        self.onVideoScrubbingChange = onVideoScrubbingChange
        self.onVideoPlayingChange = onVideoPlayingChange
        self.onCloseSheet = onCloseSheet
        self.onSheetTitleChange = onSheetTitleChange
        self.onSheetBodyTextChange = onSheetBodyTextChange
        self.onLoadFailed = onLoadFailed
        self.pollPage = { AnyView(pollPage($0)) }
        self.writePage = { AnyView(writePage($0)) }
    }

    /// The host's player is not this screen's (§2): until the host supplies one, the slot shows
    /// the activity slide placeholder.
    static var slotStandIn: AnyView { AnyView(Token.activitySlidePlaceholder) }

    var body: some View {
        if state.loadFailed {
            loadFailedPage
        } else {
            playerPage
        }
    }

    /// §3 Load failed (mirrors activities-editor §9.4): C-134 with close only over the ground, no
    /// pages, no rail. The banner is raised through `onLoadFailed`; 2 s later `onClose` leaves. The
    /// wait is cancelled with the task when the state ends first.
    private var loadFailedPage: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                Token.layoutBackground
                    .frame(width: proxy.size.width, height: proxy.size.height)
                ViewerChrome(
                    topAction: ViewerChrome.TopAction.none,
                    topInset: state.topInset,
                    onClose: onClose,
                    onShare: onShare,
                    onMenu: onMenu
                )
                .ui2Element("C-134 ViewerChrome")
                .frame(width: proxy.size.width)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
        .task {
            onLoadFailed(Self.loadFailedMessage)
            try? await Task.sleep(for: Self.loadFailedDelay)
            guard !Task.isCancelled else { return }
            onClose()
        }
    }

    private var playerPage: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let unit = width / Self.referenceWidth
            let pages = self.pages

            // §2 Layers, back to front: pages → C-133 → C-134 → the sheet's dim → C-137.
            ZStack(alignment: .topLeading) {
                ForEach(pages.filter { abs($0.index - state.anchor) <= 1 }, id: \.index) { page in
                    pageView(page, unit: unit, width: width, height: height)
                        .frame(width: width, height: height)
                        .clipped()
                        // §2 The stack: the anchor's top at −drag, a neighbour one viewport away.
                        .offset(y: CGFloat(page.index - state.anchor) * height - CGFloat(state.drag)
                            - (page.index == state.anchor ? CGFloat(state.overshoot) : 0))
                        // §3 Accessibility: "Activity n of N", mounted pages only, lesson order.
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel("Activity \(page.index + 1) of \(state.pageCount)")
                        .accessibilitySortPriority(Double(-page.index))
                }

                ActivityRail(
                    pageCount: state.pageCount,
                    activePage: state.activePage,
                    morphProgress: state.morphProgress,
                    thumbFraction: state.thumbFraction,
                    visible: state.railVisible
                )
                .ui2Element("C-133 ActivityRail")
                // FLAGGED LITERAL — activities-player §2 (C-133 §2): right edge 28 from the
                // screen's right, vertical centre at 81 % of its height; the pill is 23 wide.
                .position(x: width - Self.railRightInset - Self.railWidth / 2,
                          y: height * Self.railHeightFraction)

                ViewerChrome(
                    topAction: ViewerChrome.TopAction(rawValue: state.topAction) ?? ViewerChrome.TopAction.none,
                    topInset: state.topInset,
                    onClose: onClose,
                    onShare: onShare,
                    onMenu: onMenu
                )
                .ui2Element("C-134 ViewerChrome")
                .frame(width: width)

                if let kind = ActionSheetPreview.Kind(rawValue: state.sheetKind) {
                    // FLAGGED LITERAL — activities-player §2: the sheet's dim 0.5 (`color-black-50`).
                    Token.black50
                        .frame(width: width, height: height)
                        .accessibilityHidden(true)

                    ActionSheetPreview(
                        kind: kind,
                        title: state.sheetTitle,
                        bodyText: state.sheetBodyText,
                        prompt: state.sheetPrompt,
                        bottomInset: state.bottomInset,
                        onClose: onCloseSheet,
                        onTitleChange: onSheetTitleChange,
                        onBodyTextChange: onSheetBodyTextChange
                    )
                    .ui2Element("C-137 ActionSheetPreview")
                    // FLAGGED LITERAL — activities-player §2 (C-137 §2): top edge `topInset` + 13,
                    // filling to the screen's bottom.
                    .frame(width: width, height: height - state.topInset - Self.sheetBelowInset)
                    .offset(y: state.topInset + Self.sheetBelowInset)
                }
            }
            .frame(width: width, height: height, alignment: .topLeading)
        }
    }

    // MARK: - Pages (§2 Page types)

    @ViewBuilder
    private func pageView(_ page: Page, unit: CGFloat, width: CGFloat, height: CGFloat) -> some View {
        switch page.kind {
        case .canvas, .bible:
            canvasPage(page, unit: unit)
        case .video:
            VideoPage(
                video: { videoSlot(page.index) },
                captionLines: page.video.captionLines,
                presenterName: page.video.presenterName,
                presenterImageURL: URL(string: page.video.presenterImageURL),
                presenterInitials: page.video.presenterInitials.isEmpty ? nil : page.video.presenterInitials,
                reference: page.video.reference,
                remainingTime: page.video.remainingTime,
                progress: page.video.progress,
                playing: page.video.playing,
                buffering: page.video.buffering,
                bottomInset: state.bottomInset,
                onProgressChange: { onVideoProgressChange(page.index, $0) },
                onScrubbingChange: { onVideoScrubbingChange(page.index, $0) },
                onPlayingChange: { onVideoPlayingChange(page.index, $0) }
            )
            .ui2Element("C-135 VideoPage")
        case .youtube:
            // §2 `youtube`: `color-black-100` ground and the host's player filling the page; its
            // controls and captions are YouTube's (02 §8). No C-135.
            // §5 Page ground: "A `youtube` page's ground is `ground` or, when `nil`,
            // `color-black-100` as today."
            ZStack {
                page.ground.flatMap(ActivityPageStyle.color) ?? Token.black100
                youtubeSlot(page.index)
            }
        case .poll:
            // §2 Poll page (SPEC D19e): the page's background colour as its ground, as `fallback`
            // has, and the container's view filling the page. No C-091; the screen draws nothing
            // of the poll and adds no scroll — any scrolling is the hosted view's own.
            // §5 Page ground: `ground` or, when nil, the background colour it has today.
            ZStack(alignment: .top) {
                page.ground.flatMap(ActivityPageStyle.color) ?? page.background.color
                pollPage(page.index)
            }
        case .write:
            // §2 Write page (write-activity D15 (b)): the page's background colour as its ground,
            // as `poll` has, and the container's view filling the page. No C-091, no prompt, no
            // field and no action; any scrolling is the hosted view's own.
            // §5 Page ground: `ground` or, when nil, the background colour it has today.
            ZStack(alignment: .top) {
                page.ground.flatMap(ActivityPageStyle.color) ?? page.background.color
                writePage(page.index)
            }
        case .end:
            ViewerEndPage(title: page.title, bottomInset: state.bottomInset, onClose: onClose)
                .ui2Element("C-136 ViewerEndPage")
        case .fallback:
            fallbackPage(page)
        }
    }

    /// `canvas` and `bible`: C-091 in viewer mode with `scrollOffset` = `inner`, the document's
    /// objects as C-092, the inline rows in the content, and the pinned pill over the window.
    private func canvasPage(_ page: Page, unit: CGFloat) -> some View {
        let layout = contentLayout(page, unit: unit)
        let pinned = page.actions.first { $0.placement == .pinned }
        // §3 Tall pages: a page above 956 wu gets the extent that makes C-091's placement give
        // exactly `pageHeight` at offset 0, so the ground fills the whole page (the editor's rule).
        let extent = page.height > Self.referenceHeight
            ? tallPageExtent(page.height, pinned: pinned != nil)
            : layout.extent
        return ActivityCanvas<AnyView>(
            background: page.background,
            mode: .viewer,
            content: { AnyView(canvasContent(page, layout: layout, unit: unit)) },
            verticalAnchor: page.verticalAnchor,
            contentExtent: extent,
            pinnedAction: pinned != nil,
            scrollOffset: CGFloat(page.inner),
            // §59 (D8, D13, D20): the theme's decorations, italic, case and line height.
            textTheme: page.themeId.flatMap { id in page.themeTier.map { (id, $0) } },
            catalogue: catalogue,
            // activities-editor §64 (D7, D20): the drawings under the texts; never tappable.
            // §65.2: a Bible page's are drawn inside its content instead, so C-091 gets none.
            lineArt: page.kind == .bible ? [] : page.lineArt
        )
        .ui2Element(canvasName(page))
        .overlay(alignment: .bottom) {
            if let pinned {
                // §2 Pinned: 408u wide (16 wu inset), bottom edge 30 above the safe bottom. It
                // stays put while the content scrolls and moves with the page.
                PinnedActionPill(label: pinned.label, unit: unit, onTap: { tap(pinned) })
                    .ui2Element("C-139 PinnedActionPill")
                    // FLAGGED LITERAL — activities-player §2: the pill's 16 wu inset.
                    .padding(.horizontal, Self.pinnedInset * unit)
                    // FLAGGED LITERAL — activities-player §2 (01 §10): 30 above the safe bottom.
                    .padding(.bottom, state.bottomInset + Self.pinnedAboveSafeBottom)
            }
        }
    }

    /// C-091's slot, in wu: the objects at their transforms, then the inline rows.
    private func canvasContent(_ page: Page, layout: ContentLayout, unit: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            if let flow = page.flowTheme {
                // §60 (activities-editor §60.1): the theme's layers under the objects.
                FlowThemeLayers(style: flow, pageHeight: max(page.height, Self.referenceHeight),
                                content: flow.panel == nil ? nil : themedContentRect(page),
                                bandCitation: bandCitation(page).map { page.objects[$0].text })
            }
            // activities-editor §65.11 (D8, D15): a Bible page's drawings — after the theme's layers,
            // before the blocks, clipped to the page's height; untappable.
            if page.kind == .bible, !page.lineArt.isEmpty {
                LineArtLayer(items: page.lineArt)
                    .frame(width: Self.referenceWidth, height: max(page.height, Self.referenceHeight), alignment: .topLeading)
                    .clipped()
                    .ui2Element("C-179 LineArtLayer")
            }
            let zoned = zonedRects(page)
            ForEach(page.objects, id: \.index) { object in
                themedObject(object, on: page)
                    // §61.3: on a zoned page the object spans the zone's width at its zoned place.
                    .frame(width: zoned[object.index]?.width
                        ?? object.inset.map { Self.referenceWidth - 2 * $0 } ?? object.transform.width ?? Self.slotWidth)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { measuredHeights[object.index] = $0 }
                    .ui2Element(objectName(object))
                    // §3 Accessibility: reading order top to bottom by `y`, then array order.
                    .accessibilitySortPriority(Double(-object.transform.position.y))
                    // C-092 never offsets itself: the screen places it at `transform.position`
                    // (§61.3: at its zoned centre on a zoned page).
                    .position(zoned[object.index].map { CGPoint(x: $0.midX, y: $0.midY) } ?? object.transform.position)
            }

            ForEach(Array(layout.inlineTops.enumerated()), id: \.offset) { position, top in
                let action = page.inlineActions[position]
                // §2 Inline: C-138 is 44 pt tall in fixed points, so it is laid out in points and
                // scaled back out of the canvas's `u`; its content is centred on the page's width.
                InlineActionRow(label: action.label, onTap: { tap(action) })
                    .ui2Element(position == 0 ? "C-138 InlineActionRow" : "C-138 InlineActionRow \(position + 1)")
                    .frame(width: Self.referenceWidth * unit, height: Self.inlineRowHeight)
                    .scaleEffect(1 / unit, anchor: .topLeading)
                    .frame(width: Self.referenceWidth, height: Self.inlineRowHeight / unit, alignment: .topLeading)
                    .offset(y: top)
            }
        }
        .frame(width: Self.referenceWidth, alignment: .topLeading)
        // §60: verse styles, quotes, drop cap and italic are C-092's.
        .environment(\.flowThemeStyle, page.flowTheme)
        // §60 (D3): the passage tier's fade, only while the page overflows.
        .modifier(FlowThemeFadeMask(active: page.flowTheme?.scrolls == true && page.height > Self.referenceHeight,
                                    viewport: Self.referenceHeight))
    }

    /// §60: a citation on a themed page is drawn in the theme's style — in the band (nothing in
    /// place) for the first pair under `.band`; every other object as today.
    @ViewBuilder
    private func themedObject(_ object: TextObject, on page: Page) -> some View {
        if let flow = page.flowTheme, let position = page.objects.firstIndex(where: { $0.index == object.index }),
           citations(page).contains(position) {
            if position == bandCitation(page) {
                Color.clear.frame(height: object.seedHeight)
            } else {
                // §61.2 (D10): the block's stored font, size and colour.
                FlowThemeCitation(text: object.text, style: flow, alignment: Self.alignmentKey(object.alignment),
                                  font: object.font, size: object.size, color: object.color)
                    .ui2Element("Themed citation")
            }
        } else {
            textObject(object)
        }
    }

    /// §61.1 (D9): the page's citation / scripture pairs by kind and role, the spacers between the
    /// objects included (as the editor sees them) — answered by position in `page.objects`.
    private func citations(_ page: Page) -> [Int] {
        var blocks: [(kind: String, role: String?)] = []
        var positions: [Int: Int] = [:]
        for (position, object) in page.objects.enumerated() {
            if object.spacerBefore { blocks.append((kind: "spacer", role: nil)) }
            positions[blocks.count] = position
            blocks.append((kind: object.listStyle == .bibleVerse ? "scripture" : "text",
                           role: object.role.isEmpty ? nil : object.role))
        }
        return FlowThemeStyle.citationIndexes(blocks: blocks).compactMap { positions[$0] }
    }

    /// §61.3 (D1): on a themed page with a zone, each object's frame laid out inside it, keyed by
    /// `index` — the band's citation taking no room. Empty = today's layout.
    private func zonedRects(_ page: Page) -> [Int: CGRect] {
        guard let zone = page.flowTheme?.zone, !page.objects.isEmpty else { return [:] }
        let band = bandCitation(page)
        let rects = page.objects.map(unzonedRect)
        let heights = page.objects.indices.map { position in position == band ? 0 : rects[position].height }
        let zoned = FlowThemeStyle.zoned(rects, heights: heights, zone: zone, centred: page.zoneCentred)
        return Dictionary(uniqueKeysWithValues: zip(page.objects.map(\.index), zoned))
    }

    /// An object's frame at its transform and measured height, page units.
    private func unzonedRect(_ object: TextObject) -> CGRect {
        let width = object.inset.map { Self.referenceWidth - 2 * $0 } ?? object.transform.width ?? Self.slotWidth
        let height = measuredHeights[object.index] ?? object.seedHeight
        return CGRect(x: object.transform.position.x - width / 2, y: object.transform.position.y - height / 2,
                      width: width, height: height)
    }

    /// §60 (D4, D9): under `.band`, only the first pair's citation draws in the band.
    private func bandCitation(_ page: Page) -> Int? {
        guard page.flowTheme?.citePlacement == .band else { return nil }
        return citations(page).first
    }

    /// §60 panel: the objects' frames, at their measured heights.
    private func themedContentRect(_ page: Page) -> CGRect? {
        let zoned = zonedRects(page)
        let rects = page.objects.map { zoned[$0.index] ?? unzonedRect($0) }
        guard let first = rects.first else { return nil }
        return rects.dropFirst().reduce(first) { $0.union($1) }
    }

    private static func alignmentKey(_ alignment: CanvasTextObject.Alignment) -> String {
        switch alignment {
        case .left: return "left"
        case .right: return "right"
        case .center: return "center"
        }
    }

    private func textObject(_ object: TextObject) -> CanvasTextObject {
        CanvasTextObject(
            text: object.text,
            mode: .viewer,
            font: object.font,
            weight: object.weight,
            size: object.size,
            lineHeight: object.lineHeight,
            color: object.color,
            alignment: object.alignment,
            label: object.label,
            listStyle: object.listStyle,
            startNumber: object.startNumber,
            verseNumbers: object.verseNumbers,
            marks: object.marks,
            animation: object.animation,
            animationStart: state.animationStart,
            effect: object.effect,
            transform: object.transform,
            pageLaidOut: object.pageLaidOut,
            editing: false,
            highlights: object.highlights,
            onOpenLink: onOpenLink
        )
    }

    /// §2 `fallback`: C-091 with `background.color` only, and the title and body centred on the
    /// viewport as C-092 `font=sans`, 392 wu wide.
    private func fallbackPage(_ page: Page) -> some View {
        let start = fallbackObjectIndex(page)
        return ActivityCanvas<AnyView>(
            background: .init(color: page.background.color),
            mode: .viewer,
            content: {
                AnyView(
                    VStack(spacing: Self.fallbackGap) {
                        // FLAGGED LITERAL — activities-player §2: title weight 700, size 24.
                        fallbackText(page.title, weight: .bold, size: Self.fallbackTitleSize)
                            .ui2Element(objectName(index: start))
                        // FLAGGED LITERAL — activities-player §2: body weight 400, size 16.
                        fallbackText(page.body, weight: .regular, size: Self.fallbackBodySize)
                            .ui2Element(objectName(index: start + 1))
                    }
                    .frame(width: Self.slotWidth)
                    // With no extent the page is the viewport, and C-091's offset centres the
                    // reference canvas on it: its middle is the viewport's.
                    .position(x: Self.referenceWidth / 2, y: Self.referenceHeight / 2)
                )
            },
            verticalAnchor: .center
        )
        .ui2Element(canvasName(page))
    }

    private func fallbackText(_ text: String, weight: CanvasTextObject.Weight, size: CGFloat) -> CanvasTextObject {
        CanvasTextObject(text: text, mode: .viewer, font: .sans, weight: weight, size: size,
                         alignment: .center, editing: false)
    }

    // MARK: - §2 Canvas placement and actions

    private struct ContentLayout {
        /// C-091 `contentExtent`, wu; nil = nothing on the page.
        var extent: ClosedRange<CGFloat>?
        /// Each inline row's frame top, wu.
        var inlineTops: [CGFloat]
    }

    /// The objects' rotated, scaled box, then the inline rows (deviation 12: they count in the
    /// extent).
    private func contentLayout(_ page: Page, unit: CGFloat) -> ContentLayout {
        var top = CGFloat.infinity
        var bottom = -CGFloat.infinity
        let zoned = zonedRects(page)
        for object in page.objects {
            // §61.3: a zoned object counts at its zoned frame.
            if let rect = zoned[object.index] {
                top = min(top, rect.minY)
                bottom = max(bottom, rect.maxY)
                continue
            }
            let radians = object.transform.rotation.radians
            let width = (object.transform.width ?? Self.slotWidth) * object.transform.scale
            let height = (measuredHeights[object.index] ?? object.seedHeight) * object.transform.scale
            let half = (abs(width * sin(radians)) + abs(height * cos(radians))) / 2
            top = min(top, object.transform.position.y - half)
            bottom = max(bottom, object.transform.position.y + half)
        }
        var layout = ContentLayout(extent: nil, inlineTops: [])
        guard top <= bottom else { return layout }
        // §3 Tall pages: a closing spacer draws nothing but still pushes the rows down.
        bottom = max(bottom, page.contentBottom ?? bottom)
        // §2 Inline: 58 wu to the glyph's top, so the frame's top is 10 pt above it (OQ-C-138-001);
        // further rows 24 wu apart, frame to frame.
        var rowTop = bottom + Self.inlineGap - Self.inlineGlyphInset / unit
        for _ in page.inlineActions {
            layout.inlineTops.append(rowTop)
            bottom = rowTop + Self.inlineRowHeight / unit
            rowTop = bottom + Self.inlinePitch
        }
        layout.extent = top...bottom
        return layout
    }

    /// §3 Tall pages: top at C-091's T, bottom `pageHeight` less its B (and the pinned band).
    private func tallPageExtent(_ pageHeight: CGFloat, pinned: Bool) -> ClosedRange<CGFloat> {
        let bottom = pageHeight - Self.canvasEndSpace - (pinned ? Self.canvasPinnedHeight : 0)
        return Self.canvasTopInset...max(bottom, Self.canvasTopInset)
    }

    /// §3 Taps: the sheet kinds open the sheet, `openUrl` its link, `nextLesson` is inert (OQ-005).
    private func tap(_ action: Action) {
        switch action.kind {
        case .addToPrayerList, .write: onOpenSheet(action.id)
        case .openUrl: onOpenURL(action.value)
        case .nextLesson: break
        }
    }

    // MARK: - Part names (D11)

    private func canvasName(_ page: Page) -> String {
        let canvases = pages.filter { abs($0.index - state.anchor) <= 1 && $0.kind.drawsCanvas }
        let position = canvases.firstIndex { $0.index == page.index } ?? 0
        return position == 0 ? "C-091 ActivityCanvas" : "C-091 ActivityCanvas \(position + 1)"
    }

    private func objectName(_ object: TextObject) -> String { objectName(index: object.index) }

    private func objectName(index: Int) -> String {
        index == 0 ? "C-092 CanvasTextObject" : "C-092 CanvasTextObject \(index + 1)"
    }

    /// A fallback page's two texts are numbered after the document's objects.
    private func fallbackObjectIndex(_ page: Page) -> Int {
        state.objectTexts.count + pages.filter { $0.kind == .fallback && $0.position < page.position }.count * 2
    }

    // MARK: - §2 literals

    /// 02 §4: the 440 × 956 reference canvas, and the 392 wu slot (24 wu each side).
    private static let referenceWidth: CGFloat = 440
    /// §3 Load failed: the banner's copy, and FLAGGED LITERAL — the 2 s wait before `onClose`.
    private static let loadFailedMessage = "Couldn't load this activity."
    private static let loadFailedDelay = Duration.seconds(2)
    private static let referenceHeight: CGFloat = 956
    private static let slotWidth: CGFloat = 392
    /// C-091 §2 Sizing (its own flagged literals): T 107, B 85, the pinned action's 46.
    private static let canvasTopInset: CGFloat = 107
    private static let canvasEndSpace: CGFloat = 85
    private static let canvasPinnedHeight: CGFloat = 46
    /// FLAGGED LITERAL — activities-player §2 (C-133 §2): rail geometry.
    private static let railWidth: CGFloat = 23
    private static let railRightInset: CGFloat = 28
    private static let railHeightFraction: CGFloat = 0.81
    /// FLAGGED LITERAL — activities-player §2 (C-137 §2): the sheet's top edge, `topInset` + 13.
    private static let sheetBelowInset: CGFloat = 13
    /// FLAGGED LITERAL — activities-player §2: the pill's 16 wu inset and 30 above the safe bottom.
    private static let pinnedInset: CGFloat = 16
    private static let pinnedAboveSafeBottom: CGFloat = 30
    /// FLAGGED LITERAL — activities-player §2 (D70, OQ-C-138-001): inline gap 58 wu to the glyph,
    /// whose top is 10 pt inside C-138's 44 pt frame; stack pitch 24 wu.
    private static let inlineGap: CGFloat = 58
    private static let inlineGlyphInset: CGFloat = 10
    private static let inlineRowHeight: CGFloat = 44
    private static let inlinePitch: CGFloat = 24
    /// FLAGGED LITERAL — activities-player §2: fallback sizes 24 and 16, 16 wu apart.
    private static let fallbackTitleSize: CGFloat = 24
    private static let fallbackBodySize: CGFloat = 16
    private static let fallbackGap: CGFloat = 16
    /// GAP — activities-player §2: an object not yet measured counts one line per item at this
    /// multiple of its size (the editor's figure); the measurement replaces it.
    private static let lineHeightFactor: CGFloat = 1.25
}

// MARK: - Page ground and style, by lesson index (§5)

extension ActivitiesPlayerScreen.State {
    /// §5 Page ground and style: "The hosted poll and write views take the same values from the
    /// container through the page index". The stored ground of the `poll`, `write` or `youtube`
    /// page at a lesson index — the index `pollPage`, `writePage` and `youtubeSlot` are given;
    /// nil = none, as today.
    func ground(forPage index: Int) -> String? {
        guard let position = pagePosition(of: index, kinds: ["poll", "write", "youtube"]) else { return nil }
        return pageGrounds.indices.contains(position) ? pageGrounds[position] : nil
    }

    /// §5: the stored style of the `poll` or `write` page at a lesson index; nil = none.
    func style(forPage index: Int) -> ActivityPageStyle? {
        guard let position = pagePosition(of: index, kinds: ["poll", "write"]) else { return nil }
        return pageStyles.indices.contains(position) ? pageStyles[position] : nil
    }

    /// §5 YouTube tone: "On a `youtube` page the title and channel are toned by
    /// `ActivityPageStyle.tone(onGround:)`, which C-167 takes as `tone`". nil with no ground: as today.
    func youtubeTone(forPage index: Int) -> ActivityPageStyle.Tone? {
        guard let position = pagePosition(of: index, kinds: ["youtube"]) else { return nil }
        let ground = pageGrounds.indices.contains(position) ? pageGrounds[position] : nil
        return ground.map(ActivityPageStyle.tone(onGround:))
    }

    private func pagePosition(of index: Int, kinds: [String]) -> Int? {
        guard let position = pageIndexes.firstIndex(of: index),
              pageKinds.indices.contains(position), kinds.contains(pageKinds[position]) else { return nil }
        return position
    }
}

// MARK: - The page model, decoded from State

extension ActivitiesPlayerScreen {
    fileprivate enum Kind: String {
        case canvas, video, youtube, write, poll, end, fallback, bible

        var drawsCanvas: Bool { self == .canvas || self == .fallback || self == .bible }
    }

    fileprivate struct Video {
        var captionLines: [String]
        var presenterName: String
        var presenterImageURL: String
        var presenterInitials: String
        var reference: String
        var remainingTime: String
        var progress: Double
        var playing: Bool
        var buffering: Bool
    }

    fileprivate struct TextObject {
        var index: Int
        var text: String
        var font: CanvasTextObject.Font
        var weight: CanvasTextObject.Weight
        var size: CGFloat
        var color: Color
        var alignment: CanvasTextObject.Alignment
        var label: CanvasTextObject.Label
        var listStyle: CanvasTextObject.ListStyle
        var startNumber: Int
        var marks: [CanvasTextObject.Mark]
        var highlights: [CanvasTextObject.TextRange]
        var animation: CanvasTextObject.Animation
        var effect: CanvasTextObject.Effect
        var transform: CanvasTextObject.Transform
        var seedHeight: CGFloat
        var pageLaidOut: Bool
        var lineHeight: CGFloat?
        var verseNumbers: CanvasTextObject.VerseNumbers
        var inset: CGFloat?
        /// §61.1: the stored block role ("" = none) and a spacer directly before it.
        var role: String
        var spacerBefore: Bool
    }

    fileprivate struct Action {
        enum Kind: String { case addToPrayerList, write, openUrl, nextLesson }
        enum Placement: String { case inline, pinned }

        var id: String
        var kind: Kind
        var label: String
        var placement: Placement
        var value: String
    }

    fileprivate struct Page {
        /// The position in `pageIndexes`, and the lesson index.
        var position: Int
        var index: Int
        var kind: Kind
        var inner: Double
        /// §3 Tall pages, wu.
        var height: CGFloat
        /// The bottom of what the page lays out, wu; nil = its lowest object.
        var contentBottom: CGFloat?
        var background: ActivityCanvas<AnyView>.Background
        var verticalAnchor: ActivityCanvas<AnyView>.VerticalAnchor
        /// §59 (D20): the page's theme id and tier; nil = none.
        var themeId: String?
        var themeTier: TextTheme.Tier?
        /// activities-editor §64 (D20): the text page's placed drawings; empty = none.
        var lineArt: [LineArtLayer.Item]
        /// §60 (bible-themes): the Bible page's flow theme; nil = none.
        var flowTheme: FlowThemeStyle?
        /// §61.3: the stack centres in the theme's zone (`content.verticalAlignment` `center`).
        var zoneCentred: Bool
        /// §5 Page ground (D44): the `poll`, `write` or `youtube` page's stored ground; nil = none.
        var ground: String?
        var title: String
        var body: String
        var video: Video
        var objects: [TextObject]
        var actions: [Action]

        var inlineActions: [Action] { actions.filter { $0.placement == .inline } }
    }

    private static func value<T>(_ array: [T], _ index: Int, _ fallback: T) -> T {
        array.indices.contains(index) ? array[index] : fallback
    }

    /// 02 §9: an unknown kind is a `fallback` page; a `poll` is a `poll` page (deviation 14).
    private var pages: [Page] {
        state.pageIndexes.enumerated().map { position, index in
            let v = { (array: [String]) in Self.value(array, position, "") }
            return Page(
                position: position,
                index: index,
                kind: Kind(rawValue: v(state.pageKinds)) ?? .fallback,
                inner: Self.value(state.inner, position, 0),
                height: CGFloat(Self.value(state.pageHeights, position, Double(Self.referenceHeight))),
                contentBottom: Self.value(state.pageContentBottoms, position, nil),
                background: pageBackground(position),
                verticalAnchor: v(state.pageVerticalAnchors) == "top" ? .top : .center,
                themeId: v(state.pageThemeIds).isEmpty ? nil : v(state.pageThemeIds),
                themeTier: TextTheme.Tier(rawValue: v(state.pageThemeTiers)),
                // activities-editor §64 / §65.11: text and Bible pages.
                lineArt: [.canvas, .bible].contains(Kind(rawValue: v(state.pageKinds)))
                    ? Self.value(state.pageLineArt, position, []) : [],
                flowTheme: Self.value(state.pageFlowThemes, position, nil),
                zoneCentred: v(state.pageVerticalAlignments) == "center",
                // §5 Page ground: `poll`, `write` and `youtube` pages only.
                ground: [.poll, .write, .youtube].contains(Kind(rawValue: v(state.pageKinds)))
                    ? Self.value(state.pageGrounds, position, nil) : nil,
                title: v(state.pageTitles),
                body: v(state.pageBodies),
                video: Video(
                    captionLines: Self.value(state.pageCaptionLines, position, []),
                    presenterName: v(state.pagePresenterNames),
                    presenterImageURL: v(state.pagePresenterImageURLs),
                    presenterInitials: v(state.pagePresenterInitials),
                    reference: v(state.pageReferences),
                    remainingTime: v(state.pageRemainingTimes),
                    progress: Self.value(state.pageProgresses, position, 0),
                    playing: Self.value(state.pagePlaying, position, false),
                    buffering: Self.value(state.pageBuffering, position, false)
                ),
                objects: state.objectTexts.indices
                    .filter { Self.value(state.objectPages, $0, 0) == position }
                    .map(decodedObject),
                // 02 §9: an unknown action kind is not drawn.
                actions: state.actionIDs.indices
                    .filter { Self.value(state.actionPages, $0, 0) == position }
                    .compactMap(action)
            )
        }
    }

    private func pageBackground(_ position: Int) -> ActivityCanvas<AnyView>.Background {
        let image = URL(string: Self.value(state.pageImageURLs, position, "")).map {
            ActivityCanvas<AnyView>.Background.Image(
                imageURL: $0,
                focal: CGPoint(x: Self.value(state.pageImageFocalXs, position, 0.5),
                               y: Self.value(state.pageImageFocalYs, position, 0.5))
            )
        }
        let wash = Self.hexColor(Self.value(state.pageWashHexes, position, "")).map {
            ActivityCanvas<AnyView>.Background.Wash(color: $0, opacity: Self.value(state.pageWashOpacities, position, 0))
        }
        return .init(
            // The document always carries a colour (02 §5); a missing one is the 2.0 page ground.
            color: Self.hexColor(Self.value(state.pageColorHexes, position, "")) ?? Token.layoutBackground,
            gradient: Self.value(state.pageGradients, position, nil),
            image: image,
            wash: wash
        )
    }

    private func decodedObject(_ index: Int) -> TextObject {
        let size = CGFloat(Self.value(state.objectSizes, index, 24))
        let text = state.objectTexts[index]
        let lines = CGFloat(text.split(separator: "\n", omittingEmptySubsequences: false).count)
        let width = Self.value(state.objectWidths, index, 0)
        let measured = Self.value(state.objectHeights, index, 0)
        return TextObject(
            index: index,
            text: text,
            font: Self.font(Self.value(state.objectFonts, index, "sans")),
            weight: Self.weight(Self.value(state.objectWeights, index, "bold")),
            size: size,
            color: Self.hexColor(Self.value(state.objectColors, index, "")) ?? Token.textPrimary,
            alignment: Self.alignment(Self.value(state.objectAlignments, index, "center")),
            label: Self.label(Self.value(state.objectLabels, index, "none")),
            listStyle: Self.listStyle(Self.value(state.objectListStyles, index, "none")),
            startNumber: Self.value(state.objectStartNumbers, index, 1),
            marks: marks(for: index),
            highlights: state.highlightObjects.indices.filter { state.highlightObjects[$0] == index }.map {
                CanvasTextObject.TextRange(start: Self.value(state.highlightStarts, $0, 0),
                                           end: Self.value(state.highlightEnds, $0, 0))
            },
            animation: CanvasTextObject.Animation(
                kind: Self.animationKind(Self.value(state.objectAnimations, index, "none")),
                loop: Self.value(state.objectAnimationLoops, index, false)
            ),
            effect: Self.effect(Self.value(state.objectEffects, index, "none")),
            transform: CanvasTextObject.Transform(
                position: CGPoint(x: Self.value(state.objectXs, index, 220), y: Self.value(state.objectYs, index, 478)),
                scale: CGFloat(Self.value(state.objectScales, index, 1)),
                rotation: .degrees(Self.value(state.objectRotations, index, 0)),
                width: width > 0 ? CGFloat(width) : nil
            ),
            seedHeight: measured > 0 ? CGFloat(measured) : size * Self.lineHeightFactor * lines,
            pageLaidOut: Self.value(state.objectPageLaidOut, index, false),
            lineHeight: Self.value(state.objectLineHeights, index, nil),
            verseNumbers: Self.value(state.objectVerseNumbers, index, .inline),
            inset: Self.value(state.objectInsets, index, nil),
            role: Self.value(state.objectRoles, index, ""),
            spacerBefore: Self.value(state.objectSpacersBefore, index, false)
        )
    }

    private func marks(for index: Int) -> [CanvasTextObject.Mark] {
        state.markObjects.indices.filter { state.markObjects[$0] == index }.compactMap { mark in
            let start = Self.value(state.markStarts, mark, 0)
            let end = Self.value(state.markEnds, mark, 0)
            switch Self.value(state.markKinds, mark, "") {
            case "bold": return .init(start: start, end: end, kind: .bold)
            case "italic": return .init(start: start, end: end, kind: .italic)
            case "link": return .init(start: start, end: end, kind: .link(href: Self.value(state.markHrefs, mark, "")))
            default: return nil                                   // 02 §9: rendered without it
            }
        }
    }

    private func action(_ index: Int) -> Action? {
        guard let kind = Action.Kind(rawValue: Self.value(state.actionKinds, index, "")) else { return nil }
        return Action(
            id: state.actionIDs[index],
            kind: kind,
            label: Self.value(state.actionLabels, index, ""),
            placement: Action.Placement(rawValue: Self.value(state.actionPlacements, index, "")) ?? .inline,
            value: Self.value(state.actionValues, index, "")
        )
    }

    /// A page colour or wash is the document's data, decoded from its #rrggbb (data, not style).
    private static func hexColor(_ hex: String) -> Color? {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6, let rgb = UInt32(digits, radix: 16) else { return nil }
        return Color(red: Double((rgb >> 16) & 0xFF) / 255,
                     green: Double((rgb >> 8) & 0xFF) / 255,
                     blue: Double(rgb & 0xFF) / 255)
    }

    /// 02 §6: an unknown key falls back to `sans`.
    private static func font(_ key: String) -> CanvasTextObject.Font {
        switch key {
        case "display": return .display
        case "serif": return .serif
        case "mono": return .mono
        case "classic": return .classic
        default: return .sans
        }
    }

    private static func weight(_ key: String) -> CanvasTextObject.Weight {
        switch key {
        case "regular": return .regular
        case "medium": return .medium
        default: return .bold
        }
    }

    private static func alignment(_ key: String) -> CanvasTextObject.Alignment {
        switch key {
        case "left": return .left
        case "right": return .right
        default: return .center
        }
    }

    private static func label(_ key: String) -> CanvasTextObject.Label {
        switch key {
        case "solidDark": return .solidDark
        case "solidLight": return .solidLight
        default: return .none
        }
    }

    private static func listStyle(_ key: String) -> CanvasTextObject.ListStyle {
        switch key {
        case "bullet": return .bullet
        case "numbered": return .numbered
        case "bibleVerse": return .bibleVerse
        default: return .none
        }
    }

    /// 02 §9: an unknown animation or effect renders without it.
    private static func animationKind(_ key: String) -> CanvasTextObject.Animation.Kind {
        switch key {
        case "typewriter": return .typewriter
        case "pop": return .pop
        case "jump": return .jump
        default: return .none
        }
    }

    private static func effect(_ key: String) -> CanvasTextObject.Effect {
        switch key {
        case "sparkle": return .sparkle
        case "neon": return .neon
        case "shimmer": return .shimmer
        case "pixel": return .pixel
        default: return .none
        }
    }
}

// MARK: - Sample data (the previews' props, single-sourced for the #Preview blocks and the
// capture case). Copy is the frozen stills' (§1 deviation 1: the reference app's content stands in
// for a lesson's); colours are sampled from them; the envelope copy is 02 §2's.

extension ActivitiesPlayerScreen.State {
    /// The recorded lesson (01 §2): video, long article, scripture, share, prayer, video, article
    /// with a pinned action, end.
    private static let lessonPages = 8
    /// The recording's page ground, sampled from t12.5, t24.0 and t38.5.
    private static let teal = "#064648"
    private static let white = "#FFFFFF"

    private static let scripture = "Finally, brothers and sisters, whatever is true, whatever is noble, "
        + "whatever is right, whatever is pure, whatever is lovely, whatever is admirable—if anything is "
        + "excellent or praiseworthy—think about such things."
    private static let prayer = "God, sometimes it’s hard to focus my mind on good things. But I know You "
        + "are true, noble, right, pure, lovely, admirable, excellent, and praiseworthy—and I am grateful I "
        + "can focus my mind on You at all times. When I go through challenging situations, please remind "
        + "me of Your goodness. In Jesus’ name, Amen."
    private static let article = [
        "Do you ever think about what you think about? Or recognize that your thoughts have power? Or "
            + "consider how, over time, you’ll become what you think?",
        "Writing from a Roman prison to the believers in the Greek city of Philippi, the apostle Paul knew "
            + "firsthand the importance of battling hard things with true thoughts. He regularly dealt with "
            + "opposition, weakness, hardship, and persecution.",
        "But Paul also knew that Jesus-followers were called to a different way of thinking…",
        "“Finally, brothers and sisters, whatever is true, whatever is noble, whatever is right, whatever is "
            + "pure, whatever is lovely, whatever is admirable—anything is excellent or praiseworthy—think "
            + "about such things.”\nPhilippians 4:8 NIV",
        "Even in a broken world, God has created good things, and He’s empowered us to notice and to praise "
            + "Him for it.",
        "Focusing on what is good might look like reflecting on Jesus’ sacrifice for you. It could mean "
            + "remembering a time when you felt God protect, provide, or prepare you. Or it could look like "
            + "thanking God for the promises He’s kept, and the love He’s shown you.",
        "Following Paul’s advice isn’t about practicing positive thinking—it’s about fixing our thoughts on "
            + "God in order to cultivate the mind of Christ in our everyday lives.",
        "So today, think about what you think about. Search for a rhythm of gratefulness and worship. Thank "
            + "God for opportunities to shine light into a dark world. And look for what is good, pure, and "
            + "true wherever you go."
    ].joined(separator: "\n\n")

    private static let base = Self(
        pageCount: lessonPages, anchor: 0, drag: 0, activePage: 0, morphProgress: 0, thumbFraction: nil,
        railVisible: true, topAction: "share", topInset: 59, bottomInset: 34,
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

    /// One left-aligned object on page `page`, at centre (220, y), `width` wu wide.
    private mutating func addObject(page: Int, text: String, font: String, weight: String, size: Double,
                                    y: Double, width: Double, height: Double) {
        objectPages.append(page)
        objectTexts.append(text)
        objectFonts.append(font)
        objectColors.append(Self.white)
        objectWeights.append(weight)
        objectSizes.append(size)
        objectAlignments.append("left")
        objectXs.append(220)
        objectYs.append(y)
        objectWidths.append(width)
        objectHeights.append(height)
    }

    private mutating func addPage(index: Int, kind: String, color: String = teal) {
        pageIndexes.append(index)
        pageKinds.append(kind)
        inner.append(0)
        pageColorHexes.append(color)
    }

    /// t22.5 / t24.0: the scripture page — eyebrow, passage and reference.
    private mutating func addScripturePage(index: Int) {
        let page = pageIndexes.count
        addPage(index: index, kind: "canvas")
        addObject(page: page, text: "SCRIPTURE", font: "sans", weight: "bold", size: 11, y: 347, width: 360, height: 13.3)
        // 02 §3's own sample of this passage: serif 700 at 26.
        addObject(page: page, text: Self.scripture, font: "serif", weight: "bold", size: 26, y: 511, width: 360, height: 285.3)
        addObject(page: page, text: "Philippians 4:8 NIV", font: "sans", weight: "regular", size: 15, y: 679, width: 360, height: 18.3)
    }

    /// t38.5 (02 §11): the prayer page with its inline Add to Prayer List.
    private mutating func addPrayerPage(index: Int) {
        let page = pageIndexes.count
        addPage(index: index, kind: "canvas")
        addObject(page: page, text: "PRAYER", font: "sans", weight: "bold", size: 11, y: 183, width: 360, height: 13.3)
        addObject(page: page, text: Self.prayer, font: "sans", weight: "bold", size: 28, y: 445, width: 360, height: 474)
        actionPages.append(page)
        actionIDs.append("a1")
        actionKinds.append("addToPrayerList")
        actionLabels.append("Add to Prayer List")
        actionPlacements.append("inline")
        actionValues.append("A Prayer to Focus My Mind on God")
    }

    /// A write page (§2 Write page): the page alone — its content is the container's `writePage`.
    private mutating func addWritePage(index: Int) {
        addPage(index: index, kind: "write")
    }

    private mutating func rest(on index: Int, topAction: String = "share") {
        anchor = index
        activePage = index
        self.topAction = topAction
    }

    /// `canvas-short`: a canvas that fits, at rest — the safe band, a solid capsule, `share`.
    static let canvasShort: Self = {
        var s = base
        s.addScripturePage(index: 2)
        s.rest(on: 2)
        return s
    }()

    /// `inline-action`: as above, with the row under the last object.
    static let inlineAction: Self = {
        var s = base
        s.addPrayerPage(index: 4)
        s.rest(on: 4)
        return s
    }()

    /// `pinned-action` (t50.0 at rest, deviations 7–8): the article's heading and opening, and its
    /// pinned Start Plan; `menu`.
    static let pinnedAction: Self = {
        var s = base
        s.addPage(index: 6, kind: "canvas", color: "#0E0E0E")
        s.addObject(page: 0, text: "Transformation Starts with Your Thoughts", font: "serif", weight: "bold",
                    size: 22, y: 406, width: 392, height: 60.3)
        s.addObject(page: 0, text: "Have you ever noticed how much time you spend thinking? From the moment you "
                        + "wake up to the moment you fall asleep, your mind is always on. It replays conversations, "
                        + "plans your day, worries about what could go wrong, and imagines what could go right.\n\n"
                        + "Your thoughts are constant. And whether you realize it or not, they’re shaping "
                        + "everything about you.",
                    font: "serif", weight: "regular", size: 18, y: 578, width: 392, height: 236.7)
        s.actionPages = [0]
        s.actionIDs = ["a1"]
        s.actionKinds = ["nextLesson"]
        s.actionLabels = ["Start Plan"]
        s.actionPlacements = ["pinned"]
        s.actionValues = [""]
        s.rest(on: 6, topAction: "menu")
        return s
    }()

    /// `long-page-thumb` (t12.5 + t17.5): a long canvas scrolled mid-range, the thumb at
    /// `inner / maxInner`.
    static let longPageThumb: Self = {
        var s = base
        s.addPage(index: 1, kind: "canvas")
        s.addObject(page: 0, text: "Think About It", font: "sans", weight: "bold", size: 32, y: 277, width: 360, height: 39)
        s.addObject(page: 0, text: article, font: "sans", weight: "regular", size: 17, y: 773, width: 360, height: 881)
        s.inner = [96]
        s.thumbFraction = 0.5
        s.rest(on: 1)
        return s
    }()

    /// `bible-tall-mid-scroll` (§3 Tall pages): a `bible` page with John 3:1–36 laid out by the page
    /// and the citation under verse 36 — the editor's `bible-tall` content, page 3000 wu — scrolled
    /// to the middle: `inner` = `maxInner / 2` = (3000 − 956) / 2 on the 440 × 956 device; `menu`.
    static let bibleTallMidScroll: Self = {
        var s = base
        s.addPage(index: 2, kind: "bible", color: "#1B1F4A")
        s.pageHeights = [3000]
        s.inner = [1022]
        s.objectPages = [0, 0]
        s.objectTexts = [john3.joined(separator: "\n"), "John 3:1-36 KJV"]
        s.objectFonts = ["serif", "sans"]
        s.objectColors = [white, white]
        s.objectWeights = ["regular", "medium"]
        s.objectSizes = [18, 14]
        s.objectAlignments = ["left", "left"]
        s.objectListStyles = ["bibleVerse", "none"]
        s.objectStartNumbers = [1, 1]
        s.objectXs = [220, 220]
        s.objectYs = [1480, 2880]
        s.objectScales = [1, 1]
        s.objectRotations = [0, 0]
        s.objectWidths = [392, 392]
        s.objectHeights = [2720, 17.5]
        s.objectPageLaidOut = [true, true]
        // §3 Bible layout: gutter numbers at 1.4 leading, 32 wu inset (the scripture only).
        s.objectLineHeights = [1.4, nil]
        s.objectVerseNumbers = [.gutter, .inline]
        s.objectInsets = [32, nil]
        s.thumbFraction = 0.5
        s.rest(on: 2, topAction: "menu")
        return s
    }()

    /// §3 Tall pages: John 3:1–36 (KJV), one verse per line — the editor's `bible-tall` sample.
    private static let john3: [String] = [
        "There was a man of the Pharisees, named Nicodemus, a ruler of the Jews:",
        "The same came to Jesus by night, and said unto him, Rabbi, we know that thou art a teacher come from God: for no man can do these miracles that thou doest, except God be with him.",
        "Jesus answered and said unto him, Verily, verily, I say unto thee, Except a man be born again, he cannot see the kingdom of God.",
        "Nicodemus saith unto him, How can a man be born when he is old? can he enter the second time into his mother's womb, and be born?",
        "Jesus answered, Verily, verily, I say unto thee, Except a man be born of water and of the Spirit, he cannot enter into the kingdom of God.",
        "That which is born of the flesh is flesh; and that which is born of the Spirit is spirit.",
        "Marvel not that I said unto thee, Ye must be born again.",
        "The wind bloweth where it listeth, and thou hearest the sound thereof, but canst not tell whence it cometh, and whither it goeth: so is every one that is born of the Spirit.",
        "Nicodemus answered and said unto him, How can these things be?",
        "Jesus answered and said unto him, Art thou a master of Israel, and knowest not these things?",
        "Verily, verily, I say unto thee, We speak that we do know, and testify that we have seen; and ye receive not our witness.",
        "If I have told you earthly things, and ye believe not, how shall ye believe, if I tell you of heavenly things?",
        "And no man hath ascended up to heaven, but he that came down from heaven, even the Son of man which is in heaven.",
        "And as Moses lifted up the serpent in the wilderness, even so must the Son of man be lifted up:",
        "That whosoever believeth in him should not perish, but have eternal life.",
        "For God so loved the world, that he gave his only begotten Son, that whosoever believeth in him should not perish, but have everlasting life.",
        "For God sent not his Son into the world to condemn the world; but that the world through him might be saved.",
        "He that believeth on him is not condemned: but he that believeth not is condemned already, because he hath not believed in the name of the only begotten Son of God.",
        "And this is the condemnation, that light is come into the world, and men loved darkness rather than light, because their deeds were evil.",
        "For every one that doeth evil hateth the light, neither cometh to the light, lest his deeds should be reproved.",
        "But he that doeth truth cometh to the light, that his deeds may be made manifest, that they are wrought in God.",
        "After these things came Jesus and his disciples into the land of Judaea; and there he tarried with them, and baptized.",
        "And John also was baptizing in Aenon near to Salim, because there was much water there: and they came, and were baptized.",
        "For John was not yet cast into prison.",
        "Then there arose a question between some of John's disciples and the Jews about purifying.",
        "And they came unto John, and said unto him, Rabbi, he that was with thee beyond Jordan, to whom thou barest witness, behold, the same baptizeth, and all men come to him.",
        "John answered and said, A man can receive nothing, except it be given him from heaven.",
        "Ye yourselves bear me witness, that I said, I am not the Christ, but that I am sent before him.",
        "He that hath the bride is the bridegroom: but the friend of the bridegroom, which standeth and heareth him, rejoiceth greatly because of the bridegroom's voice: this my joy therefore is fulfilled.",
        "He must increase, but I must decrease.",
        "He that cometh from above is above all: he that is of the earth is earthly, and speaketh of the earth: he that cometh from heaven is above all.",
        "And what he hath seen and heard, that he testifieth; and no man receiveth his testimony.",
        "He that hath received his testimony hath set to his seal that God is true.",
        "For he whom God hath sent speaketh the words of God: for God giveth not the Spirit by measure unto him.",
        "The Father loveth the Son, and hath given all things into his hand.",
        "He that believeth on the Son hath everlasting life: and he that believeth not the Son shall not see life; but the wrath of God abideth on him."
    ]

    /// `mid-drag` (t24.0): the scripture page dragged 328 pt, 34 % of 956, onto the page below
    /// (deviation 10: a blank page, sampled from the still).
    static let midDrag: Self = {
        var s = base
        s.addScripturePage(index: 2)
        s.addPage(index: 3, kind: "canvas", color: "#211F22")
        s.rest(on: 2)
        s.drag = 328
        return s
    }()

    /// The recording's first page (t02.0): its cue, presenter, reference and time; position from the
    /// still's thumb (x 87 on the 52–381 track).
    private mutating func addVideoPage(playing: Bool) {
        addPage(index: 0, kind: "video", color: "")
        pageCaptionLines = [["You watch one, then another one,", "then another, and the next time"]]
        pagePresenterNames = ["Jackie Bledsoe"]
        pagePresenterImageURLs = ["http://localhost:5961/api/projects/makeready/images/luke-cage"]
        pagePresenterInitials = ["JB"]
        pageReferences = ["Philippians 4:8"]
        pageRemainingTimes = ["1:47"]
        pageProgresses = [0.106]
        pagePlaying = [playing]
        pageBuffering = [false]
        rest(on: 0, topAction: "menu")
    }

    /// `video-rail-hidden`: playing, the rail faded out.
    static let videoRailHidden: Self = {
        var s = base
        s.addVideoPage(playing: true)
        s.railVisible = false
        return s
    }()

    /// `video-paused`: the play glyph, the rail visible.
    static let videoPaused: Self = {
        var s = base
        s.addVideoPage(playing: false)
        return s
    }()

    /// `youtube`: the host's player in its slot; `menu`.
    static let youtube: Self = {
        var s = base
        s.addPage(index: 5, kind: "youtube", color: "")
        s.rest(on: 5, topAction: "menu")
        return s
    }()

    /// `write`: a `write` page with a stand-in for the container's view (§2 Write page), over its
    /// page colour; chrome and rail as on every page.
    static let write: Self = {
        var s = base
        s.addWritePage(index: 3)
        s.rest(on: 3)
        return s
    }()

    /// `end`: C-136 with the recorded lesson's title (04 §Source), the rail on the last slot.
    static let end: Self = {
        var s = base
        s.addPage(index: 7, kind: "end", color: "")
        s.pageTitles = ["Guided Scripture"]
        s.rest(on: 7, topAction: "none")
        return s
    }()

    /// `sheet-open` (t42.0): Add to Prayer List open over the prayer page.
    static let sheetOpen: Self = {
        var s = inlineAction
        s.sheetKind = "addToPrayerList"
        s.sheetTitle = "A Prayer to Focus My Mind on God"
        s.sheetBodyText = prayer
        return s
    }()

    /// `sheet-open-write`: the write sheet over the write page.
    static let sheetOpenWrite: Self = {
        var s = write
        s.sheetKind = "write"
        s.sheetPrompt = "Write your thoughts"
        return s
    }()

    /// `poll`: a `poll` page with a stand-in for the container's view (§2 Poll page), over its
    /// page colour; chrome and rail as on every page.
    static let poll: Self = {
        var s = base
        s.addPage(index: 4, kind: "poll", color: "#0E4A4D")
        s.rest(on: 4)
        return s
    }()

    /// `fallback`: an unknown kind — 02 §2's fallback copy over its page colour (02 §5).
    static let fallback: Self = {
        var s = base
        s.addPage(index: 4, kind: "unknown", color: "#0E4A4D")
        s.pageTitles = ["A new activity"]
        s.pageBodies = ["Update the app to see this."]
        s.rest(on: 4)
        return s
    }()

    /// `load-failed`: the container could not load the activity — header and close only.
    static let loadFailed: Self = {
        var s = base
        s.loadFailed = true
        return s
    }()
}

extension ActivitiesPlayerScreen {
    /// The `poll` preview's stand-in for the container-supplied `pollPage` view: C-163, read-only
    /// (no `onEdit`), as the container passes it — C-163's own `filled-one` sample.
    static var pollStandIn: some View {
        PollActivityScreen(state: .init(
            question: "Which passage spoke to you most this week?",
            description: "Think back over this week’s readings. Pick the one you keep coming back to.",
            choice: "one",
            answers: ["Genesis 1 — creation", "Psalm 23 — the shepherd", "John 1 — the Word", "Romans 8 — no condemnation"]
        ))
    }
}

extension ActivitiesPlayerScreen {
    /// The `write` preview's stand-in for the container-supplied `writePage` view: the d2m-built
    /// WriteActivityScreen, as `ActivityViewerContainer` passes it — its own `filled` sample.
    static var writeStandIn: some View {
        WriteActivityScreen(state: .init(
            title: "How has God been at work in your life this week?",
            description: "Write about one moment where you noticed Him. It doesn’t need to be long — a few honest sentences is enough."
        ))
    }
}

// MARK: - Previews (one per §3 state, in §3's order; the device canvas is the 440 × 956 recording)

#Preview("canvas-short") {
    ActivitiesPlayerScreen(state: .canvasShort)
        .frame(width: 440, height: 956)
}

#Preview("inline-action") {
    ActivitiesPlayerScreen(state: .inlineAction)
        .frame(width: 440, height: 956)
}

#Preview("pinned-action") {
    ActivitiesPlayerScreen(state: .pinnedAction)
        .frame(width: 440, height: 956)
}

#Preview("long-page-thumb") {
    ActivitiesPlayerScreen(state: .longPageThumb)
        .frame(width: 440, height: 956)
}

#Preview("mid-drag") {
    ActivitiesPlayerScreen(state: .midDrag)
        .frame(width: 440, height: 956)
}

#Preview("video-rail-hidden") {
    ActivitiesPlayerScreen(state: .videoRailHidden)
        .frame(width: 440, height: 956)
}

#Preview("video-paused") {
    ActivitiesPlayerScreen(state: .videoPaused)
        .frame(width: 440, height: 956)
}

#Preview("youtube") {
    ActivitiesPlayerScreen(state: .youtube)
        .frame(width: 440, height: 956)
}

#Preview("write") {
    ActivitiesPlayerScreen(state: .write, writePage: { _ in ActivitiesPlayerScreen.writeStandIn })
        .frame(width: 440, height: 956)
}

#Preview("poll") {
    ActivitiesPlayerScreen(state: .poll, pollPage: { _ in ActivitiesPlayerScreen.pollStandIn })
        .frame(width: 440, height: 956)
}

#Preview("end") {
    ActivitiesPlayerScreen(state: .end)
        .frame(width: 440, height: 956)
}

#Preview("sheet-open") {
    ActivitiesPlayerScreen(state: .sheetOpen)
        .frame(width: 440, height: 956)
}

#Preview("sheet-open-write") {
    ActivitiesPlayerScreen(state: .sheetOpenWrite, writePage: { _ in ActivitiesPlayerScreen.writeStandIn })
        .frame(width: 440, height: 956)
}

#Preview("fallback") {
    ActivitiesPlayerScreen(state: .fallback)
        .frame(width: 440, height: 956)
}

#Preview("load-failed") {
    ActivitiesPlayerScreen(state: .loadFailed)
        .frame(width: 440, height: 956)
}

#Preview("bible-tall-mid-scroll") {
    ActivitiesPlayerScreen(state: .bibleTallMidScroll)
        .frame(width: 440, height: 956)
}
