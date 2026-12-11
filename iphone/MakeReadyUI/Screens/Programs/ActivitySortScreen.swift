//
//  ActivitySortScreen.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from screen activity-sort in d2m (§2 layout, §3 states, §4 components).
//  §5 endpoints, cited only — this view calls none: PATCH /api/lesson-versions/:id/activities/order
//  PREVIEW ONLY: referenced by no app screen, route, tab, flag or navigation case.
//

import SwiftUI
import UIKit

/// Activity sort — a lesson's activity previews in a grid; long-press one and drag it to a new
/// place (§2, §3). A pushed page: C-040 pinned over a grid of C-079s. The caller owns the order
/// (R-01); the screen holds only the live drag (R-02) and reports each drop through `onMove`.
struct ActivitySortScreen: View {

    /// One §3 state's inputs (D15). The four arrays are parallel, in display order; "" = none.
    struct State: Equatable {
        /// Each item's identity: a new image for the same id swaps in place.
        var itemIDs: [String]
        /// `Ui2ImageCache` URLs.
        var itemImages: [String]
        /// `GlyphName` raw values, drawn on an item with no picture.
        var itemGlyphs: [String]
        /// VoiceOver labels, never rendered.
        var itemLabels: [String]
        /// §3 4: C-040 draws its spinner in place of Save.
        var saving: Bool = false
        /// False mutes Save and stops its taps.
        var saveEnabled: Bool = false
        /// §3 3: false lifts nothing; scrolling still works and nothing is dimmed.
        var dragEnabled: Bool = true
        /// lesson-sort D16: the page title. The default keeps Sort activities as it was.
        var title: String = "Sort activities"
        /// lesson-sort D3: line 2 under each item (its title), one per item. [] = none.
        var itemCaptions: [String] = []
        /// lesson-sort D3: line 1 under each place ("Day n"), one per place. Non-empty turns the
        /// captions on, and every cell gains `captionHeight`. [] = none.
        var slotCaptions: [String] = []
    }

    /// Capture-only (OQ-activity-sort-004): draws §3 `lifted` with no gesture. The app never
    /// passes it, as with C-142's pose inputs.
    struct Pose: Equatable {
        /// The lifted item's index.
        var liftedIndex: Int
        /// The slot it hovers, as an index in the list after the move.
        var hoverSlot: Int
    }

    let state: State
    var onMove: (Int, Int) -> Void = { _, _ in }   // a drop: index before, index in the list after
    var onBack: () -> Void = {}                    // C-040 back → pop to study-program-home
    var onSave: () -> Void = {}                    // C-040 Save → the container saves, then pops
    /// lesson-sort D6/D16: a tap on a cell, by index. nil (the default) = no tap, no button trait.
    var onTap: ((Int) -> Void)?
    let posed: Pose?

    /// The live drag; nil at rest. Ephemeral (R-02).
    @SwiftUI.State private var drag: Drag?
    /// The preview still sliding into its slot after a release; it stays above its neighbours.
    @SwiftUI.State private var settlingID: String?
    /// Counts lifts: one light haptic each (D7).
    @SwiftUI.State private var liftCount = 0
    @SwiftUI.State private var scrollPosition = ScrollPosition(y: 0)
    /// Where the grid is scrolled to. A box, so plain scrolling never re-renders the screen.
    @SwiftUI.State private var scrollOffset = ScrollOffsetBox()

    init(
        state: State,
        onMove: @escaping (Int, Int) -> Void = { _, _ in },
        onBack: @escaping () -> Void = {},
        onSave: @escaping () -> Void = {},
        onTap: ((Int) -> Void)? = nil,
        posed: Pose? = nil
    ) {
        self.state = state
        self.onMove = onMove
        self.onBack = onBack
        self.onSave = onSave
        self.onTap = onTap
        self.posed = posed
    }

    // MARK: - §2 constants

    private static let saveLabel = "Save"
    private static let gridSpace = "activity-sort-grid"

