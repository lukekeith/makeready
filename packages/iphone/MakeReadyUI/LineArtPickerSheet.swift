//
//  LineArtPickerSheet.swift
//  MakeReadyUI
//
//  Built from C-180-line-art-picker-sheet in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// C-180 LineArtPickerSheet — the tall sheet for choosing a line-art drawing: C-174 ThemeSheet's
/// dim, sheet and Cancel · "Line art" · Select header (OQ-C-180-1: followed value for value, not
/// consumed), then a C-034 search field, a C-130 rail of C-035 tag chips and a 3-column grid of
/// drawings, each a C-179 LineArtLayer in the page's line colour on the page's ground.
///
/// Pure (R-04, R-19): it does not search, filter, load or retry. A tap on a drawing only marks it
/// (`onMark`); Select, Cancel and Retry are the caller's to act on.
struct LineArtPickerSheet: View {

    /// §4 row 1 (R-06, R-18, R-36): what the body shows.
    enum Phase { case loading, ready, noMatch, failed }

    /// §4 `Item` (R-36): one drawing of the grid.
    struct Item: Identifiable, Equatable {
        /// What `onMark` reports and `markedID` matches (the library key).
        let id: String
        /// The label under the tile and the cell's accessibility label.
        let name: String
        /// The drawing's own viewBox.
        let w: Double
        let h: Double
        /// The drawing's paths, C-179's type, in draw order.
        let strokes: [LineArtLayer.Stroke]
        /// `#RRGGBB` — the page's line colour the drawing is shown in.
        let color: String
        /// `#RRGGBB` — the page's ground the tile is filled with.
        let ground: String
    }

    /// §4 row 1 — what the body shows.
    let phase: Phase
    /// §4 row 2 — the search text, caller-owned (R-01); "" shows the placeholder.
    let search: String
    /// §4 row 3 — the tag chips, in display order; empty draws no rail.
    let tags: [String]
    /// §4 row 4 — the tag whose chip is active; nil = none. Caller-owned (R-01).
    let activeTag: String?
    /// §4 row 5 — the drawings shown in `ready`, in display order; ignored in every other phase.
    let items: [Item]
    /// §4 row 6 — the id whose cell carries the ring; nil = none. Caller-owned (R-01).
    let markedID: String?
    /// §4 row 7 — false slides the sheet out, then calls `onHidden`.
    var visible: Bool = true
    /// §4 row 8 — the search text changed; "" when cleared (R-03, R-33).
    var onSearch: (String) -> Void = { _ in }
    /// §4 row 9 — a chip was tapped: its tag, or nil when the active chip was tapped.
    var onTag: (String?) -> Void = { _ in }
    /// §4 row 10 — a cell was tapped, with its id; it only marks.
    var onMark: (String) -> Void = { _ in }
    /// §4 row 11 — Select was tapped (never while disabled).
    var onSelect: () -> Void = {}
    /// §4 row 12 — Cancel, a tap on the dim, a header drag past the threshold, or the escape gesture.
    var onCancel: () -> Void = {}
    /// §4 row 13 — Retry was tapped in `failed`.
    var onRetry: () -> Void = {}
    /// §4 row 14 — the slide-out finished.
    var onHidden: () -> Void = {}

    /// Ephemeral (R-02): the slide's phase and the header drag.
    @State private var shown = false
    @GestureState(resetTransaction: Transaction(animation: ActionMenuMotion.slide))
    private var drag: CGFloat = 0
    @Environment(\.ui2ElementCollecting) private var capturing

