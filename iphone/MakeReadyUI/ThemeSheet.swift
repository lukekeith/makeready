//
//  ThemeSheet.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-174-theme-sheet in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// File scope: a generic type holds no static stored properties.
private enum ThemeSheetGeometry {
    /// FLAGGED LITERAL — C-174 §2 FL-1: the sheet's top sits 70 below the container's top edge.
    static let sheetTop: CGFloat = 70
    /// FLAGGED LITERAL — C-174 §2 FL-2 (as C-016 FL-2): the 36 × 5 grabber capsule.
    static let grabberWidth: CGFloat = 36
    static let grabberHeight: CGFloat = 5
    /// FLAGGED LITERAL — C-174 §2 FL-3: Done's hit target is at least 44 × 44, centred on the label.
    static let minimumHit: CGFloat = 44
    /// FLAGGED LITERAL — C-174 §2 FL-4: the card is the proof's page, 393 wide by 852 tall.
    static let cardAspect: CGFloat = 393.0 / 852.0
    /// FLAGGED LITERAL — C-174 §2: the idle ring is 1pt, the selected ring 2pt outside the frame.
    static let idleRing: CGFloat = 1
    static let selectedRing: CGFloat = 2
    /// C-174 §2: three flexible columns.
    static let columns = 3
    /// The most an upward pull lifts the sheet (ActionMenuMotion.dragOffset): the surface runs this
    /// far past the bottom edge, so a pull never uncovers it.
    static let overpull: CGFloat = 16
}

/// C-174 ThemeSheet — the tall picker sheet the cover editor's Design tool opens: a dim, then a
/// full-width sheet from 70pt below the top with a grabber, a header (title + Done) and a
/// vertically scrolling 3-column grid of cards. The caller draws each card's picture (the Card
/// slot); the sheet draws the frame, the ring on the selected card and the label under it.
///
/// It owns its slide (OQ-C-174-3, as VideoRecorderPanelSheet and C-016 do): it slides in on
/// appear, and when `visible` turns false it slides out, then calls `onHidden`.
struct ThemeSheet<Card: View>: View {
    /// §4 `Item` (R-36): `id` is what `onSelect` reports and `selectedID` matches; `title` is the
    /// label under the card and the cell's accessibility label.
    struct Item: Identifiable, Equatable {
        let id: String
        let title: String
    }

    /// §4 row 1 — the header title (OQ-C-174-1).
    let title: String
    /// §4 row 2 — the designs, in display order.
    let items: [Item]
    /// §4 row 3 — the id whose card carries the ring; nil = none. Caller-owned (R-01).
    let selectedID: String?
    /// §4 row 4 — false slides the sheet out, then calls `onHidden`.
    var visible: Bool = true
    /// §4 row 5 — a cell was tapped, with its id (R-03, R-33).
    var onSelect: (String) -> Void = { _ in }
    /// §4 row 6 — Done, a tap on the dim, a grabber drag past the threshold, or the escape gesture.
    var onDone: () -> Void = {}
    /// §4 row 7 — the slide-out finished.
    var onHidden: () -> Void = {}
    /// §4 row 8 — the Card slot (R-08): the picture inside each card frame.
    @ViewBuilder let card: (Item) -> Card

