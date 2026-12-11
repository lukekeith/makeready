//
//  LessonPreviewScreen.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from screen lesson-preview in d2m (§2 layout, §3 states, §4 components).
//  §5 endpoints: none — the container supplies the inputs and handles the callbacks.
//  PREVIEW ONLY: referenced by no app screen, route, tab, flag or navigation case.
//

import SwiftUI

/// Lesson preview — a full-screen overlay for looking through one lesson's activity pages sideways
/// and the lessons around it up and down (§2, §3). The caller owns which lesson and which page
/// show (R-01); the screen holds only the live vertical drag and the slide in progress (R-02). The
/// sideways position is the scroll view's.
struct LessonPreviewScreen: View {

    /// One §3 state's inputs. The three page arrays are parallel, in lesson order; "" = none.
    struct State: Equatable {
        var title: String
        /// Drawn exactly as passed ("DAY 1").
        var dayLabel: String
        /// `Ui2ImageCache` URLs.
        var pageImages: [String]
        /// `GlyphName` raw values, drawn on a page with no picture.
        var pageGlyphs: [String]
        /// Activity titles for VoiceOver, never rendered.
        var pageLabels: [String]
        var pageIndex: Int = 0
        var hasPrevious: Bool = false
        var hasNext: Bool = false
    }

    /// The one direction a drag works in, set by its start and held until the finger lifts. Horizontal is the
    /// scroll view's.
    enum Axis {
        case horizontal, vertical
    }

    /// Capture-only, as `ActivitySortScreen.Pose` is (OQ-activity-sort-004): draws §3 `dragging`
    /// and `between two pages` with no gesture. The app never passes it.
    struct Pose: Equatable {
        var axis: Axis
        /// The finger's travel along `axis`: negative is left or up.
        var translation: CGFloat
    }

    /// §2: the text on an empty lesson's page.
    static let emptyLabel = "No activities yet"

    let state: State
    var onPage: (Int) -> Void = { _ in }
    var onPreviousLesson: () -> Void = {}
    var onNextLesson: () -> Void = {}
    var onClose: () -> Void = {}
    private let posed: Pose?

    /// The live drag; nil while no finger is down. Only a vertical one moves anything.
    @SwiftUI.State private var drag: Drag?
    /// Where the lesson sits during a slide to another lesson.
    @SwiftUI.State private var slideOffset: CGFloat = 0
    /// True from the release that changes lesson until the new one has settled.
    @SwiftUI.State private var sliding = false
    /// Counts lesson changes; each one starts the new lesson's slide in, on a carousel of its own.
    @SwiftUI.State private var arrivals = 0
    @SwiftUI.State private var height: CGFloat = 0
    /// Resets on a cancelled gesture too, which `onEnded` never reports.
    @GestureState private var touching = false

    init(
        state: State,
        onPage: @escaping (Int) -> Void = { _ in },
        onPreviousLesson: @escaping () -> Void = {},
        onNextLesson: @escaping () -> Void = {},
        onClose: @escaping () -> Void = {},
        posed: Pose? = nil
    ) {
        self.state = state
        self.onPage = onPage
        self.onPreviousLesson = onPreviousLesson
        self.onNextLesson = onNextLesson
        self.onClose = onClose
        self.posed = posed
    }

    // MARK: - §2 and §3 constants

    /// `GlyphSize.md`, the 24×24 §2 gives the X.
    private static let closeSize = GlyphSize.md.points
    // GAP — lesson-preview §2: the X's 44×44 tap area, no hit-target token (as C-021).
    private static let closeHitTarget: CGFloat = 44
    // FLAGGED LITERAL — lesson-preview §2: 79 from the X's bottom to the title row (Figma 166 − 87), no token.
    private static let closeToTitle: CGFloat = 79
    // GAP — lesson-preview §2: the title row is 20 tall, both texts' line height, no token.
    private static let titleRowHeight: CGFloat = 20
    // FLAGGED LITERAL — lesson-preview §2: SF Pro Regular 16/20, no type token (C-047's `large` title, D77).
    private static let titleStyle = DesignTextStyle(weight: .regular, size: 16, lineHeight: 20, tracking: 0)
    // FLAGGED LITERAL — lesson-preview §2: SF Pro Bold 12/20, tracking +1.2, no type token.
    private static let dayStyle = DesignTextStyle(weight: .bold, size: 12, lineHeight: 20, tracking: 1.2)
    // FLAGGED LITERAL — lesson-preview §2: pages are 220 wide (LS-D9), no token.
    nonisolated private static let pageWidth: CGFloat = 220
    // FLAGGED LITERAL — lesson-preview §2: C-079's intrinsic height at 220 wide, no token.
    private static let pageHeight: CGFloat = 478
    nonisolated private static let pageStep: CGFloat = pageWidth + Token.Space.step4
    // FLAGGED LITERAL — lesson-preview §2 (LP-D3): what a page loses one page step from the centre (100% → 40%), no token.
    nonisolated private static let pageFade: CGFloat = 0.6

