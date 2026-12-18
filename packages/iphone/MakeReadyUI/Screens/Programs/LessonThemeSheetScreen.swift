//
//  LessonThemeSheetScreen.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from screen lesson-theme-sheet in d2m (§2 layout, §3 states, §4 components).
//  §5 endpoints, cited only — this view calls none: GET /api/design-catalogue ·
//  POST /api/programs/:id/lessons
//  (the catalogue's `lessonThemes[]` list and the create body's `theme` field are API-GAPs in §5).
//  PREVIEW ONLY: referenced by no app screen, route, tab, flag or navigation case.
//

import SwiftUI

/// File scope: a generic type holds no static stored properties.
private enum LessonThemeSheetGeometry {
    // FLAGGED LITERAL — lesson-theme-sheet §1 FL-1: the sheet's top is 70 below the container's
    // top (as C-174), no token.
    static let sheetTop: CGFloat = 70
    // FLAGGED LITERAL — lesson-theme-sheet §1 FL-2: header min height / hit target 44, no token.
    static let minimumHit: CGFloat = 44
    // FLAGGED LITERAL — lesson-theme-sheet §1 FL-3: the example page is 100 × 217 (217:100 is
    // C-174's 852:393 card aspect), no token.
    static let pageWidth: CGFloat = 100
    static let pageHeight: CGFloat = 217
    // FLAGGED LITERAL — lesson-theme-sheet §1 FL-4: list row gap 28, no token.
    static let rowGap: CGFloat = 28
    // FLAGGED LITERAL — lesson-theme-sheet §1 FL-5: page-to-label gap 6, no token.
    static let labelGap: CGFloat = 6
    // FLAGGED LITERAL — lesson-theme-sheet §1 FL-6 (OQ-007, owner): Cancel is SF Pro Text
    // Regular 16 / 21, a per-screen literal — there is no `type-callout` token.
    static let cancelStyle = DesignTextStyle(weight: .regular, size: 16, lineHeight: 21, tracking: 0)
    // FLAGGED LITERAL — lesson-theme-sheet §1 deviation 8: the example page's ring is 1pt, no token.
    static let ringWidth: CGFloat = 1
    // FLAGGED LITERAL — lesson-theme-sheet §2 (owner 2026-12-18): the marked row's example pages
    // take a 2pt `color-accent` ring — C-174's marked-ring width — drawn inside the frame so the
    // rail never clips it; no token.
    static let markedRingWidth: CGFloat = 2

    /// §2 None row: its id — what `onMark` reports and `markedID` matches.
    static let noneID = "lesson-theme-none"
    static let noneTitle = "None"
    static let noneSubtitle = "Every page starts with today's defaults"
    /// §2 Header row.
    static let title = "Lesson theme"
    static let cancelLabel = "Cancel"
    static let selectLabel = "Select"
    /// §2 / OQ-002 (owner: follow the design): C-034's placeholder.
    static let searchPlaceholder = "Search themes"
    /// §3 Load failed (D47).
    static let loadFailedMessage = "Themes couldn't load"
    static let retryLabel = "Retry"
    /// §2 Pages: the five cells in order, the kind `page` is asked for and the label under it.
    static let kinds: [(id: String, label: String)] = [
        ("cover", "Cover"), ("text", "Text"), ("bible", "Bible"), ("poll", "Poll"), ("write", "Write"),
    ]

    /// A type style's line box: its line height, or its size when the token names none.
    static func lineHeight(_ style: DesignTextStyle) -> CGFloat { style.lineHeight ?? style.size }

    /// §2 Head: title line, `space-step-2`, subtitle line (41 with the tokens' line heights —
    /// §1 deviation 2).
    static var headHeight: CGFloat {
        lineHeight(Token.TypeStyle.calloutBold) + Token.Space.step2 + lineHeight(Token.TypeStyle.footnote)
    }

    /// §2 Theme row: head, `space-field-gap`, the page, FL-5, the label line.
    static var themeRowHeight: CGFloat {
        headHeight + Token.Space.fieldGap + pageHeight + labelGap + lineHeight(Token.TypeStyle.caption)
    }
}

