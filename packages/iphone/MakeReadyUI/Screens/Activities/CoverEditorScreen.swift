//
//  CoverEditorScreen.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from screen cover-editor in d2m (§2 layout, §3 states, §4 components).
//  §5 endpoints, cited only — this view calls none: GET /api/lessons/:id/draft ·
//  PUT /api/content-activities/:id · PATCH /api/programs/:id/lessons/:lessonId ·
//  DELETE /api/content-activities/:id
//  PREVIEW ONLY: referenced by no app screen, route, tab, flag or navigation case.
//

import SwiftUI

/// cover-editor — the leader editor's cover mode: C-173 CoverPage in `editor` mode, filling the
/// whole screen, under a floating control bar laid out as the Bible page control bar — C-102
/// IconButtons, Design · Background · Elements · Line art · Reset when nothing is being edited,
/// Font · Colour while a text is, Color · Artwork while a drawing is selected, against the left
/// margin, and the ✓ alone against the right — and, while `sizeValue` is set, the C-093 size rail
/// on the trailing edge. Over the page it draws the selected drawing's box and handles, the snap
/// guides and the drag-to-delete target (§2 item 2).
///
/// §3: controlled (R-01). It holds no document state, performs no side effect and reports every
/// action; only the transient values of a live gesture live here while a finger is down, and
/// every edit is reported once, when the gesture ends. The container owns the cover document,
/// the lesson title, every panel a tool opens, the reset, and saving.
/// §2 No chrome (OQ-cover-editor-003): no header, back control, rail or chips strip — the app's
/// editor keeps its own around it. The status bar and home indicator are the system's (§1
/// deviation 4).
struct CoverEditorScreen: View {
    /// §3 `Tool` — the bar's tools; the raw values are the tool ids.
    enum Tool: String, CaseIterable {
        case font, colour, background, design, elements, lineArt, artwork, reset
    }

    /// §3: the two tools of a selected drawing, Color then Artwork.
    static let lineArtSelectedTools: [Tool] = [.colour, .artwork]

    /// One §3 state's inputs. Every §3 state is reachable by these alone.
    struct State {
        /// C-173's values, passed through unchanged with `mode = editor`. The caller resolves the
        /// eyebrow ("DAY n" when automatic, D7) and passes an empty `title` when the lesson title
        /// is blank or "Day n" (D8).
        var theme: CoverTheme
        var eyebrow: String
        var title: String
        var subtitle: String
        var eyebrowStyle = CoverPage.TextStyle()
        var titleStyle = CoverPage.TextStyle()
        var subtitleStyle = CoverPage.TextStyle()
        var background: ActivityCanvas<AnyView>.Background
        /// §3: C-173's `eyebrowVisible`, `subtitleVisible`, `day` and `eyebrowIsDay`, passed to
        /// C-173 unchanged (types and defaults are C-173's). A hidden text is not drawn, gets no
        /// placeholder and no tap target; a tap where it would be is a tap on the page. The
        /// container maps the cover document's `eyebrow.visible`, `subtitle.visible` and the
        /// resolved date line into them (D7, D20).
        var eyebrowVisible = true
        var subtitleVisible = true
        var day: Int?
        var eyebrowIsDay = false
        /// §3: the cover's placed drawings (a cover with a line-art design carries its default
        /// drawing here, D13/D14). Passed to C-173, which draws them with LineArtLayer.
        var lineArt: [LineArtLayer.Item] = []
        /// §3: the selected drawing, or nil. Non-nil draws the selection furniture and the
        /// Color · Artwork bar. One object is selected at a time: a non-nil value with a non-nil
        /// `editingSlot` is the container's to avoid.
        var selectedLineArtID: String?
        /// §3: false draws the Line art tool disabled (the page holds 12 drawings, D24).
        var lineArtToolEnabled = true
        /// §3: the first page of the Color palette (D10), passed to the container's palette.
        /// Empty means no such page. This screen draws no palette.
        var designSwatches: [String] = []
        /// §3: the text being edited, or nil when nothing is. Passed to C-173 unchanged. With no
        /// drawing selected it picks the bar state: nil → idle (Design · Background · Elements ·
        /// Line art · Reset | ✓), non-nil → editing a text (Font · Colour | ✓). The eyebrow is
        /// never a tap target in this screen (D7), so a tap never sets it to the eyebrow.
        var editingSlot: CoverPage.Slot?
        /// §3: `.dark` draws every tool glyph in `color-black` for a light ground; the container
        /// computes it from the background (relative luminance ≥ 0.5 gives `.dark`).
        var toolbarTone: ToolbarTone = .light
        /// §3 (OQ-cover-editor-002): the tool whose panel the container has open draws C-102's
        /// `selected` look; nil draws all unselected. The ✓ and Reset are never selected.
        var selectedTool: Tool?
        /// §3 (cover-preview-mode, owner walk 2026-12-12): how far the page layer is drawn moved up,
        /// in points, so the container can lift the text being edited above the keyboard. The bar
        /// and the size rail stay where they are. 0 draws the page in place.
        var pageLift: CGFloat = 0
        /// §3 (cover-preview-mode, owner walk 2026-12-12): how far the bar is drawn moved up, in
        /// points, so the container can seat it on the keyboard's top while a text is typed, as a
        /// text page's control bar rides the keyboard. 0 draws it in place.
        var stripLift: CGFloat = 0
        /// §3: the size of the text being edited, 0…1 with 1 at the top (largest). Non-nil draws
        /// the C-093 size rail (§2 layer 3); nil hides it.
        var sizeValue: CGFloat?
        /// §3: capture-only — pins a live gesture (a drag in progress, the engaged guides, the
        /// delete target shown) so a render can show it. Production passes nil.
        var lineArtGesture: LineArtGesture?
    }