    private enum Geometry {
        /// FLAGGED LITERAL — C-180 §2 FL-1 (C-174's): the sheet's top sits 70 below the container's top.
        static let sheetTop: CGFloat = 70
        /// FLAGGED LITERAL — C-180 §2 FL-3 (C-174's): the header is at least 44 tall, and Cancel's
        /// and Select's hit targets are at least 44 × 44, centred on their labels.
        static let minimumHit: CGFloat = 44
        /// FLAGGED LITERAL — C-180 §2 (C-174's): the idle ring is 1pt, the marked ring 2pt outside the tile.
        static let idleRing: CGFloat = 1
        static let markedRing: CGFloat = 2
        /// C-180 §2: three flexible columns.
        static let columns = 3
        /// FLAGGED LITERAL — C-180 §2: the 12 placeholder cells of `loading` (4 rows).
        static let placeholderCount = 12
        /// FLAGGED LITERAL — C-180 §2 (D12): 200 wu, the placed width of an `object` drawing.
        static let placedWidth: CGFloat = 200
        /// FLAGGED LITERAL — C-180 §2 (C-179's artwork constant): 440 wu, the layer's width.
        static let layerWidth: CGFloat = 440
        /// The most an upward pull lifts the sheet (ActionMenuMotion.dragOffset): the surface runs
        /// this far past the bottom edge, so a pull never uncovers it (C-174's mechanism).
        static let overpull: CGFloat = 16
    }

    /// §2 Select: enabled when a drawing is marked and the phase is `ready` or `noMatch`.
    private var selectEnabled: Bool {
        markedID != nil && (phase == .ready || phase == .noMatch)
    }

    /// §2 Search: the field is drawn disabled in `loading` and `failed`.
    private var searchEnabled: Bool {
        phase == .ready || phase == .noMatch
    }

    var body: some View {
        // The outer reader keeps the safe areas so their bottom inset is known; the layer itself
        // fills the whole container, safe areas included (§2 Sizing).
        GeometryReader { outer in
            let bottomSafe = outer.safeAreaInsets.bottom
            GeometryReader { full in
                layer(size: full.size, bottomSafe: bottomSafe)
            }
            .ignoresSafeArea()
        }
        .allowsHitTesting(visible)
        .onAppear {
            // The capture harness snapshots at once, so a captured preview shows the sheet at
            // rest (presented) rather than the first frame of its slide-up (C-174's mechanism).
            if capturing { shown = true; return }
            withAnimation(ActionMenuMotion.slide) { shown = true }
        }
        .onChange(of: visible) { _, nowVisible in
            // Re-presented mid slide-out: slide back up from wherever it is.
            guard !nowVisible else {
                withAnimation(ActionMenuMotion.slide) { shown = true }
                return
            }
            withAnimation(ActionMenuMotion.slide) {
                shown = false
            } completion: {
                onHidden()
            }
        }
        .ui2Element("LineArtPickerSheet")
    }

    // MARK: - Layer