/// Lesson theme sheet — the sheet a leader picks a lesson's theme in before the lesson is created
/// (lesson-theme-picker D2): a dim, then a full-width sheet from 70 below the top with its own
/// header row (Cancel · Lesson theme · Select), C-131 SearchFilterHeader with `material: false`
/// (D80) holding three C-035 Menu chips (Group · Look · Tags), and a lazily built list — *None*
/// first, then one row per theme with a sideways-scrolling row of five example pages.
///
/// The screen performs no side effects and reads no store (§3): search text, the chips' labels,
/// the rows, the mark and the load state are inputs, every action is a closure. The example pages
/// are the caller's (`page`, D27) and so is the filter menu (`menu`, D48), which is drawn above
/// the header, C-131 and the list inside the sheet's own layer. Presenting and dismissing are the
/// host's (OQ-004): the screen fills the container it is given, safe areas included, and owns no
/// slide.
///
/// Composed of §4's C-131 (with C-034 and C-130 inside it) and 3 × C-035. The header row, the
/// theme row and the status row are screen-local anatomy (OQ-006, owner).
struct LessonThemeSheetScreen<Page: View>: View {

    /// §3 `rows` entry: `id` is what `onMark` reports and `markedID` / `scrollTo` match.
    struct Row: Identifiable, Equatable {
        let id: String
        let title: String
        let subtitle: String

        init(id: String, title: String, subtitle: String) {
            self.id = id
            self.title = title
            self.subtitle = subtitle
        }
    }

    /// One §3 state's inputs (d2m-sheet.md's interface, verbatim).
    struct State {
        /// C-131 `query`, owned by the caller (R-01). "" shows the placeholder.
        var query: String
        /// The chips' labels: nil = the chip at rest, naming its dimension; set = active with
        /// that label (C-035; D25).
        var groupLabel: String?
        var lookLabel: String?
        var tagsLabel: String?
        /// The theme rows, in display order. *None* is not one of them: it is always first.
        var rows: [Row]
        /// The row whose head shows the check; `noneID` checks *None*; nil = none.
        var markedID: String?
        /// Set → that row is scrolled into view when the screen appears, without animation (D5).
        var scrollTo: String?
        /// §3 Load failed (D47): *None*, then "Themes couldn't load" with Retry. No theme rows.
        var loadFailed: Bool
        /// §3 No match (D25): shown under *None* when `rows` is empty.
        var emptyMessage: String?

        init(
            query: String = "",
            groupLabel: String? = nil,
            lookLabel: String? = nil,
            tagsLabel: String? = nil,
            rows: [Row] = [],
            markedID: String? = nil,
            scrollTo: String? = nil,
            loadFailed: Bool = false,
            emptyMessage: String? = nil
        ) {
            self.query = query
            self.groupLabel = groupLabel
            self.lookLabel = lookLabel
            self.tagsLabel = tagsLabel
            self.rows = rows
            self.markedID = markedID
            self.scrollTo = scrollTo
            self.loadFailed = loadFailed
            self.emptyMessage = emptyMessage
        }
    }

    /// §3 state 5 (Row swiped) as an input, for previews and captures only: which row's pages
    /// open scrolled, and to which kind. It is ephemeral view state in the app (D43), so it is
    /// not part of `State` — the `posed` precedent of ActivitySortScreen and LessonPreviewScreen.
    struct Pose {
        let rowID: String
        let kind: String

        init(rowID: String, kind: String) {
            self.rowID = rowID
            self.kind = kind
        }
    }

    let state: State
    // §3 interactions. Each is an on<Verb> closure with R-03's no-op default; the screen never
    // decides what an action means.
    var onQuery: (String) -> Void          // §3: typing in the field; "" from the clear x
    var onChip: (String) -> Void           // §3: "group" · "look" · "tags"
    var onMark: (String) -> Void           // §3: a tap anywhere on a row, with its id
    var onSelect: () -> Void               // §3: Select (always enabled, D4)
    var onCancel: () -> Void               // §3: Cancel, or a tap on the dim (OQ-004)
    var onRetry: () -> Void                // §3: Retry on the load-failed row
    var posed: Pose?
    /// §2 Menu layer (R-08 slot): the caller's C-036 FilterMenuOverlay, or nothing.
    private let menu: AnyView
    /// §2 Pages (R-08 slot): the example page for a row id and a kind (`cover`, `text`, `bible`,
    /// `poll`, `write`).
    private let page: (String, String) -> Page

