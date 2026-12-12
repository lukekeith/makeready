//
//  CoverPage.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-173-coverpage in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// C-173 CoverPage — the lesson cover page, laid out by its theme.
///
/// §2 Units: a page of the activity pager, so it composes in C-091's 440-wide reference space of
/// width units (wu); every length below is in wu and C-091 scales the page by `width / 440`.
/// `thumbnail` mode is therefore the same drawing at a smaller width.
///
/// §2 Layers: the ground is C-091 ActivityCanvas's, from `background` (this view draws none of its
/// own); the eyebrow, the title and the subtitle are each a C-092 CanvasTextObject placed by this
/// page (`pageLaidOut`, locked). The theme alone sets each text's position, alignment and weight
/// (SPEC D5); a `TextStyle` sets the face and the colour, and for the title and subtitle the size.
///
/// Disclosed R-16 exception (§1 deviation 3, the one C-091 carries): it paints its own ground and
/// fills the height it is given — the page is exactly the viewport, never scrolls, never grows.
///
/// Controlled and stateless (R-01, R-02, R-04): the caller resolves every string (the automatic
/// "DAY n" included) and the background; a tap on a text in `editor` leaves through `onTapText`.
///
/// §2 Editing in place (owner ruling 2026-12-12; `editor` only): the text `editingSlot` names is
/// drawn in C-092's editing state, in the place its theme draws it, and each edit leaves through
/// `onChangeText`; the caller stores the string and passes it back as the text prop.
///
/// OQ-C-173-004 (owner, 2026-12-11) overrides R-05 for this row: the §4 values arrive in one
/// `State` struct, with `onChangeText` and `onTapText` beside it.
struct CoverPage: View {
    /// §4 `mode` (R-06, nested per R-36).
    enum Mode {
        /// No placeholders, no taps.
        case player
        /// Placeholders for an empty title and subtitle; each drawn text taps.
        case editor
        /// A placeholder for an empty title only; no taps.
        case thumbnail
    }

    /// §4 `Slot` — which text a tap landed on.
    enum Slot {
        case eyebrow, title, subtitle
    }

    /// §4 `TextStyle` — the face, the colour and (title and subtitle only) the point size of one
    /// text; the weight is never a prop (SPEC D5, D6; size per cover-editor-polish D4/D17).
    struct TextStyle {
        /// A font key from C-092's set; nil or an unknown key draws C-092's default face (`sans`).
        var font: String?
        /// A `#RRGGBB` hex string; nil (or an unreadable one) draws `color-white-100` (SPEC D13).
        var color: String?
        /// A point size in wu for the title and subtitle; nil draws the theme's (40 / 18). Drawn
        /// exactly as given — never clamped. Ignored for the eyebrow, which stays 13.
        var size: CGFloat?

        init(font: String? = nil, color: String? = nil, size: CGFloat? = nil) {
            self.font = font
            self.color = color
            self.size = size
        }
    }

    /// §4's values, in the contract's order (OQ-C-173-004).
    struct State {
        /// §4 `theme` — which of the four layouts to draw. C-172 declares the enum.
        var theme: CoverTheme
        /// §4 `eyebrow` — the small line, already resolved by the caller (SPEC D7).
        var eyebrow: String
        /// §4 `title` — the lesson title; empty when the lesson has none (SPEC D8).
        var title: String
        /// §4 `subtitle` — may be empty.
        var subtitle: String
        /// §4 — face, colour and (title, subtitle) size of each text; an empty style is the
        /// design's default (R-07).
        var eyebrowStyle = TextStyle()
        var titleStyle = TextStyle()
        var subtitleStyle = TextStyle()
        /// §4 `background` — the ground, C-091's type.
        var background: ActivityCanvas<AnyView>.Background
        /// §4 `mode`.
        var mode: Mode
        /// §4 `editingSlot` — controlled: the one text being edited in place, or nil for none.
        /// Only honoured in `editor`; ignored in `player` and `thumbnail` (R-01, R-02).
        var editingSlot: Slot?
    }

    /// §4 Statics.
    static let titlePlaceholder = "Title"
    static let subtitlePlaceholder = "Subtitle"