    private func layer(size: CGSize, bottomSafe: CGFloat) -> some View {
        let sheetHeight = max(0, size.height - Geometry.sheetTop)
        return ZStack(alignment: .top) {
            Token.scrim
                .opacity(shown ? 1 : 0)
                .contentShape(Rectangle())
                .onTapGesture(perform: onCancel)
                .accessibilityHidden(true)
                .ui2Element("Dim")
            sheet(width: size.width, height: sheetHeight, bottomSafe: bottomSafe)
                .padding(.top, Geometry.sheetTop)
                .visualEffect { [shown, drag] effect, _ in
                    effect.offset(y: (shown ? 0 : sheetHeight + Geometry.overpull) + drag)
                }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
    }

    /// §2 Sheet: `color-modal-background`, `radius-modal` top corners, square bottom. The header,
    /// the field and the rail stay fixed; only the grid scrolls, clipped by the sheet.
    private func sheet(width: CGFloat, height: CGFloat, bottomSafe: CGFloat) -> some View {
        VStack(spacing: 0) {
            header
            searchField
            if !tags.isEmpty {
                tagRail
            }
            // §2 Body: 16 below the rail or the field. The gap sits INSIDE this area (each phase
            // applies it), so the grid scrolls under the rail's bottom edge and the marked ring,
            // which is drawn outside its tile, is not cut by the scroll view at rest.
            GeometryReader { area in
                content(width: width, viewport: area.size.height, bottomSafe: bottomSafe)
            }
        }
        .frame(width: width, height: height, alignment: .top)
        .background {
            UnevenRoundedRectangle(
                topLeadingRadius: Token.Radius.modal,
                topTrailingRadius: Token.Radius.modal,
                style: .continuous
            )
            .fill(Token.modalBackground)
            .padding(.bottom, -Geometry.overpull)
            // A tap on the surface is not a tap on the dim.
            .contentShape(Rectangle())
            .onTapGesture {}
        }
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

    // MARK: - Dismiss drag

    private var dismissDrag: some Gesture {
        // pan-ok: a vertical drag-to-dismiss on the sheet's header row, never a sideways pan.
        DragGesture(minimumDistance: 4, coordinateSpace: .global)
            .updating($drag) { value, offset, _ in
                offset = ActionMenuMotion.dragOffset(value.translation.height)
            }
            .onEnded { value in
                if ActionMenuMotion.shouldDismiss(
                    translation: value.translation.height,
                    predicted: value.predictedEndTranslation.height
                ) {
                    onCancel()
                }
            }
    }

    // MARK: - Header

    /// A type style's line box: its line height, or its size when the token names none.
    private func lineHeight(_ style: DesignTextStyle) -> CGFloat {
        style.lineHeight ?? style.size
    }

    /// §2: space-field-gap above and below a type-callout-bold line, at least 44 (FL-3).
    private var headerHeight: CGFloat {
        max(
            Geometry.minimumHit,
            Token.Space.fieldGap + lineHeight(Token.TypeStyle.calloutBold) + Token.Space.fieldGap
        )
    }

    /// §2 Header — C-174's page-header row: Cancel (leading) · "Line art" (centred on the sheet's
    /// width, not between the buttons) · Select (trailing). The only part that drags the sheet.
    private var header: some View {
        ZStack {
            // §2 / D21: the title is fixed.
            Text("Line art")
                .designTextStyle(Token.TypeStyle.calloutBold)
                .foregroundStyle(Token.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
                .accessibilityAddTraits(.isHeader)
                .ui2Element("Title")
            HStack(spacing: 0) {
                // OQ-C-174-6: Cancel is type-body-lg (no type-callout token exists).
                SwiftUI.Button(action: onCancel) {
                    Text("Cancel")
                        .designTextStyle(Token.TypeStyle.bodyLg)
                        .foregroundStyle(Token.textPrimary)
                        .lineLimit(1)
                }
                .buttonStyle(.plain)
                // FL-3: the hit target reaches 44 × 44 around the label without growing the header.
                .contentShape(Rectangle().inset(by: -(Geometry.minimumHit - lineHeight(Token.TypeStyle.bodyLg)) / 2))
                .accessibilityLabel("Cancel")
                .ui2Element("CancelButton")
                Spacer(minLength: Token.Space.fieldGap)
                SwiftUI.Button(action: onSelect) {
                    Text("Select")
                        .designTextStyle(Token.TypeStyle.calloutBold)
                        .foregroundStyle(selectEnabled ? Token.accent : Token.white30)
                        .lineLimit(1)
                }
                .buttonStyle(.plain)
                // FL-3: the hit target reaches 44 × 44 around the label without growing the header.
                .contentShape(Rectangle().inset(by: -(Geometry.minimumHit - lineHeight(Token.TypeStyle.calloutBold)) / 2))
                // §2: disabled it takes no touches and calls nothing.
                .disabled(!selectEnabled)
                .accessibilityLabel("Select")
                .ui2Element("SelectButton")
            }
        }
        .padding(.horizontal, Token.Space.pageMargin)
        .frame(maxWidth: .infinity)
        .frame(height: headerHeight)
        .contentShape(Rectangle())
        .gesture(dismissDrag)
        .ui2Element("Header")
    }

    // MARK: - Search and tags

    /// §2 Search: C-034's editable form, as C-131 uses it; focus is the field's own (R-02).
    private var searchField: some View {
        SearchField(
            text: search,
            // OQ-C-180-3: the placeholder.
            placeholder: "Search line art",
            focused: false,
            onChange: onSearch,
            onClear: { onSearch("") },
            editable: true,
            enabled: searchEnabled
        )
        .padding(.top, Token.Space.metaGap)                      // §2: 4 below the header
        .padding(.horizontal, Token.Space.pageMargin)            // §2: 16 side insets
        .ui2Element("Search")
    }

    /// §2 Tag rail: C-130, full bleed, one C-035 `Button` chip per tag in `tags` order. A tap on an
    /// inactive chip reports its tag; a tap on the active chip reports nil.
    private var tagRail: some View {
        FilterRail {
            ForEach(Array(tags.enumerated()), id: \.offset) { _, tag in
                let active = tag == activeTag
                FilterChip(
                    type: .button,
                    active: active,
                    label: tag,
                    onSelect: { onTag(active ? nil : tag) }
                )
            }
        }
        .padding(.top, Token.Space.stackGap)                     // §2: 16 below the field
        .ui2Element("Tag rail")
    }

    // MARK: - Body by phase

    @ViewBuilder
    private func content(width: CGFloat, viewport: CGFloat, bottomSafe: CGFloat) -> some View {
        switch phase {
        case .loading:
            placeholders(width: width, viewport: viewport)
        case .ready:
            grid(width: width, viewport: viewport, bottomSafe: bottomSafe)
        case .noMatch:
            noMatch(width: width, viewport: viewport)
        case .failed:
            failed(width: width, viewport: viewport)
        }
    }

    private func columnWidth(_ width: CGFloat) -> CGFloat {
        let gaps = Token.Space.pageMargin * 2 + Token.Space.fieldGap * CGFloat(Geometry.columns - 1)
        return max(0, (width - gaps) / CGFloat(Geometry.columns))
    }

    /// §2 Cell: the square tile, space-meta-gap, the type-caption label's line.
    private func cellHeight(tile: CGFloat) -> CGFloat {
        tile + Token.Space.metaGap + lineHeight(Token.TypeStyle.caption)
    }

    private var rows: [[Item]] {
        stride(from: 0, to: items.count, by: Geometry.columns).map {
            Array(items[$0..<min($0 + Geometry.columns, items.count)])
        }
    }

    // MARK: - Ready: the grid

    /// §2 Grid: insets 0 top (below the body's 16 gap), page-margin sides, section-gap + safe area bottom; field-gap between
    /// columns and rows. A plain (non-lazy) grid — the module bans lazy containers in an animated
    /// overlay (C-174's construction), where §2 names LazyVGrid; the geometry is the same.
    private func grid(width: CGFloat, viewport: CGFloat, bottomSafe: CGFloat) -> some View {
        let tile = columnWidth(width)
        let cell = cellHeight(tile: tile)
        let bottomInset = Token.Space.sectionGap + bottomSafe
        let rowCount = rows.count
        let contentHeight = Token.Space.stackGap
            + CGFloat(rowCount) * cell
            + CGFloat(max(0, rowCount - 1)) * Token.Space.fieldGap
            + bottomInset
        return ScrollView(.vertical) {
            Grid(horizontalSpacing: Token.Space.fieldGap, verticalSpacing: Token.Space.fieldGap) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    GridRow {
                        ForEach(row) { item in
                            self.cell(item, tile: tile)
                                .frame(width: tile)
                        }
                    }
                }
            }
            .padding(.top, Token.Space.stackGap)
            .padding(.horizontal, Token.Space.pageMargin)
            .padding(.bottom, bottomInset)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .scrollIndicators(.hidden)
        // §2: dragging the grid dismisses the keyboard.
        .scrollDismissesKeyboard(.immediately)
        // §2 Opening scroll (as OQ-C-174-4): scrolled so the marked cell's row is centred when it
        // is not fully visible at the top; otherwise at the top. Expressed as the initial anchor,
        // so it is decided once, from layout alone, and holds no scroll state.
        .defaultScrollAnchor(openingAnchor(viewport: viewport, contentHeight: contentHeight, cellHeight: cell))
        .frame(width: width, height: max(0, viewport))
        .ui2Element("Grid")
    }

    /// The initial anchor: `.top`, or the fraction of the scrollable range that centres the marked row.
    private func openingAnchor(viewport: CGFloat, contentHeight: CGFloat, cellHeight: CGFloat) -> UnitPoint {
        guard let markedID, let index = items.firstIndex(where: { $0.id == markedID }) else { return .top }
        let row = CGFloat(index / Geometry.columns)
        let rowTop = Token.Space.stackGap + row * (cellHeight + Token.Space.fieldGap)
        let range = contentHeight - viewport
        guard rowTop + cellHeight > viewport, range > 0 else { return .top }
        let offset = min(range, max(0, rowTop + cellHeight / 2 - viewport / 2))
        return UnitPoint(x: 0.5, y: offset / range)
    }

    /// §2 Cell (OQ-C-180-2): the tile and the drawing's name under it; ONE button (R-17).
    private func cell(_ item: Item, tile: CGFloat) -> some View {
        let marked = item.id == markedID
        return SwiftUI.Button { onMark(item.id) } label: {
            VStack(spacing: Token.Space.metaGap) {
                self.tile(item, side: tile, marked: marked)
                Text(item.name)
                    .designTextStyle(Token.TypeStyle.caption)
                    .foregroundStyle(Token.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity)
                    .frame(height: lineHeight(Token.TypeStyle.caption))
                    .ui2Element("Label")
            }
            .contentShape(Rectangle())
        }
        // §2 (as OQ-C-174-5): no pressed look — the ring moving is the feedback.
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.name)
        .accessibilityAddTraits(marked ? [.isButton, .isSelected] : .isButton)
        .ui2Element("Cell \(item.name)")
    }

    /// §2 Tile: a square filled with the page's ground, clipped by radius-card, holding the
    /// drawing; a 1pt color-card-border ring when idle, a 2pt color-white-100 ring outside the
    /// tile when marked.
    private func tile(_ item: Item, side: CGFloat, marked: Bool) -> some View {
        // §2 Out-of-contract input: a ground that does not parse draws color-layout-background.
        (Self.hex(item.ground) ?? Token.layoutBackground)
            .frame(width: side, height: side)
            .overlay(alignment: .topLeading) { drawing(item, side: side) }
            .clipShape(RoundedRectangle(cornerRadius: Token.Radius.card, style: .continuous))
            .accessibilityHidden(true)
            .overlay {
                if marked {
                    RoundedRectangle(
                        cornerRadius: Token.Radius.card + Geometry.markedRing,
                        style: .continuous
                    )
                    .strokeBorder(Token.white100, lineWidth: Geometry.markedRing)
                    .padding(-Geometry.markedRing)
                } else {
                    RoundedRectangle(cornerRadius: Token.Radius.card, style: .continuous)
                        .strokeBorder(Token.cardBorder, lineWidth: Geometry.idleRing)
                }
            }
            .ui2Element("Tile")
    }

    /// §2 The drawing in a tile: one C-179 LineArtLayer anchored at the tile's top-left corner,
    /// with the unit `u = (tile − 2 × space-field-gap) / 200` points per wu, so a 200-wu drawing
    /// sits 12 inside the tile's edges at the line weight it has on a page (D12). The item is
    /// centred on the tile and as wide as fits a 200 × 200 wu box.
    @ViewBuilder
    private func drawing(_ item: Item, side: CGFloat) -> some View {
        let unit = (side - 2 * Token.Space.fieldGap) / Geometry.placedWidth
        if unit > 0, item.w > 0, item.h > 0 {
            let center = side / 2 / unit
            let boxWidth = item.w >= item.h ? Geometry.placedWidth : Geometry.placedWidth * CGFloat(item.w / item.h)
            LineArtLayer(items: [
                LineArtLayer.Item(
                    id: item.id,
                    name: item.name,
                    w: item.w,
                    h: item.h,
                    strokes: item.strokes,
                    color: item.color,
                    tones: [],
                    center: CGPoint(x: center, y: center),
                    width: boxWidth,
                    rotation: 0
                )
            ])
            .frame(width: Geometry.layerWidth * unit, height: side, alignment: .topLeading)
        }
    }

    /// `#RRGGBB` → a colour; anything else is nil. Page data, not a token (§2).
    private static func hex(_ raw: String) -> Color? {
        guard raw.hasPrefix("#") else { return nil }
        let digits = raw.dropFirst()
        guard digits.count == 6, digits.allSatisfy(\.isHexDigit), let rgb = UInt32(digits, radix: 16) else {
            return nil
        }
        return Color(
            red: Double((rgb >> 16) & 0xff) / 255,
            green: Double((rgb >> 8) & 0xff) / 255,
            blue: Double(rgb & 0xff) / 255
        )
    }

    // MARK: - Loading

    /// §2 Body, `loading`: the grid's geometry with 12 placeholder tiles — color-white-10,
    /// radius-card, no ring, no label, no drawing. Static; it does not scroll and takes no touch.
    private func placeholders(width: CGFloat, viewport: CGFloat) -> some View {
        let tile = columnWidth(width)
        let cell = cellHeight(tile: tile)
        let rowCount = Geometry.placeholderCount / Geometry.columns
        return Grid(horizontalSpacing: Token.Space.fieldGap, verticalSpacing: Token.Space.fieldGap) {
            ForEach(0..<rowCount, id: \.self) { row in
                GridRow {
                    ForEach(0..<Geometry.columns, id: \.self) { column in
                        RoundedRectangle(cornerRadius: Token.Radius.card, style: .continuous)
                            .fill(Token.white10)
                            .frame(width: tile, height: tile)
                            // The cell keeps the label's line, so the tiles sit where the drawings will.
                            .frame(height: cell, alignment: .top)
                            .ui2Element("Placeholder \(row * Geometry.columns + column + 1)")
                    }
                }
            }
        }
        .padding(.top, Token.Space.stackGap)
        .padding(.horizontal, Token.Space.pageMargin)
        .frame(width: width, height: max(0, viewport), alignment: .top)
        .clipped()
        .allowsHitTesting(false)
        // §2 Accessibility: the placeholders are hidden; the body is one static element.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading line art")
        .ui2Element("Placeholders")
    }

    // MARK: - No match and failed

    /// §2 Body, `noMatch`: one line, centred, space-section-gap below the body's top edge.
    private func noMatch(width: CGFloat, viewport: CGFloat) -> some View {
        message("No line art matches")
            .padding(.top, Token.Space.stackGap + Token.Space.sectionGap)
            .padding(.horizontal, Token.Space.pageMargin)
            .frame(width: width, height: max(0, viewport), alignment: .top)
    }

    /// §2 Body, `failed` (OQ-C-180-3): the message, space-stack-gap, then a C-105 Button "Retry"
    /// hugging its label; a centred column space-section-gap below the body's top edge.
    private func failed(width: CGFloat, viewport: CGFloat) -> some View {
        VStack(spacing: Token.Space.stackGap) {
            message("Couldn't load line art")
            Button(label: "Retry", onTap: onRetry)
                .ui2Element("RetryButton")
        }
        .padding(.top, Token.Space.stackGap + Token.Space.sectionGap)
        .padding(.horizontal, Token.Space.pageMargin)
        .frame(width: width, height: max(0, viewport), alignment: .top)
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .designTextStyle(Token.TypeStyle.input)
            .foregroundStyle(Token.textSecondary)
            .multilineTextAlignment(.center)
            .ui2Element("Message")
    }
}