    init<Menu: View>(
        state: State,
        onQuery: @escaping (String) -> Void = { _ in },
        onChip: @escaping (String) -> Void = { _ in },
        onMark: @escaping (String) -> Void = { _ in },
        onSelect: @escaping () -> Void = {},
        onCancel: @escaping () -> Void = {},
        onRetry: @escaping () -> Void = {},
        posed: Pose? = nil,
        @ViewBuilder menu: () -> Menu,
        @ViewBuilder page: @escaping (String, String) -> Page
    ) {
        self.state = state
        self.onQuery = onQuery
        self.onChip = onChip
        self.onMark = onMark
        self.onSelect = onSelect
        self.onCancel = onCancel
        self.onRetry = onRetry
        self.posed = posed
        self.menu = AnyView(menu())
        self.page = page
    }

    /// §5: the *None* row's id. (Computed: a generic type cannot hold a stored static.)
    static var noneID: String { LessonThemeSheetGeometry.noneID }

    // MARK: - Body (§2)

    var body: some View {
        // The outer reader keeps the safe areas so their bottom inset is known; the layer itself
        // fills the whole container, safe areas included (§2).
        GeometryReader { outer in
            let bottomSafe = outer.safeAreaInsets.bottom
            GeometryReader { full in
                layer(size: full.size, bottomSafe: bottomSafe)
            }
            .ignoresSafeArea()
        }
    }

    /// §2: the dim over the whole layer, then the sheet from FL-1 below the top to the bottom edge.
    private func layer(size: CGSize, bottomSafe: CGFloat) -> some View {
        ZStack(alignment: .top) {
            Token.scrim
                .contentShape(Rectangle())
                .onTapGesture(perform: onCancel)                  // §3: a tap on the dim (OQ-004)
                .accessibilityHidden(true)
                .ui2Element("Dim")
            sheet(
                width: size.width,
                height: max(0, size.height - LessonThemeSheetGeometry.sheetTop),
                bottomSafe: bottomSafe
            )
            .padding(.top, LessonThemeSheetGeometry.sheetTop)
        }
        .frame(width: size.width, height: size.height, alignment: .top)
    }