    let state: State
    /// member-preview D11: the design catalogue the page's design is read from — the served one the app holds,
    /// `DesignCatalogue.builtIn` by default. The Design sheet is the container's, which lists
    /// `drawableCoverDesigns`; this screen lists none.
    var catalogue: DesignCatalogue = .builtIn
    /// §3 Callbacks (R-03, R-33): one per action, each a no-op by default. A tool tap calls its
    /// callback and nothing else (OQ-cover-editor-001) — the app's editor presents every panel.
    var onFont: () -> Void = {}
    var onColour: () -> Void = {}
    var onBackground: () -> Void = {}
    /// §3: fired by Design (was Theme). The container opens the Design sheet.
    var onDesign: () -> Void = {}
    /// §3: fired by Elements. The container opens the Elements panel.
    var onElements: () -> Void = {}
    /// §3: fired by the Line art tool. The app answers with the picker.
    var onLineArt: () -> Void = {}
    /// §3: fired by Artwork, the selected drawing's swap tool.
    var onArtwork: () -> Void = {}
    /// §3: fired by Reset. The container returns the cover to the current design's defaults.
    var onReset: () -> Void = {}
    /// §3: fired by the ✓. The container ends the edit and returns the page to Preview.
    var onDone: () -> Void = {}
    /// §3: a tap on a visible text of the page, placeholder included, never the eyebrow,
    /// forwarded from C-173 unchanged.
    var onTapText: (CoverPage.Slot) -> Void = { _ in }
    /// §3: an edit of the text being edited, forwarded from C-173 unchanged.
    var onChangeText: (CoverPage.Slot, String) -> Void = { _, _ in }
    /// §3: a tap on the page that is not on a text (the eyebrow and any hidden text included),
    /// forwarded from C-173 unchanged.
    var onTapPage: () -> Void = {}
    /// §3: every movement of the size rail, forwarded from C-093 (0…1, 1 at the top).
    var onSizeChange: (CGFloat) -> Void = { _ in }
    /// §3: the finger lifts off the size rail, forwarded from C-093.
    var onSizeEnded: () -> Void = {}
    /// §3: C-173's published text frames, forwarded.
    var onTextFrames: (CoverPage.TextFrames) -> Void = { _ in }
    /// §3: a tap on a drawing's box selects it; a tap off it deselects (nil).
    var onLineArtSelect: (String?) -> Void = { _ in }
    /// §3: what a gesture changed on a drawing — once, when the gesture ends.
    var onLineArtEdit: (LineArtEdit) -> Void = { _ in }
    /// §3: a drawing dragged onto the delete target and lifted there.
    var onLineArtDelete: (String) -> Void = { _ in }
    /// §3: the selected drawing's new colour, a hex. The palette is the container's (§6), so the
    /// container fires it; this screen draws no palette.
    var onLineArtColor: (String) -> Void = { _ in }

    // §3 (R-02): the transient values of a live gesture — held only while a finger is down.
    /// The drawing under the fingers as the gesture has it now.
    @SwiftUI.State private var live: LiveDrawing?
    /// What the first finger landed on; kept until the next finger-down so a tap can read it.
    @SwiftUI.State private var grab: Grab?
    @SwiftUI.State private var activeManipulations: Set<CanvasManipulation.Kind> = []
    @SwiftUI.State private var moveBase = CGPoint.zero
    @SwiftUI.State private var widthBase: CGFloat = 0
    @SwiftUI.State private var rotationBase: Double = 0
    @SwiftUI.State private var snapEngaged = ActivitiesEditorScreen.SnapEngaged()
    @SwiftUI.State private var rotationEngaged: Double?
    @SwiftUI.State private var liveGuides: [ActivityCanvasGuideSegment] = []
    @SwiftUI.State private var liveDeleteTarget: ActivityCanvas<AnyView>.DeleteTarget?
    /// A second finger, a pinch, a rotate or a handle rules delete out for the rest of the gesture.
    @SwiftUI.State private var deleteRuledOut = false
    /// The delete target's zone (label + ring, rest size), in the furniture layer's points.
    @SwiftUI.State private var deleteZone: CGRect?
    /// C-173's published text frames (page wu): what a move snaps to, and where text wins a touch.
    @SwiftUI.State private var textFrames = CoverPage.TextFrames()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// §3 (R-02): a drawing's placement while a gesture has it.
    private struct LiveDrawing: Equatable {
        var id: String
        var center: CGPoint
        var width: CGFloat
        var rotation: Double
    }

    /// What the first finger of a touch landed on.
    private enum Grab: Equatable {
        case drawing(String)
        /// A handle of the selected drawing; `direction` is its place on the box, −1…1 per axis.
        case handle(String, direction: CGPoint)

        var id: String {
            switch self {
            case .drawing(let id), .handle(let id, _): return id
            }
        }
    }

    /// §2's bar geometry — the containers `activities-editor` §15.1 draws.
    private enum Strip {
        /// FLAGGED LITERAL — cover-editor §1 deviation 3: padding 4 on every side, no token.
        static let padding: CGFloat = 4
        /// FLAGGED LITERAL — cover-editor §1 deviation 3: corner radius 8, no token.
        static let radius: CGFloat = 8
        /// FLAGGED LITERAL — cover-editor §1 deviation 3: 16 between tools, no token.
        static let gap: CGFloat = 16
        /// FLAGGED LITERAL — cover-editor §2: the 32 tool size (C-102's plain size as the tool
        /// row uses it).
        static let toolSize: CGFloat = 32
        /// The bar's height: 32 + 2 × 4 padding.
        static var height: CGFloat { toolSize + 2 * padding }
    }

    /// §2 item 2: the drawing selection furniture, on `activities-editor`'s pattern.
    private enum Furniture {
        /// GAP — cover-editor §2 item 2: the box's line weight is not stated ("the text handles'
        /// colour and weight"); C-091's 1 pt guide weight.
        static let boxLine: CGFloat = 1
        /// FLAGGED LITERAL — C-091 §2 layer 4 (E4): the text handle's capsule, 6 × 28, and its
        /// 44 hit area — the side handles are that capsule, along their side.
        static let sideHandle = CGSize(width: 6, height: 28)
        static let handleHit: CGFloat = 44
        /// GAP — cover-editor §2 item 2: the corner handle's size is not stated; a disc of twice
        /// the text handle's 6 weight.
        static let cornerHandle: CGFloat = 12
        /// A side handle never takes more than a third of a short side.
        static let sideHandleShare: CGFloat = 3
        /// FLAGGED LITERAL — activities-editor §18.7 (D33): each active snap guide is 1 pt.
        static let guideLine: CGFloat = 1
        /// FLAGGED LITERAL — C-091 §4 `deleteTarget` (D48, D50): the ring's stroke 2, the label 8
        /// above it, the ring's bottom edge 16 pt above the bottom safe area; armed = ring 1.2×,
        /// label 1.35×; show / hide ≈ 170 ms and arming ≈ 100 ms, ease-out.
        static let deleteRingStroke: CGFloat = 2
        static let deleteLabelGap: CGFloat = 8
        static let deleteBottomGap: CGFloat = 16
        static let deleteRingArmedScale: CGFloat = 1.2
        static let deleteLabelArmedScale: CGFloat = 1.35
        static let deleteFade = Animation.easeOut(duration: 0.17)
        static let deleteArm = Animation.easeOut(duration: 0.1)
        /// FLAGGED LITERAL — activities-editor §32.2: the finger leaves an armed zone 12 pt past it.
        static let deleteHysteresis: CGFloat = 12
    }

