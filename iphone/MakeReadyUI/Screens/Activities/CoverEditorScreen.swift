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
/// IconButtons, Design · Background · Elements · Reset when nothing is being edited, Font · Colour while a text
/// is, against the left margin, and the ✓ alone against the right — and, while `sizeValue` is set,
/// the C-093 size rail on the trailing edge.
///
/// §3: pure and prop-driven. It holds no state, performs no side effect and reports every action;
/// the container owns the cover document, the lesson title, every panel a tool opens, the reset,
/// and saving.
/// §2 No chrome (OQ-cover-editor-003): no header, back control, rail or chips strip — the app's
/// editor keeps its own around it. The status bar and home indicator are the system's (§1
/// deviation 4).
struct CoverEditorScreen: View {
    /// §3 `Tool` — the bar's tools; the raw values are the tool ids.
    enum Tool: String, CaseIterable {
        case font, colour, background, design, elements, reset
    }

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
        /// §3: the text being edited, or nil when nothing is. Passed to C-173 unchanged, and it
        /// picks the bar state: nil → idle (Design · Background · Elements · Reset | ✓), non-nil → editing
        /// (Font · Colour | ✓). The eyebrow is never a tap target in this screen (D7), so a tap
        /// never sets it to the eyebrow.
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
    }

    let state: State
    /// §3 Callbacks (R-03, R-33): one per action, each a no-op by default. A tool tap calls its
    /// callback and nothing else (OQ-cover-editor-001) — the app's editor presents every panel.
    var onFont: () -> Void = {}
    var onColour: () -> Void = {}
    var onBackground: () -> Void = {}
    /// §3: fired by Design (was Theme). The container opens the Design sheet.
    var onDesign: () -> Void = {}
    /// §3: fired by Elements. The container opens the Elements panel.
    var onElements: () -> Void = {}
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
        // §2: three layers — the page, the size rail, then the bar above both in hit order.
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
                    // C-173 §2 (line-art-editing D14): a line-art design draws its default drawing.
                    lineArt: CoverDesign.of(state.theme).lineArt.map { [$0.item] } ?? [],
                    mode: .editor,
                    editingSlot: state.editingSlot
                ),
                onChangeText: onChangeText,
                onTapText: onTapText,
                onTapPage: onTapPage
            )
            .ui2Element("C-173 CoverPage")
            .ignoresSafeArea(.container)
            .offset(y: -state.pageLift)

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
    /// tools container leading (idle 184 × 40, editing 88 × 40), the ✓ alone in the done container
    /// trailing (40 × 40).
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

    /// §2: Idle: Design · Background · Elements · Reset. Editing: Font · Colour.
    private var toolsContainer: some View {
        HStack(spacing: Strip.gap) {
            ForEach(Array(Self.tools(editing: state.editingSlot != nil).enumerated()), id: \.element) { index, tool in
                IconButton(
                    glyph: Self.glyph(of: tool),
                    tone: .default,
                    style: .plain,
                    // §3: Reset is never selected.
                    selected: tool != .reset && state.selectedTool == tool,
                    accessibilityLabel: Self.label(of: tool),
                    isDisabled: false,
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
            .ui2Element("C-102 IconButton \(Self.tools(editing: state.editingSlot != nil).count + 1)")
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
        case .reset: return .rotateCcw
        }
    }

    /// §3 Accessibility: the tools' labels (C-102 `accessibilityLabel`).
    private static func label(of tool: Tool) -> String {
        switch tool {
        case .font: return "Font"
        case .colour: return "Colour"
        case .background: return "Background"
        case .design: return "Design"
        case .elements: return "Elements"
        case .reset: return "Reset"
        }
    }

    /// §3 Accessibility: the ✓'s label.
    private static let doneLabel = "Done"
    /// §3: the ✓'s id in `CoverToolStripFixture.toolIds`.
    fileprivate static let doneID = "done"

    /// §2: the bar's tools before the ✓ — idle Design · Background · Elements · Reset, editing Font · Colour.
    fileprivate static func tools(editing: Bool) -> [Tool] {
        editing ? [.font, .colour] : [.design, .background, .elements, .reset]
    }
}

/// d2m's capture fixture for the cover control bar (d2m-cover-page.md; §3).
enum CoverToolStripFixture {
    /// The ids of the bar as drawn, in bar order: idle `["design", "background", "elements", "reset", "done"]`,
    /// editing `["font", "colour", "done"]`.
    static func toolIds(editing: Bool = false) -> [String] {
        CoverEditorScreen.tools(editing: editing).map(\.rawValue) + [CoverEditorScreen.doneID]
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