    /// §2 Sheet: `color-modal-background` (OQ-003, owner), `radius-modal` top corners, square
    /// bottom, clipping its content — the menu layer included (D48).
    private func sheet(width: CGFloat, height: CGFloat, bottomSafe: CGFloat) -> some View {
        VStack(spacing: 0) {
            header
            searchHeader
            list(bottomSafe: bottomSafe)
        }
        .frame(width: width, height: height, alignment: .top)
        .background {
            Token.modalBackground
                // A tap on the surface is not a tap on the dim.
                .contentShape(Rectangle())
                .onTapGesture {}
        }
        .overlay { menu }                                         // §2 Menu layer (D48, F10)
        .clipShape(UnevenRoundedRectangle(
            topLeadingRadius: Token.Radius.modal,
            topTrailingRadius: Token.Radius.modal,
            style: .continuous
        ))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, onCancel)
        .ui2Element("Sheet")
    }

    // MARK: - §2 Header row (screen-local, OQ-006)

    /// §2: Cancel (leading) · "Lesson theme" (centred on the sheet's width) · Select (trailing);
    /// `space-field-gap` above and below a row at least FL-2 tall — 68.
    private var header: some View {
        ZStack {
            Text(LessonThemeSheetGeometry.title)
                .designTextStyle(Token.TypeStyle.calloutBold)
                .foregroundStyle(Token.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
                .accessibilityAddTraits(.isHeader)
                .ui2Element("Title")
            HStack(spacing: 0) {
                SwiftUI.Button(action: onCancel) {
                    Text(LessonThemeSheetGeometry.cancelLabel)
                        .designTextStyle(LessonThemeSheetGeometry.cancelStyle)
                        .foregroundStyle(Token.textPrimary)
                        .lineLimit(1)
                        // FL-2: the hit target is at least 44 × 44.
                        .frame(
                            minWidth: LessonThemeSheetGeometry.minimumHit,
                            minHeight: LessonThemeSheetGeometry.minimumHit,
                            alignment: .leading
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(LessonThemeSheetGeometry.cancelLabel)
                .accessibilityIdentifier("lesson-theme-cancel")
                .ui2Element("CancelButton")
                Spacer(minLength: Token.Space.fieldGap)
                // §3: Select has no disabled state (D4).
                SwiftUI.Button(action: onSelect) {
                    Text(LessonThemeSheetGeometry.selectLabel)
                        .designTextStyle(Token.TypeStyle.calloutBold)
                        .foregroundStyle(Token.accent)
                        .lineLimit(1)
                        .frame(
                            minWidth: LessonThemeSheetGeometry.minimumHit,
                            minHeight: LessonThemeSheetGeometry.minimumHit,
                            alignment: .trailing
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(LessonThemeSheetGeometry.selectLabel)
                .accessibilityIdentifier("lesson-theme-select")
                .ui2Element("SelectButton")
            }
        }
        .frame(maxWidth: .infinity, minHeight: LessonThemeSheetGeometry.minimumHit)
        .padding(.vertical, Token.Space.fieldGap)
        .padding(.horizontal, Token.Space.pageMargin)
        .ui2Element("Header")
    }

    // MARK: - §2 C-131 SearchFilterHeader

    /// §2: fixed directly under the header row, no top inset (`.underShellTopNav`), and
    /// `material: false` (D80): C-131 paints nothing behind the field and chips, so the sheet's
    /// fill shows. `onSearchActiveChange` and `initiallyFocused` stay at their defaults.
    private var searchHeader: some View {
        SearchFilterHeader(
            query: state.query,
            onQueryChange: onQuery,
            placeholder: LessonThemeSheetGeometry.searchPlaceholder,
            placement: .underShellTopNav,
            material: false
        ) {
            chip("group", resting: "Group", label: state.groupLabel, part: "C-035 FilterChip")
            chip("look", resting: "Look", label: state.lookLabel, part: "C-035 FilterChip 2")
            chip("tags", resting: "Tags", label: state.tagsLabel, part: "C-035 FilterChip 3")
        }
        .ui2Element("C-131 SearchFilterHeader")
    }

    /// §2 chips slot: a C-035 `Menu` chip. nil label → the dimension name, at rest; set → that
    /// label, active. `onTap:` is passed by label — an unlabelled trailing closure on FilterChip
    /// binds to `onSelect`, which a `Menu` chip never fires.
    private func chip(_ dimension: String, resting: String, label: String?, part: String) -> some View {
        // The identifier goes on LAST: `ui2Element` names its own container, and the outermost
        // identifier on an element is the one it reports (§3 Accessibility, D29).
        FilterChip(type: .menu, active: label != nil, label: label ?? resting, onTap: { onChip(dimension) })
            .ui2Element(part)
            .accessibilityIdentifier("lesson-theme-chip-\(dimension)")
    }

    // MARK: - §2 Theme list

    /// §2: a vertical ScrollView over a lazy stack (D27: 100 rows × 5 live pages), scrolling
    /// under the fixed header and C-131. Insets `space-step-4` top, `space-page-margin` leading,
    /// none trailing (the pages bleed), `space-section-gap` + the safe area at the bottom (OQ-005).
    private func list(bottomSafe: CGFloat) -> some View {
        GeometryReader { viewport in
            ScrollViewReader { reader in
                ScrollView(.vertical) {
                    LazyVStack(alignment: .leading, spacing: LessonThemeSheetGeometry.rowGap) {
                        noneRow
                        if state.loadFailed {
                            loadFailedRow
                        } else if state.rows.isEmpty {
                            if let message = state.emptyMessage { emptyRow(message) }
                        } else {
                            ForEach(state.rows) { row in themeRow(row) }
                        }
                    }
                    .padding(.top, Token.Space.step4)
                    .padding(.leading, Token.Space.pageMargin)
                    .padding(.bottom, Token.Space.sectionGap + bottomSafe)
                }
                // §3 On appear: `scrollTo`'s row is brought into view, without animation (D5).
                .onAppear {
                    if let target = openingTarget(viewport: viewport.size.height) {
                        reader.scrollTo(target, anchor: .center)
                    }
                }
            }
        }
        .ui2Element("Theme list")
    }

    /// The row to scroll to on appear: `scrollTo`'s, unless it already sits whole inside the
    /// viewport with the list at its top — decided from layout alone (every row has one height).
    private func openingTarget(viewport: CGFloat) -> String? {
        guard !state.loadFailed, let target = state.scrollTo,
              let index = state.rows.firstIndex(where: { $0.id == target }) else { return nil }
        let step = LessonThemeSheetGeometry.themeRowHeight + LessonThemeSheetGeometry.rowGap
        let rowTop = Token.Space.step4 + LessonThemeSheetGeometry.headHeight
            + LessonThemeSheetGeometry.rowGap + CGFloat(index) * step
        return rowTop + LessonThemeSheetGeometry.themeRowHeight > viewport ? target : nil
    }

    /// §2 None row: always first, a Head and no pages.
    private var noneRow: some View {
        let marked = state.markedID == LessonThemeSheetGeometry.noneID
        return head(
            title: LessonThemeSheetGeometry.noneTitle,
            subtitle: LessonThemeSheetGeometry.noneSubtitle,
            marked: marked
        )
        .modifier(RowButton(
            label: "\(LessonThemeSheetGeometry.noneTitle), \(LessonThemeSheetGeometry.noneSubtitle)",
            identifier: LessonThemeSheetGeometry.noneID,
            marked: marked,
            onTap: { onMark(LessonThemeSheetGeometry.noneID) }
        ))
        .ui2Element("None row")
    }

    /// §2 Theme row: Head, `space-field-gap`, Pages. One button (§3): a tap anywhere on it — its
    /// pages included — marks it; a sideways drag on the pages only scrolls them.
    private func themeRow(_ row: Row) -> some View {
        let marked = state.markedID == row.id
        return VStack(alignment: .leading, spacing: Token.Space.fieldGap) {
            head(title: row.title, subtitle: row.subtitle, marked: marked)
            LessonThemePages(
                rowID: row.id,
                marked: marked,
                page: page,
                openOn: posed?.rowID == row.id ? posed?.kind : nil
            )
        }
        .modifier(RowButton(
            label: "\(row.title), \(row.subtitle)",
            identifier: "lesson-theme-\(row.id)",
            marked: marked,
            onTap: { onMark(row.id) }
        ))
        .ui2Element("Theme row \(row.title)")
    }

    /// §2 Head: the text column and the 24 × 24 mark slot, always reserved.
    private func head(title: String, subtitle: String, marked: Bool) -> some View {
        HStack(spacing: Token.Space.fieldGap) {
            VStack(alignment: .leading, spacing: Token.Space.step2) {
                Text(title)
                    .designTextStyle(Token.TypeStyle.calloutBold)
                    .foregroundStyle(Token.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(height: LessonThemeSheetGeometry.lineHeight(Token.TypeStyle.calloutBold))
                Text(subtitle)
                    .designTextStyle(Token.TypeStyle.footnote)
                    .foregroundStyle(Token.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(height: LessonThemeSheetGeometry.lineHeight(Token.TypeStyle.footnote))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // §2 Mark: the glyph `checkmark-carbon` in `color-accent` when marked, else empty.
            // The check appears without animation (§3 Motion).
            ZStack {
                if marked { Glyph(.checkmarkCarbon, size: .md, tint: Token.accent) }
            }
            .frame(width: GlyphSize.md.points, height: GlyphSize.md.points)
            .ui2Element("Mark")
        }
        .padding(.trailing, Token.Space.pageMargin)
    }

    // MARK: - §2 Status row (OQ-005, owner: the proposed defaults)

    /// §3 No match: the caller's message under *None* — `type-body-sm`, `color-text-secondary`,
    /// wrapping, 16 trailing.
    private func emptyRow(_ message: String) -> some View {
        Text(message)
            .designTextStyle(Token.TypeStyle.bodySm)
            .foregroundStyle(Token.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, Token.Space.pageMargin)
            .ui2Element("Status row")
    }

    /// §3 Load failed (D47): "Themes couldn't load" with a trailing Retry text button —
    /// `type-link`, `color-accent`, hit target at least 44.
    private var loadFailedRow: some View {
        HStack(spacing: Token.Space.fieldGap) {
            Text(LessonThemeSheetGeometry.loadFailedMessage)
                .designTextStyle(Token.TypeStyle.bodySm)
                .foregroundStyle(Token.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            SwiftUI.Button(action: onRetry) {
                Text(LessonThemeSheetGeometry.retryLabel)
                    .designTextStyle(Token.TypeStyle.link)
                    .foregroundStyle(Token.accent)
                    .lineLimit(1)
                    .frame(
                        minWidth: LessonThemeSheetGeometry.minimumHit,
                        minHeight: LessonThemeSheetGeometry.minimumHit,
                        alignment: .trailing
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(LessonThemeSheetGeometry.retryLabel)
            .ui2Element("RetryButton")
        }
        .padding(.trailing, Token.Space.pageMargin)
        .ui2Element("Status row")
    }
}

/// §3 Accessibility: a row is ONE button labelled with its title and subtitle, with the selected
/// trait when marked, under its `lesson-theme-…` identifier. A tap gesture, not a `Button`, so the
/// row's pages keep their sideways scroll.
private struct RowButton: ViewModifier {
    let label: String
    let identifier: String
    let marked: Bool
    let onTap: () -> Void

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityAddTraits(marked ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction(.default, onTap)
            .accessibilityIdentifier(identifier)
    }
}

/// §2 Pages: one row's five example pages — cover · text · bible · poll · write — in a sideways
/// rail with no indicators that bleeds to the sheet's trailing edge. Where it is scrolled to is
/// this row's own ephemeral state (§3 state 5, D43): other rows do not move.
private struct LessonThemePages<Page: View>: View {
    let rowID: String
    /// The row is the marked one: every page takes the 2pt `color-accent` ring (owner 2026-12-18).
    let marked: Bool
    let page: (String, String) -> Page

    /// The kind the rail opens scrolled to (a pose); nil = at its leading edge. After that the
    /// scroll offset is the rail's own.
    let openOn: String?

    /// The rail's opening anchor: the posed kind's place among the five, as a fraction of the
    /// scrollable range — decided once, from layout alone, and holding no scroll state.
    private var openingAnchor: UnitPoint {
        let kinds = LessonThemeSheetGeometry.kinds
        guard let openOn, kinds.count > 1,
              let index = kinds.firstIndex(where: { $0.id == openOn }) else { return .leading }
        return UnitPoint(x: CGFloat(index) / CGFloat(kinds.count - 1), y: 0.5)
    }

    var body: some View {
        HorizontalRail(showsIndicators: false) {
            HStack(alignment: .top, spacing: Token.Space.elementGap) {
                ForEach(LessonThemeSheetGeometry.kinds, id: \.id) { kind in
                    cell(kind: kind.id, label: kind.label)
                }
            }
            .padding(.trailing, Token.Space.pageMargin)           // §2: trailing content inset 16
        }
        .defaultScrollAnchor(openingAnchor)
        .ui2Element("Pages")
    }

    /// §2 Cell: the page frame (FL-3) — `page` fills it, clipped by `radius-card`, under a 1pt
    /// `color-white-10` ring, or a 2pt `color-accent` ring on the marked row (owner 2026-12-18; it
    /// appears without animation, as the check does) — then FL-5 and its label.
    private func cell(kind: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: LessonThemeSheetGeometry.labelGap) {
            Color.clear
                .frame(width: LessonThemeSheetGeometry.pageWidth, height: LessonThemeSheetGeometry.pageHeight)
                .overlay { page(rowID, kind) }
                .clipShape(RoundedRectangle(cornerRadius: Token.Radius.card, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: Token.Radius.card, style: .continuous)
                        .strokeBorder(marked ? Token.accent : Token.white10,
                                      lineWidth: marked ? LessonThemeSheetGeometry.markedRingWidth
                                                        : LessonThemeSheetGeometry.ringWidth)
                }
            Text(label)
                .designTextStyle(Token.TypeStyle.caption)
                .foregroundStyle(Token.textSecondary)
                .lineLimit(1)
                .frame(height: LessonThemeSheetGeometry.lineHeight(Token.TypeStyle.caption))
        }
    }
}

// MARK: - Sample states (one per §3 state; single-sourced for the previews and the capture case)

extension LessonThemeSheetScreen.State {
    /// §3 state 1 — frame 4953:13415: empty query, chips at rest, *Evergreen* marked and in view.
    /// (The frame's third row, "Night Watch", shows no subtitle, so it is left out.)
    static var atRest: Self {
        Self(
            rows: [
                .init(id: "morning-prayer", title: "Morning Prayer",
                      subtitle: "Topics · Daily devotions and quiet mornings"),
                .init(id: "evergreen", title: "Evergreen",
                      subtitle: "Church year · Advent, steady faith, Psalm 1"),
            ],
            markedID: "evergreen",
            scrollTo: "evergreen"
        )
    }

    /// §3 state 2 — frame 4953:13634: query "easter", Group active "Church year", *Easter
    /// Morning* marked.
    static var searchingFiltered: Self {
        Self(
            query: "easter",
            groupLabel: "Church year",
            rows: [
                .init(id: "easter-morning", title: "Easter Morning",
                      subtitle: "Church year · Easter, resurrection and new life"),
                .init(id: "empty-tomb", title: "Empty Tomb",
                      subtitle: "Church year · Easter Sunday: he is risen"),
            ],
            markedID: "easter-morning"
        )
    }

    /// §3 state 3 — no rows and the app's no-match text (D25).
    static var noMatch: Self {
        Self(
            markedID: "evergreen",
            emptyMessage: "No themes match. Try another look or group, or clear the search."
        )
    }

    /// §3 state 4 — the catalogue has no lesson themes (D47); *None* is the marked row.
    static var loadFailed: Self {
        Self(markedID: LessonThemeSheetGeometry.noneID, loadFailed: true)
    }
}

/// The previews' `page`: a plain coloured page (§3 Captures).
private var samplePage: Color { Token.layoutBackground }

/// The previews' `menu` for §3 state 6: the Group menu (D25's five groups, single-select).
private var sampleGroupMenu: some View {
    FilterMenuOverlay(
        options: ["Church year", "Topics", "Scripture", "People", "Moods & places"]
            .map { FilterMenuOverlay.Option(id: $0, label: $0) },
        selectionMode: .single,
        selectedIDs: []
    )
    .filterMenuPresentation(isPresented: true)
}

// The screen fills its container, safe areas included (§2), so each preview is the device frame
// itself — 440 × 956 — not a padded page.

#Preview("At rest") {
    LessonThemeSheetScreen(state: .atRest, menu: {}, page: { _, _ in samplePage })
        .frame(width: 440, height: 956)
}

#Preview("Searching / filtered") {
    LessonThemeSheetScreen(state: .searchingFiltered, menu: {}, page: { _, _ in samplePage })
        .frame(width: 440, height: 956)
}

#Preview("No match") {
    LessonThemeSheetScreen(state: .noMatch, menu: {}, page: { _, _ in samplePage })
        .frame(width: 440, height: 956)
}

#Preview("Load failed") {
    LessonThemeSheetScreen(state: .loadFailed, menu: {}, page: { _, _ in samplePage })
        .frame(width: 440, height: 956)
}

#Preview("Row swiped") {
    LessonThemeSheetScreen(
        state: .atRest,
        posed: .init(rowID: "morning-prayer", kind: "poll"),
        menu: {},
        page: { _, _ in samplePage }
    )
    .frame(width: 440, height: 956)
}

#Preview("Menu open") {
    LessonThemeSheetScreen(state: .atRest, menu: { sampleGroupMenu }, page: { _, _ in samplePage })
        .frame(width: 440, height: 956)
}