    // Owner 2026-12-11 (supersedes the fixed 112-wide cell, D5): always three columns, each cell as wide as
    // the screen allows between the page margins, `space-step-4` gaps unchanged.
    nonisolated static let columnCount = 3
    /// One cell's width for a grid `width` wide: the room between the margins, less the two gaps, in thirds.
    nonisolated static func cellWidth(width: CGFloat) -> CGFloat {
        let room = width - Token.Space.pageMargin * 2 - Token.Space.step4 * CGFloat(columnCount - 1)
        return max(1, room / CGFloat(columnCount))
    }
    /// §2: C-079's intrinsic height, `width × 956 / 440`.
    nonisolated static func cellHeight(width: CGFloat) -> CGFloat { cellWidth(width: width) * 956 / 440 }
    nonisolated static func columnPitch(width: CGFloat) -> CGFloat { cellWidth(width: width) + Token.Space.step4 }
    // FLAGGED LITERAL — lesson-sort D3: the caption's two line boxes (Token.TypeStyle.caption
    // 14, stepTitle 18) under an 8 gap; no tokens for the boxes.
    nonisolated private static let captionGap: CGFloat = Token.Space.step8
    nonisolated private static let dayLineBox: CGFloat = 14
    nonisolated private static let titleLineBox: CGFloat = 18
    /// Empty space under the title, wider than `captionGap`, so a caption reads with its own picture and not the next row's.
    nonisolated private static let captionBottomGap: CGFloat = Token.Space.step16
    /// The height one cell gains with captions, its gap under the picture and its bottom gap included.
    nonisolated static let captionHeight: CGFloat = captionGap + dayLineBox + titleLineBox + captionBottomGap

    /// Row top to the next row's top.
    nonisolated static func rowPitch(width: CGFloat, hasCaptions: Bool) -> CGFloat {
        cellHeight(width: width) + Token.Space.step4 + (hasCaptions ? captionHeight : 0)
    }
    // FLAGGED LITERAL — activity-sort §2: the lifted preview's scale (OQ-activity-sort-003), no token.
    private static let liftedScale: CGFloat = 1.05
    // FLAGGED LITERAL — activity-sort §3: auto-scroll zone and top speed (D8), no tokens.
    nonisolated private static let autoScrollZone: CGFloat = 64
    nonisolated private static let autoScrollMaxSpeed: CGFloat = 600

    // MARK: - Pure helpers (§3)

    /// Previews per row: always three (owner 2026-12-11); the cells take the width instead.
    nonisolated static func columns(width: CGFloat) -> Int { columnCount }

    /// The slot holding `point`, measured from the first cell's top-left in scrolled content. The
    /// column is clamped to the row and the index to the first and last item.
    nonisolated static func slot(at point: CGPoint, count: Int, columns: Int, width: CGFloat, hasCaptions: Bool = false) -> Int {
        guard count > 0 else { return 0 }
        let perRow = max(1, columns)
        let column = min(max(Int((point.x / columnPitch(width: width)).rounded(.down)), 0), perRow - 1)
        let row = max(Int((point.y / rowPitch(width: width, hasCaptions: hasCaptions)).rounded(.down)), 0)
        return min(row * perRow + column, count - 1)
    }

    /// Points per second, negative upwards: 0 until the finger is within 64 pt of an edge of the
    /// visible grid, rising linearly to 600 at the edge and beyond it.
    nonisolated static func autoScrollSpeed(fingerY: CGFloat, height: CGFloat) -> CGFloat {
        let toTop = fingerY
        let toBottom = height - fingerY
        let nearest = min(toTop, toBottom)
        guard nearest < autoScrollZone else { return 0 }
        let speed = min((autoScrollZone - nearest) / autoScrollZone, 1) * autoScrollMaxSpeed
        return toTop < toBottom ? -speed : speed
    }

    // MARK: - Body (§2 top → bottom)