    /// The eight handles' places on the box, −1…1 per axis: four corners, then four sides.
    private static let handleDirections: [CGPoint] = [
        CGPoint(x: -1, y: -1), CGPoint(x: 1, y: -1), CGPoint(x: 1, y: 1), CGPoint(x: -1, y: 1),
        CGPoint(x: 0, y: -1), CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 1), CGPoint(x: -1, y: 0)
    ]

    /// §2 layer 3: the size rail, placed as `activities-editor`'s `sizeLine` places it.
    private enum Rail {
        /// FLAGGED LITERAL — activities-editor §2 item 3 / video-polish D11: `sliderInset`, C-093's
        /// frame 11 from the trailing edge.
        static let inset: CGFloat = 11
        /// FLAGGED LITERAL — cover-editor §2: the rail up to 263.5 long.
        static let maxLength: CGFloat = 263.5
        /// FLAGGED LITERAL — cover-editor §2 (C-093 §4): `min(263.5, free − 32)`.
        static let clearance: CGFloat = 32
    }

    var body: some View {
        // §2: the page, the drawing furniture, the size rail, then the bar above them in hit order.
        ZStack(alignment: .bottom) {
            // §2 layer 1: the page is exactly the viewport, under the status bar and the home
            // indicator. It paints its own ground, so the screen paints none.
            CoverPage(
                state: .init(
                    theme: state.theme,
                    eyebrow: state.eyebrow,
                    eyebrowVisible: state.eyebrowVisible,
                    day: state.day,
                    eyebrowIsDay: state.eyebrowIsDay,
                    title: state.title,
                    subtitle: state.subtitle,
                    subtitleVisible: state.subtitleVisible,
                    eyebrowStyle: state.eyebrowStyle,
                    titleStyle: state.titleStyle,
                    subtitleStyle: state.subtitleStyle,
                    background: state.background,
                    // §3: the placed drawings, as the live gesture has them.
                    lineArt: shownLineArt,
                    mode: .editor,
                    editingSlot: state.editingSlot
                ),
                design: CoverDesign.resolve(id: state.theme.rawValue, in: catalogue),
                onChangeText: onChangeText,
                onTapText: onTapText,
                onTapPage: tapPage,
                onTextFrames: { frames in
                    if frames != textFrames { textFrames = frames }
                    onTextFrames(frames)
                }
            )
            .ui2Element("C-173 CoverPage")
            .ignoresSafeArea(.container)
            .offset(y: -state.pageLift)

            // §2 item 2: the selection furniture, over the page and under the rail and the bar.
            lineArtFurniture

            // §2 layer 3: the size rail, only while `sizeValue` is set. It never moves with
            // `pageLift`.
            if let sizeValue = state.sizeValue {
                sizeRail(sizeValue)
            }

            // §2 layer 2: tools against the left page margin, the ✓ against the right, their
            // bottom edge `space-page-margin` above the bottom safe area.
            bar
                .padding(.horizontal, Token.Space.pageMargin)
                .padding(.bottom, Token.Space.pageMargin)
                .offset(y: -state.stripLift)
        }
    }

    // MARK: - §2 item 2: the drawing selection furniture

    /// §3: the drawings as drawn now — the live gesture's placement, or the pinned capture
    /// gesture's drag offset, over the container's.
    private var shownLineArt: [LineArtLayer.Item] {
        state.lineArt.map { item in
            if let live, live.id == item.id {
                return item.placed(center: live.center, width: live.width, rotation: live.rotation)
            }
            if let pinned = state.lineArtGesture, pinned.id == item.id {
                return item.placed(center: CGPoint(x: item.center.x + pinned.offset.width,
                                                   y: item.center.y + pinned.offset.height),
                                   width: item.width, rotation: item.rotation)
            }
            return item
        }
    }

    /// The drawing the box is drawn around: the one under a live gesture, else the selected one.
    private var boxedLineArt: LineArtLayer.Item? {
        let id = live?.id ?? state.selectedLineArtID
        return shownLineArt.first { $0.id == id }
    }

    /// §3 Gestures: a drawing takes a touch only while no text is being edited (one object at a
    /// time) and no capture gesture is pinned.
    private var drawingsTakeTouches: Bool {
        state.editingSlot == nil && state.lineArtGesture == nil
    }

    /// §2 item 2: the box and its 8 handles, the guides and the delete target, in the page's own
    /// space (the whole screen, 440 wu wide), plus the canvas recognisers and — in Edit — each
    /// drawing's accessibility element (D30). Draws nothing a touch can land on: the recognisers
    /// are the canvas-wide ones `activities-editor` uses (§10.10), and a tap is C-173's.
    private var lineArtFurniture: some View {
        GeometryReader { proxy in
            let unit = proxy.size.width / ActivitiesEditorScreen.LineArt.pageWidth
            let barTop = proxy.size.height - proxy.safeAreaInsets.bottom - Token.Space.pageMargin
                - Strip.height - state.stripLift
            ZStack(alignment: .topLeading) {
                // The parts that sit on the page move with it (`pageLift`).
                ZStack(alignment: .topLeading) {
                    ForEach(shownLineArt) { item in
                        // §3 Accessibility (D30): one element per drawing; activating it selects it.
                        Color.clear
                            .frame(width: item.width * unit, height: item.boxHeight * unit)
                            .rotationEffect(.degrees(item.rotation))
                            .position(x: item.center.x * unit, y: item.center.y * unit)
                            .accessibilityElement()
                            .accessibilityLabel("\(item.name), line art")
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction { onLineArtSelect(item.id) }
                    }
                    guides(unit: unit)
                    if let item = boxedLineArt {
                        selectionBox(item, unit: unit)
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                .offset(y: -state.pageLift)

                // The delete target holds still against the screen.
                ZStack(alignment: .topLeading) {
                    if let look = shownDeleteTarget {
                        deleteTarget(look, unit: unit, size: proxy.size, safeBottom: proxy.safeAreaInsets.bottom)
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                .animation(reduceMotion ? nil : Furniture.deleteFade, value: shownDeleteTarget != nil)

                // §3 Gestures: drag, pinch and rotate, anywhere above the bar.
                CanvasManipulation(
                    accepts: { point in point.y < barTop },
                    canBegin: { kind in canBegin(kind) },
                    onUpdate: { manipulate($0, unit: unit, pageHeight: proxy.size.height / unit) },
                    onTouchDown: { point in grab = point.flatMap { target(at: $0, unit: unit) } },
                    onManipulation: {},
                    onAllUp: {}
                )
                .accessibilityHidden(true)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
        .allowsHitTesting(false)
        .ignoresSafeArea(.container)
    }

    /// §2 item 2 Box: a rectangle around the drawing's box, rotated with it, with 4 corner and 4
    /// side handles in the text handles' colour (`color-white-100`).
    private func selectionBox(_ item: LineArtLayer.Item, unit: CGFloat) -> some View {
        let size = CGSize(width: item.width * unit, height: item.boxHeight * unit)
        return ZStack {
            Rectangle()
                .strokeBorder(Token.white100, lineWidth: Furniture.boxLine)
            ForEach(Array(Self.handleDirections.enumerated()), id: \.offset) { index, direction in
                handle(direction, box: size)
                    .ui2Element("Handle \(index + 1)")
                    .position(x: size.width / 2 * (1 + direction.x), y: size.height / 2 * (1 + direction.y))
            }
        }
        .frame(width: size.width, height: size.height)
        .ui2Element("Drawing selection")
        .rotationEffect(.degrees(item.rotation))
        .position(x: item.center.x * unit, y: item.center.y * unit)
        .accessibilityHidden(true)
    }

    /// One handle: a disc at a corner, the text handle's capsule along a side.
    @ViewBuilder
    private func handle(_ direction: CGPoint, box: CGSize) -> some View {
        if direction.x != 0 && direction.y != 0 {
            Circle()
                .fill(Token.white100)
                .frame(width: Furniture.cornerHandle, height: Furniture.cornerHandle)
        } else if direction.x != 0 {
            Capsule()
                .fill(Token.white100)
                .frame(width: Furniture.sideHandle.width,
                       height: min(Furniture.sideHandle.height, box.height / Furniture.sideHandleShare))
        } else {
            Capsule()
                .fill(Token.white100)
                .frame(width: min(Furniture.sideHandle.height, box.width / Furniture.sideHandleShare),
                       height: Furniture.sideHandle.width)
        }
    }

    /// §2 item 2 Guides: a thin line per engaged snap, in the editor's guide look
    /// (`color-white-80`, 1 pt), drawn while a move is engaged on a snap target.
    @ViewBuilder
    private func guides(unit: CGFloat) -> some View {
        let segments = state.lineArtGesture?.guides ?? liveGuides
        if !segments.isEmpty {
            Path { path in
                for segment in segments {
                    path.move(to: CGPoint(x: segment.from.x * unit, y: segment.from.y * unit))
                    path.addLine(to: CGPoint(x: segment.to.x * unit, y: segment.to.y * unit))
                }
            }
            .stroke(Token.white80, lineWidth: Furniture.guideLine)
            .accessibilityHidden(true)
            .ui2Element("Snap guides")
        }
    }

    /// The delete target to draw: the live drag's, else the pinned capture gesture's.
    private var shownDeleteTarget: ActivityCanvas<AnyView>.DeleteTarget? {
        liveDeleteTarget ?? (state.lineArtGesture?.deleteTargetShown == true ? .visible : nil)
    }

    /// §2 item 2 Delete target: text's drag-to-delete target as `activities-editor` draws it
    /// (C-091 §4 `deleteTarget`, D48/D50) — the label 8 above a 44 wu white ring holding the trash
    /// glyph, centred, the ring's bottom edge 16 pt above the bottom safe area.
    private func deleteTarget(_ look: ActivityCanvas<AnyView>.DeleteTarget, unit: CGFloat, size: CGSize,
                              safeBottom: CGFloat) -> some View {
        let armed = look == .armed
        let ring = ActivityCanvas<AnyView>.deleteRing
        return VStack(spacing: Furniture.deleteLabelGap) {
            Text("Drag to delete")
                // GAP — C-091 §4 `deleteTarget` (D50): semibold 13 pt; the closest semibold style.
                .designTextStyle(Token.TypeStyle.captionSemibold)
                .foregroundStyle(Token.white100)
                .fixedSize()
                .scaleEffect(armed ? Furniture.deleteLabelArmedScale : 1)
            ZStack {
                Circle()
                    .strokeBorder(Token.white100, lineWidth: Furniture.deleteRingStroke)
                Glyph(.trash2, size: .md, tint: Token.white100)
            }
            .frame(width: ring, height: ring)
            .scaleEffect(armed ? Furniture.deleteRingArmedScale : 1)
        }
        .animation(reduceMotion ? nil : Furniture.deleteArm, value: armed)
        .fixedSize()
        // The page's figures are wu: the target scales with the page, about its bottom edge.
        .scaleEffect(unit, anchor: .bottom)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.furnitureSpace)) } action: { frame in
            if frame != deleteZone { deleteZone = frame }
        }
        .ui2Element("Delete target")
        .frame(width: size.width, height: size.height - safeBottom - Furniture.deleteBottomGap, alignment: .bottom)
        .coordinateSpace(.named(Self.furnitureSpace))
        .transition(.opacity)
        .accessibilityElement()
        .accessibilityLabel(armed ? "Release to delete" : "Drag to delete")
    }

    private static let furnitureSpace = "CoverEditorScreen.furniture"

    // MARK: - §3 Gestures on a drawing

    /// §3 Select: a tap C-173 did not give to a text. On a drawing's box it selects that drawing;
    /// off every drawing it deselects, and is the page's tap as before.
    private func tapPage() {
        if drawingsTakeTouches, let grab {
            if case .drawing(let id) = grab { onLineArtSelect(id) }
            return
        }
        if state.selectedLineArtID != nil { onLineArtSelect(nil) }
        onTapPage()
    }

    /// §3 (D26): what a finger at `point` (the furniture layer's points) lands on — a handle of
    /// the selected drawing, else nothing where a text is (text wins), else the topmost drawing.
    private func target(at point: CGPoint, unit: CGFloat) -> Grab? {
        guard drawingsTakeTouches else { return nil }
        // The page's own space, wu: the page is drawn `pageLift` up.
        let place = CGPoint(x: point.x / unit, y: (point.y + state.pageLift) / unit)
        let reach = Furniture.handleHit / 2 / unit
        if let selected = state.lineArt.first(where: { $0.id == state.selectedLineArtID }) {
            let local = selected.local(place)
            let half = CGSize(width: selected.width / 2, height: selected.boxHeight / 2)
            for direction in Self.handleDirections
            where abs(local.x - direction.x * half.width) <= reach && abs(local.y - direction.y * half.height) <= reach {
                return .handle(selected.id, direction: direction)
            }
        }
        let texts = [textFrames.titleBlock, textFrames.subtitle, textFrames.dateLine].compactMap { $0 }
        if texts.contains(where: { $0.contains(place) }) { return nil }
        // Among drawings the one drawn last (topmost) wins. A thin drawing still has a 44 pt reach.
        return state.lineArt.last { item in
            let local = item.local(place)
            return abs(local.x) <= max(item.width / 2, reach) && abs(local.y) <= max(item.boxHeight / 2, reach)
        }.map { Grab.drawing($0.id) }
    }

    /// §3: a move needs a drawing or a handle under the first finger; a pinch or a rotate acts on
    /// that drawing, else the selected one. Nothing begins while a tool's panel is open.
    private func canBegin(_ kind: CanvasManipulation.Kind) -> Bool {
        guard drawingsTakeTouches, state.selectedTool == nil else { return false }
        if kind == .move { return grab != nil }
        return (grab?.id ?? state.selectedLineArtID) != nil
    }

    /// §3 Move / Resize / Rotate: each frame goes to the display only; when the last recogniser
    /// ends, the gesture is reported once — `onLineArtDelete` when dropped on the armed target,
    /// else `onLineArtEdit` with only what changed.
    private func manipulate(_ update: CanvasManipulation.Update, unit: CGFloat, pageHeight: CGFloat) {
        if update.phase == .ended {
            activeManipulations.remove(update.kind)
            if update.kind != .move { setDeleteTarget(nil) }
            guard activeManipulations.isEmpty else { return }
            let drop = liveDeleteTarget == .armed && !update.cancelled
            let ended = live
            setDeleteTarget(nil)
            deleteRuledOut = false
            snapEngaged = .init()
            rotationEngaged = nil
            liveGuides = []
            live = nil
            guard let ended, let stored = state.lineArt.first(where: { $0.id == ended.id }) else { return }
            if drop {
                onLineArtDelete(ended.id)
            } else if !update.cancelled, let edit = Self.edit(from: stored, to: ended) {
                onLineArtEdit(edit)
            }
            return
        }
        if update.phase == .began, live == nil {
            guard let id = grab?.id ?? state.selectedLineArtID,
                  let item = state.lineArt.first(where: { $0.id == id }) else { return }
            live = LiveDrawing(id: id, center: item.center, width: item.width, rotation: item.rotation)
            // §3 (D26): a drag that starts on an unselected drawing selects it and moves it.
            if state.selectedLineArtID != id { onLineArtSelect(id) }
        }
        guard var next = live, let item = state.lineArt.first(where: { $0.id == next.id }) else { return }
        if update.phase == .began {
            activeManipulations.insert(update.kind)
            // Each recogniser starts from the drawing as it is now.
            switch update.kind {
            case .move: moveBase = next.center
            case .pinch: widthBase = next.width
            case .rotate: rotationBase = next.rotation
            }
            if update.kind == .move, case .handle = grab { widthBase = next.width }
            trackDeleteTarget(update)
            return
        }
        guard activeManipulations.contains(update.kind) else { return }
        trackDeleteTarget(update)
        switch update.kind {
        case .move:
            let moved = CGSize(width: update.translation.width / unit, height: update.translation.height / unit)
            if case .handle(_, let direction) = grab {
                // §3 Resize: a handle scales uniformly about the centre — the finger's travel read
                // along the handle's own arm, as a share of that arm.
                next.width = ActivitiesEditorScreen.lineArtWidth(
                    from: widthBase, scale: Self.handleScale(direction, moved: moved, item: item, width: widthBase))
            } else {
                let raw = CGPoint(x: moveBase.x + moved.width, y: moveBase.y + moved.height)
                if liveDeleteTarget == .armed {
                    // activities-editor §31.5: while armed the object does not snap.
                    snapEngaged = .init()
                    liveGuides = []
                    next.center = raw
                } else {
                    next.center = snappedMove(raw, drawing: next, item: item, unit: unit, pageHeight: pageHeight)
                }
            }
        case .pinch:
            // §3 Resize: pinch scales uniformly; it never snaps.
            next.width = ActivitiesEditorScreen.lineArtWidth(from: widthBase, scale: update.scale)
        case .rotate:
            // §3 Rotate: snapping every 45°, engaging within 4° and releasing at 6°.
            let snapped = ActivitiesEditorScreen.snapRotation(
                rotationBase + update.rotation * 180 / .pi, engaged: rotationEngaged)
            rotationEngaged = snapped.engaged
            next.rotation = snapped.angle
        }
        var transaction = Transaction()
        transaction.animation = nil
        withTransaction(transaction) { live = next }
    }

    /// §3 Move (D8): one move frame snapped to the closed list — the page's centre lines and
    /// margins, the texts' frames C-173 publishes, and every other drawing's box.
    private func snappedMove(_ raw: CGPoint, drawing: LiveDrawing, item: LineArtLayer.Item, unit: CGFloat,
                             pageHeight: CGFloat) -> CGPoint {
        let texts = [textFrames.titleBlock, textFrames.subtitle, textFrames.dateLine].compactMap { $0 }
        let drawings = state.lineArt.filter { $0.id != drawing.id }.map(\.bounds)
        let result = ActivitiesEditorScreen.lineArtSnap(
            raw,
            size: CGSize(width: drawing.width, height: drawing.width * CGFloat(item.h / item.w)),
            rotation: drawing.rotation,
            others: texts + drawings,
            page: .cover(height: pageHeight),
            unit: unit,
            engaged: snapEngaged
        )
        snapEngaged = result.engaged
        liveGuides = result.guides
        return result.position
    }

    /// §3 Delete: the target shows during a one-finger move of a drawing; a second finger, a
    /// pinch, a rotate or a handle hides it for the rest of the gesture. It arms while the finger
    /// is in its zone (and until the finger is 12 pt past it).
    private func trackDeleteTarget(_ update: CanvasManipulation.Update) {
        var isHandle = false
        if case .handle = grab { isHandle = true }
        if update.kind != .move || update.touches > 1 || activeManipulations != [.move] || isHandle {
            deleteRuledOut = true
        }
        guard !deleteRuledOut else {
            setDeleteTarget(nil)
            return
        }
        guard let zone = deleteZone else {
            setDeleteTarget(.visible)
            return
        }
        let reach = liveDeleteTarget == .armed ? Furniture.deleteHysteresis : 0
        setDeleteTarget(zone.insetBy(dx: -reach, dy: -reach).contains(update.location) ? .armed : .visible)
    }

    /// The target fades in as the drag starts and out on release; arming is the target's own.
    private func setDeleteTarget(_ next: ActivityCanvas<AnyView>.DeleteTarget?) {
        guard next != liveDeleteTarget else { return }
        if (next == nil) != (liveDeleteTarget == nil) {
            withAnimation(reduceMotion ? nil : Furniture.deleteFade) { liveDeleteTarget = next }
        } else {
            liveDeleteTarget = next
        }
    }

    /// §3 Resize: the uniform scale a handle drag asks for — the handle's arm from the box centre
    /// (page wu, rotated with the box), and the finger's travel along it.
    private static func handleScale(_ direction: CGPoint, moved: CGSize, item: LineArtLayer.Item,
                                    width: CGFloat) -> CGFloat {
        let half = CGSize(width: width / 2, height: width * CGFloat(item.h / item.w) / 2)
        let radians = item.rotation * .pi / 180
        let local = CGPoint(x: direction.x * half.width, y: direction.y * half.height)
        let arm = CGPoint(x: local.x * cos(radians) - local.y * sin(radians),
                          y: local.x * sin(radians) + local.y * cos(radians))
        let length = arm.x * arm.x + arm.y * arm.y
        guard length > 0 else { return 1 }
        return max(((arm.x + moved.width) * arm.x + (arm.y + moved.height) * arm.y) / length, 0)
    }

    /// §3 `LineArtEdit`: only what the gesture changed; nil when it changed nothing.
    private static func edit(from stored: LineArtLayer.Item, to ended: LiveDrawing) -> LineArtEdit? {
        var edit = LineArtEdit(id: stored.id)
        if ended.center.x != stored.center.x { edit.x = ended.center.x }
        if ended.center.y != stored.center.y { edit.y = ended.center.y }
        if ended.width != stored.width { edit.width = ended.width }
        if ended.rotation != stored.rotation { edit.rotation = ended.rotation }
        return edit == LineArtEdit(id: stored.id) ? nil : edit
    }

    // MARK: - §2 layer 3: the size rail

    /// §2: C-093 on the trailing edge, `sliderInset` from the right, centred in the free height
    /// between the top of the screen content and the top of the bar (after `stripLift`), length
    /// `min(263.5, free − 32)`.
    private func sizeRail(_ value: CGFloat) -> some View {
        GeometryReader { proxy in
            let free = max(proxy.size.height - Token.Space.pageMargin - Strip.height - state.stripLift, 0)
            TextSizeSlider(value: value,
                           length: max(min(Rail.maxLength, free - Rail.clearance), 0),
                           onChange: onSizeChange, onEnded: onSizeEnded)
                .ui2Element("C-093 TextSizeSlider")
                .padding(.trailing, Rail.inset)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .frame(height: free)
        }
    }

    // MARK: - §2 layer 2: the cover control bar

    /// §2: the Bible page control bar's layout (`activities-editor` §41.5 `pageControlBar`) — the
    /// tools container leading (idle 232 × 40, editing a text or a drawing selected 88 × 40), the
    /// ✓ alone in the done container trailing (40 × 40).
    private var bar: some View {
        HStack(spacing: Token.Space.elementGap) {
            toolsContainer
                .frame(maxWidth: .infinity, alignment: .leading)
            doneContainer
        }
        // §3 Accessibility: the tools read left to right, after the page.
        .accessibilityElement(children: .contain)
        .ui2Element("Cover control bar")
    }

    /// §2: Idle: Design · Background · Elements · Line art · Reset. Editing a text: Font · Colour.
    /// A drawing selected: Color · Artwork.
    private var toolsContainer: some View {
        HStack(spacing: Strip.gap) {
            ForEach(Array(barTools.enumerated()), id: \.element) { index, tool in
                IconButton(
                    glyph: Self.glyph(of: tool),
                    tone: .default,
                    style: .plain,
                    // §3: Reset is never selected.
                    selected: tool != .reset && state.selectedTool == tool,
                    accessibilityLabel: Self.label(of: tool, drawingSelected: state.selectedLineArtID != nil),
                    // §2: the Line art tool draws disabled while `lineArtToolEnabled` is false (D24).
                    isDisabled: tool == .lineArt && !state.lineArtToolEnabled,
                    toolbarTone: state.toolbarTone,
                    onTap: { tap(tool) }
                )
                .frame(width: Strip.toolSize, height: Strip.toolSize)
                .ui2Element(index == 0 ? "C-102 IconButton" : "C-102 IconButton \(index + 1)")
            }
        }
        .modifier(BarContainer(tone: state.toolbarTone))
    }

    /// §2: the ✓ alone in its own container, against the right page margin.
    private var doneContainer: some View {
        Group {
            // §2: the ✓ — the text page control bar's `checkmarkCarbon` control; never selected.
            IconButton(
                glyph: .checkmarkCarbon,
                tone: .default,
                style: .plain,
                selected: false,
                accessibilityLabel: Self.doneLabel,
                isDisabled: false,
                toolbarTone: state.toolbarTone,
                onTap: onDone
            )
            .frame(width: Strip.toolSize, height: Strip.toolSize)
            .ui2Element("C-102 IconButton \(barTools.count + 1)")
        }
        .modifier(BarContainer(tone: state.toolbarTone))
        .ui2Element("Done editing")
    }

    /// §2: one floating container's surface — padding 4, radius 8.
    private struct BarContainer: ViewModifier {
        let tone: ToolbarTone

        func body(content: Content) -> some View {
            content
                .padding(Strip.padding)
                .background {
                    // FLAGGED LITERAL — cover-editor §1 deviation 3: the system ultra-thin material;
                    // no `material` token family exists. The container is `activities-editor`
                    // §15.1's, so its scheme follows the tone as that container's does (§26.3):
                    // the dark material under `.light` glyphs, the light one under `.dark` glyphs.
                    RoundedRectangle(cornerRadius: Strip.radius)
                        .fill(.ultraThinMaterial)
                        .environment(\.colorScheme, tone == .dark ? .light : .dark)
                }
        }
    }

    /// §3: a tool tap calls that tool's callback, once, and changes nothing the screen draws.
    private func tap(_ tool: Tool) {
        switch tool {
        case .font: onFont()
        case .colour: onColour()
        case .background: onBackground()
        case .design: onDesign()
        case .elements: onElements()
        case .lineArt: onLineArt()
        case .artwork: onArtwork()
        case .reset: onReset()
        }
    }

    /// §2 Tool glyphs (library glyphs). `color-sphere` is full colour and keeps its gradient.
    private static func glyph(of tool: Tool) -> GlyphName {
        switch tool {
        case .font: return .textFont
        case .colour: return .colorSphere
        case .background: return .image
        case .design: return .layoutDashboard
        case .elements: return .listChecks
        // §2 names `shapes` and `replace`; neither is in the glyph library, so each takes the
        // library glyph that best fits its label (replaceable without a re-spec of the layout).
        // theme-artwork D1: Line art draws two overlapping circles, as on the text and Bible bars.
        case .lineArt: return .blend
        // Change artwork draws the same two circles: both tools open the line-art picker (owner 2026-12-15).
        case .artwork: return .blend
        case .reset: return .rotateCcw
        }
    }

    /// theme-artwork D2: a tool's label as the bar shows it with no drawing selected — the swap tool
    /// reads "Change artwork".
    static func toolLabel(_ tool: Tool) -> String {
        label(of: tool, drawingSelected: false)
    }

    /// §3 Accessibility: the tools' labels (C-102 `accessibilityLabel`).
    private static func label(of tool: Tool, drawingSelected: Bool) -> String {
        switch tool {
        case .font: return "Font"
        // §3: "Colour" for a text, "Color" for a selected drawing.
        case .colour: return drawingSelected ? "Color" : "Colour"
        case .background: return "Background"
        case .design: return "Design"
        case .elements: return "Elements"
        case .lineArt: return "Line art"
        case .artwork: return "Change artwork"
        case .reset: return "Reset"
        }
    }

    /// §3 Accessibility: the ✓'s label.
    private static let doneLabel = "Done"
    /// §3: the ✓'s id in `CoverToolStripFixture.toolIds`.
    fileprivate static let doneID = "done"

    /// §2: the bar's tools before the ✓ — a drawing selected Color · Artwork; else editing a text
    /// Font · Colour; else idle Design · Background · Elements · Line art · Reset.
    fileprivate static func tools(editing: Bool, drawingSelected: Bool = false) -> [Tool] {
        if drawingSelected { return lineArtSelectedTools }
        return editing ? [.font, .colour] : [.design, .background, .elements, .lineArt, .reset]
    }

    /// The tools this state's bar draws.
    private var barTools: [Tool] {
        Self.tools(editing: state.editingSlot != nil, drawingSelected: state.selectedLineArtID != nil)
    }
}

/// d2m's capture fixture for the cover control bar (d2m-cover-page.md; §3).
enum CoverToolStripFixture {
    /// The ids of the bar as drawn, in bar order: idle
    /// `["design", "background", "elements", "lineArt", "reset", "done"]`, editing a text
    /// `["font", "colour", "done"]`, a drawing selected `["colour", "artwork", "done"]`.
    static func toolIds(editing: Bool = false, drawingSelected: Bool = false) -> [String] {
        CoverEditorScreen.tools(editing: editing, drawingSelected: drawingSelected).map(\.rawValue)
            + [CoverEditorScreen.doneID]
    }
}

// MARK: - A placed drawing's geometry (page wu)

private extension LineArtLayer.Item {
    /// The box height: `width × h / w`.
    var boxHeight: CGFloat { w > 0 ? width * CGFloat(h / w) : 0 }

    /// The box's axis-aligned bounds, rotation included.
    var bounds: CGRect {
        ActivitiesEditorScreen.rotatedBounds(center: center, size: CGSize(width: width, height: boxHeight),
                                             rotation: .degrees(rotation))
    }

    /// A page point in the box's own axes, from its centre.
    func local(_ point: CGPoint) -> CGPoint {
        let radians = -rotation * .pi / 180
        let dx = point.x - center.x
        let dy = point.y - center.y
        return CGPoint(x: dx * cos(radians) - dy * sin(radians), y: dx * sin(radians) + dy * cos(radians))
    }

    /// This drawing placed elsewhere.
    func placed(center: CGPoint, width: CGFloat, rotation: Double) -> Self {
        .init(id: id, name: name, w: w, h: h, strokes: strokes, color: color, tones: tones,
              center: center, width: width, rotation: rotation)
    }
}

// MARK: - Sample data (the previews' props, single-sourced for the #Preview blocks and the
// capture case)

extension CoverEditorScreen.State {
    /// FLAGGED LITERAL — cover-editor §3: the default ground, solid #1C1C1E (lesson-cover D13);
    /// no token.
    private static let defaultGround = Color(red: 28.0 / 255, green: 28.0 / 255, blue: 30.0 / 255)

    /// §3 `middle`: all three texts (C-173's sample strings), the default ground, no tool
    /// selected, tone `.light`.
    static let middle = Self(
        theme: .middle,
        eyebrow: "DAY 3",
        title: "The Good Shepherd",
        subtitle: "John 10:1-18",
        background: .init(color: defaultGround)
    )

    /// `middle` with one §3 state's differences applied.
    private static func sample(_ change: (inout Self) -> Void) -> Self {
        var state = middle
        change(&state)
        return state
    }

    /// §3 `top`, `center`, `bottom`: one per theme.
    static let top = sample { $0.theme = .numeral }
    static let center = sample { $0.theme = .center }
    static let bottom = sample { $0.theme = .band }

    /// §3 `new-cover`: theme `middle`, `title` and `subtitle` empty; eyebrow "DAY 1".
    static let newCover = sample {
        $0.eyebrow = "DAY 1"
        $0.title = ""
        $0.subtitle = ""
    }

    /// §3 `styled`: each text with its own font and colour (C-173 `Styled texts`) over an image
    /// with a wash (C-173 `Image and wash`: `color-black` at 40%). The image is the catalog's
    /// `john-lazarus-called`.
    static let styled = sample {
        $0.theme = .numeral
        $0.eyebrow = "WEEK ONE"
        $0.eyebrowStyle = .init(font: "mono", color: "#FFD60A")
        $0.titleStyle = .init(font: "serif", color: "#FFD60A")
        $0.subtitleStyle = .init(font: "display", color: "#FFFFFF")
        $0.background.image = URL(string: "http://localhost:5961/api/projects/makeready/images/john-lazarus-called")
            .map { .init(imageURL: $0, focal: CGPoint(x: 0.5, y: 0.5)) }
        $0.background.wash = .init(color: Token.black, opacity: 0.4)
    }

    /// §3 `light-ground`: a light solid background with `toolbarTone = .dark`. The ground is
    /// `color-white-100` (activities-editor's light sample page); the texts are set to #000000
    /// so they read on it.
    static let lightGround = sample {
        $0.background = .init(color: Token.white100)
        $0.eyebrowStyle = .init(color: "#000000")
        $0.titleStyle = .init(color: "#000000")
        $0.subtitleStyle = .init(color: "#000000")
        $0.toolbarTone = .dark
    }

    /// §3 `tool-selected`: `selectedTool = .design`.
    static let toolSelected = sample { $0.selectedTool = .design }

    /// §3 `editing` (kept from the earlier build; no longer a §3 state): `editingSlot = .title`.
    static let editing = sample { $0.editingSlot = .title }

    /// §3 `idle`: the default idle bar.
    static let idle = middle

    /// §3 `typing-title`: `editingSlot = .title`, `sizeValue = 0.5` — Font · Colour | ✓ and the rail.
    static let typingTitle = sample {
        $0.editingSlot = .title
        $0.sizeValue = 0.5
    }

    /// §3 `elements-hidden`: `eyebrowVisible = false`, `subtitleVisible = false` (idle bar) — the
    /// page draws the date line and the subtitle neither as text nor as placeholder.
    static let elementsHidden = sample {
        $0.eyebrowVisible = false
        $0.subtitleVisible = false
    }

    /// §3 `shaped`: the shaped design `arch`, which clips the image (C-173), idle bar. The image is
    /// the catalog's `john-lazarus-called`.
    static let shaped = sample {
        $0.theme = .arch
        $0.background.image = URL(string: "http://localhost:5961/api/projects/makeready/images/john-lazarus-called")
            .map { .init(imageURL: $0, focal: CGPoint(x: 0.5, y: 0.5)) }
    }

    /// §3 `typing-subtitle`: `editingSlot = .subtitle`, `sizeValue = nil` — Font · Colour | ✓, no rail.
    static let typingSubtitle = sample { $0.editingSlot = .subtitle }

    /// §3 per-design state `numeral`: idle bar, `eyebrowIsDay = true`, `day` set.
    static let numeral = sample {
        $0.theme = .numeral
        $0.eyebrowIsDay = true
        $0.day = 3
    }

    /// §3 per-design state `split-date`: the split date-line design, idle bar, `eyebrowIsDay = true`,
    /// `day` set. The image is the catalog's `john-lazarus-called`.
    static let splitDate = sample {
        $0.theme = .split
        $0.eyebrowIsDay = true
        $0.day = 3
        $0.background.image = URL(string: "http://localhost:5961/api/projects/makeready/images/john-lazarus-called")
            .map { .init(imageURL: $0, focal: CGPoint(x: 0.5, y: 0.5)) }
    }

    /// FLAGGED LITERAL — C-173 §4 `summit`'s design: its wash, #1C2A4A at 82%.
    private static let summitWash = Color(red: 28.0 / 255, green: 42.0 / 255, blue: 74.0 / 255)

    /// §3 `summit-idle`: a Summit (line-art) design cover with its default drawing, idle bar. The
    /// ground is the default one under the design's wash.
    static let summitIdle = sample {
        $0.theme = .summit
        $0.background.wash = .init(color: summitWash, opacity: 0.82)
        $0.lineArt = CoverDesign.resolve(id: CoverTheme.summit.rawValue, in: .builtIn).lineArt.map { [$0.item] } ?? []
    }

    /// `summit-idle` with one §3 state's differences applied.
    private static func summit(_ change: (inout Self) -> Void) -> Self {
        var state = summitIdle
        change(&state)
        return state
    }

    /// §3 `drawing-selected`: the drawing selected — box with 8 handles, bar Color · Artwork | ✓.
    static let drawingSelected = summit { $0.selectedLineArtID = $0.lineArt.first?.id }

    /// §3 `drawing-drag-guide`: mid-drag with a guide to the title block engaged — the drawing
    /// dragged 16 wu right, where its left edge meets the title block's (x 31.33 on the 440 × 956
    /// page); the guide runs from the drawing's top (y 268.33) to the title block's bottom (y 679).
    static let drawingDragGuide = summit {
        $0.selectedLineArtID = $0.lineArt.first?.id
        $0.lineArtGesture = $0.lineArt.first.map {
            LineArtGesture(id: $0.id, offset: CGSize(width: 16, height: 0),
                           guides: [.init(from: CGPoint(x: 31.33, y: 268.33), to: CGPoint(x: 31.33, y: 679))])
        }
    }

    /// §3 `drawing-delete-target`: mid-drag with the delete target shown.
    static let drawingDeleteTarget = summit {
        $0.selectedLineArtID = $0.lineArt.first?.id
        $0.lineArtGesture = $0.lineArt.first.map {
            LineArtGesture(id: $0.id, offset: CGSize(width: 0, height: -120), deleteTargetShown: true)
        }
    }

    /// §3 `color-open`: a drawing selected with `selectedTool = .colour`.
    static let colorOpen = summit {
        $0.selectedLineArtID = $0.lineArt.first?.id
        $0.selectedTool = .colour
    }

    /// §3 `placed-drawing`: a non-line-art design (`middle`) with a placed drawing — the library's
    /// Mountain, 200 wu wide (an `object` drawing's placed width, D12), white.
    static let placedDrawing = sample {
        $0.lineArt = CoverDesign.resolve(id: CoverTheme.summit.rawValue, in: .builtIn).lineArt.map {
            [LineArtLayer.Item(id: "placed-1", name: $0.item.name, w: $0.item.w, h: $0.item.h, strokes: $0.item.strokes,
                   color: "#FFFFFF", tones: [], center: CGPoint(x: 220, y: 300), width: 200, rotation: 0)]
        } ?? []
    }

    /// §3 `line-art-disabled`: `lineArtToolEnabled = false` — idle bar with Line art disabled.
    static let lineArtDisabled = sample { $0.lineArtToolEnabled = false }
}

// The device canvas (D22): iphone-16-pro-max, 440 × 956, top inset 59, bottom inset 34. The page
// fills the whole screen, so the insets are real safe areas here, as they are in the app.

#Preview("middle") {
    CoverEditorScreen(state: .middle)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("top") {
    CoverEditorScreen(state: .top)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("center") {
    CoverEditorScreen(state: .center)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("bottom") {
    CoverEditorScreen(state: .bottom)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("new-cover") {
    CoverEditorScreen(state: .newCover)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("styled") {
    CoverEditorScreen(state: .styled)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("light-ground") {
    CoverEditorScreen(state: .lightGround)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("tool-selected") {
    CoverEditorScreen(state: .toolSelected)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("editing") {
    CoverEditorScreen(state: .editing)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("idle") {
    CoverEditorScreen(state: .idle)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("typing-title") {
    CoverEditorScreen(state: .typingTitle)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("typing-subtitle") {
    CoverEditorScreen(state: .typingSubtitle)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("elements-hidden") {
    CoverEditorScreen(state: .elementsHidden)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("shaped") {
    CoverEditorScreen(state: .shaped)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("numeral") {
    CoverEditorScreen(state: .numeral)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("split-date") {
    CoverEditorScreen(state: .splitDate)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("summit-idle") {
    CoverEditorScreen(state: .summitIdle)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("drawing-selected") {
    CoverEditorScreen(state: .drawingSelected)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("drawing-drag-guide") {
    CoverEditorScreen(state: .drawingDragGuide)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("drawing-delete-target") {
    CoverEditorScreen(state: .drawingDeleteTarget)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("color-open") {
    CoverEditorScreen(state: .colorOpen)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("placed-drawing") {
    CoverEditorScreen(state: .placedDrawing)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("line-art-disabled") {
    CoverEditorScreen(state: .lineArtDisabled)
        .safeAreaPadding(.top, 59)
        .safeAreaPadding(.bottom, 34)
        .frame(width: 440, height: 956, alignment: .top)
}