    // FLAGGED LITERALS — lesson-preview §3: how far a drag travels before it counts, no tokens.
    nonisolated private static let axisTravel: CGFloat = 10
    nonisolated private static let lessonTravel: CGFloat = 80
    nonisolated private static let lessonPredicted: CGFloat = 160
    // FLAGGED LITERAL — lesson-preview §3: C-094's rubber-band damping, no token.
    private static let rubberBand: CGFloat = 0.55

    // MARK: - Pure helpers (§3)

    /// Nil until the drag has travelled 10 pt, then the axis with the larger part.
    nonisolated static func axis(for translation: CGSize) -> Axis? {
        guard hypot(translation.width, translation.height) >= axisTravel else { return nil }
        return abs(translation.width) > abs(translation.height) ? .horizontal : .vertical
    }

    /// LP-D3: 1 for a centred page, falling to 0.4 one page step away and beyond. `offset` is in
    /// points from the centre, either way.
    nonisolated static func pageOpacity(offset: CGFloat) -> CGFloat {
        1 - pageFade * min(1, abs(offset) / pageStep)
    }

    /// 1 for the next lesson (up), −1 for the previous (down), 0 to stay.
    nonisolated static func lessonStep(
        translation: CGFloat, predicted: CGFloat, hasPrevious: Bool, hasNext: Bool
    ) -> Int {
        // Forwards is up. A drag flicked back the way it came cancels itself out.
        let forwards = translation < -lessonTravel || predicted < -lessonPredicted
        let back = translation > lessonTravel || predicted > lessonPredicted
        if forwards == back { return 0 }
        if forwards { return hasNext ? 1 : 0 }
        return hasPrevious ? -1 : 0
    }

    // MARK: - Body (§2 top → bottom)