    /// Ephemeral (R-02): the slide's phase and the grabber drag.
    @State private var shown = false
    @GestureState(resetTransaction: Transaction(animation: ActionMenuMotion.slide))
    private var drag: CGFloat = 0
    @Environment(\.ui2ElementCollecting) private var capturing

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
            // rest (presented) rather than the first frame of its slide-up (C-016's mechanism).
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
        .ui2Element("ThemeSheet")
    }

    // MARK: - Layer

    private func layer(size: CGSize, bottomSafe: CGFloat) -> some View {
        let sheetHeight = max(0, size.height - ThemeSheetGeometry.sheetTop)
        return ZStack(alignment: .top) {
            Token.scrim
                .opacity(shown ? 1 : 0)
                .contentShape(Rectangle())
                .onTapGesture(perform: onDone)
                .accessibilityHidden(true)
                .ui2Element("Dim")
            sheet(width: size.width, height: sheetHeight, bottomSafe: bottomSafe)
                .padding(.top, ThemeSheetGeometry.sheetTop)
                .visualEffect { [shown, drag] effect, _ in
                    effect.offset(y: (shown ? 0 : sheetHeight + ThemeSheetGeometry.overpull) + drag)
                }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
    }

    /// §2 Sheet: `color-modal-background`, `radius-modal` top corners, square bottom.
    private func sheet(width: CGFloat, height: CGFloat, bottomSafe: CGFloat) -> some View {
        VStack(spacing: 0) {
            grabberStrip
            header
            grid(width: width, viewport: height - grabberStripHeight - headerHeight, bottomSafe: bottomSafe)
        }
        .frame(width: width, height: height, alignment: .top)
        .background {
            UnevenRoundedRectangle(
                topLeadingRadius: Token.Radius.modal,
                topTrailingRadius: Token.Radius.modal,
                style: .continuous
            )
            .fill(Token.modalBackground)
            .padding(.bottom, -ThemeSheetGeometry.overpull)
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
        .accessibilityAction(.escape, onDone)
        .ui2Element("Sheet")
    }

    // MARK: - Grabber strip

    /// §2: space-step-4 + 5 + space-step-4.
    private var grabberStripHeight: CGFloat {
        Token.Space.step4 + ThemeSheetGeometry.grabberHeight + Token.Space.step4
    }

    /// §2 GrabberStrip — the only part that drags the sheet (OQ-C-174-3).
    private var grabberStrip: some View {
        Capsule()
            .fill(Token.white30)
            .frame(width: ThemeSheetGeometry.grabberWidth, height: ThemeSheetGeometry.grabberHeight)
            .ui2Element("Grabber")
            .padding(.top, Token.Space.step4)
            .frame(maxWidth: .infinity, alignment: .top)
            .frame(height: grabberStripHeight, alignment: .top)
            .contentShape(Rectangle())
            .gesture(dismissDrag)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Close")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, onDone)
            .ui2Element("GrabberStrip")
    }

    private var dismissDrag: some Gesture {
        // pan-ok: a vertical drag-to-dismiss on the sheet's grabber strip, never a sideways pan.
        DragGesture(minimumDistance: 4, coordinateSpace: .global)
            .updating($drag) { value, offset, _ in
                offset = ActionMenuMotion.dragOffset(value.translation.height)
            }
            .onEnded { value in
                if ActionMenuMotion.shouldDismiss(
                    translation: value.translation.height,
                    predicted: value.predictedEndTranslation.height
                ) {
                    onDone()
                }
            }
    }

    // MARK: - Header

    /// §2: space-field-gap above and below a type-callout-bold line.
    private var headerHeight: CGFloat {
        Token.Space.fieldGap + lineHeight(Token.TypeStyle.calloutBold) + Token.Space.fieldGap
    }

    private var header: some View {
        HStack(spacing: 0) {
            Text(title)
                .designTextStyle(Token.TypeStyle.calloutBold)
                .foregroundStyle(Token.textPrimary)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
                .ui2Element("Title")
            Spacer(minLength: Token.Space.fieldGap)
            SwiftUI.Button(action: onDone) {
                Text("Done")
                    .designTextStyle(Token.TypeStyle.calloutBold)
                    .foregroundStyle(Token.accent)
                    .lineLimit(1)
            }
            .buttonStyle(.plain)
            // FL-3: the hit target reaches 44 × 44 around the label without growing the header.
            .contentShape(Rectangle().inset(by: -(ThemeSheetGeometry.minimumHit - lineHeight(Token.TypeStyle.calloutBold)) / 2))
            .accessibilityLabel("Done")
            .ui2Element("DoneButton")
        }
        .padding(.vertical, Token.Space.fieldGap)
        .padding(.horizontal, Token.Space.pageMargin)
        .frame(height: headerHeight)
        .ui2Element("Header")
    }

    // MARK: - Grid

    /// A type style's line box: its line height, or its size when the token names none.
    private func lineHeight(_ style: DesignTextStyle) -> CGFloat {
        style.lineHeight ?? style.size
    }


    private func columnWidth(_ width: CGFloat) -> CGFloat {
        let gaps = Token.Space.pageMargin * 2 + Token.Space.fieldGap * CGFloat(ThemeSheetGeometry.columns - 1)
        return max(0, (width - gaps) / CGFloat(ThemeSheetGeometry.columns))
    }

    private var rows: [[Item]] {
        stride(from: 0, to: items.count, by: ThemeSheetGeometry.columns).map {
            Array(items[$0..<min($0 + ThemeSheetGeometry.columns, items.count)])
        }
    }

    /// §2 Grid: insets meta-gap top, page-margin sides, section-gap + safe area bottom; field-gap
    /// between columns and rows. A plain (non-lazy) grid — the module bans lazy containers in an
    /// animated overlay.
    private func grid(width: CGFloat, viewport: CGFloat, bottomSafe: CGFloat) -> some View {
        let column = columnWidth(width)
        let cardHeight = column / ThemeSheetGeometry.cardAspect
        let cellHeight = cardHeight + Token.Space.metaGap + lineHeight(Token.TypeStyle.caption)
        let bottomInset = Token.Space.sectionGap + bottomSafe
        let rowCount = rows.count
        let contentHeight = Token.Space.metaGap
            + CGFloat(rowCount) * cellHeight
            + CGFloat(max(0, rowCount - 1)) * Token.Space.fieldGap
            + bottomInset
        return ScrollView(.vertical) {
            Grid(horizontalSpacing: Token.Space.fieldGap, verticalSpacing: Token.Space.fieldGap) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    GridRow {
                        ForEach(row) { item in
                            cell(item, cardHeight: cardHeight)
                                .frame(width: column)
                        }
                    }
                }
            }
            .padding(.top, Token.Space.metaGap)
            .padding(.horizontal, Token.Space.pageMargin)
            .padding(.bottom, bottomInset)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .scrollIndicators(.hidden)
        // OQ-C-174-4: open scrolled so the selected card's row is centred when it is not fully
        // visible at the top; otherwise at the top. Expressed as the initial anchor, so it is
        // decided once, from layout alone, and holds no scroll state.
        .defaultScrollAnchor(openingAnchor(
            viewport: viewport, contentHeight: contentHeight, cellHeight: cellHeight
        ))
        .frame(height: max(0, viewport))
        .ui2Element("Grid")
    }

    /// The initial anchor for OQ-C-174-4: `.top`, or the fraction of the scrollable range that
    /// centres the selected row.
    private func openingAnchor(viewport: CGFloat, contentHeight: CGFloat, cellHeight: CGFloat) -> UnitPoint {
        guard let selectedID, let index = items.firstIndex(where: { $0.id == selectedID }) else { return .top }
        let row = CGFloat(index / ThemeSheetGeometry.columns)
        let rowTop = Token.Space.metaGap + row * (cellHeight + Token.Space.fieldGap)
        let range = contentHeight - viewport
        guard rowTop + cellHeight > viewport, range > 0 else { return .top }
        let offset = min(range, max(0, rowTop + cellHeight / 2 - viewport / 2))
        return UnitPoint(x: 0.5, y: offset / range)
    }

    /// §2 Cell: the card frame and its label; ONE button (R-17).
    private func cell(_ item: Item, cardHeight: CGFloat) -> some View {
        let selected = item.id == selectedID
        return SwiftUI.Button { onSelect(item.id) } label: {
            VStack(spacing: Token.Space.metaGap) {
                cardFrame(item, selected: selected)
                    .frame(height: cardHeight)
                Text(item.title)
                    .designTextStyle(Token.TypeStyle.caption)
                    .foregroundStyle(Token.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity)
                    .ui2Element("Label")
            }
            .contentShape(Rectangle())
        }
        // OQ-C-174-5: no pressed look — the ring moving is the feedback.
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.title)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .ui2Element("Cell \(item.title)")
    }

    /// §2 CardFrame: the Card slot at the frame's size, clipped by radius-card; a 1pt
    /// color-card-border ring when idle, a 2pt color-white-100 ring outside the frame when selected.
    private func cardFrame(_ item: Item, selected: Bool) -> some View {
        Color.clear
            .overlay { card(item) }
            .clipShape(RoundedRectangle(cornerRadius: Token.Radius.card, style: .continuous))
            .accessibilityHidden(true)
            .overlay {
                if selected {
                    RoundedRectangle(
                        cornerRadius: Token.Radius.card + ThemeSheetGeometry.selectedRing,
                        style: .continuous
                    )
                    .strokeBorder(Token.white100, lineWidth: ThemeSheetGeometry.selectedRing)
                    .padding(-ThemeSheetGeometry.selectedRing)
                } else {
                    RoundedRectangle(cornerRadius: Token.Radius.card, style: .continuous)
                        .strokeBorder(Token.cardBorder, lineWidth: ThemeSheetGeometry.idleRing)
                }
            }
            .ui2Element("CardFrame")
    }
}