    /// OQ-C-173-004: the §4 values.
    let state: State
    /// §4 `onChangeText` — the slot being edited and its new full string, on every edit (R-03,
    /// R-33). Never fires outside `editor` or for a slot that is not `editingSlot`. No render
    /// effect; defaulted to a no-op.
    var onChangeText: (Slot, String) -> Void = { _, _ in }
    /// §4 `onTapText` — a tap on a text in `editor`, with its slot (R-03, R-33). Never fires in
    /// `player` or `thumbnail`. No render effect; defaulted to a no-op.
    var onTapText: (Slot) -> Void = { _ in }
    /// §4 (cover-preview-mode, owner walk 2026-12-12): a tap on the page that is not on a text, in
    /// `editor` only (R-03, R-33). The container ends the text being edited. Never fires in
    /// `player` or `thumbnail`.
    var onTapPage: () -> Void = {}

    /// C-173 §2's geometry, in wu (OQ-C-173-002, ratified by the owner 2026-12-11).
    private enum Geometry {
        /// FLAGGED LITERAL — C-173 §2: side inset 24 each side (C-091's edit-slot inset), text width 392.
        static let sideInset: CGFloat = 24
        /// FLAGGED LITERAL — C-173 §2: a top-placed text starts at y 107 (C-091's `T`).
        static let topAnchor: CGFloat = 107
        /// FLAGGED LITERAL — C-173 §2: a bottom-placed text ends 85 above the page bottom (C-091's `B`).
        static let bottomAnchor: CGFloat = 85
        /// FLAGGED LITERAL — C-173 §2: eyebrow size 13, one line.
        static let eyebrowSize: CGFloat = 13
        static let eyebrowLines = 1
        /// FLAGGED LITERAL — C-173 §2: title default size 40, at most 4 lines at any size.
        static let titleSize: CGFloat = 40
        static let titleLines = 4
        /// FLAGGED LITERAL — C-173 §2: subtitle default size 18, at most 4 lines at any size.
        static let subtitleSize: CGFloat = 18
        static let subtitleLines = 4
        /// FLAGGED LITERAL — C-173 §2 Interaction: a text's hit area is at least 44 wu tall.
        static let minimumHit: CGFloat = 44
        /// FLAGGED LITERAL — OQ-C-173-003 ruling: a placeholder is its text's colour at 50% opacity.
        static let placeholderOpacity: Double = 0.5
    }

    /// What one slot draws: its text, or the placeholder standing for it.
    private struct Drawn {
        let text: String
        let isPlaceholder: Bool
    }

    var body: some View {
        // §5: C-091 as a fixed page that takes no gesture of its own in any mode — its `viewer`
        // window with no scroll offset and no content extent is exactly the viewport, anchored at
        // the top so page y 0 is viewport y 0.
        ActivityCanvas<AnyView>(
            background: state.background,
            mode: .viewer,
            content: { AnyView(texts) },
            verticalAnchor: .top
        )
        .ui2Element("CoverPage")
    }

    // MARK: - §2 Theme layouts

    /// The three texts in C-091's slot, which is the page: 440 wu wide, the viewport tall.
    private var texts: some View {
        themeLayout
            .padding(.horizontal, Geometry.sideInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // §4 `onTapPage`: in `editor`, a tap target behind the texts takes what they don't.
            .background {
                if state.mode == .editor {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture(perform: onTapPage)
                        .accessibilityHidden(true)
                }
            }
            // §2 Interaction: nothing is tappable in `player` and `thumbnail`.
            .allowsHitTesting(state.mode == .editor)
    }

    @ViewBuilder
    private var themeLayout: some View {
        switch state.theme {
        case .middle:
            // One block, vertically centred on the page; the eyebrow directly above the title.
            // A text that draws nothing takes no space, so the block re-centres.
            VStack(alignment: .leading, spacing: Token.Space.elementGap) {
                text(.eyebrow)
                titleBlock
            }
            .frame(maxHeight: .infinity, alignment: .center)
        case .top:
            // Title and subtitle top-left, eyebrow bottom-left.
            VStack(alignment: .leading, spacing: 0) {
                titleBlock
                Spacer(minLength: Token.Space.elementGap)
                text(.eyebrow)
            }
            .padding(.top, Geometry.topAnchor)
            .padding(.bottom, Geometry.bottomAnchor)
        case .center:
            // Title and subtitle one block, centred on the page; eyebrow bottom-centre.
            ZStack {
                titleBlock
                    .frame(maxHeight: .infinity, alignment: .center)
                text(.eyebrow)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, Geometry.bottomAnchor)
            }
        case .bottom:
            // Eyebrow top-left, title and subtitle bottom-left.
            VStack(alignment: .leading, spacing: 0) {
                text(.eyebrow)
                Spacer(minLength: Token.Space.elementGap)
                titleBlock
            }
            .padding(.top, Geometry.topAnchor)
            .padding(.bottom, Geometry.bottomAnchor)
        }
    }