    var body: some View {
        ZStack(alignment: .top) {
            // §3: the title row and the pages move together as one lesson; the X stays still.
            lesson
                .padding(.top, Token.Space.step16 + Self.closeSize + Self.closeToTitle)
                // One layer, so the slide moves the title row and the carousel as a single lesson.
                .compositingGroup()
                .offset(y: lessonOffset)
            closeButton
                .padding(.top, Token.Space.step16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // Opaque, and under the safe areas too.
        .background(Token.layoutBackground)
        .contentShape(Rectangle())
        // Simultaneous, so the carousel's scroll view keeps its own touches; `axis(for:)` keeps the two apart.
        .simultaneousGesture(swipe)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        // A cancelled gesture settles back with no callback. After a normal release `drag` is
        // already nil.
        .onChange(of: touching) { _, isTouching in if !isTouching { cancelDrag() } }
        // Runs after the new lesson has been placed off screen, so it slides from there.
        .onChange(of: arrivals) { settleLesson() }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, onClose)
    }

    private var closeButton: some View {
        SwiftUI.Button(action: onClose) {
            Glyph(.closeLargeCarbon)
                .contentShape(Rectangle().inset(by: -(Self.closeHitTarget - Self.closeSize) / 2))
        }
        .buttonStyle(.plain)                       // pressed is the system highlight, as on C-021
        .accessibilityLabel("Close")
        .accessibilityAddTraits(.isButton)
        .ui2Element("Close")
    }

    private var lesson: some View {
        VStack(spacing: Token.Space.step16) {
            titleRow
            carousel
        }
    }

    private var titleRow: some View {
        HStack(spacing: Token.Space.step16) {
            Text(state.title)
                .designTextStyle(Self.titleStyle)
                .foregroundStyle(Token.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .ui2Element("Title")
            Text(state.dayLabel)
                .designTextStyle(Self.dayStyle)
                .foregroundStyle(Token.accent)
                .fixedSize()
                .ui2Element("Day label")
        }
        .frame(height: Self.titleRowHeight)
        .padding(.horizontal, Token.Space.pageMargin)
    }

    // MARK: - Carousel

    private var carousel: some View {
        Group {
            if isEmptyLesson {
                emptyPage
            } else {
                GeometryReader { proxy in pages(in: proxy.size.width) }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.pageHeight)
        // One element for the current page: it keeps VoiceOver's focus as the page changes, and
        // the neighbours are never reachable.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isEmptyLesson ? Self.emptyLabel : text(state.pageLabels, at: currentPage))
        .accessibilityValue(isEmptyLesson ? "" : "page \(currentPage + 1) of \(state.pageImages.count)")
        .accessibilityScrollAction { edge in
            switch edge {
            case .leading: changePage(to: currentPage - 1)
            case .trailing: changePage(to: currentPage + 1)
            default: break
            }
        }
        .accessibilityActions {
            if state.hasPrevious {
                SwiftUI.Button("Previous lesson") { slideLesson(by: -1) }
            }
            if state.hasNext {
                SwiftUI.Button("Next lesson") { slideLesson(by: 1) }
            }
        }
    }

    /// LP-D2: the system's scroll, momentum and bounce, always settling with a page centred. The side
    /// margins are half the spare width, so the first and the last page centre too.
    private func pages(in width: CGFloat) -> some View {
        ScrollViewReader { proxy in
            // Not `HorizontalRail`: it halts a glide at touch-down, so a touch that lifts without dragging
            // would leave the carousel between two pages. There is no vertical scroll view here to yield to.
            // swiftlint:disable:next raw_horizontal_scrollview
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: Token.Space.step4) {
                    ForEach(state.pageImages.indices, id: \.self) { index in
                        page(at: index)
                    }
                }
                .scrollTargetLayout()
                .offset(x: posedTravel(along: .horizontal))
            }
            .contentMargins(.horizontal, max(width - Self.pageWidth, 0) / 2, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned(limitBehavior: .never))
            // Opens on the caller's page from the first layout; `scrollPosition` alone gets there a pass later.
            .defaultScrollAnchor(openingAnchor, for: .initialOffset)
            .scrollPosition(id: centredPage, anchor: .center)
            // The scroll view has its own pan, which would follow a diagonal drag along with the lesson.
            .scrollDisabled(sliding || movingLesson)
            // Disabling cancels that pan wherever it had got to, and a cancelled pan need not settle on a page.
            .onChange(of: movingLesson) { _, isMoving in
                guard isMoving else { return }
                withAnimation(Token.Motion.swipeSettle) { proxy.scrollTo(currentPage, anchor: .center) }
            }
            // A new lesson gets a new scroll view: it starts at its own page, and a glide still running
            // on the old one ends with it.
            .id(arrivals)
        }
    }

    /// Page n of the scrollable run from the first page (0) to the last (1).
    private var openingAnchor: UnitPoint {
        UnitPoint(x: CGFloat(currentPage) / CGFloat(max(state.pageImages.count - 1, 1)), y: 0)
    }

    /// The scroll position, both ways: the caller's page scrolls the carousel, and the page that
    /// reaches the centre is reported once, unless a lesson is sliding.
    private var centredPage: Binding<Int?> {
        Binding(
            get: { currentPage },
            set: { page in
                guard !sliding, let page, page != currentPage else { return }
                onPage(page)
            }
        )
    }

    private func page(at index: Int) -> some View {
        ActivityScreenshot(image: image(at: index), glyph: GlyphName(rawValue: text(state.pageGlyphs, at: index)))
            .frame(width: Self.pageWidth)
            .ui2Element(Self.partName("C-079 ActivityScreenshot", ordinal: index + 1))
            // LP-D3: read from where the page is on every frame, so it brightens as it slides in.
            .visualEffect { page, proxy in
                let visible = proxy.bounds(of: .scrollView(axis: .horizontal))
                return page.opacity(Self.pageOpacity(offset: visible.map { proxy.size.width / 2 - $0.midX } ?? 0))
            }
    }

    private var emptyPage: some View {
        ActivityScreenshot(image: nil)
            .frame(width: Self.pageWidth)
            .ui2Element("C-079 ActivityScreenshot")
            .overlay {
                Text(Self.emptyLabel)
                    .designTextStyle(Token.TypeStyle.bodySm)
                    .foregroundStyle(Token.textSecondary)
                    .ui2Element("Empty label")
            }
    }

    // MARK: - Offsets

    /// How far the whole lesson sits from rest: a slide in progress, or the finger's travel,
    /// resisted where there is no lesson that way.
    private var lessonOffset: CGFloat {
        let upDown = verticalTravel
        let free = upDown < 0 ? state.hasNext : state.hasPrevious
        return slideOffset + (free ? upDown : Self.resisted(upDown, over: height))
    }

    /// True while a drag moves the lesson up or down.
    private var movingLesson: Bool {
        (posed?.axis ?? drag?.axis) == .vertical
    }

    private var verticalTravel: CGFloat {
        if posed != nil { return posedTravel(along: .vertical) }
        guard let drag, drag.axis == .vertical else { return 0 }
        return drag.translation
    }

    private func posedTravel(along axis: Axis) -> CGFloat {
        guard let posed, posed.axis == axis else { return 0 }
        return posed.translation
    }

    /// C-094's rubber band: follows the finger with growing resistance, never past `length`.
    private static func resisted(_ travel: CGFloat, over length: CGFloat) -> CGFloat {
        guard length > 0 else { return 0 }
        let damped = (1 - 1 / (abs(travel) * rubberBand / length + 1)) * length
        return travel < 0 ? -damped : damped
    }

    // MARK: - Drag

    private var swipe: some Gesture {
        // transition-review C1 exception, recorded: the drag is `@State` (`drag`), not `@GestureState`, because the axis
        // lock and the ignored drag need state that outlives one change. The hazard C1 guards against is covered: a
        // cancelled drag clears through `touching` (`@GestureState`), and the gesture sits on the still container, so
        // the local coordinate space does not move under the finger.
        // pan-ok: the vertical lesson drag on a full-screen overlay; a sideways start is left to the carousel's scroll view
        DragGesture(minimumDistance: Self.axisTravel)
            .updating($touching) { _, touching, _ in touching = true }
            .onChanged(follow)
            .onEnded(release)
    }

    private func follow(_ value: DragGesture.Value) {
        // A drag that starts while a lesson is sliding is ignored to its end.
        var next = drag ?? Drag(ignored: sliding)
        guard !next.ignored else {
            drag = next
            return
        }
        next.axis = next.axis ?? Self.axis(for: value.translation)
        // A sideways drag is the scroll view's; its axis is held so it never turns into a lesson step.
        if next.axis == .vertical { next.translation = value.translation.height }
        drag = next
    }

    private func release(_ value: DragGesture.Value) {
        guard let released = drag, !released.ignored, released.axis == .vertical else {
            drag = nil
            return
        }
        let step = Self.lessonStep(
            translation: value.translation.height,
            predicted: value.predictedEndTranslation.height,
            hasPrevious: state.hasPrevious,
            hasNext: state.hasNext
        )
        if step == 0 { cancelDrag() } else { slideLesson(by: step) }
    }

    private func cancelDrag() {
        guard let cancelled = drag else { return }
        guard cancelled.axis == .vertical else {
            drag = nil
            return
        }
        withAnimation(Token.Motion.swipeSettle) { drag = nil }
    }

    /// VoiceOver's one-page scroll: the caller's new page scrolls the carousel.
    private func changePage(to target: Int) {
        guard !sliding, state.pageImages.indices.contains(target), target != currentPage else { return }
        withAnimation(Token.Motion.swipeSettle) { onPage(target) }
    }

    /// The old lesson leaves in the finger's direction, then the new one comes in from the other side.
    private func slideLesson(by step: Int) {
        guard !sliding else { return }
        sliding = true
        withAnimation(Token.Motion.swipeSettle) {
            drag = nil
            slideOffset = -CGFloat(step) * height
        } completion: {
            var swap = Transaction()
            swap.disablesAnimations = true
            withTransaction(swap) {
                if step > 0 { onNextLesson() } else { onPreviousLesson() }
                slideOffset = CGFloat(step) * height
                arrivals += 1
            }
        }
    }

    private func settleLesson() {
        withAnimation(Token.Motion.swipeSettle) {
            slideOffset = 0
        } completion: {
            sliding = false
        }
    }

    // MARK: - Pages

    private var isEmptyLesson: Bool { state.pageImages.isEmpty }

    private var currentPage: Int {
        min(max(state.pageIndex, 0), max(state.pageImages.count - 1, 0))
    }

    /// The caller's resolved image, read from the module's cache; the screen loads nothing (R-19).
    private func image(at index: Int) -> Image? {
        guard let url = URL(string: text(state.pageImages, at: index)),
              let image = Ui2ImageCache.shared.image(for: url) else { return nil }
        return Image(uiImage: image)
    }

    private func text(_ values: [String], at index: Int) -> String {
        values.indices.contains(index) ? values[index] : ""
    }

    /// `"C-### <Name>"`, with `" N"` from the second instance on.
    private static func partName(_ base: String, ordinal: Int) -> String {
        ordinal <= 1 ? base : "\(base) \(ordinal)"
    }

    /// One live drag. `axis` is nil until it has travelled far enough to have one.
    private struct Drag {
        let ignored: Bool
        var axis: Axis?
        var translation: CGFloat = 0
    }
}

// MARK: - Sample states (the preview props, written as Swift)

extension LessonPreviewScreen.State {
    /// §3 1 middle page — the Figma frame's title and day, a page on each side.
    static let middlePage = Self(
        title: "Name of the lesson",
        dayLabel: "DAY 1",
        pageImages: [
            "http://localhost:5961/api/projects/makeready/images/proverbs-peace-over-plenty",
            "http://localhost:5961/api/projects/makeready/images/proverbs-iron-sharpens-iron",
            "http://localhost:5961/api/projects/makeready/images/proverbs-gentle-answer"
        ],
        pageGlyphs: ["", "", ""],
        pageLabels: [
            "Bible verse: Proverbs 17:1", "Bible verse: Proverbs 27:17", "Bible verse: Proverbs 15:1"
        ],
        pageIndex: 1,
        hasNext: true
    )

