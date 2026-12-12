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
/// whole screen, under a floating strip of three C-102 IconButtons — Background · Theme · ✓ when
/// nothing is being edited, Font · Colour · ✓ while a text is.
///
/// §3: pure and prop-driven. It holds no state, performs no side effect and reports every action;
/// the container owns the cover document, the lesson title, every panel a tool opens, and saving.
/// §2 No chrome (OQ-cover-editor-003): no header, back control, rail or chips strip — the app's
/// editor keeps its own around it. The status bar and home indicator are the system's (§1
/// deviation 4).
struct CoverEditorScreen: View {
    /// §3 `Tool` — the strip's tools; the raw values are the tool ids.
    enum Tool: String, CaseIterable {
        case font, colour, background, theme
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
        /// §3: the text being edited, or nil when nothing is. Passed to C-173 unchanged, and it
        /// picks the strip state: nil → idle (Background · Theme · ✓), non-nil → editing
        /// (Font · Colour · ✓).
        var editingSlot: CoverPage.Slot?
        /// §3: `.dark` draws every tool glyph in `color-black` for a light ground; the container
        /// computes it from the background (relative luminance ≥ 0.5 gives `.dark`).
        var toolbarTone: ToolbarTone = .light
        /// §3 (OQ-cover-editor-002): the tool whose panel the container has open draws C-102's
        /// `selected` look; nil draws all unselected. The ✓ is never selected.
        var selectedTool: Tool?
        /// §3 (cover-preview-mode, owner walk 2026-12-12): how far the page layer is drawn moved up,
        /// in points, so the container can lift the text being edited above the keyboard. The strip
        /// stays where it is. 0 draws the page in place.
        var pageLift: CGFloat = 0
        /// §3 (cover-preview-mode, owner walk 2026-12-12): how far the strip is drawn moved up, in
        /// points, so the container can seat it on the keyboard's top while a text is typed, as a
        /// text page's tool bar rides the keyboard. 0 draws it in place.
        var stripLift: CGFloat = 0
    }

    let state: State
    /// §3 Callbacks (R-03, R-33): one per action, each a no-op by default. A tool tap calls its
    /// callback and nothing else (OQ-cover-editor-001) — the app's editor presents every panel.
    var onFont: () -> Void = {}
    var onColour: () -> Void = {}
    var onBackground: () -> Void = {}
    var onTheme: () -> Void = {}
    /// §3: fired by the ✓. The container ends the edit and returns the page to Preview.
    var onDone: () -> Void = {}
    /// §3: a tap on a text of the page, placeholder included, forwarded from C-173 unchanged.
    var onTapText: (CoverPage.Slot) -> Void = { _ in }
    /// §3: an edit of the text being edited, forwarded from C-173 unchanged.
    var onChangeText: (CoverPage.Slot, String) -> Void = { _, _ in }
    /// §3: a tap on the page that is not on a text, forwarded from C-173 unchanged.
    var onTapPage: () -> Void = {}

    /// §2's strip geometry — the container `activities-editor` §15.1 draws.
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
    }

    var body: some View {
        // §2: two layers — the page, then the strip above it in hit order.
        ZStack(alignment: .bottom) {
            // §2 layer 1: the page is exactly the viewport, under the status bar and the home
            // indicator. It paints its own ground, so the screen paints none.
            CoverPage(
                state: .init(
                    theme: state.theme,
                    eyebrow: state.eyebrow,
                    title: state.title,
                    subtitle: state.subtitle,
                    eyebrowStyle: state.eyebrowStyle,
                    titleStyle: state.titleStyle,
                    subtitleStyle: state.subtitleStyle,
                    background: state.background,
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

            // §2 layer 2: centred, hugging its tools, its bottom edge `space-page-margin` above
            // the bottom safe area.
            strip
                .padding(.bottom, Token.Space.pageMargin)
                .offset(y: -state.stripLift)
        }
    }

    // MARK: - §2 layer 2: the cover tool strip

    /// §2: one container — 3 tools × 32 + 2 gaps × 16 + 2 × 4 padding = 136 × 40, in both strip
    /// states. Idle: Background · Theme · ✓. Editing: Font · Colour · ✓. The ✓ is last in both.
    private var strip: some View {
        HStack(spacing: Strip.gap) {
            ForEach(Array(Self.tools(editing: state.editingSlot != nil).enumerated()), id: \.element) { index, tool in
                IconButton(
                    glyph: Self.glyph(of: tool),
                    tone: .default,
                    style: .plain,
                    selected: state.selectedTool == tool,
                    accessibilityLabel: Self.label(of: tool),
                    isDisabled: false,
                    toolbarTone: state.toolbarTone,
                    onTap: { tap(tool) }
                )
                .frame(width: Strip.toolSize, height: Strip.toolSize)
                .ui2Element(index == 0 ? "C-102 IconButton" : "C-102 IconButton \(index + 1)")
            }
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
            .ui2Element("C-102 IconButton 3")
        }
        .padding(Strip.padding)
        .background {
            // FLAGGED LITERAL — cover-editor §1 deviation 3: the system ultra-thin material; no
            // `material` token family exists. The container is `activities-editor` §15.1's, so
            // its scheme follows the tone as that container's does (§26.3): the dark material
            // under `.light` glyphs, the light one under `.dark` glyphs.
            RoundedRectangle(cornerRadius: Strip.radius)
                .fill(.ultraThinMaterial)
                .environment(\.colorScheme, state.toolbarTone == .dark ? .light : .dark)
        }
        // §3 Accessibility: the tools read left to right, after the page.
        .accessibilityElement(children: .contain)
        .ui2Element("Cover tool strip")
    }

    /// §3: a tool tap calls that tool's callback, once, and changes nothing the screen draws.
    private func tap(_ tool: Tool) {
        switch tool {
        case .font: onFont()
        case .colour: onColour()
        case .background: onBackground()
        case .theme: onTheme()
        }
    }

    /// §2 Tool glyphs (library glyphs). `color-sphere` is full colour and keeps its gradient.
    private static func glyph(of tool: Tool) -> GlyphName {
        switch tool {
        case .font: return .textFont
        case .colour: return .colorSphere
        case .background: return .image
        case .theme: return .layoutDashboard
        }
    }

    /// §3 Accessibility: the tools' labels (C-102 `accessibilityLabel`).
    private static func label(of tool: Tool) -> String {
        switch tool {
        case .font: return "Font"
        case .colour: return "Colour"
        case .background: return "Background"
        case .theme: return "Theme"
        }
    }

    /// §3 Accessibility: the ✓'s label.
    private static let doneLabel = "Done"
    /// §3: the ✓'s id in `CoverToolStripFixture.toolIds`.
    fileprivate static let doneID = "done"

    /// §2: the strip's tools before the ✓ — idle Background · Theme, editing Font · Colour.
    fileprivate static func tools(editing: Bool) -> [Tool] {
        editing ? [.font, .colour] : [.background, .theme]
    }
}

/// d2m's capture fixture for the cover tool strip (d2m-cover-page.md; §3).
enum CoverToolStripFixture {
    /// The ids of the strip as drawn, in strip order: idle `["background", "theme", "done"]`,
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
    static let top = sample { $0.theme = .top }
    static let center = sample { $0.theme = .center }
    static let bottom = sample { $0.theme = .bottom }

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
        $0.theme = .top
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

    /// §3 `tool-selected`: `selectedTool = .theme`.
    static let toolSelected = sample { $0.selectedTool = .theme }

    /// §3 `editing`: `editingSlot = .title` — the strip shows Font · Colour · ✓.
    static let editing = sample { $0.editingSlot = .title }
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