    var body: some View {
        // §2: the header is pinned; the grid below it is the screen's one scroll region
        // (deviation 3). The status bar is the harness's.
        VStack(spacing: 0) {
            pageHeader
            // §3: with no items only the header is drawn.
            if state.itemIDs.isEmpty {
                Spacer(minLength: 0)
            } else {
                GeometryReader { proxy in
                    grid(Metrics(size: proxy.size, count: state.itemIDs.count, hasCaptions: !state.slotCaptions.isEmpty))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Token.layoutBackground)
        .sensoryFeedback(.impact(weight: .light), trigger: liftCount)
        // §3: turning drags off, or a changed list, puts a held preview back with no `onMove`.
        .onChange(of: state.dragEnabled) { _, enabled in if !enabled { cancelDrag() } }
        .onChange(of: state.itemIDs) { cancelDrag() }
    }

    private var pageHeader: some View {
        PageHeader(
            style: .backAndLink,
            title: state.title,
            showTitle: true,
            leadingGlyph: .back,
            rightButtons: [],
            trailingLabel: Self.saveLabel,
            trailingEnabled: state.saveEnabled,
            trailingLoading: state.saving,
            onLeading: onBack,
            onDone: onSave
        )
        .ui2Element("C-040 PageHeader")
    }

    // MARK: - Grid

    private func grid(_ metrics: Metrics) -> some View {
        ScrollView(.vertical) {
            // Every preview is placed by hand, not by a grid: the same view moves between slots,
            // so a drag keeps its gesture and the neighbours can slide.
            ZStack(alignment: .topLeading) {
                ForEach(Array(state.itemIDs.enumerated()), id: \.element) { index, id in
                    preview(index: index, id: id, metrics: metrics)
                }
            }
            .frame(width: metrics.size.width, height: metrics.contentHeight, alignment: .topLeading)
        }
        .scrollPosition($scrollPosition)
        .scrollDisabled(drag != nil)               // only auto-scroll moves the grid during a drag
        .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y + $0.contentInsets.top },
                                action: { _, offset in scrollOffset.value = offset })
        .coordinateSpace(.named(Self.gridSpace))
        .background { autoScrollClock(metrics) }
    }

    /// One C-079 in the slot it currently shows in, or under the finger while held.
    private func preview(index: Int, id: String, metrics: Metrics) -> some View {
        let slot = displaySlot(of: index)
        let isLifted = liftedMove?.from == index
        let heldOrigin = drag.flatMap { $0.id == id ? $0.origin : nil }
        let origin = heldOrigin ?? metrics.origin(ofSlot: slot)
        return cell(index: index, slot: slot, metrics: metrics)
            .frame(width: metrics.cellWidth)
            .contentShape(Rectangle())
            .gesture(LongPressDrag(
                isEnabled: state.dragEnabled && posed == nil,
                space: Self.gridSpace,
                onBegan: { lift(index: index, id: id, finger: $0, metrics: metrics) },
                onChanged: { moveFinger(to: $0, metrics: metrics) },
                onEnded: drop,
                onCancelled: cancelDrag
            ))
            // D21: one element reading its label and position, with the move actions.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text(state.itemLabels, at: index))
            .accessibilityValue("position \(index + 1) of \(metrics.count)")
            .modifier(TapModifier(onTap: onTap.map { _ in { tap(index) } }))
            .accessibilityActions {
                if state.dragEnabled, index > 0 {
                    SwiftUI.Button("Move earlier") { move(from: index, to: index - 1) }
                }
                if state.dragEnabled, index < metrics.count - 1 {
                    SwiftUI.Button("Move later") { move(from: index, to: index + 1) }
                }
            }
            .ui2Element(Self.partName("C-079 ActivityScreenshot", ordinal: index + 1))
            // One layer, so the shadow falls on the cell and not on each caption line (captions only).
            .modifier(CompositedWhen(metrics.hasCaptions))
            .scaleEffect(isLifted ? Self.liftedScale : 1)
            .designShadow(isLifted ? Token.Elevation.liftedRow : Self.noShadow)
            .offset(x: origin.x, y: origin.y)
            // The neighbours slide as the gap moves; the held preview tracks the finger exactly.
            .animation(heldOrigin == nil ? Token.Motion.sheetSnap : nil, value: slot)
            .zIndex(isLifted || settlingID == id ? 1 : 0)
    }

    /// The picture, with its two caption lines under it when the captions are on. Line 1 is the
    /// place the cell shows in (it renumbers while a card is held); line 2 is the item's own.
    @ViewBuilder
    private func cell(index: Int, slot: Int, metrics: Metrics) -> some View {
        let picture = ActivityScreenshot(image: image(at: index), glyph: glyph(at: index))
        if metrics.hasCaptions {
            VStack(alignment: .leading, spacing: 0) {
                picture
                VStack(alignment: .leading, spacing: 0) {
                    captionLine(text(state.slotCaptions, at: slot), style: Token.TypeStyle.caption,
                                color: Token.textSecondary, box: Self.dayLineBox, width: metrics.cellWidth)
                    captionLine(text(state.itemCaptions, at: index), style: Token.TypeStyle.stepTitle,
                                color: Token.textPrimary, box: Self.titleLineBox, width: metrics.cellWidth)
                }
                .padding(.top, Self.captionGap)
            }
        } else {
            picture
        }
    }