    /// §3 2 first page — with a title long enough to truncate.
    static let firstPage: Self = {
        var state = Self.middlePage
        state.title = "Iron sharpens iron: friendship, mentoring and accountability"
        state.pageIndex = 0
        return state
    }()

    /// §3 3 last page.
    static let lastPage: Self = {
        var state = Self.middlePage
        state.pageIndex = 2
        return state
    }()

    /// §3 4 page without a picture — a glyph on the first two, neither on the third.
    static let withoutPictures: Self = {
        var state = Self.middlePage
        state.pageImages = ["", "", ""]
        state.pageGlyphs = ["text-content", "poll", ""]
        state.pageLabels = ["Text: Welcome", "Poll: Who sharpens you?", "Text: Untitled"]
        return state
    }()

    /// §3 5 empty lesson.
    static let emptyLesson = Self(
        title: "Name of the lesson",
        dayLabel: "DAY 1",
        pageImages: [],
        pageGlyphs: [],
        pageLabels: [],
        hasNext: true
    )
}

#Preview("middle page") {
    LessonPreviewScreen(state: .middlePage)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("first page") {
    LessonPreviewScreen(state: .firstPage)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("last page") {
    LessonPreviewScreen(state: .lastPage)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("page without a picture") {
    LessonPreviewScreen(state: .withoutPictures)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("empty lesson") {
    LessonPreviewScreen(state: .emptyLesson)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("dragging") {
    LessonPreviewScreen(state: .middlePage, posed: .init(axis: .horizontal, translation: -112))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("between two pages") {
    LessonPreviewScreen(state: .middlePage, posed: .init(axis: .horizontal, translation: -56))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("at rest") {
    LessonPreviewScreen(state: .middlePage)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}