    /// §2: in every theme the subtitle sits directly below the title, `space-element-gap` apart —
    /// one stacked block at every size: its height is the two drawn heights plus the gap, and the
    /// theme places it as a whole, so a large title or subtitle grows it and never overlaps.
    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: Token.Space.elementGap) {
            text(.title)
            text(.subtitle)
        }
    }

    // MARK: - §2 Empty texts

    /// §2 Editing in place: whether this slot is the text being edited — `editor` only.
    private func isEdited(_ slot: Slot) -> Bool {
        state.mode == .editor && state.editingSlot == slot
    }

    /// §2 Empty texts (SPEC D8): what a slot draws in this mode; nil = nothing, and no space.
    /// §2 Editing in place: the text being edited always draws, as the caller's own string — an
    /// empty one shows C-092's editing state for an empty text, never this page's placeholder.
    private func drawn(_ slot: Slot) -> Drawn? {
        if isEdited(slot) {
            switch slot {
            case .eyebrow: return Drawn(text: state.eyebrow, isPlaceholder: false)
            case .title: return Drawn(text: state.title, isPlaceholder: false)
            case .subtitle: return Drawn(text: state.subtitle, isPlaceholder: false)
            }
        }
        switch slot {
        case .eyebrow:
            return state.eyebrow.isEmpty ? nil : Drawn(text: state.eyebrow, isPlaceholder: false)
        case .title:
            if !state.title.isEmpty { return Drawn(text: state.title, isPlaceholder: false) }
            return state.mode == .player ? nil : Drawn(text: Self.titlePlaceholder, isPlaceholder: true)
        case .subtitle:
            if !state.subtitle.isEmpty { return Drawn(text: state.subtitle, isPlaceholder: false) }
            return state.mode == .editor ? Drawn(text: Self.subtitlePlaceholder, isPlaceholder: true) : nil
        }
    }

    // MARK: - §2 layer 2: one text

    /// One text as a C-092, page-laid-out and locked: `viewer` mode in `player` and `thumbnail`,
    /// `editor` mode with `onTap` in `editor` (§5). A placeholder is passed to C-092 as its text
    /// and laid out exactly as the text it stands for. §2 Editing in place: the text
    /// `editingSlot` names is in C-092's editing state (caret, keyboard, wraps as typed) — still
    /// page-laid-out, so nothing about it can be dragged, resized or rotated — and reports each
    /// edit through `onChangeText`; the other two stay locked.
    @ViewBuilder
    private func text(_ slot: Slot) -> some View {
        if let drawn = drawn(slot) {
            let style = style(of: slot)
            let fill = color(of: style)
            let isEdited = isEdited(slot)
            CanvasTextObject(
                text: drawn.text,
                onChange: { onChangeText(slot, $0) },
                mode: state.mode == .editor ? .editor : .viewer,
                font: font(of: style),
                weight: weight(of: slot),
                size: size(of: slot),
                color: drawn.isPlaceholder ? fill.opacity(Geometry.placeholderOpacity) : fill,
                alignment: state.theme == .center ? .center : .left,
                pageLaidOut: true,
                editing: isEdited,
                isLocked: !isEdited,
                onTap: { onTapText(slot) }
            )
            // §2: the eyebrow is one line, the title and subtitle wrap to at most 4, then
            // tail-truncate.
            .lineLimit(lineLimit(of: slot))
            .truncationMode(.tail)
            // §2 Interaction: the hit area is at least 44 wu tall. The taller target hangs behind
            // the text and takes no layout space, so the texts keep their theme positions. The
            // text being edited takes its taps as caret placement and never calls `onTapText`.
            .background {
                if state.mode == .editor && !isEdited {
                    Color.clear
                        .frame(minHeight: Geometry.minimumHit)
                        .contentShape(Rectangle())
                        .onTapGesture { onTapText(slot) }
                        .accessibilityHidden(true)
                }
            }
            .modifier(SlotAccessibility(
                slot: slot,
                text: drawn.text,
                isEditor: state.mode == .editor,
                isEdited: isEdited,
                onTap: { onTapText(slot) }
            ))
            .ui2Element(elementName(of: slot, isPlaceholder: drawn.isPlaceholder))
        }
    }

    /// §2's anatomy names; a placeholder says so.
    private func elementName(of slot: Slot, isPlaceholder: Bool) -> String {
        switch slot {
        case .eyebrow: return "Eyebrow"
        case .title: return isPlaceholder ? "Title placeholder" : "Title"
        case .subtitle: return isPlaceholder ? "Subtitle placeholder" : "Subtitle"
        }
    }

    private func style(of slot: Slot) -> TextStyle {
        switch slot {
        case .eyebrow: return state.eyebrowStyle
        case .title: return state.titleStyle
        case .subtitle: return state.subtitleStyle
        }
    }

    /// §2: one default size per text across all four themes; §4 `TextStyle.size` overrides the
    /// title's and the subtitle's, unclamped. The eyebrow ignores it.
    private func size(of slot: Slot) -> CGFloat {
        switch slot {
        case .eyebrow: return Geometry.eyebrowSize
        case .title: return state.titleStyle.size ?? Geometry.titleSize
        case .subtitle: return state.subtitleStyle.size ?? Geometry.subtitleSize
        }
    }

    /// §2: eyebrow `medium`, title `bold`, subtitle `regular`.
    private func weight(of slot: Slot) -> CanvasTextObject.Weight {
        switch slot {
        case .eyebrow: return .medium
        case .title: return .bold
        case .subtitle: return .regular
        }
    }

    private func lineLimit(of slot: Slot) -> Int {
        switch slot {
        case .eyebrow: return Geometry.eyebrowLines
        case .title: return Geometry.titleLines
        case .subtitle: return Geometry.subtitleLines
        }
    }

    /// §4 `TextStyle.font`: a key from C-092's set; nil or an unknown key draws `sans`.
    private func font(of style: TextStyle) -> CanvasTextObject.Font {
        switch style.font {
        case "display": return .display
        case "serif": return .serif
        case "mono": return .mono
        case "classic": return .classic
        default: return .sans
        }
    }

    /// §4 `TextStyle.color`: `#RRGGBB`; nil or unreadable draws `color-white-100` (SPEC D13).
    private func color(of style: TextStyle) -> Color {
        guard let raw = style.color else { return Token.white100 }
        let hex = raw.hasPrefix("#") ? String(raw.dropFirst()) : raw
        guard hex.count == 6, let rgb = UInt32(hex, radix: 16) else { return Token.white100 }
        return Color(
            red: Double((rgb >> 16) & 0xff) / 255,
            green: Double((rgb >> 8) & 0xff) / 255,
            blue: Double(rgb & 0xff) / 255
        )
    }

    /// §2 Accessibility (R-17). `editor`: each text is a button labelled "Small line", "Title" or
    /// "Subtitle" with the drawn text as its value; the text being edited is C-092's text field
    /// with the same label. Otherwise the title carries the header trait and the texts read
    /// eyebrow, title, subtitle whatever the theme.
    private struct SlotAccessibility: ViewModifier {
        let slot: Slot
        let text: String
        let isEditor: Bool
        let isEdited: Bool
        let onTap: () -> Void

        private var label: String {
            switch slot {
            case .eyebrow: return "Small line"
            case .title: return "Title"
            case .subtitle: return "Subtitle"
            }
        }

        private var readingOrder: Double {
            switch slot {
            case .eyebrow: return 3
            case .title: return 2
            case .subtitle: return 1
            }
        }

        func body(content: Content) -> some View {
            if isEdited {
                content
                    .accessibilityLabel(label)
                    .accessibilitySortPriority(readingOrder)
            } else if isEditor {
                content
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(label)
                    .accessibilityValue(text)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction(.default, onTap)
                    .accessibilitySortPriority(readingOrder)
            } else {
                content
                    .accessibilityAddTraits(slot == .title ? .isHeader : [])
                    .accessibilitySortPriority(readingOrder)
            }
        }
    }
}