    /// One caption line: leading, one line, tail ellipsis; blank keeps its box.
    private func captionLine(_ value: String, style: DesignTextStyle, color: Color, box: CGFloat, width: CGFloat) -> some View {
        Text(value)
            .designTextStyle(style)
            .foregroundColor(color)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(width: width, height: box, alignment: .leading)
    }

    /// A tap on a cell. Not while a card is held and not while saving. A hold is never also a
    /// tap by construction: the tap is a UIKit recognizer beside the long-press one, and UIKit
    /// lets only one of two recognizers on a view recognize (no simultaneous recognition).
    private func tap(_ index: Int) {
        guard let onTap, !state.saving, drag == nil, posed == nil else { return }
        onTap(index)
    }

    /// The lifted row's shadow, fully transparent: the view tree is the same lifted or not.
    private static var noShadow: DesignShadow {
        let lifted = Token.Elevation.liftedRow
        return DesignShadow(color: .clear, x: lifted.x, y: lifted.y, blur: lifted.blur)
    }

    /// Ticks once a frame while the finger is held near an edge; paused otherwise.
    private func autoScrollClock(_ metrics: Metrics) -> some View {
        let speed = drag.map { Self.autoScrollSpeed(fingerY: $0.finger.y, height: metrics.size.height) } ?? 0
        return TimelineView(.animation(paused: speed == 0)) { context in
            Color.clear.onChange(of: context.date) { last, now in
                autoScroll(by: speed, elapsed: now.timeIntervalSince(last), metrics: metrics)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: - Drag

    /// The lifted item's move: the live drag, or the capture pose.
    private var liftedMove: (from: Int, to: Int)? {
        if let posed { return (posed.liftedIndex, posed.hoverSlot) }
        return drag.map { ($0.from, $0.to) }
    }

    /// Where an item shows while another hovers: the items between the two slots shift by one.
    private func displaySlot(of index: Int) -> Int {
        guard let (from, to) = liftedMove else { return index }
        if index == from { return to }
        if index > from, index <= to { return index - 1 }
        if index < from, index >= to { return index + 1 }
        return index
    }

    private func lift(index: Int, id: String, finger: CGPoint, metrics: Metrics) {
        guard state.dragEnabled, drag == nil else { return }
        let origin = metrics.origin(ofSlot: index)
        let scroll = scrollOffset.value
        let grab = CGSize(width: finger.x - origin.x, height: finger.y + scroll - origin.y)
        withAnimation(Token.Motion.sheetSnap) {
            drag = Drag(id: id, from: index, to: index, finger: finger, grab: grab, scroll: scroll)
        }
        liftCount += 1
    }

    private func moveFinger(to finger: CGPoint, metrics: Metrics) {
        guard var next = drag else { return }
        next.finger = finger
        next.to = metrics.slot(under: next)
        drag = next
    }

    /// D8: scrolls the grid one frame. The held preview stays under the finger and the gap follows.
    private func autoScroll(by speed: CGFloat, elapsed: TimeInterval, metrics: Metrics) {
        guard var next = drag, speed != 0 else { return }
        // The clock's first tick after a pause spans the whole pause: cap it at two 60 Hz frames.
        let step = speed * CGFloat(min(max(elapsed, 0), 1.0 / 30))
        let scroll = min(max(next.scroll + step, 0), metrics.maxScroll)
        guard scroll != next.scroll else { return }
        next.scroll = scroll
        next.to = metrics.slot(under: next)
        drag = next
        scrollPosition.scrollTo(y: scroll)
    }

    /// Release: the preview slides into the gap, and `onMove` fires once if it changed place.
    private func drop() {
        guard let dropped = drag else { return }
        settle(dropped) {
            if dropped.to != dropped.from { onMove(dropped.from, dropped.to) }
        }
    }

    /// Cancelled, drags turned off, or the list changed: back to its slot, no `onMove`.
    private func cancelDrag() {
        guard let held = drag else { return }
        settle(held) {}
    }

    private func settle(_ held: Drag, report: () -> Void) {
        settlingID = held.id
        withAnimation(Token.Motion.sheetSnap) {
            drag = nil
            report()
        } completion: {
            if settlingID == held.id { settlingID = nil }
        }
    }

    /// VoiceOver's "Move earlier" / "Move later".
    private func move(from: Int, to: Int) {
        withAnimation(Token.Motion.sheetSnap) { onMove(from, to) }
    }

    // MARK: - Items

    /// The caller's resolved image, read from the module's cache; the screen loads nothing (R-19).
    private func image(at index: Int) -> Image? {
        guard let url = URL(string: text(state.itemImages, at: index)),
              let image = Ui2ImageCache.shared.image(for: url) else { return nil }
        return Image(uiImage: image)
    }

    private func glyph(at index: Int) -> GlyphName? {
        GlyphName(rawValue: text(state.itemGlyphs, at: index))
    }

    private func text(_ values: [String], at index: Int) -> String {
        values.indices.contains(index) ? values[index] : ""
    }

    /// `"C-### <Name>"`, with `" N"` from the second instance on.
    private static func partName(_ base: String, ordinal: Int) -> String {
        ordinal <= 1 ? base : "\(base) \(ordinal)"
    }

    // MARK: - Drag and layout values

    /// One live drag. `finger` is in the visible grid's space; the origin is in scrolled content.
    private struct Drag {
        let id: String
        let from: Int
        var to: Int
        var finger: CGPoint
        /// From the preview's top-left to the finger, fixed at the lift.
        let grab: CGSize
        var scroll: CGFloat

        var origin: CGPoint {
            CGPoint(x: finger.x - grab.width, y: finger.y + scroll - grab.height)
        }
    }

    /// The grid's geometry for one size: `space-page-margin` gutters and `space-section-gap` above
    /// and below, both scrolling with the content.
    private struct Metrics {
        let size: CGSize
        let count: Int
        var hasCaptions: Bool = false

        var rowPitch: CGFloat { ActivitySortScreen.rowPitch(width: size.width, hasCaptions: hasCaptions) }
        var cellWidth: CGFloat { ActivitySortScreen.cellWidth(width: size.width) }

        var columns: Int { ActivitySortScreen.columns(width: size.width) }

        var contentHeight: CGFloat {
            let rows = (count + columns - 1) / columns
            return Token.Space.sectionGap * 2 + CGFloat(rows) * rowPitch - Token.Space.step4
        }

        var maxScroll: CGFloat { max(0, contentHeight - size.height) }

        func origin(ofSlot slot: Int) -> CGPoint {
            CGPoint(
                x: Token.Space.pageMargin + CGFloat(slot % columns) * ActivitySortScreen.columnPitch(width: size.width),
                y: Token.Space.sectionGap + CGFloat(slot / columns) * rowPitch
            )
        }

        func slot(under drag: Drag) -> Int {
            let point = CGPoint(
                x: drag.finger.x - Token.Space.pageMargin,
                y: drag.finger.y + drag.scroll - Token.Space.sectionGap
            )
            return ActivitySortScreen.slot(at: point, count: count, columns: columns, width: size.width, hasCaptions: hasCaptions)
        }
    }

    private final class ScrollOffsetBox {
        var value: CGFloat = 0
    }

}

// MARK: - Compositing

/// Flattens a cell with captions into one layer before it is scaled, shadowed and offset, so the
/// shadow falls on the cell and not on each text line. Without captions the cell is left as it was.
private struct CompositedWhen: ViewModifier {
    let on: Bool
    init(_ on: Bool) { self.on = on }

    @ViewBuilder
    func body(content: Content) -> some View {
        if on { content.compositingGroup() } else { content }
    }
}

// MARK: - Gesture

/// The tap and its button trait, installed only when the screen has a tap: with `onTap` nil
/// the cell carries no extra recognizer and no accessibility action (D6).
private struct TapModifier: ViewModifier {
    var onTap: (() -> Void)?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let onTap {
            content
                .gesture(TapRecognizer(action: onTap))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(.default, onTap)
        } else {
            content
        }
    }
}

/// A single tap as UIKit's recognizer, so it is arbitrated against `LongPressDrag` (and the
/// ScrollView's pan) by UIKit: a touch that became a hold or a scroll is never also a tap.
private struct TapRecognizer: UIGestureRecognizerRepresentable {
    var action: () -> Void

    func makeUIGestureRecognizer(context: Context) -> UITapGestureRecognizer { UITapGestureRecognizer() }

    func handleUIGestureRecognizerAction(_ tap: UITapGestureRecognizer, context: Context) {
        if tap.state == .ended { action() }
    }
}

/// A system-length long-press that then follows the finger. UIKit's recognizer, not a SwiftUI
/// long-press + drag: that pair holds the touch and stops the grid scrolling (risk F7). This one
/// fails as soon as the finger travels before the hold completes, leaving the swipe to the
/// ScrollView; once it begins, the ScrollView's pan cannot.
private struct LongPressDrag: UIGestureRecognizerRepresentable {
    var isEnabled: Bool
    /// The coordinate space the finger is reported in.
    var space: String
    var onBegan: (CGPoint) -> Void
    var onChanged: (CGPoint) -> Void
    var onEnded: () -> Void
    var onCancelled: () -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let press = UILongPressGestureRecognizer()
        press.isEnabled = isEnabled
        return press
    }

    /// Disabling a live recognizer cancels it, so drags turned off mid-hold put the preview back.
    func updateUIGestureRecognizer(_ press: UILongPressGestureRecognizer, context: Context) {
        if press.isEnabled != isEnabled { press.isEnabled = isEnabled }
    }

    func handleUIGestureRecognizerAction(_ press: UILongPressGestureRecognizer, context: Context) {
        let finger = context.converter.location(in: .named(space))
        switch press.state {
        case .began: onBegan(finger)
        case .changed: onChanged(finger)
        case .ended: onEnded()
        case .cancelled, .failed: onCancelled()
        default: break
        }
    }
}

// MARK: - Sample states (the preview props, written as Swift)

extension ActivitySortScreen.State {
    /// §3 1 rest — nine activities: five pictures, three glyphs, one with neither.
    static let rest = Self(
        itemIDs: ["activity-1", "activity-2", "activity-3", "activity-4", "activity-5",
                  "activity-6", "activity-7", "activity-8", "activity-9"],
        itemImages: [
            "http://localhost:5961/api/projects/makeready/images/proverbs-beginning-of-wisdom",
            "",
            "http://localhost:5961/api/projects/makeready/images/proverbs-gentle-answer",
            "",
            "",
            "http://localhost:5961/api/projects/makeready/images/proverbs-iron-sharpens-iron",
            "",
            "http://localhost:5961/api/projects/makeready/images/proverbs-go-to-ant",
            "http://localhost:5961/api/projects/makeready/images/proverbs-wisdom-crossroads"
        ],
        itemGlyphs: ["", "text-content", "", "video-record", "", "", "poll", "", ""],
        itemLabels: [
            "Bible verse: Proverbs 9:10", "Text: Welcome", "Bible verse: Proverbs 15:1",
            "Video: A gentle answer", "Text: Untitled", "Bible verse: Proverbs 27:17",
            "Poll: Who sharpens you?", "Bible verse: Proverbs 6:6–11", "Bible verse: Proverbs 4:10–27"
        ]
    )

    /// §3 3 drag-off — draws exactly as rest.
    static let dragOff: Self = {
        var state = Self.rest
        state.dragEnabled = false
        return state
    }()

    /// §3 4 saving — the spinner in place of Save; the container also turns drags off.
    static let savingSample: Self = {
        var state = Self.rest
        state.saving = true
        state.saveEnabled = true
        state.dragEnabled = false
        return state
    }()

    /// §3 5 item without a picture — C-079's `empty-glyph` look, and `empty` for the fifth.
    static let withoutPictures: Self = {
        var state = Self.rest
        state.itemImages = Array(repeating: "", count: 9)
        state.itemGlyphs = ["cross", "text-content", "cross", "video-record", "", "cross", "poll", "cross", "cross"]
        return state
    }()
}

#Preview("rest") {
    ActivitySortScreen(state: .rest)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("lifted") {
    ActivitySortScreen(state: .rest, posed: .init(liftedIndex: 7, hoverSlot: 1))
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("drag-off") {
    ActivitySortScreen(state: .dragOff)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("saving") {
    ActivitySortScreen(state: .savingSample)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("item without a picture") {
    ActivitySortScreen(state: .withoutPictures)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}
