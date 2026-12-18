//
//  ViewRegistry.swift
//  MakeReadyCaptureTests
//
//  Maps fixture "view" keys to SwiftUI views.
//  Add new cases here as you add capture fixtures for more screens.
//

import SwiftUI
import CoreImage
@testable import MakeReady
// UI 2.0 preview views are their own module (docs/ui2/preview-build.md §2), so their
// types carry no prefix — and six of them share a name with a 1.0 type in MakeReady.
// Every 2.0 reference below is therefore module-qualified: `MakeReadyUI.TextInput`, not
// `TextInput`. @testable, not a plain import, so the module stays internal-by-default.
@testable import MakeReadyUI

enum ViewRegistryError: Error {
    case unknownView(String)
}

// MARK: - CaptureCase (d2m designer-live-picks D5)

/// How a NORMAL preview frames a component: its master width (and height) pin, the specimen margin,
/// the alignment it fills the device width with, and whether the component hugs its content. A
/// design capture (`bare`) draws the component without any of it — the runner's one rule. The normal
/// preview always fills the device width on `color-layout-background` (OQ-PB-2 default).
struct PreviewFrame {
    var width: CGFloat? = nil
    var height: CGFloat? = nil
    var marginEdges: Edge.Set = .all
    var margin: CGFloat = MakeReadyUI.Token.Space.pageMargin
    var alignment: Alignment = .center
    /// The component hugs its content (C-035 FilterChip): a bare capture lays it out `.fixedSize()`.
    var intrinsic: Bool = false
}

/// A case's bare component and its preview frame. `previewFrame` nil: an unconverted case, whose
/// `view` already carries its frame (D10 — framed, never bare).
struct CaptureCase {
    let view: AnyView
    let previewFrame: PreviewFrame?

    /// The normal preview — exactly the modifier chain a case wrote inline before it was converted.
    func previewView() -> AnyView {
        guard let f = previewFrame else { return view }
        var v = view
        if f.width != nil || f.height != nil { v = AnyView(v.frame(width: f.width, height: f.height)) }
        return AnyView(
            v.padding(f.marginEdges, f.margin)
                .frame(maxWidth: .infinity, alignment: f.alignment)
                .background(MakeReadyUI.Token.layoutBackground)
        )
    }
}

/// Where a converted case records itself while `buildCaptureView` runs. The part functions keep returning
/// `AnyView?` (the stack-overflow split), so a converted case returns `declareCase(view, frame)`, which
/// records its CaptureCase here and answers the normal preview.
/// ⚠️ `buildCaptureCase` keeps whatever declared LAST, so only a case's OWN return may call `declareCase` —
/// never a shared helper or a sub-view inside a screen case.
@MainActor enum CaptureCaseSink { static var declared: CaptureCase? }

/// ui2-shell D11 / Task 12c (owner choice 2026-10-25): a chrome-less Home section-root screen is
/// captured INSIDE the shell's TopNav (collapsed, section Home) + the 16pt gap, so d2m's Figma
/// comparison still matches the frozen frame (which draws the whole page incl. the nav row) while
/// the screen file stays content-only. Wrap a section screen here once it drops its own TopNav;
/// do NOT wrap one that still embeds TopNav (it would double).
@MainActor
func homeSectionCapture<Content: View>(_ content: Content) -> AnyView {
    AnyView(HomeSectionLayout(model: .constant(UI2ShellModel())) { content })
}

@MainActor
func declareCase<V: View>(_ view: V, _ frame: PreviewFrame) -> AnyView {
    let built = CaptureCase(view: AnyView(view), previewFrame: frame)
    CaptureCaseSink.declared = built
    return built.previewView()
}

/// The fixture's CaptureCase: the one a converted case declared, else the unconverted case's framed view.
@MainActor
func buildCaptureCase(for fixture: CaptureFixture) throws -> CaptureCase {
    CaptureCaseSink.declared = nil
    defer { CaptureCaseSink.declared = nil }
    let framed = try buildCaptureView(for: fixture)
    return CaptureCaseSink.declared ?? CaptureCase(view: framed, previewFrame: nil)
}

/// Builds the SwiftUI view for a given fixture, wrapping it with
/// the required environment objects (AuthManager, OverlayManager).
///
/// A thin dispatcher: the out-of-line cases are routed here so their view's type-metadata
/// resolution runs WITHOUT `buildCaptureViewInline`'s Debug stack frame beneath it — that frame
/// is large enough that a deep SwiftUI body type overflows the thread (C-085 build, 2026-09-30).
@MainActor
func buildCaptureView(for fixture: CaptureFixture) throws -> AnyView {
    switch fixture.view {
    case "component.ui2.C-037": return try buildUI2C037(fixture)
    case "component.ui2.C-083": return try buildUI2C083(fixture)
    case "component.ui2.C-084": return try buildUI2C084(fixture)
    case "component.ui2.C-085": return try buildUI2C085(fixture)
    case "component.ui2.C-086": return try buildUI2C086(fixture)
    case "component.ui2.C-088": return try buildUI2C088(fixture)
    case "component.ui2.C-089": return try buildUI2C089(fixture)
    case "component.ui2.C-090": return try buildUI2C090(fixture)
    case "component.ui2.C-092": return try buildUI2C092(fixture)
    case "component.ui2.C-093": return try buildUI2C093(fixture)
    case "component.ui2.C-104": return try buildUI2C104(fixture)
    case "screen.2.0.home-kpi-picker": return try buildScreenHomeKpiPicker(fixture)
    case "screen.2.0.login": return try buildScreenLogin(fixture)
    case "screen.2.0.request-detail": return try buildScreenRequestDetail(fixture)
    default: return try buildCaptureViewInline(for: fixture)
    }
}

@MainActor @inline(never)
private func buildCaptureViewInline(for fixture: CaptureFixture) throws -> AnyView {
    let authManager = makeMockAuthManager(from: fixture.auth)

    // One switch per part, each out of line with its own stack frame. In Debug (-Onone)
    // every case's locals get their own stack slot, and a single switch over every
    // fixture grew past the 8 MB main-thread stack (EXC_BAD_ACCESS "Thread stack size
    // exceeded" on entry, 2026-09-30). Add new cases to the LAST part; start a new part
    // once it holds 25.
    if let view = try buildCaptureViewPart5(fixture, authManager: authManager) { return view }
    if let view = try buildCaptureViewPart6(fixture, authManager: authManager) { return view }
    if let view = try buildCaptureViewPart7(fixture, authManager: authManager) { return view }
    if let view = try buildCaptureViewPart8(fixture, authManager: authManager) { return view }
    if let view = try buildCaptureViewPart9(fixture, authManager: authManager) { return view }
    if let view = try buildCaptureViewPart10(fixture, authManager: authManager) { return view }
    if let view = try buildCaptureViewPart11(fixture, authManager: authManager) { return view }
    if let view = try buildCaptureViewPart12(fixture, authManager: authManager) { return view }
    if let view = try buildCaptureViewPart13(fixture, authManager: authManager) { return view }
    if let view = try buildCaptureViewPart14(fixture, authManager: authManager) { return view }
    throw ViewRegistryError.unknownView(fixture.view)
}





/// Part 5 of `buildCaptureView` — nil when `fixture.view` is not one of its cases.
@MainActor @inline(never)
private func buildCaptureViewPart5(_ fixture: CaptureFixture, authManager: AuthManager) throws -> AnyView? {
    switch fixture.view {
    case "component.ui2.C-045":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-045: missing state.component")
        }
        // C-045 §4 gives no default for `placeholder`, `kind` or `focused`, so a nil is a
        // fixture bug, not a value to guess. `text` defaults to "" — §4's own "empty →
        // placeholder shows"; `alignment` (.leading) and `countryCode` ("+1") are §4 defaults.
        guard let placeholder = c.placeholder else {
            throw ViewRegistryError.unknownView("component.ui2.C-045: missing props.placeholder")
        }
        guard let kindRaw = c.kind, let kind = MakeReadyUI.TextInput.Kind(rawValue: kindRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-045: props.kind must be single|multi|phone")
        }
        guard let focused = c.focused else {
            throw ViewRegistryError.unknownView("component.ui2.C-045: missing props.focused")
        }
        let ui2C045Alignment: MakeReadyUI.TextInput.Alignment
        if let alignmentRaw = c.alignment {
            guard let parsed = MakeReadyUI.TextInput.Alignment(rawValue: alignmentRaw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-045: props.alignment must be leading|center")
            }
            ui2C045Alignment = parsed
        } else {
            ui2C045Alignment = .leading
        }
        return declareCase(
            MakeReadyUI.TextInput(
                text: c.text ?? "",
                placeholder: placeholder,
                kind: kind,
                alignment: ui2C045Alignment,
                focused: focused,
                countryCode: c.countryCode ?? "+1"
            ),
            PreviewFrame(width: 387)  // OQ-PB-1 default: C-045 §1 deviation 2 master width
        )
    case "component.ui2.C-040":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-040: missing state.component")
        }
        // C-040 §4: `style` and `rightButtons` are required, so a nil is a fixture bug, not a
        // value to guess. `title` is `String?` outright. Every other prop has a §4 default:
        // showTitle / showIcons true, leadingGlyph back, leadingLabel "Cancel", trailingLabel "Done",
        // trailingEnabled true, leadingEnabled true, trailingLoading false (D66), showsDone false.
        guard let styleRaw = c.style?.stringValue else {
            throw ViewRegistryError.unknownView("component.ui2.C-040: missing props.style")
        }
        let ui2C040Style: MakeReadyUI.PageHeader.Style
        switch styleRaw {
        case "default": ui2C040Style = .default
        case "textButtons": ui2C040Style = .textButtons
        case "twoIcons": ui2C040Style = .twoIcons
        case "backAndLink": ui2C040Style = .backAndLink
        case "tabs": ui2C040Style = .tabs               // theme-backgrounds D18
        default:
            throw ViewRegistryError.unknownView(
                "component.ui2.C-040: props.style must be default|textButtons|twoIcons|backAndLink|tabs"
            )
        }
        guard let ui2C040RightRaw = c.rightButtons else {
            throw ViewRegistryError.unknownView("component.ui2.C-040: missing props.rightButtons")
        }
        // An unknown glyph name is a fixture bug, not a value to guess.
        let ui2C040Leading: MakeReadyUI.GlyphButton.Glyph
        if let raw = c.leadingGlyph {
            guard let parsed = MakeReadyUI.GlyphButton.Glyph(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-040: props.leadingGlyph \"\(raw)\" is not a C-021 glyph")
            }
            ui2C040Leading = parsed
        } else {
            ui2C040Leading = .back                     // §4 default
        }
        let ui2C040Right: [MakeReadyUI.GlyphButton.Glyph] = try ui2C040RightRaw.map { raw in
            guard let parsed = MakeReadyUI.GlyphButton.Glyph(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-040: props.rightButtons \"\(raw)\" is not a C-021 glyph")
            }
            return parsed
        }
        let ui2C040Header = MakeReadyUI.PageHeader(
            style: ui2C040Style,
            title: c.title,
            showTitle: c.showTitle ?? true,
            showIcons: c.showIcons ?? true,
            showsDone: c.showsDone ?? false,         // §4 default false (owner, 2026-11-21)
            leadingGlyph: ui2C040Leading,
            rightButtons: ui2C040Right,
            // §4 `tabs` / `selectedTabID` (D18): defaults [] and "". A fixture tab is its label,
            // which doubles as its id.
            tabs: (c.tabs ?? []).map { MakeReadyUI.PageHeader.Tab(id: $0, label: $0) },
            selectedTabID: c.selectedTabID ?? "",
            leadingLabel: c.leadingLabel ?? "Cancel",
            leadingEnabled: c.leadingEnabled ?? true,
            trailingLabel: c.trailingLabel ?? "Done",
            trailingEnabled: c.trailingEnabled ?? true,
            trailingLoading: c.trailingLoading ?? false
        )
        // The master width and specimen margin are the PREVIEW's frame. A fill capture (designer-pick-width)
        // and a design capture draw the bare header at the page width — the runner's rule (designer-live-picks D5).
        return declareCase(ui2C040Header, PreviewFrame(width: 398))  // C-040 §1: each symbol 398×56
    case "component.ui2.C-024":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-024: missing state.component")
        }
        // C-024 §4 gives a default only for `targetBars` (nil = one bar per point) and
        // `averageLabel` (nil = line only), so those two read straight through. `series`,
        // `align`, `widthFill` and `showAverage` have no contract default — a nil is a fixture
        // bug, not a value to guess. `averageLabelSide` is only meaningful with a label.
        guard let series = c.series else {
            throw ViewRegistryError.unknownView("component.ui2.C-024: missing props.series")
        }
        guard let alignRaw = c.align, let align = MakeReadyUI.SparkBarChart.Align(rawValue: alignRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-024: props.align must be top|center|bottom")
        }
        guard let fillRaw = c.widthFill, let widthFill = MakeReadyUI.SparkBarChart.WidthFill(rawValue: fillRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-024: props.widthFill must be bars|gaps")
        }
        guard let showAverage = c.showAverage else {
            throw ViewRegistryError.unknownView("component.ui2.C-024: missing props.showAverage")
        }
        let ui2C024LabelSide: MakeReadyUI.SparkBarChart.LabelSide
        switch c.averageLabelSide {
        case "left": ui2C024LabelSide = .left
        case "right", nil: ui2C024LabelSide = .right   // §4: right is the designed placement
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-024: props.averageLabelSide must be left|right")
        }
        return declareCase(
            MakeReadyUI.SparkBarChart(
                series: series,
                targetBars: c.targetBars,
                align: align,
                widthFill: widthFill,
                showAverage: showAverage,
                averageLabel: c.averageLabel,
                averageLabelSide: ui2C024LabelSide
            ),
            // OQ-PB-1: C-024 states no master width — §4 Sizing is explicit that the component
            // has NO intrinsic size and fills its container, so the call site must fix BOTH
            // axes. 97×64 is §2's stated sample footprint, i.e. the frozen snapshot's own
            // symbol size, which is what makes the render and the snapshot comparable.
            PreviewFrame(width: 97, height: 64)
        )
    default:
        return nil
    }
}

/// Part 6 of `buildCaptureView` — nil when `fixture.view` is not one of its cases.
@MainActor @inline(never)
private func buildCaptureViewPart6(_ fixture: CaptureFixture, authManager: AuthManager) throws -> AnyView? {
    switch fixture.view {
    case "component.ui2.C-021":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-021: missing state.component")
        }
        // C-021 §4 gives no default for `glyph` — it is the whole of the component, so a
        // nil or an unknown name is a fixture bug, not a value to guess. `onTap` (R-33) is
        // interaction-bearing and defaulted to a no-op in the view.
        guard let glyphRaw = c.glyph, let glyph = MakeReadyUI.GlyphButton.Glyph(rawValue: glyphRaw) else {
            throw ViewRegistryError.unknownView(
                "component.ui2.C-021: props.glyph must be one of C-021 §3's ten glyph names"
            )
        }
        return declareCase(
            MakeReadyUI.GlyphButton(glyph: glyph, enabled: c.enabled ?? true),   // §4 default true (D78)
            // No master width to pin: the component hugs its 24pt glyph (its 44pt tap area is
            // a content shape, OQ-C-021-001), so the call site adds only the page margin and
            // the ground the snapshot is framed on.
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "component.ui2.C-026":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-026: missing state.component")
        }
        // C-026 §4 gives no default for `days` or `window` — they are the whole of the chart,
        // so a nil is a fixture bug, not a value to guess. `onPan` is interaction-bearing and
        // defaulted to a no-op in the view (OQ-PB-3). `today` is the capture seam: §3 derives
        // `state` from whether today falls inside the window, and reading the real clock would
        // make the render change state on its own — see MakeReadyUI/DualSeriesBarChart.swift.
        guard let timeline = c.days?.timeline else {
            throw ViewRegistryError.unknownView("component.ui2.C-026: missing props.days (day timeline)")
        }
        guard let windowSpec = c.window,
              let windowStart = makeUI2ChartDate(windowSpec.start),
              let windowEnd = makeUI2ChartDate(windowSpec.end),
              windowStart <= windowEnd else {
            throw ViewRegistryError.unknownView("component.ui2.C-026: props.window must be { start, end } as yyyy-MM-dd, start ≤ end")
        }
        guard let today = makeUI2ChartDate(c.today?.stringValue) else {
            throw ViewRegistryError.unknownView("component.ui2.C-026: missing props.today (yyyy-MM-dd)")
        }
        let ui2C026Days: [MakeReadyUI.DualSeriesBarChart.Day] = try timeline.map {
            guard let date = makeUI2ChartDate($0.date) else {
                throw ViewRegistryError.unknownView("component.ui2.C-026: props.days[].date \"\($0.date)\" is not yyyy-MM-dd")
            }
            return MakeReadyUI.DualSeriesBarChart.Day(
                date: date, scheduled: $0.scheduled, completed: $0.completed
            )
        }
        return AnyView(
            MakeReadyUI.DualSeriesBarChart(
                days: ui2C026Days,
                window: windowStart...windowEnd,
                today: today
            )
            // OQ-PB-1: C-026 §2 states a FIXED 440×149 footprint, so both axes are pinned here.
            // 440pt is exactly the iPhone 16 Pro Max logical width the runner renders at, which
            // is why this call site adds NO page margin — §2's "full-bleed within
            // `space-page-margin` insets on consumers" describes the consumer's inset, and
            // applying it here would squeeze the chart to 408 and invalidate every x in §2.
            .frame(width: 440, height: 149)
            .frame(maxWidth: .infinity)
            .background(MakeReadyUI.Token.layoutBackground)  // OQ-PB-2 default
        )
    case "component.ui2.C-034":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-034: missing state.component")
        }
        // C-034 §4 gives no default for `placeholder` (§1 deviation 1: every consumer sets its
        // own) or `focused`, so a nil in either is a fixture bug. `text` defaults to empty —
        // §4: "empty → placeholder shows" — which is the contract's own default, not a guess.
        // `onChange`/`onClear` are interaction-bearing and no-ops in the view (OQ-PB-3).
        guard let placeholder = c.placeholder else {
            throw ViewRegistryError.unknownView("component.ui2.C-034: missing props.placeholder")
        }
        guard let focused = c.focused else {
            throw ViewRegistryError.unknownView("component.ui2.C-034: missing props.focused")
        }
        // OQ-PB-1 default: the contract's master width. §1 deviation 2 — "Master symbols are 387pt wide;
        // consumers are width-driven." 387 is the preview's frame; a bare capture fills the width it is offered.
        return declareCase(
            MakeReadyUI.SearchField(
                text: c.text ?? "",
                placeholder: placeholder,
                focused: focused,
                showsClearWhenEmpty: c.showsClearWhenEmpty ?? false   // §4 default `false`
            ),
            PreviewFrame(width: 387)
        )
    case "component.ui2.C-029":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-029: missing state.component")
        }
        // C-029 §4 gives no default for any of the four props — `hourValues` is the whole of the
        // ring and the centre trio is the whole of the key value — so a nil is a fixture bug,
        // not a value to guess. C-029 has no interaction-bearing props at all (§3: "display-only;
        // the chart itself has no interactivity"), so OQ-PB-3 does not arise here.
        guard let hourValues = c.hourValues, hourValues.count == 24 else {
            throw ViewRegistryError.unknownView("component.ui2.C-029: props.hourValues must be 24 numbers")
        }
        guard let centerValue = c.centerValue,
              let centerUnit = c.centerUnit,
              let centerCaption = c.centerCaption else {
            throw ViewRegistryError.unknownView(
                "component.ui2.C-029: missing props.centerValue / centerUnit / centerCaption"
            )
        }
        return declareCase(
            MakeReadyUI.RadialDayClock(
                hourValues: hourValues,
                centerValue: centerValue,
                centerUnit: centerUnit,
                centerCaption: centerCaption
            ),
            // OQ-PB-1 default: C-029 §2 states a fixed 357×326 footprint, so both axes are
            // pinned here. §2 also says "labels overhang the frame's layout box on all four
            // sides", so the page margin below is doing real work — without it the 12 AM and
            // 12 PM labels would sit on the image edge, exactly as they do in the frozen
            // snapshot's own 374×334 export.
            PreviewFrame(width: 357, height: 326, intrinsic: true)
        )
    case "component.ui2.C-030":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-030: missing state.component")
        }
        // C-030 §4 gives no default for either prop — `bins` is the whole of the chart and
        // `tickLabels` the whole of the tick row — so a nil is a fixture bug, not a value to
        // guess. §4 states "No pan/interaction props", so OQ-PB-3 does not arise here.
        guard let bins = c.bins, !bins.isEmpty else {
            throw ViewRegistryError.unknownView("component.ui2.C-030: missing props.bins")
        }
        guard let tickLabels = c.tickLabels else {
            throw ViewRegistryError.unknownView("component.ui2.C-030: missing props.tickLabels")
        }
        return declareCase(
            MakeReadyUI.TimeActivityChart(
                bins: bins,
                // Back to §4's tuple type; CaptureUI2TickLabel exists only because a tuple is
                // not Codable (see CaptureFixture.swift).
                tickLabels: tickLabels.map { (value: $0.value, unit: $0.unit) }
            ),
            // OQ-PB-1 default: C-030 §2 states a fixed 438×140 footprint (chart 100 + gap 16 +
            // tick row 24), so both axes are pinned here. 438 is wider than the 408 a page-margin
            // inset would leave on a 440pt Pro Max, so this call site adds NO horizontal margin —
            // squeezing the chart would invalidate §2's 5px pitch and its 88-bar count.
            PreviewFrame(width: 438, height: 140, marginEdges: .vertical, intrinsic: true)
        )
    case "component.ui2.C-019":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-019: missing state.component")
        }
        // C-019 §3 is a MIXED state matrix: two rows belong to the C-019 row and four to
        // C-069 NavTabButton, whose contract is C-019 §2b and which has no contract file —
        // and therefore no comparison row — of its own. So both units render through this
        // one case, dispatched on `presentation`, which is C-069's prop alone.
        //
        // C-069 now has a contract and a case of its own (component.ui2.C-069, `expansion` 0…1 +
        // `hasAdd`); these legacy C-019 previews map their old props onto it — `presentation` →
        // the designed endpoint, `addAction` presence → `hasAdd`.
        if let presentationRaw = c.presentation {
            guard presentationRaw == "collapsed" || presentationRaw == "expanded" else {
                throw ViewRegistryError.unknownView(
                    "component.ui2.C-019: props.presentation must be collapsed|expanded"
                )
            }
            // §4 (C-069) gives no default for `label` or `active`, so a nil is a fixture bug,
            // not a value to guess. `addAction` is optional by contract — absent means the
            // card renders no add slot, which is exactly §2b's collapsed case.
            guard let label = c.label else {
                throw ViewRegistryError.unknownView("component.ui2.C-019: missing props.label")
            }
            guard let active = c.active else {
                throw ViewRegistryError.unknownView("component.ui2.C-019: missing props.active")
            }
            return declareCase(
                MakeReadyUI.NavTabButton(
                    label: label,
                    expansion: presentationRaw == "expanded" ? 1 : 0,
                    active: active,
                    hasAdd: c.addAction ?? false
                ),
                PreviewFrame(alignment: .leading, intrinsic: true)  // §2b sizes itself; sit leading
            )
        }
        // §4 (C-019) gives no default for `tabs`, `selectedTab` or `expansion`; `scrollOffset`
        // is 0 at both designed resting states (§3 designs no scrolled one — the scrolled
        // positions live only in the evidence-only instance frame), so 0 is the contract's
        // value here, not a guess.
        guard let tabs = c.tabs else {
            throw ViewRegistryError.unknownView("component.ui2.C-019: missing props.tabs")
        }
        guard let selectedTab = c.selectedTab else {
            throw ViewRegistryError.unknownView("component.ui2.C-019: missing props.selectedTab")
        }
        guard let expansion = c.expansion else {
            throw ViewRegistryError.unknownView("component.ui2.C-019: missing props.expansion")
        }
        return declareCase(
            MakeReadyUI.TopNav(
                tabs: tabs,
                selectedTab: selectedTab,
                expansion: expansion,
                scrollOffset: c.scrollOffset ?? 0
            ),
            // OQ-PB-1 has no master width to take here: §2's content is 656 (collapsed) /
            // 1048 (expanded), both wider than the 440pt device, and §2 says the row "clips
            // at the raw edges — no fade mask". So the row is given the DEVICE width and
            // clips, which IS the design; framing it at 656/1048 would only overflow the
            // capture. 440 is pinned rather than `maxWidth: .infinity` because the harness
            // proposes an unconstrained width, against which `.infinity` resolves to the
            // row's own 656/1048 and the clip never happens — §2's own "the 440pt device".
            // For the same reason this call site adds no HORIZONTAL margin: §2 owns the
            // row's `px-8` inset, and a page margin here would be a second one.
            PreviewFrame(width: 440, marginEdges: .vertical)
        )
    case "component.ui2.C-042":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-042: missing state.component")
        }
        // C-042 §4 gives no default for `label` — it is the one prop every state carries —
        // so a nil is a fixture bug, not a value to guess. `value`, `tags` and `indicator`
        // are optional by contract (they ARE the §3 state axis), and §4 spells `multiline`
        // as a plain Bool whose designed value is false in five of the six states, which is
        // the contract's default rather than an invented one. `onTap` is interaction-bearing
        // and defaulted to a no-op in the view (OQ-PB-3).
        guard let ui2C042Label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-042: missing props.label")
        }
        var ui2C042Indicator: MakeReadyUI.EditableFieldRow.Indicator?
        if let spec = c.indicator {
            guard let tone = MakeReadyUI.EditableFieldRow.Indicator.Tone(rawValue: spec.tone) else {
                throw ViewRegistryError.unknownView(
                    "component.ui2.C-042: props.indicator.tone must be positive|negative"
                )
            }
            ui2C042Indicator = .init(text: spec.text, tone: tone)
        }
        return declareCase(
            MakeReadyUI.EditableFieldRow(
                label: ui2C042Label,
                value: c.value,
                tags: c.tags,
                indicator: ui2C042Indicator,
                multiline: c.multiline ?? false
            ),
            // OQ-PB-1 default: the contract's master width. §1 deviation 2 — "Set symbols
            // are 376pt wide; consumers render at their content width (members-profile:
            // 408) — width-driven, not a variant." 376 is what the frozen snapshot shows,
            // and its chevron's box right edge lands on exactly that, so 376 is what is
            // diffable.
            PreviewFrame(width: 376)
        )
    case "component.ui2.C-066":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-066: missing state.component")
        }
        // C-066 §3 is a MIXED state matrix, like C-019's: one row is the C-066 container and
        // one is C-067 ActionMenuRow, which has its own registry row but ships inside C-066's
        // contract file and therefore owns no comparison row of its own. Both units render
        // through this one case, dispatched on `actions` — C-066's prop alone.
        if let actions = c.actions {
            // §4 gives no default for `actions`: it IS the component, so a nil is a fixture
            // bug, not a value to guess. `onSelect` / `onDone` are interaction-bearing and
            // defaulted to no-ops in the view (OQ-PB-3).
            return AnyView(
                MakeReadyUI.ActionMenuOverlay(
                    title: c.title,
                    message: c.message,
                    actions: actions.map {
                        MakeReadyUI.ActionMenuOverlay.ActionItem(
                            glyph: $0.glyph,
                            label: $0.label,
                            tone: $0.tone == "destructive" ? .destructive : .standard,
                            enabled: $0.enabled ?? true
                        )
                    },
                    doneLabel: c.doneLabel ?? "Done",
                    note: c.note ?? "",
                    toggleLabel: c.toggleLabel ?? "",
                    toggleOn: c.toggleOn ?? false,
                    toggleEnabled: c.toggleEnabled ?? true
                )
                // OQ-PB-1 default: the contract's master width. §2 — "432pt wide in the
                // frame (content 384)" — and §1 deviation 3 makes only the HEIGHT
                // content-driven, so the width is pinned and the height is not. The frozen
                // snapshot is exactly 432×212 with the panel bleeding to its edges, which is
                // why this call site adds no page margin: the snapshot has none to match.
                .frame(width: 432)
                .frame(maxWidth: .infinity)             // fill the device width the runner renders at
                .background(MakeReadyUI.Token.layoutBackground)  // OQ-PB-2 default
            )
        }
        // §4 (C-067) gives no default for `glyph` or `label` — together they are the whole of
        // the row — so a nil in either is a fixture bug. `onTap` is a no-op in the view.
        guard let glyph = c.glyph else {
            throw ViewRegistryError.unknownView("component.ui2.C-066: missing props.glyph")
        }
        guard let label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-066: missing props.label")
        }
        return AnyView(
            MakeReadyUI.ActionMenuRow(glyph: glyph, label: label)
                // OQ-PB-1: C-067 states no master width of its own — it is width-driven
                // inside C-066. §2's "content 384" is the width the frozen snapshot renders
                // it at, so it is the width at which the row's chevron lands where the
                // snapshot has it.
                .frame(width: 384)
                .padding(MakeReadyUI.Token.Space.rowGap)   // §2's p24, so the row sits where C-066 puts it
                .frame(maxWidth: .infinity)
                .background(MakeReadyUI.Token.modalBackground)   // §2: the surface C-067 always renders on
        )
    // "component.ui2.C-025" — RETIRED 2026-09-21 by `/d2m-component-merge C-023 C-025`:
    // C-025 DayActivityCard was merged into C-023 RailCard as `kind=day`, its fixture retired
    // with its row, and its view (DayActivityCard.swift) removed. The merged view — both
    // kinds, one case "component.ui2.C-023" below — was written by `/d2m-component-build
    // C-023` (2026-09-21) from the merged contract. The decoding fields the C-025 case introduced
    // (CaptureFixture.swift: `state`, `percent`, `details`, `date`, `weekday`, `dateState`,
    // `line1`, `line2`, `detailsState`, the retyped `day`) stay — additive optionals are
    // never removed — and are re-commented there to name C-023.

    case "component.ui2.C-033":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-033: missing state.component")
        }
        let ui2C033Style: MakeReadyUI.ObjectCard.Style
        switch c.style?.stringValue {
        case "default": ui2C033Style = .standard
        case "noBar": ui2C033Style = .noBar
        case "program": ui2C033Style = .program
        case "pending": ui2C033Style = .pending
        case "enrolled": ui2C033Style = .enrolled
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-033: props.style must be default|noBar|program|pending|enrolled")
        }
        let ui2C033Color: MakeReadyUI.ObjectCard.BandColor
        switch c.color {
        case "green": ui2C033Color = .green
        case "yellow": ui2C033Color = .yellow
        case "red": ui2C033Color = .red
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-033: props.color must be green|yellow|red")
        }
        // Seed the photo synchronously so the snapshot's single layout pass can render it.
        // Same mechanism, and the same reason, as CaptureEnvironment's 1.0 image seeding:
        // an `AsyncImage` task cannot finish inside that pass. `MakeReadyUI` imports SwiftUI
        // only, so it has its own cache (MakeReadyUI/Ui2ImageCache.swift) rather than
        // `MakeReady.ImageCache`.
        if let photo = c.photoURL, let photoURL = URL(string: photo),
           photoURL.scheme?.hasPrefix("http") == true,
           let data = try? Data(contentsOf: photoURL), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: photoURL)
        }
        // C-033 §4 gives a default for exactly one prop — `showLink` (§3d: "boolean prop,
        // default true") — so that is the only `??` with a contract behind it. `title` and
        // `percent` are required in both states, and a nil there is a fixture bug.
        guard let ui2C033Title = c.title, let ui2C033Percent = c.percent?.stringValue else {
            throw ViewRegistryError.unknownView("component.ui2.C-033: props.title and props.percent are required")
        }
        return declareCase(
            MakeReadyUI.ObjectCard(
                style: ui2C033Style,
                color: ui2C033Color,
                title: ui2C033Title,
                photoURL: c.photoURL,
                // §4 scopes `members` and `label` to `noBar`, so their absence in `Default` is
                // the contract, not a missing default — and `Default` renders neither (it
                // hard-codes "complete", deviation 7).
                members: c.members ?? "",
                // §4 scopes `days` to `pending` / `enrolled` — the fixture's `days` is the shared Int field
                // (`CaptureDays.duration`), formatted here as the display string the view takes.
                days: c.days?.duration.map(String.init) ?? "",
                percent: ui2C033Percent,
                label: c.label ?? "",
                showLink: c.showLink ?? true,
                // §4 scopes `progress` to `default`; `noBar` draws no bar at all.
                progress: c.progress ?? 0
            ),
            // OQ-PB-1: C-033 §2 opens "179×228 in every state", so the component states its
            // own footprint and the call site does not fix one — it only supplies the outer
            // margin and the ground.
            PreviewFrame(intrinsic: true)
        )
    case "component.ui2.C-046":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-046: missing state.component")
        }
        // C-046 §4 gives no default for `label`, `field`, `style`, `layout` or `placeholder`,
        // so a nil is a fixture bug, not a value to guess. `text` defaults to "" — C-045 §4's
        // own "empty → placeholder shows", which C-046 §4 delegates to verbatim.
        guard let label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-046: missing props.label")
        }
        guard let fieldRaw = c.field, let field = MakeReadyUI.FieldGroup.Field(rawValue: fieldRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-046: props.field must be Text|Multiline Text|Phone")
        }
        guard let styleRaw = c.style?.stringValue, let ui2C046Style = MakeReadyUI.FieldGroup.Style(rawValue: styleRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-046: props.style must be Default|Focus")
        }
        guard let layoutRaw = c.layout, let ui2C046Layout = MakeReadyUI.FieldGroup.Layout(rawValue: layoutRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-046: props.layout must be Default|Centered")
        }
        guard let ui2C046Placeholder = c.placeholder else {
            throw ViewRegistryError.unknownView("component.ui2.C-046: missing props.placeholder")
        }
        return declareCase(
            MakeReadyUI.FieldGroup(
                label: label,
                field: field,
                style: ui2C046Style,
                layout: ui2C046Layout,
                text: c.text ?? "",
                placeholder: ui2C046Placeholder,
                warning: c.warning ?? false   // §4 default false
            ),
            PreviewFrame(width: 387)  // OQ-PB-1 default: C-046 §1 deviation 2 master width
        )
    case "component.ui2.C-038":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-038: missing state.component")
        }
        // C-038 §4 gives no default for `size`, so a nil is a fixture bug, not a value to guess.
        // `imageURL` and `initials` are optional outright — each state supplies only the content
        // it draws (§3a).
        guard let ui2C038Size = c.size?.doubleValue else {
            throw ViewRegistryError.unknownView("component.ui2.C-038: missing props.size")
        }
        let ui2C038ImageURL = c.imageURL.flatMap(URL.init(string:))
        // C-038 §4 `shape` / `selected` — host-set, so a missing value takes the contract's
        // default (`round` / `false`). `shape` reuses the existing `shape` field and `selected`
        // the retyped `selected` field (`.boolValue`, as C-047 does) — no new field.
        let ui2C038Shape: MakeReadyUI.Avatar.Shape
        if let ui2C038ShapeRaw = c.shape {
            guard let parsed = MakeReadyUI.Avatar.Shape(rawValue: ui2C038ShapeRaw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-038: props.shape must be round|square")
            }
            ui2C038Shape = parsed
        } else {
            ui2C038Shape = .round
        }
        let ui2C038Selected = c.selected?.boolValue ?? false
        // OQ-C-038-3 (d): state is derived-only, so the view takes no `state`. The fixture still
        // carries the §3 label; it must agree with what the content derives, or the preview
        // would be captured under the wrong label.
        let ui2C038Derived = MakeReadyUI.Avatar.derive(imageURL: ui2C038ImageURL, initials: c.initials)
        if let ui2C038Raw = c.state, ui2C038Raw != ui2C038Derived.rawValue {
            throw ViewRegistryError.unknownView(
                "component.ui2.C-038: props.state \(ui2C038Raw) disagrees with the content, which derives \(ui2C038Derived.rawValue)")
        }
        // Seed the photo synchronously so the snapshot's single layout pass can render it —
        // same mechanism and same reason as the C-033 case above.
        if let photoURL = ui2C038ImageURL, photoURL.scheme?.hasPrefix("http") == true,
           let data = try? Data(contentsOf: photoURL), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: photoURL)
        }
        return declareCase(
            MakeReadyUI.Avatar(
                imageURL: ui2C038ImageURL,
                initials: c.initials,
                size: CGFloat(ui2C038Size),
                shape: ui2C038Shape,
                selected: ui2C038Selected
            ),
            // C-038 §3b — the set designs ONE diameter and the component states its own
            // footprint, so the call site fixes no width; it supplies the outer margin and the
            // ground only.
            PreviewFrame(intrinsic: true)
        )
    case "component.ui2.C-062":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-062: missing state.component")
        }
        // C-062 §4 gives no default for either prop, so a nil is a fixture bug, not a value to
        // guess. `percent` reuses the retyped `percent` field (`.intValue`, as the retired C-025 case did — now C-023 `kind=day`) and
        // `size` the retyped `size` field (`.stringValue`, as the 1.0 cards do) — both carry
        // the contract's own prop names, so neither needed a new field.
        guard let ui2C062Percent = c.percent?.intValue else {
            throw ViewRegistryError.unknownView("component.ui2.C-062: missing props.percent")
        }
        guard let ui2C062Raw = c.size?.stringValue,
              let ui2C062Size = MakeReadyUI.PercentDisc.Size(rawValue: ui2C062Raw) else {
            throw ViewRegistryError.unknownView(
                "component.ui2.C-062: props.size must be Green 1|Green 2|Yellow 1|Yellow 2|Red 1|size6")
        }
        return declareCase(
            MakeReadyUI.PercentDisc(percent: ui2C062Percent, size: ui2C062Size),
            // OQ-PB-1: C-062 §2/§3c — the slot is 80×80 in EVERY variant, so the component
            // states its own footprint and the call site fixes no width; it supplies the
            // outer margin and the ground only.
            PreviewFrame(intrinsic: true)
        )
    case "component.ui2.C-053":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-053: missing state.component")
        }
        // C-053 §4 has exactly one prop and gives it no default, so a nil is a fixture bug,
        // not a value to guess. It reuses the existing `state` field under the contract's own
        // prop name (CaptureFixture.swift) — no new field.
        guard let ui2C053Raw = c.state,
              let ui2C053State = MakeReadyUI.StatusBadge.State(rawValue: ui2C053Raw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-053: props.state must be published|draft")
        }
        return declareCase(
            MakeReadyUI.StatusBadge(state: ui2C053State),
            // OQ-PB-1: C-053 §3b — "Width is not a variant": the pill hugs its label, so
            // the component states its own footprint and the call site fixes no width; it
            // supplies the outer margin and the ground only.
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "component.ui2.C-027":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-027: missing state.component")
        }
        // C-027 §4 gives no prop a default, so a nil is a fixture bug, not a value to guess.
        // Both props reuse existing fields under the contract's own names — no additions.
        //
        // `color`'s value set is owned by tokens.md (§4), not by an enum on the view, so the
        // fixture carries the TOKEN ROW NAME and it resolves here. An unknown name throws
        // rather than defaulting: a typo must not render as a plausible colour.
        guard let ui2C027ColorName = c.color else {
            throw ViewRegistryError.unknownView("component.ui2.C-027: missing props.color")
        }
        let ui2C027Color: Color
        switch ui2C027ColorName {
        case "color-accent":   ui2C027Color = MakeReadyUI.Token.accent
        case "color-white-20": ui2C027Color = MakeReadyUI.Token.white20
        default:
            throw ViewRegistryError.unknownView(
                "component.ui2.C-027: props.color '\(ui2C027ColorName)' is not a tokens.md colour this case resolves")
        }
        guard let ui2C027Label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-027: missing props.label")
        }
        return declareCase(
            MakeReadyUI.LegendItem(color: ui2C027Color, label: ui2C027Label),
            // OQ-PB-1: C-027 §3b — "Width is not a variant": the row hugs its label, so
            // the component states its own footprint and the call site fixes no width; it
            // supplies the outer margin and the ground only.
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "component.ui2.C-022":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-022: missing state.component")
        }
        // C-022 §4 gives no prop a default, so a nil is a fixture bug, not a value to guess.
        // `value` and `label` reuse existing fields under the contract's own names, and so does
        // `align` — the struct's `align` is C-024's, the same name and the same `String?`, so
        // rule 3's second bound is satisfied without a rename. Only `layout` is additive.
        guard let ui2C022Value = c.value else {
            throw ViewRegistryError.unknownView("component.ui2.C-022: missing props.value")
        }
        guard let ui2C022Label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-022: missing props.label")
        }
        guard let ui2C022LayoutRaw = c.layout,
              let ui2C022Layout = MakeReadyUI.MetaPair.Layout(rawValue: ui2C022LayoutRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-022: props.layout must be inline|stacked")
        }
        // C-022 §4: "`align` is inert under `layout=stacked`. That is a sparse matrix, not a
        // missing state." So the stacked state carries no `align` key and `.left` is passed as
        // the unread placeholder — `stackedColumn` never reads it, and §3d declines to propose a
        // stacked `align` rather than inventing one. Under `inline` the key is required: both
        // orders are designed (§3a), so a nil there IS a fixture bug.
        let ui2C022Align: MakeReadyUI.MetaPair.Align
        switch ui2C022Layout {
        case .stacked:
            ui2C022Align = .left
        case .inline:
            guard let raw = c.align, let parsed = MakeReadyUI.MetaPair.Align(rawValue: raw) else {
                throw ViewRegistryError.unknownView(
                    "component.ui2.C-022: props.align must be Left|Right when layout=inline")
            }
            ui2C022Align = parsed
        }
        return declareCase(
            MakeReadyUI.MetaPair(
                value: ui2C022Value,
                label: ui2C022Label,
                layout: ui2C022Layout,
                align: ui2C022Align,
                // C-022 §4 gives `valueFirst` a default — `false`, the drawn order — so a missing
                // key is the contract's own value here, not a guess. Inert under `layout=inline`.
                valueFirst: c.valueFirst ?? false
            ),
            // OQ-PB-1: C-022 §3c — "Width is not a variant … every form hugs its content", and
            // §2 sets neither height. The contract states no master width, so the call site
            // fixes none; it supplies the outer margin and the ground only, as C-027's does.
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "component.ui2.C-052":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-052: missing state.component")
        }
        // C-052 §4 gives neither rendering prop a default (R-07), so a nil is a fixture bug,
        // not a value to guess. `content` decodes C-052's `DayChip.Content` object through the
        // either-shape `CaptureContentOrChildren` (C-091's slot is the other shape); `state`
        // reuses the existing `String?` field under the contract's own name.
        let ui2C052Content: MakeReadyUI.DayChip.Content
        switch (c.content?.dayChip?.day, c.content?.dayChip?.weekday, c.content?.dayChip?.label) {
        case let (day?, nil, nil):
            ui2C052Content = .day(day)
        case let (nil, weekday?, nil):
            ui2C052Content = .weekday(letter: weekday.letter, name: weekday.name)
        case let (nil, nil, label?):
            ui2C052Content = .label(label)
        default:
            throw ViewRegistryError.unknownView(
                "component.ui2.C-052: props.content must be {\"day\": n}, {\"weekday\": {\"letter\", \"name\"}} or {\"label\": s}"
            )
        }
        let ui2C052IsLabel: Bool
        if case .label = ui2C052Content { ui2C052IsLabel = true } else { ui2C052IsLabel = false }
        guard let ui2C052Raw = c.state,
              let ui2C052State = MakeReadyUI.DayChip.State(rawValue: ui2C052Raw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-052: props.state must be Default|Active")
        }
        return declareCase(
            MakeReadyUI.DayChip(
                content: ui2C052Content,
                state: ui2C052State,
                isEmpty: c.isEmpty ?? false,
                fillToken: c.fillToken,
                isUsed: c.isUsed ?? false
            ),
            // C-052 §2 fixes the day and weekday footprints (40×48, 32×32), so the call site fixes
            // no width for them. The label look fills its column (2026-11-10): one 5-column grid
            // column at 375pt (~60pt) is the width the call site gives it.
            ui2C052IsLabel
                ? PreviewFrame(width: 60, alignment: .leading)
                : PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "component.ui2.C-057":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-057: missing state.component")
        }
        // C-057 §4 gives `progress` no default, so a nil is a fixture bug, not a value to guess.
        guard let ui2C057Progress = c.progress else {
            throw ViewRegistryError.unknownView("component.ui2.C-057: props.progress is required")
        }
        // note 2026-09-12T02:28:29.097Z renames §4's `style` {Thick, Thin} to a t-shirt `size`;
        // the fixture carries lg/sm, which are the note's names for the two DESIGNED heights.
        // `md` and `xs` (OQ-C-125-001) are §3 rows of their own.
        guard let ui2C057SizeRaw = c.size?.stringValue,
              let ui2C057Size = MakeReadyUI.PercentBar.Size(rawValue: ui2C057SizeRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-057: props.size must be xs|sm|md|lg")
        }
        guard let ui2C057AlignedRaw = c.aligned,
              let ui2C057Aligned = MakeReadyUI.PercentBar.Aligned(rawValue: ui2C057AlignedRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-057: props.aligned must be Right|Left")
        }
        // note 2026-09-12T02:28:29.097Z: solid is the default fill.
        let ui2C057FillStyle: MakeReadyUI.PercentBar.FillStyle
        if let raw = c.fillStyle {
            guard let parsed = MakeReadyUI.PercentBar.FillStyle(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-057: props.fillStyle must be solid|gradient")
            }
            ui2C057FillStyle = parsed
        } else {
            ui2C057FillStyle = .solid
        }
        // note 2026-09-12T02:28:29.097Z: the colour is an OVERRIDE — nil derives it from the
        // thresholds. Carried as a tokens.md row name, the way C-027's `color` is, because
        // SwiftLint forbids `Color(hex:)` and an unrecognised name must throw rather than
        // render a plausible colour.
        var ui2C057FillColor: Color?
        if let name = c.fillColor {
            switch name {
            case "color-positive": ui2C057FillColor = MakeReadyUI.Token.positive
            case "color-warning":  ui2C057FillColor = MakeReadyUI.Token.warning
            case "color-negative": ui2C057FillColor = MakeReadyUI.Token.negative
            case "color-accent":   ui2C057FillColor = MakeReadyUI.Token.accent
            default:
                throw ViewRegistryError.unknownView(
                    "component.ui2.C-057: props.fillColor '\(name)' is not a tokens.md colour this case resolves")
            }
        }
        // note 2026-09-12T02:28:29.097Z: "there should be a default applied 0.2 red, 0.4 yellow
        // 0.7 green" — supplied by the view, so a missing key is the note's own value.
        let ui2C057Thresholds = c.thresholds.map {
            MakeReadyUI.PercentBar.Thresholds(red: $0.red, yellow: $0.yellow, green: $0.green)
        } ?? .standard
        // Omitted by every fixture on purpose: an animating fill would race the capture.
        var ui2C057Animation: MakeReadyUI.PercentBar.FillAnimation?
        if let a = c.fillAnimation {
            guard let easing = MakeReadyUI.PercentBar.Easing(rawValue: a.easing) else {
                throw ViewRegistryError.unknownView(
                    "component.ui2.C-057: props.fillAnimation.easing must be linear|easeIn|easeOut|easeInOut")
            }
            ui2C057Animation = MakeReadyUI.PercentBar.FillAnimation(duration: a.duration, easing: easing)
        }
        return declareCase(
            MakeReadyUI.PercentBar(
                progress: ui2C057Progress,
                fillColor: ui2C057FillColor,
                size: ui2C057Size,
                aligned: ui2C057Aligned,
                fillStyle: ui2C057FillStyle,
                thresholds: ui2C057Thresholds,
                fillAnimation: ui2C057Animation
            ),
            // OQ-PB-1: C-057 §1 deviation 2 — "The track width is the sheet's, not the
            // component's … The bar fills the width its host gives it and takes no width prop."
            // 255 is what the sheet draws and what the frozen snapshot measures, so the call
            // site pins it: the diff is against that render, not against a device-width bar.
            PreviewFrame(width: 255, alignment: .leading)
        )
    case "component.ui2.C-035":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-035: missing state.component")
        }
        // C-035 §4 `type` enumerates its values, so an unrecognised one must throw rather than
        // fall back to a plausible presentation.
        guard let ui2C035TypeRaw = c.type,
              let ui2C035Type = MakeReadyUI.FilterChip.ChipType(rawValue: ui2C035TypeRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-035: props.type must be Menu|Button|Font")
        }
        // §4 gives `active` and `label` no default (R-07) — a nil is a fixture bug.
        guard let ui2C035Active = c.active else {
            throw ViewRegistryError.unknownView("component.ui2.C-035: props.active is required")
        }
        guard let ui2C035Label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-035: props.label is required")
        }
        // §4: "`font` is required in `type=Font`" and ignored by the other types. The value set is
        // C-092's (`CanvasTextObject.Font`), decoded exactly as C-092's own case decodes it.
        var ui2C035Font: MakeReadyUI.CanvasTextObject.Font?
        switch c.font {
        case "display": ui2C035Font = .display
        case "sans": ui2C035Font = .sans
        case "serif": ui2C035Font = .serif
        case "mono": ui2C035Font = .mono
        case "classic": ui2C035Font = .classic
        case nil: ui2C035Font = nil
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-035: props.font must be display|sans|serif|mono|classic")
        }
        if ui2C035Type == .font && ui2C035Font == nil {
            throw ViewRegistryError.unknownView("component.ui2.C-035: props.font is required in type=Font")
        }
        // NO width frame: C-035 §3b — every type hugs its label, so the preview fills the device
        // width leading-aligned and a bare capture is the chip at its own size.
        return declareCase(
            MakeReadyUI.FilterChip(
                type: ui2C035Type,
                active: ui2C035Active,
                label: ui2C035Label,
                font: ui2C035Font
            ),
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "component.ui2.C-064":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-064: missing state.component")
        }
        // C-064 §4 gives neither prop a default — the `3`/`3` Figma renders are sample content
        // (§1 deviation 1), not the contract's defaults — so a nil is a fixture bug, not a value
        // to guess.
        guard let ui2C064Months = c.months else {
            throw ViewRegistryError.unknownView("component.ui2.C-064: props.months is required")
        }
        // `days` is the polymorphic `CaptureDays`; C-064 §4 types it `Int`, which is the field's
        // `.duration` branch. C-026 reads `.timeline` from the same field.
        guard let ui2C064Days = c.days?.duration else {
            throw ViewRegistryError.unknownView("component.ui2.C-064: props.days must be an Int")
        }
        return declareCase(
            MakeReadyUI.DateSpanIndicator(months: ui2C064Months, days: ui2C064Days),
            // OQ-PB-1: C-064 §2 fixes the component's own footprint at 184×88 (§1 deviation
            // 5: "The 88 and the 184 **are** set"), so the call site fixes no width — it
            // supplies the outer margin and the ground only, as C-052's and C-053's do.
            // Whether that box is designed or authoring residue is OQ-C-064-2; if the owner
            // rules "hug the content", the frame comes off the view, not off this line.
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "component.ui2.C-047":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-047: missing state.component")
        }
        // C-047 §4 gives `title` and `selected` no default — "Private" and the two Figma
        // symbols' `state` are sample content (§1 deviation 1), not the contract's defaults —
        // so a nil is a fixture bug, not a value to guess. `description` is `String?` in §4
        // itself: nil IS the contract's title-only configuration, so it passes through as is.
        guard let ui2C047Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-047: props.title is required")
        }
        // `selected` decodes Bool-or-String since the C-028 retype (CaptureFixture.swift); C-047's
        // is the Bool, so a String here is as much a fixture bug as a missing key.
        guard let ui2C047Selected = c.selected?.boolValue else {
            throw ViewRegistryError.unknownView("component.ui2.C-047: props.selected is required")
        }
        // C-047 §4 `size` (D77) defaults to `.default`. It reuses the existing `size` field
        // (Double-or-String, as C-048 does) — no new field; an unknown value throws.
        var ui2C047Size = MakeReadyUI.RadioOptionRow.Size.default
        if let raw = c.size?.stringValue {
            guard let parsed = MakeReadyUI.RadioOptionRow.Size(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-047: props.size must be default|large")
            }
            ui2C047Size = parsed
        }
        return declareCase(
            MakeReadyUI.RadioOptionRow(
                title: ui2C047Title,
                description: c.description,
                selected: ui2C047Selected,
                // §4 gives both a default of `false`, so a missing key is that default.
                recommended: c.recommended ?? false,
                disabled: c.disabled ?? false,
                size: ui2C047Size
            ),
            // OQ-PB-1: C-047 §1 deviation 2 — "The symbols are 408 wide; the row is
            // width-driven by its consumer." 408 is the sampled width the frozen snapshot
            // measures, so the call site pins it: the diff is against that render, and the
            // sampled description wraps to the same two lines it does in Figma.
            PreviewFrame(width: 408, alignment: .leading)
        )
    case "component.ui2.C-048":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-048: missing state.component")
        }
        // C-048 §4 gives `label` and `role` no default, so a nil is a fixture bug, not a value
        // to guess. `role` enumerates its values, so an unrecognised one must throw rather than
        // fall back to a plausible paint row (rule 5's one-owner rule, read from this side).
        guard let ui2C048Label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-048: props.label is required")
        }
        guard let ui2C048RoleRaw = c.role,
              let ui2C048Role = MakeReadyUI.PageActionButton.Role(rawValue: ui2C048RoleRaw) else {
            throw ViewRegistryError.unknownView(
                "component.ui2.C-048: props.role must be affirmative|destructive|prominent|secondary|accent")
        }
        // C-048 §4 #3: `size` defaults to `.md`. It reuses the existing `size` field
        // (CaptureDoubleOrString, read as its string — the C-092 / card precedent).
        var ui2C048Size = MakeReadyUI.PageActionButton.Size.md
        if let raw = c.size?.stringValue {
            guard let s = MakeReadyUI.PageActionButton.Size(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-048: props.size must be md|lg")
            }
            ui2C048Size = s
        }
        // C-048 §4 #3–#5: `glyph` is any library glyph (nil = label-only); `glyphPosition` and
        // `layout` default to `.trailing` / `.spread`. A value outside a closed set throws.
        var ui2C048Glyph: MakeReadyUI.GlyphName?
        if let raw = c.glyph {
            guard let g = MakeReadyUI.GlyphName(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-048: props.glyph '\(raw)' is not a library glyph")
            }
            ui2C048Glyph = g
        }
        var ui2C048GlyphPosition = MakeReadyUI.PageActionButton.GlyphPosition.trailing
        if let raw = c.glyphPosition {
            guard let p = MakeReadyUI.PageActionButton.GlyphPosition(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-048: props.glyphPosition must be leading|trailing")
            }
            ui2C048GlyphPosition = p
        }
        var ui2C048Layout = MakeReadyUI.PageActionButton.Layout.spread
        if let raw = c.layout {
            guard let l = MakeReadyUI.PageActionButton.Layout(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-048: props.layout must be spread|centered")
            }
            ui2C048Layout = l
        }
        return declareCase(
            MakeReadyUI.PageActionButton(
                label: ui2C048Label,
                role: ui2C048Role,
                size: ui2C048Size,
                glyph: ui2C048Glyph,
                glyphPosition: ui2C048GlyphPosition,
                layout: ui2C048Layout,
                // C-048 §4 gives `enabled` a default — `true` — so a missing key is the
                // contract's own value here, not a guess.
                enabled: c.enabled ?? true
            ),
            // OQ-PB-1: C-048 §2 — "**Width is the consumer's.** The symbols hug their label;
            // every consumer stretches the button to its content width — 408 on the 440pt screen
            // frames … Hug width is sheet presentation only and is never rendered in a screen."
            // So the call site pins 408, the width both screen consumers use. The frozen snapshot
            // is the SET at hug width, so width is not comparable against it by construction —
            // height, paint, radius and type are.
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-039":
        guard fixture.state?.component != nil else {
            throw ViewRegistryError.unknownView("component.ui2.C-039: missing state.component")
        }
        // C-039 §4 has exactly one prop, `action`, which is interaction-bearing and defaulted
        // to a no-op in the view — so the `default` state's prop bag is authored empty and
        // nothing on `c` is read. §1 deviation 1: there is no variant prop to decode.
        return declareCase(
            MakeReadyUI.ClearSearchButton(),
            // No master width to pin (OQ-PB-1): like C-021 this component states its own
            // footprint — §2's 32×32 frame — so the call site adds only the page margin
            // and the ground. §1 deviation 2: the frozen snapshot is framed over the design
            // file's page ground `#030405` = `color-layout-background`, and the component
            // itself paints no fill, so that ground lives HERE, not in the view.
            PreviewFrame(intrinsic: true)
        )
    case "component.ui2.C-028":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-028: missing state.component")
        }
        // C-028 §4 gives neither `options` nor `selected` a default, so a nil is a fixture
        // bug, not a value to guess. Both reuse existing fields under the contract's own
        // names: `options` decodes `[String]` (`.strings`, retyped for C-036); `selected` was `Bool?` and is retyped to
        // decode Bool-or-String (CaptureFixture.swift) — C-028's is the String.
        guard let ui2C028Options = c.options?.strings else {
            throw ViewRegistryError.unknownView("component.ui2.C-028: props.options is required")
        }
        guard let ui2C028Selected = c.selected?.stringValue else {
            throw ViewRegistryError.unknownView("component.ui2.C-028: props.selected (String) is required")
        }
        return declareCase(
            MakeReadyUI.InlineDropdown(options: ui2C028Options, selected: ui2C028Selected),
            // OQ-PB-1: C-028 §3b — "Width is not a variant": the row hugs its label, so the
            // component states its own footprint (61×24 at "All time") and the call site
            // fixes no width; it supplies the outer margin and the ground only. §2:
            // "Placement is the consumer's, not this row's."
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "component.ui2.C-049":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-049: missing state.component")
        }
        // C-049 §4 gives `label` no default, so a nil is a fixture bug, not a value to guess.
        // `style` enumerates its values and defaults to `default`, so a MISSING key is the
        // contract's own value while an unrecognised one must throw (rule 5's one-owner rule).
        guard let ui2C049Label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-049: props.label is required")
        }
        let ui2C049Style: MakeReadyUI.LinkButton.Style
        if let raw = c.style?.stringValue {
            guard let parsed = MakeReadyUI.LinkButton.Style(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-049: props.style must be default|muted")
            }
            ui2C049Style = parsed
        } else {
            ui2C049Style = .default
        }
        return declareCase(
            MakeReadyUI.LinkButton(
                label: ui2C049Label,
                style: ui2C049Style,
                // C-049 §4 gives `isEnabled` a default — `true` — so a missing key is the
                // contract's own value here, not a guess.
                isEnabled: c.isEnabled ?? true
            ),
            // OQ-PB-1: C-049 §2 — "**Hug-width** — the component is as wide as its label and
            // never stretches", so the call site fixes no width; it supplies the outer margin
            // and the ground only, leading-aligned as both consumers place it (C-051 leading
            // under the prompt; C-020 trailing in its header row — a consumer's choice).
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "component.ui2.C-077":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-077: missing state.component")
        }
        // C-077 §4 gives no prop a default — the "25%" / "0%" Figma renders are sample
        // content (§1 deviation 1) — so a nil is a fixture bug, not a value to guess.
        // `direction` enumerates its values (rule 5's one-owner rule): an unrecognised one
        // must throw rather than render a plausible arrow. It is never derived from `label`
        // (owner ruling 2026-09-17, OQ-C-077-2).
        guard let ui2C077DirectionRaw = c.direction else {
            throw ViewRegistryError.unknownView("component.ui2.C-077: props.direction is required")
        }
        guard let ui2C077Direction = MakeReadyUI.TrendIndicator.Direction(rawValue: ui2C077DirectionRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-077: props.direction must be up|down|neutral")
        }
        // `polarity` (owner note 2026-09-17 04:23, assimilated) enumerates its values the same
        // way and is independent of `direction` — all nine cells are legal (OQ-C-077-4), so
        // the case validates each prop alone and never the pair.
        guard let ui2C077PolarityRaw = c.polarity else {
            throw ViewRegistryError.unknownView("component.ui2.C-077: props.polarity is required")
        }
        guard let ui2C077Polarity = MakeReadyUI.TrendIndicator.Polarity(rawValue: ui2C077PolarityRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-077: props.polarity must be positive|negative|neutral")
        }
        guard let ui2C077Label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-077: props.label is required")
        }
        return declareCase(
            MakeReadyUI.TrendIndicator(direction: ui2C077Direction, polarity: ui2C077Polarity, label: ui2C077Label),
            // OQ-PB-1: C-077 §3b — "Width is not a variant": the row hugs its label, so
            // the component states its own footprint and the call site fixes no width; it
            // supplies the outer margin and the ground only, as C-027's does.
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    default:
        return nil
    }
}

/// Part 7 of `buildCaptureView` — nil when `fixture.view` is not one of its cases.
@MainActor @inline(never)
private func buildCaptureViewPart7(_ fixture: CaptureFixture, authManager: AuthManager) throws -> AnyView? {
    switch fixture.view {
    case "component.ui2.C-051":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-051: missing state.component")
        }
        // C-051 §4: `state`, `promptCopy` and `suggestions` are **Required**, so a nil is a
        // fixture bug, not a value to guess; `pairs` defaults to empty. `state` enumerates its values (rule 5's one-owner rule):
        // an unrecognised one must throw rather than render a plausible body.
        guard let ui2C051StateRaw = c.state else {
            throw ViewRegistryError.unknownView("component.ui2.C-051: props.state is required")
        }
        guard let ui2C051State = MakeReadyUI.AISuggestionsBlock.State(rawValue: ui2C051StateRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-051: props.state must be prompt|generating|list|regenerating|empty")
        }
        guard let ui2C051PromptCopy = c.promptCopy else {
            throw ViewRegistryError.unknownView("component.ui2.C-051: props.promptCopy is required")
        }
        guard let ui2C051Suggestions = c.suggestions else {
            throw ViewRegistryError.unknownView("component.ui2.C-051: props.suggestions is required")
        }
        return declareCase(
            MakeReadyUI.AISuggestionsBlock(
                state: ui2C051State,
                promptCopy: ui2C051PromptCopy,
                suggestions: ui2C051Suggestions,
                pairs: (c.pairs ?? []).map { .init(title: $0.title, description: $0.description) }
            ),
            // OQ-PB-1: C-051 §2 — "full container width (deviation 1)": every designed frame
            // is 408 wide, the page's content width at the design viewport, so the call site
            // fixes that master width and supplies the outer margin and the ground.
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-050":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-050: missing state.component")
        }
        // C-050 §4 gives `title` no default — it is the whole of the row's content and is
        // **Required** (R-07) — so a nil is a fixture bug, not a value to guess. `onAdd` is
        // interaction-bearing and defaulted to a no-op in the view (R-03).
        guard let ui2C050Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-050: props.title is required")
        }
        return declareCase(
            MakeReadyUI.SuggestionRow(title: ui2C050Title, description: c.description),
            // OQ-PB-1: C-050 §1 deviation 1 — "Width is container-driven … the three consumed
            // instances in `3860:8334` are 408 (the page's content width)". The sheet symbol
            // is 304, but the consumer is what the row is for, so the call site fixes the
            // consumed width (C-051's own master width) and supplies the margin and ground.
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-078":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-078: missing state.component")
        }
        // C-078 §4 gives `suggestions` no default — "Required — no frame shows a default" (R-07)
        // — so a nil is a fixture bug, not a value to guess. `onPick` is interaction-bearing
        // and defaulted to a no-op in the view (R-03).
        guard let ui2C078Suggestions = c.suggestions else {
            throw ViewRegistryError.unknownView("component.ui2.C-078: props.suggestions is required")
        }
        return declareCase(
            MakeReadyUI.SuggestionRows(
                suggestions: ui2C078Suggestions,
                pairs: (c.pairs ?? []).map { .init(title: $0.title, description: $0.description) }
            ),
            // OQ-PB-1: C-078 §1 deviation 1 — "Width is container-driven. Both designed
            // instances are 408 wide — the page's content width." The call site fixes that
            // master width (C-051's own) and supplies the margin and the ground (R-16).
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-070":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-070: missing state.component")
        }
        // C-070 §4 gives a default for nothing — all four rows are **Required** (R-07) — so a
        // missing one is a fixture bug, not a value to guess.
        guard let ui2C070Month = c.month else {
            throw ViewRegistryError.unknownView("component.ui2.C-070: props.month is required")
        }
        guard let ui2C070Weekday = c.weekday else {
            throw ViewRegistryError.unknownView("component.ui2.C-070: props.weekday is required")
        }
        // `day` is a two-shape field (CaptureFixture.swift): C-070 §4 types it `String`, so
        // this case asks for the String and never converts an Int.
        guard let ui2C070Day = c.day?.stringValue else {
            throw ViewRegistryError.unknownView("component.ui2.C-070: props.day (String) is required")
        }
        let ui2C070State: MakeReadyUI.DateBlock.State
        switch c.state {
        case "default": ui2C070State = .default
        case "today": ui2C070State = .today
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-070: props.state must be default|today")
        }
        return declareCase(
            MakeReadyUI.DateBlock(
                month: ui2C070Month,
                weekday: ui2C070Weekday,
                day: ui2C070Day,
                state: ui2C070State
            ),
            // OQ-PB-1: C-070 §2 — "97×38 as designed, in both states … the symbol is 97 wide
            // because its one consumer slot (C-025's content width — now C-023 `kind=day`) is 97". The call site fixes
            // that master width and supplies the outer margin and the ground (R-16).
            PreviewFrame(width: 97)
        )
    case "component.ui2.C-071":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-071: missing state.component")
        }
        // C-071 §4 gives a default for nothing — `line1` and `state` are **Required** (R-07),
        // so a missing one is a fixture bug, not a value to guess. `line2` is `String?` by
        // contract: absent means nil (the two `single` states), not a default.
        guard let ui2C071Line1 = c.line1 else {
            throw ViewRegistryError.unknownView("component.ui2.C-071: props.line1 is required")
        }
        let ui2C071State: MakeReadyUI.ValuePair.State
        switch c.state {
        case "default": ui2C071State = .default
        case "nothing": ui2C071State = .nothing
        case "muted": ui2C071State = .muted
        case "lessonDay": ui2C071State = .lessonDay
        case "highlighted": ui2C071State = .highlighted
        case "single": ui2C071State = .single
        case "singleMuted": ui2C071State = .singleMuted
        default:
            throw ViewRegistryError.unknownView(
                "component.ui2.C-071: props.state must be default|nothing|muted|lessonDay|highlighted|single|singleMuted"
            )
        }
        return declareCase(
            MakeReadyUI.ValuePair(
                line1: ui2C071Line1,
                line2: c.line2,
                state: ui2C071State
            ),
            // OQ-PB-1: C-071 §2 — "95×36 in every state (97×36 inside C-025 — deviation 3)";
            // the symbol is 95 and the block is width-driven, so the call site fixes the
            // symbol's master width and supplies the outer margin and the ground (R-16).
            PreviewFrame(width: 95)
        )
    case "component.ui2.C-023":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-023: missing state.component")
        }
        // C-023 §4: `kind` is the absorbing axis and is required; every other prop is "required
        // within its kind and nil outside it", and "a nil where the kind needs a value is a
        // defect, not a default" — so each kind guards its own required props and throws. The
        // genuinely optional ones read straight through: `averageLabel` (nil = line only),
        // `percent` (only `percentCircle`), `line2` (C-071's single-line states).
        let ui2C023Kind: MakeReadyUI.RailCard.Kind
        switch c.kind {
        case "metric": ui2C023Kind = .metric
        case "day": ui2C023Kind = .day
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-023: props.kind must be metric|day")
        }
        let ui2C023Card: MakeReadyUI.RailCard
        let ui2C023Width: CGFloat
        switch ui2C023Kind {
        case .metric:
            guard let title = c.title else {
                throw ViewRegistryError.unknownView("component.ui2.C-023: metric — props.title is required")
            }
            guard let series = c.series else {
                throw ViewRegistryError.unknownView("component.ui2.C-023: metric — props.series is required")
            }
            guard let value = c.value else {
                throw ViewRegistryError.unknownView("component.ui2.C-023: metric — props.value is required")
            }
            // `trendDirection` / `trendPolarity` take C-077's value sets (rule 5's one-owner
            // rule): an unrecognised value throws rather than rendering a plausible arrow, and
            // the pair is never validated together — all nine cells are legal (OQ-C-077-4).
            guard let directionRaw = c.trendDirection,
                  let direction = MakeReadyUI.TrendIndicator.Direction(rawValue: directionRaw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-023: metric — props.trendDirection must be up|down|neutral")
            }
            guard let polarityRaw = c.trendPolarity,
                  let polarity = MakeReadyUI.TrendIndicator.Polarity(rawValue: polarityRaw) else {
                throw ViewRegistryError.unknownView(
                    "component.ui2.C-023: metric — props.trendPolarity must be positive|negative|neutral"
                )
            }
            guard let trendLabel = c.trendLabel else {
                throw ViewRegistryError.unknownView("component.ui2.C-023: metric — props.trendLabel is required")
            }
            ui2C023Card = MakeReadyUI.RailCard(
                kind: .metric,
                title: title,
                series: series,
                averageLabel: c.averageLabel,
                value: value,
                trendDirection: direction,
                trendPolarity: polarity,
                trendLabel: trendLabel
            )
            // OQ-PB-1: C-023 §2a — "140×192 fixed"; §3d: width follows `kind` and is not a
            // prop, so the call site fixes the kind's master width (R-16).
            ui2C023Width = 140
        case .day:
            let dayState: MakeReadyUI.RailCard.DayState
            switch c.state {
            case "standard": dayState = .standard
            case "transparent": dayState = .transparent
            case "percentCircle": dayState = .percentCircle
            default:
                throw ViewRegistryError.unknownView(
                    "component.ui2.C-023: day — props.state must be standard|transparent|percentCircle"
                )
            }
            guard let month = c.month else {
                throw ViewRegistryError.unknownView("component.ui2.C-023: day — props.month is required")
            }
            guard let weekday = c.weekday else {
                throw ViewRegistryError.unknownView("component.ui2.C-023: day — props.weekday is required")
            }
            // `day` is a two-shape field (CaptureFixture.swift): C-023 §4 types it `String`
            // (→ C-070 `day`), so this case asks for the String and never converts an Int.
            guard let day = c.day?.stringValue else {
                throw ViewRegistryError.unknownView("component.ui2.C-023: day — props.day (String) is required")
            }
            let dateState: MakeReadyUI.DateBlock.State
            switch c.dateState {
            case "default": dateState = .default
            case "today": dateState = .today
            default:
                throw ViewRegistryError.unknownView("component.ui2.C-023: day — props.dateState must be default|today")
            }
            // §4: `series` required in `standard` / `transparent`, nil in `percentCircle`;
            // `percent` required in `percentCircle`, nil otherwise.
            if dayState != .percentCircle, c.series == nil {
                throw ViewRegistryError.unknownView("component.ui2.C-023: day — props.series is required outside percentCircle")
            }
            // `percent` is a two-shape field: C-023 §4 types it `Int` (→ C-062 `percent`).
            if dayState == .percentCircle, c.percent?.intValue == nil {
                throw ViewRegistryError.unknownView("component.ui2.C-023: day — props.percent (Int) is required in percentCircle")
            }
            guard let line1 = c.line1 else {
                throw ViewRegistryError.unknownView("component.ui2.C-023: day — props.line1 is required")
            }
            let detailsState: MakeReadyUI.ValuePair.State
            switch c.detailsState {
            case "default": detailsState = .default
            case "nothing": detailsState = .nothing
            case "muted": detailsState = .muted
            case "lessonDay": detailsState = .lessonDay
            case "highlighted": detailsState = .highlighted
            case "single": detailsState = .single
            case "singleMuted": detailsState = .singleMuted
            default:
                throw ViewRegistryError.unknownView(
                    "component.ui2.C-023: day — props.detailsState must be default|nothing|muted|lessonDay|highlighted|single|singleMuted"
                )
            }
            ui2C023Card = MakeReadyUI.RailCard(
                kind: .day,
                series: c.series,
                state: dayState,
                month: month,
                weekday: weekday,
                day: day,
                dateState: dateState,
                percent: c.percent?.intValue,
                line1: line1,
                line2: c.line2,
                detailsState: detailsState
            )
            // OQ-PB-1: C-023 §2b — "131×192 in every `state`"; §3d: width follows `kind`.
            ui2C023Width = 131
        }
        return declareCase(
            ui2C023Card,
            PreviewFrame(width: ui2C023Width)
        )
    case "component.ui2.C-031":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-031: missing state.component")
        }
        // C-031 §4 (R-07): every prop is required and none has a designed default, so a nil is
        // a fixture bug, not a value to guess. `percent` reuses the two-shape `percent` field
        // (`.intValue`, as C-062 reads it); `count` is `Int` by OQ-C-031-6 and reuses the
        // existing `count: Int?`; `label`, `progress` and `subtitle` already exist under the
        // contract's own names and types. `statusColor` is the one added field.
        guard let ui2C031Percent = c.percent?.intValue else {
            throw ViewRegistryError.unknownView("component.ui2.C-031: props.percent (Int) is required")
        }
        guard let ui2C031Label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-031: props.label is required")
        }
        guard let ui2C031Count = c.count else {
            throw ViewRegistryError.unknownView("component.ui2.C-031: props.count (Int) is required")
        }
        guard let ui2C031Progress = c.progress else {
            throw ViewRegistryError.unknownView("component.ui2.C-031: props.progress is required")
        }
        guard let ui2C031Subtitle = c.subtitle else {
            throw ViewRegistryError.unknownView("component.ui2.C-031: props.subtitle is required")
        }
        // OQ-C-031-1: the closed set C-033 §3b reads from its own `color` field; C-031's
        // prop is `statusColor`, so it is carried under that name (rule 3's second bound).
        guard let ui2C031Raw = c.statusColor,
              let ui2C031Color = MakeReadyUI.EnrollmentStatusRow.StatusColor(rawValue: ui2C031Raw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-031: props.statusColor must be green|yellow|red")
        }
        return declareCase(
            MakeReadyUI.EnrollmentStatusRow(
                percent: ui2C031Percent,
                label: ui2C031Label,
                count: ui2C031Count,
                progress: ui2C031Progress,
                subtitle: ui2C031Subtitle,
                statusColor: ui2C031Color
            ),
            // OQ-PB-1: C-031 §2 — "410×64 in the set, width-driven"; the frozen snapshot is the
            // 410 symbol, so the call site pins that master width (the consumer's 408 is §1
            // deviation 3) and supplies the outer margin and the ground.
            PreviewFrame(width: 410)
        )
    case "component.ui2.C-068":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-068: missing state.component")
        }
        // C-068 §4 gives `label` no default — it is per-instance content (§1 deviation 1) — so
        // a nil is a fixture bug, not a value to guess. `style` defaults to `default` by
        // contract. Both reuse existing fields under the contract's own prop names
        // (CaptureFixture.swift `label` / `style`) — no new field.
        guard let ui2C068Label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-068: missing props.label")
        }
        guard let ui2C068Style = MakeReadyUI.TagChip.Style(rawValue: c.style?.stringValue ?? "default") else {
            throw ViewRegistryError.unknownView("component.ui2.C-068: props.style must be default|solid")
        }
        return declareCase(
            MakeReadyUI.TagChip(label: ui2C068Label, style: ui2C068Style),
            // OQ-PB-1: C-068 §1 deviation 2 — the chip is content-width (hug), "a consumer
            // never sets its width", so the component states its own footprint and the
            // call site fixes no width; it supplies the outer margin and the ground only.
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "component.ui2.C-043":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-043: missing state.component")
        }
        // C-043 §4 gives `value` no default — it is per-instance content (§1 deviation 1) — so
        // a nil is a fixture bug, not a value to guess. `label` defaults to nil (`Single`),
        // `state` to `default` and `labelPosition` to `trailing`, all by contract. `value` /
        // `label` / `state` reuse existing fields; `labelPosition` is its own field
        // (CaptureFixture.swift, added 2026-10-24 with the OQ-C-043-1 rename).
        guard let ui2C043Value = c.value else {
            throw ViewRegistryError.unknownView("component.ui2.C-043: missing props.value")
        }
        guard let ui2C043State = MakeReadyUI.MetaChip.State(rawValue: c.state ?? "default") else {
            throw ViewRegistryError.unknownView(
                "component.ui2.C-043: props.state must be default|accent|complete|highlighted|muted")
        }
        guard let ui2C043LabelPosition = MakeReadyUI.MetaChip.LabelPosition(
            rawValue: c.labelPosition ?? "trailing") else {
            throw ViewRegistryError.unknownView("component.ui2.C-043: props.labelPosition must be trailing|leading")
        }
        return declareCase(
            MakeReadyUI.MetaChip(
                value: ui2C043Value,
                label: c.label,
                state: ui2C043State,
                labelPosition: ui2C043LabelPosition
            ),
            // OQ-PB-1: C-043 §1 deviation 2 — the chip is content-width (hug), "a consumer
            // never sets its width", so the component states its own footprint and the
            // call site fixes no width; it supplies the outer margin and the ground only,
            // as C-068's does.
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "component.ui2.C-076":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-076: missing state.component")
        }
        // C-076 §4 defaults every prop to the designed value, so a missing key is the
        // contract's own default, never a guess. `period` is not read: the shared `period`
        // field is a String (CaptureComponent), and a static capture is phase 0 at any period.
        var ui2C076Color = MakeReadyUI.Token.accent
        if let name = c.color {
            switch name {
            case "color-accent":        ui2C076Color = MakeReadyUI.Token.accent
            case "color-text-primary":  ui2C076Color = MakeReadyUI.Token.textPrimary
            case "color-positive":      ui2C076Color = MakeReadyUI.Token.positive
            case "color-negative":      ui2C076Color = MakeReadyUI.Token.negative
            case "color-highlight":     ui2C076Color = MakeReadyUI.Token.highlight
            default:
                throw ViewRegistryError.unknownView(
                    "component.ui2.C-076: props.color '\(name)' is not a colour token this case resolves")
            }
        }
        var ui2C076Direction = MakeReadyUI.ActivitySpinner.RotationDirection.clockwise
        if let raw = c.direction {
            switch raw {
            case "clockwise":        ui2C076Direction = .clockwise
            case "counterclockwise": ui2C076Direction = .counterclockwise
            default:
                throw ViewRegistryError.unknownView(
                    "component.ui2.C-076: props.direction must be clockwise|counterclockwise")
            }
        }
        return declareCase(
            MakeReadyUI.ActivitySpinner(
                size: CGFloat(c.size?.doubleValue ?? 24),
                strokeWidth: CGFloat(c.strokeWidth ?? 2),
                color: ui2C076Color,
                direction: ui2C076Direction
            )
                // C-076 §2 Pose: the drawn frame is phase 0. The spin starts in onAppear; with
                // animations off it jumps straight to one full turn, which IS phase 0, so the
                // capture cannot catch the ring mid-turn.
                .transaction { $0.disablesAnimations = true },
            // OQ-PB-1: C-076 §2 — "a glyph states a fixed intrinsic size", so the call site
            // fixes no width; it supplies the outer margin and the ground only, as C-043's does.
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "component.ui2.C-020":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-020: missing state.component")
        }
        // C-020 §4: `title` is **Required**, so a nil is a fixture bug. `style` defaults to
        // `.section` and `accessory` to `.none`, both by contract. `title` / `style` reuse the
        // existing fields; `accessory` is the one new field (CaptureUI2SectionAccessory).
        guard let ui2C020Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-020: props.title is required")
        }
        guard let ui2C020Style = MakeReadyUI.SectionHeader.Style(rawValue: c.style?.stringValue ?? "section") else {
            throw ViewRegistryError.unknownView("component.ui2.C-020: props.style must be section|block")
        }
        let ui2C020Accessory: MakeReadyUI.SectionHeader.Accessory
        if let a = c.accessory?.meta {
            guard let glyph = MakeReadyUI.GlyphButton.Glyph(rawValue: a.glyph) else {
                throw ViewRegistryError.unknownView("component.ui2.C-020: accessory.meta.glyph is not a C-021 glyph")
            }
            var secondaryGlyph: MakeReadyUI.GlyphButton.Glyph?
            if let raw = a.secondaryGlyph {
                guard let parsed = MakeReadyUI.GlyphButton.Glyph(rawValue: raw) else {
                    throw ViewRegistryError.unknownView("component.ui2.C-020: accessory.meta.secondaryGlyph is not a C-021 glyph")
                }
                secondaryGlyph = parsed
            }
            ui2C020Accessory = .meta(
                value: a.value, label: a.label, glyph: glyph,
                secondaryGlyph: secondaryGlyph, secondaryLabel: a.secondaryLabel ?? "Sort",
                secondaryEnabled: a.secondaryEnabled ?? true
            )
        } else if let a = c.accessory?.link {
            guard let linkStyle = MakeReadyUI.LinkButton.Style(rawValue: a.style) else {
                throw ViewRegistryError.unknownView("component.ui2.C-020: accessory.link.style must be default|muted")
            }
            ui2C020Accessory = .link(label: a.label, style: linkStyle)
        } else if let a = c.accessory?.dropdown {
            ui2C020Accessory = .dropdown(label: a.label)
        } else if let a = c.accessory?.caption {
            guard let glyph = MakeReadyUI.GlyphButton.Glyph(rawValue: a.glyph) else {
                throw ViewRegistryError.unknownView("component.ui2.C-020: accessory.caption.glyph is not a C-021 glyph")
            }
            ui2C020Accessory = .caption(label: a.label, glyph: glyph)
        } else {
            ui2C020Accessory = .none
        }
        return declareCase(
            MakeReadyUI.SectionHeader(title: ui2C020Title, style: ui2C020Style, accessory: ui2C020Accessory),
            // OQ-PB-1: C-020 §2 — width-driven (R-16); every live instance's content width is
            // 408 (440 with px16, or 408 at x16 — §1 deviation 1), so the call site fixes that
            // master width and supplies the outer margin and the ground.
            PreviewFrame(width: 408)
        )
    case "screen.2.0.edit-text-single-field":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.edit-text-single-field: missing state.component")
        }
        // A missing field takes this build's `clean` sample (§2's Group name content table).
        let screen = MakeReadyUI.EditTextSingleFieldScreen(
            state: .init(
                title: c.title ?? "Group name",
                description: c.description ?? "The group name is the primary title for your group that will be surfaced anytime the group is displayed in a MakeReady app",
                label: c.label ?? "Group name",
                placeholder: c.placeholder ?? "",
                text: c.text ?? "Young professionals",
                loadedValue: c.loadedValue ?? "Young professionals",
                focused: c.focused ?? false,
                saving: c.saving ?? false,
                promptCopy: c.promptCopy ?? "If you need help coming up with a name for your group, MakeReady AI can analyze your content and provide suggestions.",
                aiState: c.aiState ?? "prompt",
                suggestions: c.suggestions ?? []
            )
        )
        // The canvas: devices[0]'s width (iphone-16-pro-max, 440pt) × the linked frame's height.
        if let height = c.__frameHeight {
            return AnyView(screen.frame(width: 440, height: CGFloat(height), alignment: .top))
        }
        return AnyView(screen.frame(width: 440))
    case "screen.2.0.edit-option-field":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.edit-option-field: missing state.component")
        }
        // A missing field takes this build's `clean` sample (the Visibility Use, frozen frame).
        let screen = MakeReadyUI.EditOptionFieldScreen(
            state: .init(
                title: c.title ?? "Visibility",
                description: c.description ?? "Visibility determines who is able to view the group",
                options: c.options?.strings ?? ["Private", "Public"],
                optionDescriptions: c.optionDescriptions ?? [
                    "Only active members of the group can view information about the group, organization, and group leader.",
                    "Anyone can search and view information about the group and the group leader."
                ],
                loadedValue: c.loadedValue ?? "Private",
                selectedOption: c.selectedOption ?? "Private",
                saving: c.saving ?? false,
                errorMessage: c.errorMessage ?? ""
            )
        )
        // The canvas: devices[0]'s width (iphone-16-pro-max, 440pt) × the linked frame's height.
        if let height = c.__frameHeight {
            return AnyView(screen.frame(width: 440, height: CGFloat(height), alignment: .top))
        }
        return AnyView(screen.frame(width: 440))
    case "screen.2.0.edit-options-custom-field":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.edit-options-custom-field: missing state.component")
        }
        // A missing field takes this build's `clean` sample (the Age-range instance, frozen frame).
        let screen = MakeReadyUI.EditOptionsCustomFieldScreen(
            state: .init(
                title: c.title ?? "Age range",
                description: c.description ?? "If an age range is specified, then every member who joins must fall within the specified range.",
                options: c.options?.strings ?? ["Any age", "18 - 25", "26 - 35", "36 - 50", "Custom range"],
                presetMinimums: c.presetMinimums ?? [18, 26, 36],
                presetMaximums: c.presetMaximums ?? [25, 35, 50],
                minimumLabel: c.minimumLabel ?? "Minimum age",
                maximumLabel: c.maximumLabel ?? "Maximum age",
                minimumPlaceholder: c.minimumPlaceholder ?? "18",
                maximumPlaceholder: c.maximumPlaceholder ?? "24",
                selectedOption: c.selectedOption ?? "Any age",
                minimum: c.minimum ?? "",
                maximum: c.maximum ?? "",
                loadedMinimum: c.loadedMinimum ?? "",
                loadedMaximum: c.loadedMaximum ?? "",
                focusedInput: c.focusedInput ?? "",
                saving: c.saving ?? false
            )
        )
        // The canvas: devices[0]'s width (iphone-16-pro-max, 440pt) × the linked frame's height.
        if let height = c.__frameHeight {
            return AnyView(screen.frame(width: 440, height: CGFloat(height), alignment: .top))
        }
        return AnyView(screen.frame(width: 440))
    case "screen.2.0.edit-text-multi-field":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.edit-text-multi-field: missing state.component")
        }
        // A missing field takes this build's `clean` sample (§2's Group description content table;
        // the label is OQ-edit-text-multi-field-1's proposed default).
        let screen = MakeReadyUI.EditTextMultiFieldScreen(
            state: .init(
                title: c.title ?? "Description",
                description: c.description ?? "The group description is used to help others understand the purpose of your group at a glance.",
                label: c.label ?? "Group description",
                placeholder: c.placeholder ?? "",
                text: c.text ?? "A group designed for young men who are out of college and are beginning their professional journey",
                loadedValue: c.loadedValue ?? "A group designed for young men who are out of college and are beginning their professional journey",
                focused: c.focused ?? false,
                saving: c.saving ?? false,
                promptCopy: c.promptCopy ?? "If you need help writing a description for your group, MakeReady AI can analyze your content and provide suggestions.",
                aiState: c.aiState ?? "prompt",
                suggestions: c.suggestions ?? []
            )
        )
        // The canvas: devices[0]'s width (iphone-16-pro-max, 440pt) × the linked frame's height.
        if let height = c.__frameHeight {
            return AnyView(screen.frame(width: 440, height: CGFloat(height), alignment: .top))
        }
        return AnyView(screen.frame(width: 440))
    case "component.ui2.C-032":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-032: missing state.component")
        }
        // C-032 §4: `title`, `author` and `createdLabel` are required (no contract default), so a
        // nil is a fixture bug. `onMenu` has R-03's no-op default and no render effect.
        guard let ui2C032Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-032: props.title is required")
        }
        guard let ui2C032Author = c.author else {
            throw ViewRegistryError.unknownView("component.ui2.C-032: props.author is required")
        }
        guard let ui2C032Created = c.createdLabel else {
            throw ViewRegistryError.unknownView("component.ui2.C-032: props.createdLabel is required")
        }
        return declareCase(
            MakeReadyUI.FollowedProgramHeader(title: ui2C032Title, author: ui2C032Author, createdLabel: ui2C032Created),
            // C-032 §2: "At the designed width of 408, the call site's `space-page-margin` inset
            // sits outside this row" — the master width, margin and ground live here (R-16).
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-054":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-054: missing state.component")
        }
        // C-054 §4: `title`, `progress`, `progressLabel` and `metadata` are required (no contract
        // default), so a nil is a fixture bug. `imageURL` / `initials` default to nil; `onTap`
        // has R-03's no-op default and no render effect.
        guard let ui2C054Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-054: props.title is required")
        }
        guard let ui2C054Progress = c.progress else {
            throw ViewRegistryError.unknownView("component.ui2.C-054: props.progress is required")
        }
        guard let ui2C054ProgressLabel = c.progressLabel else {
            throw ViewRegistryError.unknownView("component.ui2.C-054: props.progressLabel is required")
        }
        guard let ui2C054Metadata = c.metadata else {
            throw ViewRegistryError.unknownView("component.ui2.C-054: props.metadata is required (may be [])")
        }
        // Each entry is a C-043 MetaChip's own props. C-054 §3 spells them with C-043's RULED
        // names — `state: accent` (OQ-C-043-5) and `labelPosition: leading | trailing`
        // (OQ-C-043-1), which C-043 §4 and its build carry since 2026-10-24; `purple` is still
        // read as `accent` for older fixtures. An unrecognised value throws.
        var ui2C054Chips: [MakeReadyUI.AvatarProgressRow.Chip] = []
        for (index, item) in ui2C054Metadata.enumerated() {
            guard let value = item.value else {
                throw ViewRegistryError.unknownView("component.ui2.C-054: metadata[\(index)].value is required")
            }
            let state: MakeReadyUI.MetaChip.State
            switch item.state ?? "default" {
            case "accent", "purple": state = .accent
            case "default": state = .default
            case "complete": state = .complete
            default:
                throw ViewRegistryError.unknownView(
                    "component.ui2.C-054: metadata[\(index)].state must be default|accent|complete")
            }
            let labelPosition: MakeReadyUI.MetaChip.LabelPosition
            switch item.labelPosition ?? "trailing" {
            case "trailing": labelPosition = .trailing
            case "leading": labelPosition = .leading
            default:
                throw ViewRegistryError.unknownView(
                    "component.ui2.C-054: metadata[\(index)].labelPosition must be leading|trailing")
            }
            ui2C054Chips.append(.init(value: value, label: item.label, state: state, labelPosition: labelPosition))
        }
        // Seed the photo synchronously so the snapshot's single layout pass can render it —
        // same mechanism and same reason as the C-033 / C-038 cases above.
        let ui2C054ImageURL = c.imageURL.flatMap(URL.init(string:))
        if let photoURL = ui2C054ImageURL, photoURL.scheme?.hasPrefix("http") == true,
           let data = try? Data(contentsOf: photoURL), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: photoURL)
        }
        return declareCase(
            MakeReadyUI.AvatarProgressRow(
                title: ui2C054Title,
                imageURL: ui2C054ImageURL,
                initials: c.initials,
                progress: ui2C054Progress,
                progressLabel: ui2C054ProgressLabel,
                metadata: ui2C054Chips
            ),
            // C-054 §1 deviation 3: "the row fills the width its host gives it (R-16). 408 is the
            // sheet's sample" — the master width, margin and ground live here.
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-060":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-060: missing state.component")
        }
        // C-060 §4: every prop Required (R-07) — a missing one is a fixture bug, not a value to guess.
        guard let ui2C060Month = c.month else {
            throw ViewRegistryError.unknownView("component.ui2.C-060: props.month is required")
        }
        guard let ui2C060Weekday = c.weekday else {
            throw ViewRegistryError.unknownView("component.ui2.C-060: props.weekday is required")
        }
        // `day` is a two-shape field (CaptureFixture.swift): C-060 §4 types it `String`.
        guard let ui2C060Day = c.day?.stringValue else {
            throw ViewRegistryError.unknownView("component.ui2.C-060: props.day (String) is required")
        }
        return declareCase(
            MakeReadyUI.CalendarDateCard(month: ui2C060Month, weekday: ui2C060Weekday, day: ui2C060Day),
            // C-060 §1 deviation 4: "Width is the call site's (R-16); 96 is what every known call
            // site gives" — the master width, margin and ground live here.
            PreviewFrame(width: 96)
        )
    case "component.ui2.C-079":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-079: missing state.component")
        }
        // C-079 §4 `image: Image?` — the fixture names the screenshot by URL and this case
        // resolves it, playing the caller (R-04 / R-19: the view does no loading). Absent is
        // `nil`, the `empty` state. A URL that is present but unreadable is a fixture bug,
        // not a quiet fall-back to `empty`.
        var ui2C079Image: Image?
        if let raw = c.image {
            guard let url = URL(string: raw), let data = try? Data(contentsOf: url),
                  let uiImage = UIImage(data: data) else {
                throw ViewRegistryError.unknownView("component.ui2.C-079: props.image \"\(raw)\" is not a readable image URL")
            }
            ui2C079Image = Image(uiImage: uiImage)
        }
        return declareCase(
            // C-079 §4 `glyph` (2026-11-09): the shared `glyph` field carries a GlyphName raw
            // value; absent is `nil`. A name the library does not have is a fixture bug.
            MakeReadyUI.ActivityScreenshot(image: ui2C079Image, glyph: try c.glyph.map { raw in
                guard let name = MakeReadyUI.GlyphName(rawValue: raw) else {
                    throw ViewRegistryError.unknownView("component.ui2.C-079: props.glyph \"\(raw)\" is not a library glyph")
                }
                return name
            }),
            // C-079 §2: "The design instance is 112×244" — the master width, margin and
            // ground live here (R-16); the height follows from the width.
            PreviewFrame(width: 112)
        )
    case "component.ui2.C-067":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-067: missing state.component")
        }
        // §4: `glyph` and `label` are required (R-07), so a nil is a fixture bug. `tone`
        // defaults to `.standard`; `onTap` is a no-op in the view.
        guard let glyph = c.glyph else {
            throw ViewRegistryError.unknownView("component.ui2.C-067: missing props.glyph")
        }
        guard let label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-067: missing props.label")
        }
        let ui2C067Tone: MakeReadyUI.ActionMenuRow.Tone
        switch c.tone ?? "standard" {
        case "standard": ui2C067Tone = .standard
        case "destructive": ui2C067Tone = .destructive
        case let other:
            throw ViewRegistryError.unknownView("component.ui2.C-067: props.tone \"\(other)\" must be standard|destructive")
        }
        return declareCase(
            MakeReadyUI.ActionMenuRow(glyph: glyph, label: label, tone: ui2C067Tone),
            // C-067 §1: the symbol is 369×56 — the master width; margin and ground live
            // here (R-16).
            PreviewFrame(width: 369)
        )
    case "component.ui2.C-080":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-080: missing state.component")
        }
        // C-080 §4: `glyph`, `title` and `description` are required (R-07) — a nil is a
        // fixture bug. `glyph` is a glyph-library name; an unknown one is a fixture bug too.
        // `onTap` is a no-op in the view. All three reuse existing fields under §4's own names.
        guard let ui2C080GlyphRaw = c.glyph else {
            throw ViewRegistryError.unknownView("component.ui2.C-080: missing props.glyph")
        }
        guard let ui2C080Glyph = MakeReadyUI.GlyphName(rawValue: ui2C080GlyphRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-080: props.glyph \"\(ui2C080GlyphRaw)\" is not a library glyph")
        }
        guard let ui2C080Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-080: missing props.title")
        }
        guard let ui2C080Description = c.description else {
            throw ViewRegistryError.unknownView("component.ui2.C-080: missing props.description")
        }
        return declareCase(
            MakeReadyUI.ActivityTypeCard(
                glyph: ui2C080Glyph,
                title: ui2C080Title,
                description: ui2C080Description
            ),
            // C-080 §2: "Designed at 200×180 in a two-column grid" — the master width; the
            // height follows from it. Margin and ground live here (R-16).
            PreviewFrame(width: 200)
        )
    case "screen.2.0.home-dashboard":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.home-dashboard: missing state.component")
        }
        // A missing field takes this build's `populated` sample (the frozen frame `default`),
        // single-sourced on the screen's State so the props, the #Preview blocks and this case
        // cannot drift apart.
        let sample = MakeReadyUI.HomeDashboardScreen.State.populated
        // C-033's avatars: the fixture names each photo by URL and the harness resolves the
        // bytes (the same seam the C-033 case uses) — the view itself performs no network.
        for photo in c.groupPhotoURLs ?? sample.groupPhotoURLs {
            if let photoURL = URL(string: photo), photoURL.scheme?.hasPrefix("http") == true,
               MakeReadyUI.Ui2ImageCache.shared.image(for: photoURL) == nil,
               let data = try? Data(contentsOf: photoURL), let image = UIImage(data: data) {
                MakeReadyUI.Ui2ImageCache.shared.seed(image, for: photoURL)
            }
        }
        // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
        // max(its height, the content's length), under the top safe area — the bare screen here.
        return homeSectionCapture(MakeReadyUI.HomeDashboardScreen(
            state: .init(
                metricCount: c.metricCount ?? sample.metricCount,
                kpiTitles: c.kpiTitles ?? sample.kpiTitles,
                kpiValues: c.kpiValues ?? sample.kpiValues,
                kpiTrendDirections: c.kpiTrendDirections ?? sample.kpiTrendDirections,
                kpiTrendPolarities: c.kpiTrendPolarities ?? sample.kpiTrendPolarities,
                kpiTrendLabels: c.kpiTrendLabels ?? sample.kpiTrendLabels,
                kpiAverageLabels: c.kpiAverageLabels ?? sample.kpiAverageLabels,
                kpiSeries: c.kpiSeries ?? sample.kpiSeries,
                dayMonths: c.dayMonths ?? sample.dayMonths,
                dayWeekdays: c.dayWeekdays ?? sample.dayWeekdays,
                dayNumbers: c.dayNumbers ?? sample.dayNumbers,
                dayDateStates: c.dayDateStates ?? sample.dayDateStates,
                daySeries: c.daySeries ?? sample.daySeries,
                dayLine1s: c.dayLine1s ?? sample.dayLine1s,
                dayLine2s: c.dayLine2s ?? sample.dayLine2s,
                dayDetailsStates: c.dayDetailsStates ?? sample.dayDetailsStates,
                dayDates: c.dayDates ?? sample.dayDates,
                chartDates: c.chartDates ?? sample.chartDates,
                chartScheduled: c.chartScheduled ?? sample.chartScheduled,
                chartCompleted: c.chartCompleted ?? sample.chartCompleted,
                chartWindowStart: c.chartWindowStart ?? sample.chartWindowStart,
                chartWindowEnd: c.chartWindowEnd ?? sample.chartWindowEnd,
                chartToday: c.chartToday ?? sample.chartToday,
                sessionRange: c.sessionRange ?? sample.sessionRange,
                hourValues: c.hourValues ?? sample.hourValues,
                centerValue: c.centerValue ?? sample.centerValue,
                centerUnit: c.centerUnit ?? sample.centerUnit,
                centerCaption: c.centerCaption ?? sample.centerCaption,
                bins: c.bins ?? sample.bins,
                sessionTickValues: c.sessionTickValues ?? sample.sessionTickValues,
                sessionTickUnits: c.sessionTickUnits ?? sample.sessionTickUnits,
                activeCount: c.activeCount ?? sample.activeCount,
                engagementPercent: c.engagementPercent ?? sample.engagementPercent,
                engagementLabel: c.engagementLabel ?? sample.engagementLabel,
                engagementCount: c.engagementCount ?? sample.engagementCount,
                engagementProgress: c.engagementProgress ?? sample.engagementProgress,
                engagementSubtitle: c.engagementSubtitle ?? sample.engagementSubtitle,
                engagementColor: c.engagementColor ?? sample.engagementColor,
                followedCount: c.followedCount ?? sample.followedCount,
                programTitles: c.programTitles ?? sample.programTitles,
                programAuthors: c.programAuthors ?? sample.programAuthors,
                programCreatedLabels: c.programCreatedLabels ?? sample.programCreatedLabels,
                groupProgramIndices: c.groupProgramIndices ?? sample.groupProgramIndices,
                groupTitles: c.groupTitles ?? sample.groupTitles,
                groupPhotoURLs: c.groupPhotoURLs ?? sample.groupPhotoURLs,
                groupMembers: c.groupMembers ?? sample.groupMembers,
                groupPercents: c.groupPercents ?? sample.groupPercents,
                groupColors: c.groupColors ?? sample.groupColors,
                groupShowLinks: c.groupShowLinks ?? sample.groupShowLinks
            )
        ))
    case "component.ui2.C-037":
        // Out of line to keep buildCaptureView's Debug stack frame under the thread limit
        // (moved 2026-09-30 when the C-085 case overflowed it; body unchanged).
        return try buildUI2C037(fixture)
    case "component.ui2.C-061":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-061: missing state.component")
        }
        // C-061 §4: `active` and `label` are required with no default (R-07) — a nil is a
        // fixture bug, not a value to guess.
        guard let ui2C061Active = c.active else {
            throw ViewRegistryError.unknownView("component.ui2.C-061: props.active is required")
        }
        guard let ui2C061Label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-061: props.label is required")
        }
        return declareCase(
            MakeReadyUI.ActivitySlide(active: ui2C061Active, label: ui2C061Label),
            // C-061 §2: "Fixed 33×44, its intrinsic size. The host places it and does not
            // stretch it." — no master width; margin and ground live here (R-16).
            PreviewFrame(intrinsic: true)
        )
    case "screen.2.0.create-study-program":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.create-study-program: missing state.component")
        }
        // A missing field takes this build's `empty` sample (the preview linked to the frozen
        // frame `default`), single-sourced on the screen's State.
        let sample = MakeReadyUI.CreateStudyProgramScreen.State.empty
        // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
        // max(its height, the content's length), under the top safe area — the bare screen here.
        return AnyView(MakeReadyUI.CreateStudyProgramScreen(
            state: .init(
                text: c.text ?? sample.text,
                creating: c.creating ?? sample.creating,
                errorMessage: c.errorMessage ?? sample.errorMessage
            )
        ))
    case "screen.2.0.create-group":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.create-group: missing state.component")
        }
        // A missing field takes this build's `empty` sample (the preview linked to the frozen
        // frame `default`), single-sourced on the screen's State.
        let sample = MakeReadyUI.CreateGroupScreen.State.empty
        // The canvas is the harness's (CaptureRunner's `screen.*` branch) — the bare screen here.
        return AnyView(MakeReadyUI.CreateGroupScreen(
            state: .init(
                text: c.text ?? sample.text,
                focused: c.focused ?? sample.focused,
                creating: c.creating ?? sample.creating
            )
        ))
    case "screen.2.0.invite-member":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.invite-member: missing state.component")
        }
        // A missing field takes this build's `name-empty` sample (§3's initial state),
        // single-sourced on the screen's State.
        let sample = MakeReadyUI.InviteMemberScreen.State.nameEmpty
        // The canvas is the harness's (CaptureRunner's `screen.*` branch) — the bare screen here.
        return AnyView(MakeReadyUI.InviteMemberScreen(
            state: .init(
                step: c.step ?? sample.step,
                inviteeName: c.inviteeName ?? sample.inviteeName,
                digits: c.digits ?? sample.digits,
                sending: c.sending ?? sample.sending
            )
        ))
    default:
        return nil
    }
}

/// Part 8 of `buildCaptureView` — nil when `fixture.view` is not one of its cases.
@MainActor @inline(never)
private func buildCaptureViewPart8(_ fixture: CaptureFixture, authManager: AuthManager) throws -> AnyView? {
    switch fixture.view {
    case "component.ui2.C-065":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-065: missing state.component")
        }
        // C-065 §4: `dateLabel` and `text` are required (R-07), so a nil is a fixture bug.
        // `highlight` defaults to nil and `tone` to `.neutral`.
        guard let dateLabel = c.dateLabel else {
            throw ViewRegistryError.unknownView("component.ui2.C-065: missing props.dateLabel")
        }
        guard let text = c.text else {
            throw ViewRegistryError.unknownView("component.ui2.C-065: missing props.text")
        }
        let ui2C065Tone: MakeReadyUI.TimelineEventRow.Tone
        switch c.tone ?? "neutral" {
        case "neutral": ui2C065Tone = .neutral
        case "positive": ui2C065Tone = .positive
        case "accent": ui2C065Tone = .accent
        case let other:
            throw ViewRegistryError.unknownView("component.ui2.C-065: props.tone \"\(other)\" must be neutral|positive|accent")
        }
        return declareCase(
            MakeReadyUI.TimelineEventRow(dateLabel: dateLabel, text: text, highlight: c.highlight, tone: ui2C065Tone),
            // C-065 §2: the symbols are 408 wide (440 − 2 × `space-page-margin`) — the master
            // width; margin and ground live here (R-16).
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-082":
        guard fixture.state?.component != nil else {
            throw ViewRegistryError.unknownView("component.ui2.C-082: missing state.component")
        }
        // C-082 §4 has exactly one prop, `onClose`, which is interaction-bearing and defaulted
        // to a no-op in the view — so each state's prop bag is authored empty and nothing on
        // `c` is read. §3 `pressed` is ephemeral (R-02, OQ-C-036-8) and has no prop to set.
        return declareCase(
            MakeReadyUI.ModalCloseButton(),
            // No master width: §2 fixes the control at 44×44 and the host positions it,
            // so the call site adds only the page margin and the ground (R-16).
            PreviewFrame(intrinsic: true)
        )
    case "component.ui2.C-055":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-055: missing state.component")
        }
        // C-055 §4: all three props are required (R-07) — a nil is a fixture bug. Each row's
        // `label`, `progress` and `countLabel` are required too. `Row.color` and `mode` are
        // OQ-C-055-001 additions §4 does not carry yet, so the fixture cannot set them and
        // they take their defaults (palette colour, `.isolated`).
        guard let ui2C055ValueTitle = c.valueColumnTitle else {
            throw ViewRegistryError.unknownView("component.ui2.C-055: props.valueColumnTitle is required")
        }
        guard let ui2C055CountTitle = c.countColumnTitle else {
            throw ViewRegistryError.unknownView("component.ui2.C-055: props.countColumnTitle is required")
        }
        guard let ui2C055RawRows = c.rows else {
            throw ViewRegistryError.unknownView("component.ui2.C-055: props.rows is required (may be [])")
        }
        var ui2C055Rows: [MakeReadyUI.CategoryBarTable.Row] = []
        for (index, row) in ui2C055RawRows.enumerated() {
            guard let label = row.label, let progress = row.progress, let countLabel = row.countLabel else {
                throw ViewRegistryError.unknownView(
                    "component.ui2.C-055: rows[\(index)] needs label, progress and countLabel")
            }
            ui2C055Rows.append(.init(label: label, progress: progress, countLabel: countLabel))
        }
        return declareCase(
            MakeReadyUI.CategoryBarTable(
                valueColumnTitle: ui2C055ValueTitle,
                countColumnTitle: ui2C055CountTitle,
                rows: ui2C055Rows
            ),
            // C-055 §2: "Width = the host's (R-16)"; 408 is the source frame's width.
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-059":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-059: missing state.component")
        }
        // C-059 §4: `state`, `title`, `progress` and `metaChips` are required (no contract
        // default), so a nil is a fixture bug. `description`, `caption`, `captionLead` and `cover`
        // default to nil, `captionTone` to §4's `.accent`;
        // `onTap` is §4's no-op default (the initializer without it) — no render effect.
        guard let ui2C059State = c.state.flatMap(MakeReadyUI.StudyProgramRow.State.init(rawValue:)) else {
            throw ViewRegistryError.unknownView("component.ui2.C-059: props.state must be Condensed|Progress|Complete|Enrolled|Program")
        }
        guard let ui2C059Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-059: props.title is required")
        }
        guard let ui2C059Progress = c.progress else {
            throw ViewRegistryError.unknownView("component.ui2.C-059: props.progress is required")
        }
        guard let ui2C059MetaChips = c.metaChips else {
            throw ViewRegistryError.unknownView("component.ui2.C-059: props.metaChips is required (may be [])")
        }
        // Each entry is a C-043 MetaChip's own §4 props, spelled as C-043 §4 spells them
        // (`state`, and `align` → C-043 `labelPosition`) with C-043's defaults.
        var ui2C059Chips: [MakeReadyUI.StudyProgramRow.Chip] = []
        for (index, item) in ui2C059MetaChips.enumerated() {
            guard let value = item.value else {
                throw ViewRegistryError.unknownView("component.ui2.C-059: metaChips[\(index)].value is required")
            }
            // C-043 §4 renamed `purple` → `accent` (OQ-C-043-5) and `align: left|right` →
            // `labelPosition: trailing|leading` (OQ-C-043-1); this row's own §4 still spells the tuple
            // `align`, so both spellings are read.
            let state: MakeReadyUI.MetaChip.State
            switch item.state ?? "default" {
            case "default": state = .default
            case "accent", "purple": state = .accent
            case "complete": state = .complete
            case "highlighted": state = .highlighted
            case "muted": state = .muted
            default:
                throw ViewRegistryError.unknownView(
                    "component.ui2.C-059: metaChips[\(index)].state must be default|accent|complete|highlighted|muted")
            }
            let align: MakeReadyUI.MetaChip.LabelPosition
            switch item.align ?? "left" {
            case "left", "trailing": align = .trailing
            case "right", "leading": align = .leading
            default:
                throw ViewRegistryError.unknownView("component.ui2.C-059: metaChips[\(index)].align must be left|right")
            }
            ui2C059Chips.append(.init(value: value, label: item.label, state: state, align: align))
        }
        // §4 `cover: Image?` — the fixture names the cover by URL and this case resolves it,
        // playing the caller (R-19 / R-32: the row does no loading). Absent is `nil`, the
        // `missing-cover` state; a URL that is present but unreadable is a fixture bug.
        var ui2C059Cover: Image?
        if let raw = c.cover {
            guard let url = URL(string: raw), let data = try? Data(contentsOf: url),
                  let uiImage = UIImage(data: data) else {
                throw ViewRegistryError.unknownView("component.ui2.C-059: props.cover \"\(raw)\" is not a readable image URL")
            }
            ui2C059Cover = Image(uiImage: uiImage)
        }
        var ui2C059CaptionTone = MakeReadyUI.StudyProgramRow.CaptionTone.accent
        if let raw = c.captionTone {
            guard let tone = MakeReadyUI.StudyProgramRow.CaptionTone(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-059: props.captionTone must be accent|muted")
            }
            ui2C059CaptionTone = tone
        }
        return declareCase(
            MakeReadyUI.StudyProgramRow(
                state: ui2C059State,
                title: ui2C059Title,
                description: c.description,
                caption: c.caption,
                captionLead: c.captionLead,
                captionTone: ui2C059CaptionTone,
                progress: ui2C059Progress,
                metaChips: ui2C059Chips,
                cover: ui2C059Cover
            ),
            // C-059 §2 Root: "fills the width it is given (designed at 408)" — the master
            // width, margin and ground live here (R-16).
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-063":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-063: missing state.component")
        }
        // C-063 §4: `header`, `title`, `metaLabel` and `slides` are required (R-07 — no
        // designed default), so a nil is a fixture bug. `progress` is `Double?` (nil = none).
        // `onOpen` / `onSelectSlide` are §4's no-op defaults — no render effect.
        let ui2C063Header: MakeReadyUI.LessonCard.Header
        if let numbered = c.header?.numbered, c.header?.linked == nil {
            ui2C063Header = .numbered(lessonNumber: numbered.lessonNumber)
        } else if let linked = c.header?.linked, c.header?.numbered == nil {
            ui2C063Header = .linked(label: linked.label)
        } else {
            throw ViewRegistryError.unknownView(
                "component.ui2.C-063: props.header needs exactly one of numbered{lessonNumber}|linked{label}")
        }
        guard let ui2C063Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-063: props.title is required")
        }
        guard let ui2C063MetaLabel = c.metaLabel else {
            throw ViewRegistryError.unknownView("component.ui2.C-063: props.metaLabel is required")
        }
        guard let ui2C063RawSlides = c.slides else {
            throw ViewRegistryError.unknownView("component.ui2.C-063: props.slides is required (may be [])")
        }
        // Each slide's `image` is named by URL and resolved here, playing the caller (R-19 /
        // R-32; the C-079 precedent). Absent is `nil` (C-079 `empty`); a URL that is present
        // but unreadable is a fixture bug.
        var ui2C063Slides: [MakeReadyUI.LessonCard.Slide] = []
        for (index, item) in ui2C063RawSlides.enumerated() {
            guard let label = item.label else {
                throw ViewRegistryError.unknownView("component.ui2.C-063: slides[\(index)].label is required")
            }
            var image: Image?
            if let raw = item.image {
                guard let url = URL(string: raw), let data = try? Data(contentsOf: url),
                      let uiImage = UIImage(data: data) else {
                    throw ViewRegistryError.unknownView(
                        "component.ui2.C-063: slides[\(index)].image \"\(raw)\" is not a readable image URL")
                }
                image = Image(uiImage: uiImage)
            }
            ui2C063Slides.append(.init(image: image, label: label))
        }
        return declareCase(
            MakeReadyUI.LessonCard(
                header: ui2C063Header,
                title: ui2C063Title,
                metaLabel: ui2C063MetaLabel,
                progress: c.progress,
                slides: ui2C063Slides,
                // §4 #8–10: a fixture cannot carry a closure, so `true` means the host set it.
                onAddActivity: c.onAddActivity == true ? {} : nil,
                onActions: c.onActions == true ? {} : nil,
                metaUnit: c.metaUnit,
                showsDayLabel: c.showsDayLabel ?? false, // §4 #11: the contract's default
                onSort: c.onSort == true ? {} : nil, // lesson-polish D5: true = the host set it
                sortEnabled: c.sortEnabled ?? true,
                themeName: c.themeName, // lesson-theme-picker D13: nil = no theme label
                themeColor: c.themeColor
            ),
            // C-063 §1 dev 3: the card is full-bleed at the host's width — the frame-local
            // source is 440 wide, so the master width is 440 with no horizontal margin (its
            // insets are internal). §1 dev 2: the source's py16 is the host's, so it lives
            // here as vertical padding only (R-16).
            PreviewFrame(width: 440, marginEdges: .vertical)
        )
    case "component.ui2.C-081":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-081: missing state.component")
        }
        // C-081 §4: `slides` and `activeID` are required (R-07 — no designed default), so a
        // missing `slides` is a fixture bug; `activeID` absent is its own designed value, nil
        // ("none is outlined"). `onSelectSlide` / `onAdd` are §4's no-op defaults.
        guard let ui2C081RawSlides = c.slides else {
            throw ViewRegistryError.unknownView("component.ui2.C-081: props.slides is required (may be [])")
        }
        // Each slide's `image` is named by URL and resolved here, playing the caller (R-19 /
        // R-32; the C-079 / C-063 precedent). Absent is `nil` (→ C-061); a URL that is present
        // but unreadable is a fixture bug.
        var ui2C081Slides: [MakeReadyUI.ActivityNavBar.Slide] = []
        for (index, item) in ui2C081RawSlides.enumerated() {
            guard let id = item.id else {
                throw ViewRegistryError.unknownView("component.ui2.C-081: slides[\(index)].id is required")
            }
            guard let label = item.label else {
                throw ViewRegistryError.unknownView("component.ui2.C-081: slides[\(index)].label is required")
            }
            var image: Image?
            if let raw = item.image {
                guard let url = URL(string: raw), let data = try? Data(contentsOf: url),
                      let uiImage = UIImage(data: data) else {
                    throw ViewRegistryError.unknownView(
                        "component.ui2.C-081: slides[\(index)].image \"\(raw)\" is not a readable image URL")
                }
                image = Image(uiImage: uiImage)
            }
            ui2C081Slides.append(.init(id: id, image: image, label: label))
        }
        return AnyView(
            MakeReadyUI.ActivityNavBar(slides: ui2C081Slides, activeID: c.activeID)
            // C-081 §1: symbol 440×76 — the master width. The four-side 16 inset is the bar's
            // own (§2 Padding), so the call site adds no margin, only the ground (R-16).
            .frame(width: 440)
            .frame(maxWidth: .infinity)
            .background(MakeReadyUI.Token.layoutBackground)
        )
    case "screen.2.0.members-profile":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.members-profile: missing state.component")
        }
        // A missing field takes this build's `populated` sample (the preview linked to the frozen
        // frame `default`), single-sourced on the screen's State.
        let sample = MakeReadyUI.MembersProfileScreen.State.populated
        // C-038 / C-037 photos and C-059 covers: the fixture names each image by URL and the
        // harness resolves the bytes into the preview module's cache (the home-dashboard seam) —
        // the view itself performs no network.
        let ui2MembersProfileImages = [c.avatarURL ?? sample.avatarURL]
            + (c.groupPhotoURLs ?? sample.groupPhotoURLs)
            + (c.programCoverURLs ?? sample.programCoverURLs)
        for raw in ui2MembersProfileImages {
            if let url = URL(string: raw), url.scheme?.hasPrefix("http") == true,
               MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
               let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
                MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
            }
        }
        // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
        // max(its height, the content's length), under the top safe area — the bare screen here.
        return AnyView(MakeReadyUI.MembersProfileScreen(
            state: .init(
                memberName: c.memberName ?? sample.memberName,
                email: c.email ?? sample.email,
                avatarURL: c.avatarURL ?? sample.avatarURL,
                initials: c.initials ?? sample.initials,
                age: c.age.map { String($0) } ?? sample.age,
                role: c.role ?? sample.role,
                birthday: c.birthday ?? sample.birthday,
                joined: c.joined ?? sample.joined,
                organization: c.organization ?? sample.organization,
                phone: c.phone ?? sample.phone,
                phoneVerified: c.phoneVerified ?? sample.phoneVerified,
                gender: c.gender ?? sample.gender,
                address: c.address ?? sample.address,
                emergencyContactName: c.emergencyContact ?? sample.emergencyContactName,
                emergencyContactPhone: c.emergencyContactPhone ?? sample.emergencyContactPhone,
                dayMonths: c.dayMonths ?? sample.dayMonths,
                dayWeekdays: c.dayWeekdays ?? sample.dayWeekdays,
                dayNumbers: c.dayNumbers ?? sample.dayNumbers,
                dayDateStates: c.dayDateStates ?? sample.dayDateStates,
                daySeries: c.daySeries ?? sample.daySeries,
                dayLine1s: c.dayLine1s ?? sample.dayLine1s,
                dayLine2s: c.dayLine2s ?? sample.dayLine2s,
                dayDetailsStates: c.dayDetailsStates ?? sample.dayDetailsStates,
                groupTitles: c.groupTitles ?? sample.groupTitles,
                groupPhotoURLs: c.groupPhotoURLs ?? sample.groupPhotoURLs,
                groupLeaders: c.groupLeaders ?? sample.groupLeaders,
                groupJoinedDates: c.groupJoinedDates ?? sample.groupJoinedDates,
                programTitles: c.programTitles ?? sample.programTitles,
                programStates: c.programStates ?? sample.programStates,
                programProgress: c.programProgress ?? sample.programProgress,
                programCompleteCounts: c.programCompleteCounts ?? sample.programCompleteCounts,
                programHours: c.programHours ?? sample.programHours,
                programCoverURLs: c.programCoverURLs ?? sample.programCoverURLs
            )
        ))
    case "component.ui2.C-036":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-036: missing state.component")
        }
        // §7 tag-flow form: `sections` (the `.filterMenu` shape — see CaptureSectionsField) +
        // `selectedIDs`, in draft mode (a no-op onSave draws the Clear / Save row as the app does).
        if let ui2C036Sections = c.sections?.filterMenu {
            let ui2C036FlowView = MakeReadyUI.FilterMenuOverlay(
                sections: ui2C036Sections.map { section in
                    MakeReadyUI.FilterMenuOverlay.Section(
                        title: section.title,
                        options: section.options.map {
                            MakeReadyUI.FilterMenuOverlay.Option(id: $0.id, label: $0.label, glyph: nil)
                        }
                    )
                },
                selectedIDs: Set(c.selectedIDs ?? []),
                onSave: { _ in }
            )
            return AnyView(
                ui2C036FlowView
                    // Same frame and stand-in top inset as the list form below (§1, OQ-C-036-6).
                    .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: 53) }
                    .frame(width: 440, height: 893)
                    .frame(maxWidth: .infinity)
                    .background(MakeReadyUI.Token.layoutBackground)  // OQ-PB-2 default
            )
        }
        // §4 `options` is required (R-07) and IS the component, so a nil is a fixture bug.
        // `options` decodes the object shape here (`.items`) — see CaptureStringsOrOptions.
        guard let ui2C036Options = c.options?.items else {
            throw ViewRegistryError.unknownView("component.ui2.C-036: props.options ([Option]) is required")
        }
        // OQ-C-036-009's selection API: `selectionMode` and `selectedIDs` are both required
        // (R-07); an empty `selectedIDs` is legal (a plain option menu with no checkmark).
        let ui2C036Mode: MakeReadyUI.FilterMenuOverlay.SelectionMode
        switch c.selectionMode {
        case "single": ui2C036Mode = .single
        case "multiple": ui2C036Mode = .multiple
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-036: props.selectionMode must be single|multiple")
        }
        guard let ui2C036Selected = c.selectedIDs else {
            throw ViewRegistryError.unknownView("component.ui2.C-036: props.selectedIDs is required (may be [])")
        }
        let ui2C036View = MakeReadyUI.FilterMenuOverlay(
            options: ui2C036Options.map {
                MakeReadyUI.FilterMenuOverlay.Option(id: $0.id, label: $0.label, glyph: $0.glyph)
            },
            selectionMode: ui2C036Mode,
            selectedIDs: Set(ui2C036Selected),
            // §8 draft mode: `onSave: true` draws the Clear · Save row; nil/false is the list form
            // with no header row, as before.
            onSave: c.onSave == true ? { _ in } : nil
        )
        // The Presented state (§3) is the same view through the §4 modifier; the other states
        // are the bare view, which paints no dim (OQ-C-036-4).
        let ui2C036Content: AnyView = c.isPresented.map {
            AnyView(ui2C036View.MakeReadyUI::filterMenuPresentation(isPresented: $0))
        } ?? AnyView(ui2C036View)
        return AnyView(
            ui2C036Content
                // The frozen frame is 440×893 (§1). A component renders with no safe area, so
                // Figma's list top y=53 — OQ-C-036-6: "Figma's 53 stands in for the status
                // bar" — is supplied here as the top safe-area inset, and the zero bottom inset
                // puts the close button's bottom at `space-section-gap` (y=817, as drawn).
                .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: 53) }
                .frame(width: 440, height: 893)
                .frame(maxWidth: .infinity)
                .background(MakeReadyUI.Token.layoutBackground)  // OQ-PB-2 default
        )
    case "screen.2.0.members-home":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.members-home: missing state.component")
        }
        // A missing field takes this build's `populated` sample (the preview linked to the frozen
        // frame `default`), single-sourced on the screen's State.
        let sample = MakeReadyUI.MembersHomeScreen.State.populated
        // C-038 photos inside C-037: the fixture names each image by URL and the harness resolves
        // the bytes into the preview module's cache (the home-dashboard seam) — the view itself
        // performs no network.
        for raw in c.memberPhotoURLs ?? sample.memberPhotoURLs {
            if let url = URL(string: raw), url.scheme?.hasPrefix("http") == true,
               MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
               let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
                MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
            }
        }
        // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
        // max(its height, the content's length), under the top safe area — the bare screen here.
        return AnyView(MakeReadyUI.MembersHomeScreen(
            state: .init(
                searchText: c.searchText ?? sample.searchText,
                groupFilterLabel: c.groupFilterLabel ?? sample.groupFilterLabel,
                leaderFilterLabel: c.leaderFilterLabel ?? sample.leaderFilterLabel,
                groupOptions: c.groupOptions ?? sample.groupOptions,
                leaderOptions: c.leaderOptions ?? sample.leaderOptions,
                showsLeaderFilter: c.showsLeaderFilter ?? sample.showsLeaderFilter,
                memberNames: c.memberNames ?? sample.memberNames,
                memberPhotoURLs: c.memberPhotoURLs ?? sample.memberPhotoURLs,
                memberInitials: c.memberInitials ?? sample.memberInitials,
                memberJoinedLabels: c.memberJoinedLabels ?? sample.memberJoinedLabels,
                memberGroupCounts: c.memberGroupCounts ?? sample.memberGroupCounts
            )
        ))
    case "screen.2.0.groups-home":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.groups-home: missing state.component")
        }
        // A missing field takes this build's `populated` sample (the preview linked to the frozen
        // frame `default`), single-sourced on the screen's State.
        let sample = MakeReadyUI.GroupsHomeScreen.State.populated
        // C-038 photos inside C-037: the fixture names each image by URL and the harness resolves
        // the bytes into the preview module's cache (the home-dashboard seam) — the view itself
        // performs no network.
        for raw in c.groupPhotoURLs ?? sample.groupPhotoURLs {
            if let url = URL(string: raw), url.scheme?.hasPrefix("http") == true,
               MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
               let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
                MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
            }
        }
        // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
        // max(its height, the content's length), under the top safe area — the bare screen here.
        return AnyView(MakeReadyUI.GroupsHomeScreen(
            state: .init(
                searchText: c.searchText ?? sample.searchText,
                orgFilterVisible: c.orgFilterVisible ?? sample.orgFilterVisible,
                orgFilterLabel: c.orgFilterLabel ?? sample.orgFilterLabel,
                leaderFilterLabel: c.leaderFilterLabel ?? sample.leaderFilterLabel,
                orgOptions: c.orgOptions ?? sample.orgOptions,
                leaderOptions: c.leaderOptions ?? sample.leaderOptions,
                groupNames: c.groupNames ?? sample.groupNames,
                groupPhotoURLs: c.groupPhotoURLs ?? sample.groupPhotoURLs,
                groupLeaderNames: c.groupLeaderNames ?? sample.groupLeaderNames,
                groupMemberCounts: c.groupMemberCounts ?? sample.groupMemberCounts
            )
        ))
    case "component.ui2.C-058":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-058: missing state.component")
        }
        // C-058 §4: `groupName` and `leaderName` are required (no contract default), so a nil is a
        // fixture bug. `imageURL` / `initials` default to nil; `onOpen` has R-03's no-op default
        // and no render effect.
        guard let ui2C058GroupName = c.groupName else {
            throw ViewRegistryError.unknownView("component.ui2.C-058: props.groupName is required")
        }
        guard let ui2C058LeaderName = c.leaderName else {
            throw ViewRegistryError.unknownView("component.ui2.C-058: props.leaderName is required")
        }
        // Seed the photo synchronously so the snapshot's single layout pass can render it —
        // same mechanism and same reason as the C-033 / C-038 / C-054 cases above.
        let ui2C058ImageURL = c.imageURL.flatMap(URL.init(string:))
        if let photoURL = ui2C058ImageURL, photoURL.scheme?.hasPrefix("http") == true,
           let data = try? Data(contentsOf: photoURL), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: photoURL)
        }
        return declareCase(
            MakeReadyUI.GroupSectionHeader(
                groupName: ui2C058GroupName,
                leaderName: ui2C058LeaderName,
                imageURL: ui2C058ImageURL,
                initials: c.initials,
                // §4 `count` (2026-10-30): optional — absent keeps the arrow.
                count: c.count,
                // §4 `onAdd` (2026-10-30): a closure has no fixture value; `true` sets a no-op one
                // so §3 `with-count-add` renders its add button. Absent keeps it nil.
                onAdd: c.onAdd == true ? {} : nil
            ),
            // C-058 §2: the row "fills the width it is given (408 at design)" — the master width,
            // margin and ground live here (R-16).
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-083":
        // Out of line on purpose: buildCaptureView's Debug stack frame is at the thread's
        // limit, and one more inline case overflows it (crash in the C-083 build, 2026-09-30).
        return try buildUI2C083(fixture)
    case "component.ui2.C-085":
        // Out of line for the same stack-frame reason as C-083.
        return try buildUI2C085(fixture)
    case "screen.2.0.activity-new":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenActivityNew(fixture)
    case "component.ui2.C-087":
        // Out of line for the same stack-frame reason as C-083.
        return try buildUI2C087(fixture)
    case "screen.2.0.study-program-home":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenStudyProgramHome(fixture)
    case "screen.2.0.invite-home":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenInviteHome(fixture)
    case "screen.2.0.enrollment-home":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenEnrollmentHome(fixture)
    case "screen.2.0.invites-home":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenInvitesHome(fixture)
    case "screen.2.0.groups-detail":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenGroupsDetail(fixture)
    case "screen.2.0.enrollments-home":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenEnrollmentsHome(fixture)
    case "screen.2.0.search-home":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenSearchHome(fixture)
    case "screen.2.0.activities-editor":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenActivitiesEditor(fixture)
    case "screen.2.0.edit-cover":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenEditCover(fixture)
    case "component.ui2.C-102":
        // Out of line for the same stack-frame reason as C-083.
        return try buildUI2C102(fixture)
    default:
        return nil
    }
}

/// Part 9 of `buildCaptureView` — nil when `fixture.view` is not one of its cases.
@MainActor @inline(never)
private func buildCaptureViewPart9(_ fixture: CaptureFixture, authManager: AuthManager) throws -> AnyView? {
    switch fixture.view {
    case "component.ui2.C-105":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-105: missing state.component")
        }
        // C-105 §4 (R-07): `label` is required — a nil is a fixture bug, not a value to guess.
        // `leadingGlyph` / `trailingGlyph` default to nil (none on that side); `onTap` is the
        // view's no-op default. §3 `pressed` is ephemeral (R-02, OQ-C-105-002) and has no prop to
        // set, so it renders at rest, as C-102's and C-104's do.
        guard let ui2C105Label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-105: props.label is required")
        }
        let ui2C105Leading = try c.leadingGlyph.map { raw -> MakeReadyUI.GlyphName in
            guard let name = MakeReadyUI.GlyphName(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-105: props.leadingGlyph \"\(raw)\" is not a library glyph")
            }
            return name
        }
        let ui2C105Trailing = try c.trailingGlyph.map { raw -> MakeReadyUI.GlyphName in
            guard let name = MakeReadyUI.GlyphName(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-105: props.trailingGlyph \"\(raw)\" is not a library glyph")
            }
            return name
        }
        return declareCase(
            MakeReadyUI.Button(label: ui2C105Label, leadingGlyph: ui2C105Leading, trailingGlyph: ui2C105Trailing),
            // No master width: §2 hugs its content at a fixed 36pt height and the host positions
            // it, so the call site adds only the page margin and the ground (R-16).
            PreviewFrame(intrinsic: true)
        )
    case "component.ui2.C-091":
        return try buildUI2C091(fixture)
    case "component.ui2.C-095":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-095: missing state.component")
        }
        // C-095 §4: `color` is required — a nil or unreadable hex is a fixture bug, not a value
        // to guess. `armed` defaults to false; `onTap` is the view's no-op default. Press
        // feedback is ephemeral (R-02) and renders at rest.
        guard let ui2C095Raw = c.color, let ui2C095Color = ui2C091Hex(ui2C095Raw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-095: props.color must be #rrggbb")
        }
        return declareCase(
            MakeReadyUI.ColorPickerWell(color: ui2C095Color, armed: c.armed ?? false),
            // §2: fixed 34×34, no master width — the well hugs its own disc.
            PreviewFrame(intrinsic: true)
        )
    case "component.ui2.C-096":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-096: missing state.component")
        }
        // C-096 §4: `color` and `label` are required — a nil or unreadable hex is a fixture bug,
        // not a value to guess. `selected` defaults to false; `onTap` is the view's no-op
        // default. Press feedback is ephemeral (R-02) and renders at rest.
        guard let ui2C096Raw = c.color, let ui2C096Color = ui2C091Hex(ui2C096Raw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-096: props.color must be #rrggbb")
        }
        guard let ui2C096Label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-096: props.label is required")
        }
        return declareCase(
            MakeReadyUI.ColorSwatch(
                color: ui2C096Color,
                label: ui2C096Label,
                selected: c.selected?.boolValue ?? false
            ),
            // §2: fixed 24×24, no master width — the swatch hugs its own tile.
            PreviewFrame(intrinsic: true)
        )
    case "component.ui2.C-097":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-097: missing state.component")
        }
        // C-097 §4 (R-07): `pageCount` is required — a nil is a fixture bug, not a value to guess.
        // `page` defaults to 0 (the design's first dot active).
        guard let ui2C097PageCount = c.pageCount else {
            throw ViewRegistryError.unknownView("component.ui2.C-097: props.pageCount is required")
        }
        return declareCase(
            MakeReadyUI.PageIndicator(pageCount: ui2C097PageCount, page: c.page ?? 0),
            // §2 / §5: centred in the width its consumer hands it — C-094's 440pt panel, the
            // device width, so no page margin (the C-091 precedent).
            PreviewFrame(width: 440, margin: 0)
        )
    case "component.ui2.C-094":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-094: missing state.component")
        }
        // C-094 §4 (R-07): `currentColor` and `swatches` are required — a nil or unreadable hex
        // is a fixture bug, not a value to guess. `page` defaults to 0 (the design's first dot
        // active); the three callbacks are the view's no-op defaults.
        guard let ui2C094Raw = c.currentColor, let ui2C094Color = ui2C091Hex(ui2C094Raw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-094: props.currentColor must be #rrggbb")
        }
        guard let ui2C094RawPages = c.swatches else {
            throw ViewRegistryError.unknownView("component.ui2.C-094: props.swatches is required")
        }
        let ui2C094Pages = try ui2C094RawPages.map { rawPage in
            try rawPage.map { swatch -> MakeReadyUI.TextColorPalette.NamedColor in
                guard let color = ui2C091Hex(swatch.color) else {
                    throw ViewRegistryError.unknownView("component.ui2.C-094: swatch \"\(swatch.name)\" color must be #rrggbb")
                }
                return .init(name: swatch.name, color: color)
            }
        }
        return declareCase(
            MakeReadyUI.TextColorPalette(currentColor: ui2C094Color, swatches: ui2C094Pages, page: c.page ?? 0,
                                         showsWell: c.showsWell ?? true),
            // §2: 440 × 66 — the panel fills the device width, so no page margin (the C-097 /
            // C-091 precedent).
            PreviewFrame(width: 440, margin: 0)
        )
    case "component.ui2.C-106":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-106: missing state.component")
        }
        // C-106 §4 (R-07): `items` (never empty) and `selectedID` are required — a nil is a fixture
        // bug. `onSelect` is the view's no-op default.
        guard let ui2C106Raw = c.items, !ui2C106Raw.isEmpty else {
            throw ViewRegistryError.unknownView("component.ui2.C-106: props.items is required and never empty")
        }
        guard let ui2C106Selected = c.selectedID else {
            throw ViewRegistryError.unknownView("component.ui2.C-106: props.selectedID is required")
        }
        let ui2C106Items: [MakeReadyUI.ChipStrip.Item] = try ui2C106Raw.enumerated().map { index, raw in
            guard let id = raw.id, let label = raw.label else {
                throw ViewRegistryError.unknownView("component.ui2.C-106: items[\(index)] needs id and label")
            }
            // `font` is C-092's value set, decoded exactly as C-092's and C-035's cases decode it.
            let font: MakeReadyUI.CanvasTextObject.Font?
            switch raw.font {
            case "display": font = .display
            case "sans": font = .sans
            case "serif": font = .serif
            case "mono": font = .mono
            case "classic": font = .classic
            case nil: font = nil
            default:
                throw ViewRegistryError.unknownView("component.ui2.C-106: items[\(index)].font must be display|sans|serif|mono|classic")
            }
            return .init(id: id, label: label, font: font)
        }
        // §2: the strip fills the width it is given and its 16pt insets are its own scroll-content
        // insets, so it is captured full-bleed (no horizontal page margin; the C-081 / C-094
        // precedent). `__frameWidth` (harness key) narrows it to reach §3 `overflow`.
        return declareCase(
            MakeReadyUI.ChipStrip(items: ui2C106Items, selectedID: ui2C106Selected),
            PreviewFrame(width: CGFloat(c.__frameWidth ?? 440), marginEdges: .vertical, alignment: .leading)
        )
    case "component.ui2.C-108":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-108: missing state.component")
        }
        // C-108 §4 (R-07): `key` is required — a nil is a fixture bug. The fixture spells it as
        // §3 does ("digit(1)", "delete"). `enabled` defaults to true (§4); `onTap` and
        // `onLongPress` are the view's no-op defaults. §3 `pressed` is ephemeral (R-02) and has
        // no prop to set, so `digit-pressed` renders the key at rest, as C-102's does.
        guard let ui2C108KeyRaw = c.key else {
            throw ViewRegistryError.unknownView("component.ui2.C-108: props.key is required")
        }
        let ui2C108Key: MakeReadyUI.KeypadKey.Key
        if ui2C108KeyRaw == "delete" {
            ui2C108Key = .delete
        } else if ui2C108KeyRaw.hasPrefix("digit("), ui2C108KeyRaw.hasSuffix(")"),
                  let digit = Int(ui2C108KeyRaw.dropFirst(6).dropLast()), (0...9).contains(digit) {
            ui2C108Key = .digit(digit)
        } else {
            throw ViewRegistryError.unknownView("component.ui2.C-108: props.key must be digit(0)…digit(9) | delete")
        }
        return declareCase(
            MakeReadyUI.KeypadKey(key: ui2C108Key, enabled: c.enabled ?? true),
            // No master width: §2 fixes the key at 64×64 and C-107 places it, so the call site
            // adds only the page margin and the ground (R-16).
            PreviewFrame(intrinsic: true)
        )
    case "component.ui2.C-107":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-107: missing state.component")
        }
        // C-107 §4: `enabled` and `deleteEnabled` default to true. `onDigit`, `onDelete` and
        // `onClear` are the view's no-op defaults.
        return declareCase(
            MakeReadyUI.NumberKeypad(enabled: c.enabled ?? true, deleteEnabled: c.deleteEnabled ?? true),
            // §2: the designed footprint is 320 wide, the master width. The keypad centres its 256pt
            // grid in that width (OQ-C-107-002), so the frame alone sets the 32pt side inset.
            PreviewFrame(width: 320)
        )
    case "component.ui2.C-109":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-109: missing state.component")
        }
        // C-109 §4 (R-07): `tone` and `animated` are both required — a nil is a fixture bug.
        guard let ui2C109Tone = c.tone.flatMap(MakeReadyUI.ConfirmationMark.Tone.init(rawValue:)) else {
            throw ViewRegistryError.unknownView("component.ui2.C-109: props.tone must be success|warning|error")
        }
        guard let ui2C109Animated = c.animated else {
            throw ViewRegistryError.unknownView("component.ui2.C-109: props.animated is required")
        }
        return declareCase(
            MakeReadyUI.ConfirmationMark(tone: ui2C109Tone, animated: ui2C109Animated),
            // §2: designed at 100×100 (invite-member's frame); width-driven and square (R-16).
            PreviewFrame(width: 100)
        )
    case "component.ui2.C-069":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-069: missing state.component")
        }
        // C-069 §4 (R-07): `label`, `expansion` and `active` are required — a nil is a fixture
        // bug. `hasAdd` defaults to true; `onTap` / `onAdd` are the view's no-op defaults. §3
        // `pressed` is ephemeral @State (R-02, OQ-C-069-003) with no prop to set, so it renders
        // at rest, as C-105's does.
        guard let ui2C069Label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-069: props.label is required")
        }
        guard let ui2C069Expansion = c.expansion else {
            throw ViewRegistryError.unknownView("component.ui2.C-069: props.expansion is required")
        }
        guard let ui2C069Active = c.active else {
            throw ViewRegistryError.unknownView("component.ui2.C-069: props.active is required")
        }
        return declareCase(
            MakeReadyUI.NavTabButton(
                label: ui2C069Label,
                expansion: CGFloat(ui2C069Expansion),
                active: ui2C069Active,
                hasAdd: c.hasAdd ?? true
            ),
            // No master width: §2 hugs the label collapsed and is a fixed 124×96 card expanded.
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "component.ui2.C-110":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-110: missing state.component")
        }
        // C-110 §4 (R-07): `code` and `copied` are required — a nil is a fixture bug, not a value
        // to guess. `onCopy` is the view's no-op default. The glyph's pressed dim is ephemeral
        // @State (R-02, OQ-C-110-001) with no prop to set, so it renders at rest.
        guard let ui2C110Code = c.code else {
            throw ViewRegistryError.unknownView("component.ui2.C-110: props.code is required")
        }
        guard let ui2C110Copied = c.copied else {
            throw ViewRegistryError.unknownView("component.ui2.C-110: props.copied is required")
        }
        return declareCase(
            MakeReadyUI.CopyableCodeCard(code: ui2C110Code, copied: ui2C110Copied),
            // §2: designed at 408 wide (invite-qr's code card, 16,119 · 408×56); width-driven (R-16).
            PreviewFrame(width: 408)
        )
    case "screen.2.0.study-programs":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenStudyPrograms(fixture)
    case "component.ui2.C-111":
        // Out of line for the same stack-frame reason as C-083.
        return try buildUI2C111(fixture)
    case "screen.2.0.invite-qr":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenInviteQr(fixture)
    case "component.ui2.C-114":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-114: missing state.component")
        }
        // C-114 §4 (R-07): `hairline` is required — a nil is a fixture bug, not a value to guess.
        guard let ui2C114Hairline = c.hairline else {
            throw ViewRegistryError.unknownView("component.ui2.C-114: props.hairline is required")
        }
        return declareCase(
            MakeReadyUI.WeekdayHeader(hairline: ui2C114Hairline),
            // §2: the full screen width, no side margin (02-design §4.1) — the C-091 precedent.
            PreviewFrame(width: 440, margin: 0)
        )
    case "component.ui2.C-112":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-112: missing state.component")
        }
        // C-112 §4 (R-07): `eventTypes` is required — a nil is a fixture bug, not a value to guess.
        guard let ui2C112Raw = c.eventTypes else {
            throw ViewRegistryError.unknownView("component.ui2.C-112: props.eventTypes is required ([] renders nothing)")
        }
        let ui2C112Types = try ui2C112Raw.map { raw -> MakeReadyUI.EventIndicator.EventType in
            guard let type = MakeReadyUI.EventIndicator.EventType(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-112: props.eventTypes \"\(raw)\" must be lesson|meeting|online|deadline|social|other")
            }
            return type
        }
        return declareCase(
            MakeReadyUI.EventIndicator(eventTypes: ui2C112Types),
            // §2: sized by its count (5/14/22/30 × 4), centred by its parent — it hugs its content.
            PreviewFrame(intrinsic: true)
        )
    case "component.ui2.C-113":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-113: missing state.component")
        }
        // C-113 §4 (R-07): `date`, `today` and `eventTypes` are required — a nil is a fixture
        // bug, not a value to guess. `onTap` is the view's no-op default; the pressed circle is
        // ephemeral @State (R-02) with no prop to set, so it renders at rest.
        guard let ui2C113Raw = c.date?.string,
              let ui2C113Date = ui2C113DateFormatter.date(from: ui2C113Raw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-113: props.date is required (yyyy-MM-dd)")
        }
        guard let ui2C113Today = c.today?.boolValue else {
            throw ViewRegistryError.unknownView("component.ui2.C-113: props.today is required (Bool)")
        }
        guard let ui2C113TypesRaw = c.eventTypes else {
            throw ViewRegistryError.unknownView("component.ui2.C-113: props.eventTypes is required ([] = no indicator)")
        }
        let ui2C113Types = try ui2C113TypesRaw.map { raw -> MakeReadyUI.EventIndicator.EventType in
            guard let type = MakeReadyUI.EventIndicator.EventType(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-113: props.eventTypes \"\(raw)\" must be lesson|meeting|online|deadline|social|other")
            }
            return type
        }
        return declareCase(
            MakeReadyUI.MonthDayCell(date: ui2C113Date, today: ui2C113Today, eventTypes: ui2C113Types),
            // §2: colW × 69, colW = 440 / 7 in C-115 (§1 snapshot: "Columns are 440/7 = 62.86 pt").
            PreviewFrame(width: 440.0 / 7.0)
        )
    case "component.ui2.C-115":
        // Out of line for the same stack-frame reason as C-083.
        return try buildUI2C115(fixture)
    case "component.ui2.C-116":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-116: missing state.component")
        }
        // C-116 §4 (R-07): `week`, `selected` and `today` are required — a nil is a fixture bug,
        // not a value to guess. `onSelectDate` / `onNextWeek` / `onPreviousWeek` are the view's
        // no-op defaults; the pressed circle is ephemeral @State (R-02), so it renders at rest.
        guard let ui2C116WeekRaw = c.week,
              let ui2C116Week = ui2C113DateFormatter.date(from: String(ui2C116WeekRaw.prefix(10))) else {
            throw ViewRegistryError.unknownView("component.ui2.C-116: props.week is required (yyyy-MM-dd)")
        }
        guard let ui2C116SelectedRaw = c.selected?.stringValue,
              let ui2C116Selected = ui2C113DateFormatter.date(from: String(ui2C116SelectedRaw.prefix(10))) else {
            throw ViewRegistryError.unknownView("component.ui2.C-116: props.selected is required (yyyy-MM-dd)")
        }
        guard let ui2C116TodayRaw = c.today?.stringValue,
              let ui2C116Today = ui2C115DateTimeFormatter.date(from: ui2C116TodayRaw)
                ?? ui2C113DateFormatter.date(from: String(ui2C116TodayRaw.prefix(10))) else {
            throw ViewRegistryError.unknownView("component.ui2.C-116: props.today is required (yyyy-MM-ddTHH:mm:ss)")
        }
        return declareCase(
            MakeReadyUI.WeekStrip(week: ui2C116Week, selected: ui2C116Selected, today: ui2C116Today),
            // §2: "the full screen width … 7 equal columns of width / 7" — the C-114/C-115 precedent.
            PreviewFrame(width: 440, margin: 0)
        )
    case "component.ui2.C-117":
        // Out of line for the same stack-frame reason as C-083.
        return try buildUI2C117(fixture)
    case "component.ui2.C-118":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-118: missing state.component")
        }
        // C-118 §4 (R-07): `title` and `eventType` are required — a nil is a fixture bug, not a
        // value to guess. `onTap` is the view's no-op default; the pressed dim is ephemeral
        // (R-02), so it renders at rest.
        guard let ui2C118Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-118: props.title is required")
        }
        guard let ui2C118TypeRaw = c.eventType,
              let ui2C118Type = MakeReadyUI.EventIndicator.EventType(rawValue: ui2C118TypeRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-118: props.eventType is required (lesson|meeting|online|deadline|social|other)")
        }
        return declareCase(
            MakeReadyUI.AllDayEventChip(title: ui2C118Title, eventType: ui2C118Type),
            // §3 Preview frame "372×20": the C-120 all-day row's span (x 66 → trailing − 2); the
            // chip states its own 20 pt height.
            PreviewFrame(width: 372, alignment: .leading)
        )
    case "component.ui2.C-119":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-119: missing state.component")
        }
        // C-119 §4 (R-07): `label` is required — a nil is a fixture bug, not a value to guess.
        guard let ui2C119Label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-119: props.label is required")
        }
        return declareCase(
            MakeReadyUI.NowIndicator(label: ui2C119Label),
            // §3 Preview frame "440×14": the full timeline width; the row states its own 14 pt
            // height. Edge to edge so x 60 is measured from the frame's leading edge.
            PreviewFrame(width: 440, margin: 0)
        )
    default:
        return nil
    }
}

/// Part 10 of `buildCaptureView` — nil when `fixture.view` is not one of its cases.
@MainActor @inline(never)
private func buildCaptureViewPart10(_ fixture: CaptureFixture, authManager: AuthManager) throws -> AnyView? {
    switch fixture.view {
    case "component.ui2.C-120":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-120: missing state.component")
        }
        // C-120 §4 (R-07): `timedEvents`, `allDayEvents`, `allDayExpanded` and `topMinute` are
        // required — a nil is a fixture bug, not a value to guess. `nowMinute` is `Int?` (nil =
        // not today's page). Every callback is the view's no-op default.
        guard let ui2C120TimedRaw = c.timedEvents else {
            throw ViewRegistryError.unknownView("component.ui2.C-120: props.timedEvents is required")
        }
        let ui2C120Timed = try ui2C120TimedRaw.map { e -> MakeReadyUI.DayTimeline.TimedEvent in
            guard let kind = MakeReadyUI.CalendarEventBlock.DetailKind(rawValue: e.detailKind) else {
                throw ViewRegistryError.unknownView("component.ui2.C-120: timedEvents[].detailKind must be location|online|group")
            }
            guard let type = MakeReadyUI.EventIndicator.EventType(rawValue: e.eventType) else {
                throw ViewRegistryError.unknownView("component.ui2.C-120: timedEvents[].eventType must be lesson|meeting|online|deadline|social|other")
            }
            return MakeReadyUI.DayTimeline.TimedEvent(
                id: e.id, title: e.title, detail: e.detail, detailKind: kind, eventType: type,
                recurring: e.recurring, startMinute: e.startMinute, endMinute: e.endMinute,
                timeRangeText: e.timeRangeText
            )
        }
        guard let ui2C120AllDayRaw = c.allDayEvents else {
            throw ViewRegistryError.unknownView("component.ui2.C-120: props.allDayEvents is required")
        }
        let ui2C120AllDay = try ui2C120AllDayRaw.map { e -> MakeReadyUI.DayTimeline.AllDayEvent in
            guard let type = MakeReadyUI.EventIndicator.EventType(rawValue: e.eventType) else {
                throw ViewRegistryError.unknownView("component.ui2.C-120: allDayEvents[].eventType must be lesson|meeting|online|deadline|social|other")
            }
            return MakeReadyUI.DayTimeline.AllDayEvent(id: e.id, title: e.title, eventType: type)
        }
        guard let ui2C120Expanded = c.allDayExpanded else {
            throw ViewRegistryError.unknownView("component.ui2.C-120: props.allDayExpanded is required")
        }
        guard let ui2C120Top = c.topMinute else {
            throw ViewRegistryError.unknownView("component.ui2.C-120: props.topMinute is required")
        }
        return declareCase(
            MakeReadyUI.DayTimeline(
                timedEvents: ui2C120Timed,
                allDayEvents: ui2C120AllDay,
                allDayExpanded: ui2C120Expanded,
                nowMinute: c.nowMinute,
                topMinute: ui2C120Top
            ),
            // §3 "Previews sample the axes (440×651 frames)": the day area under the subtitle
            // hairline, edge to edge so x 56/64/66 are measured from the frame's leading edge.
            PreviewFrame(width: 440, height: 651, margin: 0)
        )
    case "component.ui2.C-121":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-121: missing state.component")
        }
        // C-121 §4 (R-07): `title`, `detailKind`, `eventType`, `timing` and `past` are required —
        // a nil is a fixture bug, not a value to guess. `detail` defaults to nil (§4);
        // `startTime` / `endTime` are `String?` (`allDay` uses neither); `onTap` is the view's
        // no-op default and the pressed highlight is ephemeral (R-02), so it renders at rest.
        guard let ui2C121Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-121: props.title is required")
        }
        guard let ui2C121KindRaw = c.detailKind,
              let ui2C121Kind = MakeReadyUI.CalendarEventBlock.DetailKind(rawValue: ui2C121KindRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-121: props.detailKind is required (location|online|group)")
        }
        guard let ui2C121TypeRaw = c.eventType,
              let ui2C121Type = MakeReadyUI.EventIndicator.EventType(rawValue: ui2C121TypeRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-121: props.eventType is required (lesson|meeting|online|deadline|social|other)")
        }
        guard let ui2C121TimingRaw = c.timing,
              let ui2C121Timing = MakeReadyUI.CalendarEventRow.Timing(rawValue: ui2C121TimingRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-121: props.timing is required (timed|continues|ends|allDay)")
        }
        guard let ui2C121Past = c.past else {
            throw ViewRegistryError.unknownView("component.ui2.C-121: props.past is required")
        }
        return declareCase(
            MakeReadyUI.CalendarEventRow(
                title: ui2C121Title,
                detail: c.detail,
                detailKind: ui2C121Kind,
                eventType: ui2C121Type,
                timing: ui2C121Timing,
                startTime: c.startTime,
                endTime: c.endTime,
                past: ui2C121Past
            ),
            // §3 "preview frame 440×52": full screen width, edge to edge — the row carries its
            // own x 20 / trailing − 20 insets (§2), so the frame adds no margin.
            PreviewFrame(width: 440, margin: 0)
        )
    case "component.ui2.C-122":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-122: missing state.component")
        }
        // C-122 §4 (R-07): `title` and `message` are required — a nil is a fixture bug, not a
        // value to guess.
        guard let ui2C122Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-122: props.title is required")
        }
        guard let ui2C122Message = c.message else {
            throw ViewRegistryError.unknownView("component.ui2.C-122: props.message is required")
        }
        return declareCase(
            MakeReadyUI.CalendarEmptyState(title: ui2C122Title, message: ui2C122Message),
            // §3 "preview frame 320 wide" — the frozen crop's width.
            PreviewFrame(width: 320)
        )
    case "component.ui2.C-128":
        // Out of line for the same stack-frame reason as C-083.
        return try buildUI2C128(fixture)
    case "component.ui2.C-126":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-126: missing state.component")
        }
        // C-126 §4 (R-07): `value` ("HH:mm") is required — a nil is a fixture bug, not a value to
        // guess. `onChange` is the view's no-op default.
        guard let ui2C126Value = c.value else {
            throw ViewRegistryError.unknownView("component.ui2.C-126: props.value (HH:mm) is required")
        }
        return declareCase(
            MakeReadyUI.TimeDialPicker(value: ui2C126Value),
            // C-126 §2: the dial block is 357 wide (the labels overhang it); height is intrinsic.
            PreviewFrame(width: 357)
        )
    case "component.ui2.C-127":
        // Out of line for the same stack-frame reason as C-083.
        return try buildUI2C127(fixture)
    case "screen.2.0.calendar-home":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenCalendarHome(fixture)
    case "screen.2.0.enrollment-select-group":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenEnrollmentSelectGroup(fixture)
    case "screen.2.0.enrollment-select-program":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenEnrollmentSelectProgram(fixture)
    case "screen.2.0.enrollment-select-invite-time":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenEnrollmentSelectInviteTime(fixture)
    case "screen.2.0.enrollment-select-sync":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenEnrollmentSelectSync(fixture)
    case "screen.2.0.enrollment-select-access":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenEnrollmentSelectAccess(fixture)
    case "screen.2.0.enrollment-select-schedule":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenEnrollmentSelectSchedule(fixture)
    case "component.ui2.C-125":
        // Out of line for the same stack-frame reason as C-083.
        return try buildUI2C125(fixture)
    case "component.ui2.C-123":
        // Out of line for the same stack-frame reason as C-083.
        return try buildUI2C123(fixture)
    case "component.ui2.C-124":
        // Out of line for the same stack-frame reason as C-083.
        return try buildUI2C124(fixture)
    case "screen.2.0.groups-enroll-program":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenGroupsEnrollProgram(fixture)
    case "component.ui2.C-129":
        // Out of line for the same stack-frame reason as C-083.
        return try buildUI2C129(fixture)
    case "screen.2.0.media-home":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenMediaHome(fixture)
    case "component.ui2.C-130":
        // Out of line for the same stack-frame reason as C-083.
        return try buildUI2C130(fixture)
    case "component.ui2.C-131":
        // Out of line for the same stack-frame reason as C-083.
        return try buildUI2C131(fixture)
    case "component.ui2.C-132":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-132: missing state.component")
        }
        // C-132 §4 (R-07): `glyph`, `title` and `message` are required — a nil is a fixture bug,
        // not a value to guess.
        guard let ui2C132GlyphRaw = c.glyph else {
            throw ViewRegistryError.unknownView("component.ui2.C-132: props.glyph is required")
        }
        guard let ui2C132Glyph = MakeReadyUI.GlyphName(rawValue: ui2C132GlyphRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-132: props.glyph '\(ui2C132GlyphRaw)' is not a library glyph")
        }
        guard let ui2C132Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-132: props.title is required")
        }
        guard let ui2C132Message = c.message else {
            throw ViewRegistryError.unknownView("component.ui2.C-132: props.message is required")
        }
        return declareCase(
            // C-132 §4: `actionLabel` / `onAction` are optional (nil default). A fixture
            // `actionLabel` (the C-141 field, reused) draws the with-action button; `onAction`
            // has no render effect, so it is a no-op here.
            MakeReadyUI.EmptyState(
                glyph: ui2C132Glyph,
                title: ui2C132Title,
                message: ui2C132Message,
                actionLabel: c.actionLabel,
                onAction: c.actionLabel == nil ? nil : {}
            ),
            // C-132 §2: "At the designed 408pt width" — the frozen snapshot's width.
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-133":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-133: missing state.component")
        }
        // C-133 §4 (R-07): every prop is required — a nil is a fixture bug. `thumbFraction` is
        // `Double?` by contract, where nil is its designed solid-capsule value.
        guard let ui2C133PageCount = c.pageCount else {
            throw ViewRegistryError.unknownView("component.ui2.C-133: props.pageCount is required")
        }
        guard let ui2C133ActivePage = c.activePage else {
            throw ViewRegistryError.unknownView("component.ui2.C-133: props.activePage is required")
        }
        guard let ui2C133MorphProgress = c.morphProgress else {
            throw ViewRegistryError.unknownView("component.ui2.C-133: props.morphProgress is required")
        }
        guard let ui2C133Visible = c.visible else {
            throw ViewRegistryError.unknownView("component.ui2.C-133: props.visible is required")
        }
        return declareCase(
            MakeReadyUI.ActivityRail(
                pageCount: ui2C133PageCount,
                activePage: ui2C133ActivePage,
                morphProgress: ui2C133MorphProgress,
                thumbFraction: c.thumbFraction,
                visible: ui2C133Visible
            ),
            // C-133 §2: a fixed 23 × 88 pill with no master width.
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "screen.2.0.library-home":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.library-home: missing state.component")
        }
        // §3 phase; a missing one is the default `populated`. The search states are `populated`
        // with search text (the screen filters live). The canvas is the harness's (CaptureRunner's
        // `screen.*` branch) — the bare screen here.
        guard let libraryPhase = MakeReadyUI.LibraryHomeScreen.State.Phase(rawValue: c.phase ?? "populated") else {
            throw ViewRegistryError.unknownView("screen.2.0.library-home: props.phase must be populated | loading | empty | coming-soon")
        }
        let librarySelectedTypes = try Set((c.selectedTypes ?? []).map { raw -> MakeReadyUI.LibraryItemType in
            guard let type = MakeReadyUI.LibraryItemType(rawValue: raw) else {
                throw ViewRegistryError.unknownView("screen.2.0.library-home: props.selectedTypes[] \"\(raw)\" must be note | memo | video")
            }
            return type
        })
        let libraryISO = ISO8601DateFormatter()
        let libraryUpdatedAt = try (c.rowUpdatedAt ?? []).map { raw -> Date in
            guard let date = libraryISO.date(from: raw) else {
                throw ViewRegistryError.unknownView("screen.2.0.library-home: props.rowUpdatedAt \"\(raw)\" is not ISO8601")
            }
            return date
        }
        let libraryMemos = try (c.memos ?? []).map { memo -> MakeReadyUI.LibraryHomeScreen.State.MemoRowInput in
            guard let recordedAt = libraryISO.date(from: memo.recordedAt) else {
                throw ViewRegistryError.unknownView("screen.2.0.library-home: memos[].recordedAt \"\(memo.recordedAt)\" is not ISO8601")
            }
            // C-006's `preview` encoding, as the component.ui2.C-006 case decodes it.
            let preview: MakeReadyUI.MemoListRow.Preview
            switch memo.preview {
            case "transcript": preview = .transcript(memo.previewText ?? "")
            case "transcribing": preview = .transcribing
            case "audioOnly": preview = .audioOnly
            case "waitingToUpload": preview = .waitingToUpload
            default:
                throw ViewRegistryError.unknownView("screen.2.0.library-home: memos[].preview \"\(memo.preview)\" must be transcript | transcribing | audioOnly | waitingToUpload")
            }
            return .init(id: memo.id, title: memo.title, durationLabel: memo.durationLabel, dateLabel: memo.dateLabel,
                         recordedAt: recordedAt, preview: preview)
        }
        let libraryVideos = try (c.videos ?? []).map { video -> MakeReadyUI.LibraryHomeScreen.State.VideoRowInput in
            guard let recordedAt = libraryISO.date(from: video.recordedAt) else {
                throw ViewRegistryError.unknownView("screen.2.0.library-home: videos[].recordedAt \"\(video.recordedAt)\" is not ISO8601")
            }
            let preview: MakeReadyUI.LibraryHomeScreen.State.VideoRowInput.Preview
            switch video.preview {
            case "transcript": preview = .transcript(video.previewText ?? "")
            case "transcribing": preview = .transcribing
            case "uploading": preview = .uploading
            case "processing": preview = .processing
            default:
                throw ViewRegistryError.unknownView("screen.2.0.library-home: videos[].preview \"\(video.preview)\" must be transcript | transcribing | uploading | processing")
            }
            return .init(id: video.id, title: video.title, durationLabel: video.durationLabel, dateLabel: video.dateLabel,
                         recordedAt: recordedAt, preview: preview)
        }
        return AnyView(MakeReadyUI.LibraryHomeScreen(
            state: .init(
                phase: libraryPhase,
                searchText: c.searchText ?? "",
                searchFocused: c.searchFocused ?? false,
                selectedTypes: librarySelectedTypes,
                typeMenuOpen: c.typeMenuOpen ?? false,
                rowTitles: c.rowTitles ?? [],
                rowDates: c.rowDates ?? [],
                rowPreviews: c.rowPreviews ?? [],
                rowContexts: c.rowContexts ?? [],
                rowUpdatedAt: libraryUpdatedAt,
                memos: libraryMemos,
                videos: libraryVideos,
                openRow: c.openRow,
                deleteConfirmPresented: c.deleteConfirmPresented ?? false
            )
        ))
    case "screen.2.0.note-editor":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.note-editor: missing state.component")
        }
        // `text` is N1 markdown and `selection` its "location,length" string, decoded with C-001's
        // own fixture helpers below. A missing value is this build's new-empty default. The canvas
        // is the harness's (CaptureRunner's `screen.*` branch) — the bare screen here.
        let noteEditorText = ui2C001ParseNoteMarkdown(c.text ?? "")
        let noteEditorSelection = try ui2C001ResolveSelection(c.selection?.stringValue ?? "0,0", in: noteEditorText)
        var noteEditorStyles = Set<MakeReadyUI.InlineStyle>()
        for raw in c.activeStyles ?? [] {
            guard let style = MakeReadyUI.InlineStyle(rawValue: raw) else {
                throw ViewRegistryError.unknownView("screen.2.0.note-editor: props.activeStyles \"\(raw)\" must be bold|italic|underline|strikethrough")
            }
            noteEditorStyles.insert(style)
        }
        return AnyView(MakeReadyUI.NoteEditorScreen(
            state: .init(
                text: noteEditorText,
                selection: noteEditorSelection,
                editing: c.editing ?? true,
                canUndo: c.canUndo ?? false,
                activeStyles: noteEditorStyles,
                listMenuPresented: c.listMenuPresented ?? false
            )
        ))
    case "screen.2.0.memo-detail":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.memo-detail: missing state.component")
        }
        // §3 shared fixture defaults; a missing `transcript` is `paragraphs`. The canvas is the
        // harness's (CaptureRunner's `screen.*` branch) — the bare screen here.
        guard let memoTranscript = MakeReadyUI.MemoDetailScreen.State.Transcript(rawValue: c.transcript ?? "paragraphs") else {
            throw ViewRegistryError.unknownView("screen.2.0.memo-detail: props.transcript must be paragraphs | transcribing | unavailable")
        }
        return AnyView(MakeReadyUI.MemoDetailScreen(
            state: .init(
                title: c.title ?? "Memo 3",
                dateLabel: c.dateLabel ?? "Today 7:43 PM",
                duration: c.duration?.doubleValue ?? 16,
                elapsed: c.elapsed ?? 0,
                playing: c.playing ?? false,
                playerReady: c.playerReady ?? true,
                transcript: memoTranscript,
                paragraphStarts: c.paragraphStarts ?? [],
                paragraphTexts: c.paragraphTexts ?? [],
                renaming: c.renaming ?? false,
                deleteConfirmPresented: c.deleteConfirmPresented ?? false
            )
        ))
    case "screen.2.0.video-recorder":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.video-recorder: missing state.component")
        }
        // §3 phase / §5 layout / the screen-local sheet; a missing field takes the `ready-to-record`
        // sample (the screen's State defaults). The canvas is the harness's (CaptureRunner's
        // `screen.*` branch) — the bare screen here.
        guard let recorderLayout = MakeReadyUI.VideoRecorderScreen.State.Layout(rawValue: c.layout ?? "lessonInline") else {
            throw ViewRegistryError.unknownView("screen.2.0.video-recorder: props.layout must be lessonInline | fullScreen")
        }
        guard let recorderPhase = MakeReadyUI.VideoRecorderScreen.State.Phase(rawValue: c.phase ?? "ready") else {
            throw ViewRegistryError.unknownView("screen.2.0.video-recorder: props.phase must be ready | preRoll | recording | paused | endCountdown | permissionDenied | review | trim")
        }
        guard let recorderSheet = MakeReadyUI.VideoRecorderScreen.State.Sheet(rawValue: c.sheet ?? "") else {
            throw ViewRegistryError.unknownView("screen.2.0.video-recorder: props.sheet must be \"\" | length | countdown | filters | teleprompter")
        }
        // §1 deviation 4: the sample still, resolved into the preview module's cache (the
        // video-detail seam) — the view itself performs no network.
        if let raw = c.cameraImageURL, let url = URL(string: raw), url.scheme?.hasPrefix("http") == true,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
        }
        let recorderDefaults = MakeReadyUI.VideoRecorderScreen.State()
        return AnyView(MakeReadyUI.VideoRecorderScreen(
            state: .init(
                layout: recorderLayout,
                phase: recorderPhase,
                countdownNumeral: c.countdownNumeral ?? recorderDefaults.countdownNumeral,
                segments: c.segments ?? recorderDefaults.segments,
                liveDuration: c.liveDuration ?? recorderDefaults.liveDuration,
                length: c.length ?? recorderDefaults.length,
                countdownValue: c.countdownValue ?? recorderDefaults.countdownValue,
                lengthMode: c.lengthMode ?? recorderDefaults.lengthMode,
                endCountdown: c.endCountdown ?? recorderDefaults.endCountdown,
                countdownSound: c.countdownSound ?? recorderDefaults.countdownSound,
                filterLook: c.filterLook ?? recorderDefaults.filterLook,
                strength: c.strength ?? recorderDefaults.strength,
                teleprompterOn: c.teleprompterOn ?? recorderDefaults.teleprompterOn,
                script: c.script ?? recorderDefaults.script,
                speed: c.speed ?? recorderDefaults.speed,
                textSize: c.textSize ?? recorderDefaults.textSize,
                reviewPlaying: c.reviewPlaying ?? recorderDefaults.reviewPlaying,
                reviewElapsed: c.reviewElapsed ?? recorderDefaults.reviewElapsed,
                reviewDuration: c.reviewDuration ?? recorderDefaults.reviewDuration,
                reviewScrubbing: c.reviewScrubbing ?? recorderDefaults.reviewScrubbing,
                railLabelsVisible: c.railLabelsVisible ?? recorderDefaults.railLabelsVisible,
                sheet: recorderSheet,
                cameraImageURL: c.cameraImageURL ?? recorderDefaults.cameraImageURL
            ),
            // §2d Review: Edit is drawn only when `onEdit` is set.
            onEdit: {}
        ))
    case "screen.2.0.video-detail":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.video-detail: missing state.component")
        }
        // §3 shared fixture defaults; a missing `status` is `ready`, a missing `transcript` is
        // `paragraphs`. The canvas is the harness's (CaptureRunner's `screen.*` branch).
        guard let videoStatus = MakeReadyUI.VideoDetailScreen.State.Status(rawValue: c.status ?? "ready") else {
            throw ViewRegistryError.unknownView("screen.2.0.video-detail: props.status must be ready | uploading | processing | error")
        }
        guard let videoTranscript = MakeReadyUI.VideoDetailScreen.State.Transcript(rawValue: c.transcript ?? "paragraphs") else {
            throw ViewRegistryError.unknownView("screen.2.0.video-detail: props.transcript must be paragraphs | transcribing | unavailable")
        }
        // The poster: the fixture names it by URL and the harness resolves the bytes into the
        // preview module's cache (the home-dashboard seam) — the view itself performs no network.
        if let raw = c.thumbnailURL, let url = URL(string: raw), url.scheme?.hasPrefix("http") == true,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
        }
        return AnyView(MakeReadyUI.VideoDetailScreen(
            state: .init(
                title: c.title ?? "Video 3",
                dateLabel: c.dateLabel ?? "Today 7:43 PM",
                duration: c.duration?.doubleValue ?? 45,
                thumbnailURL: c.thumbnailURL ?? "",
                status: videoStatus,
                elapsed: c.elapsed ?? 0,
                playing: c.playing ?? false,
                playerReady: c.playerReady ?? true,
                transcript: videoTranscript,
                paragraphStarts: c.paragraphStarts ?? [],
                paragraphTexts: c.paragraphTexts ?? [],
                lessonUseCount: c.lessonUseCount ?? 0,
                renaming: c.renaming ?? false,
                menuPresented: c.menuPresented ?? false,
                deleteConfirmPresented: c.deleteConfirmPresented ?? false
            )
        ))
    case "component.ui2.C-134":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-134: missing state.component")
        }
        // C-134 §4 (R-07): both are required, so a nil is a fixture bug.
        guard let ui2C134TopAction = c.topAction.flatMap(MakeReadyUI.ViewerChrome.TopAction.init(rawValue:)) else {
            throw ViewRegistryError.unknownView("component.ui2.C-134: props.topAction must be share | menu | none")
        }
        guard let ui2C134TopInset = c.topInset else {
            throw ViewRegistryError.unknownView("component.ui2.C-134: props.topInset is required")
        }
        return declareCase(
            MakeReadyUI.ViewerChrome(topAction: ui2C134TopAction, topInset: ui2C134TopInset)
                // C-134 §3: the component paints no page, so the preview supplies a page-coloured
                // backdrop — the flat page colour sampled from the frozen crop (#064648), no token.
                .background(Color(red: 6 / 255, green: 70 / 255, blue: 72 / 255)),
            // C-134 §2: full width on the recording's 440 pt screen, no outer padding.
            PreviewFrame(width: 440, margin: 0, alignment: .top)
        )
    default:
        return nil
    }
}

/// Part 11 of `buildCaptureView` — nil when `fixture.view` is not one of its cases.
@MainActor @inline(never)
private func buildCaptureViewPart11(_ fixture: CaptureFixture, authManager: AuthManager) throws -> AnyView? {
    switch fixture.view {
    case "component.ui2.C-135":
        return try buildUI2C135(fixture)
    case "component.ui2.C-136":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-136: missing state.component")
        }
        // C-136 §4 (R-07): `title` and `bottomInset` are required, so a nil is a fixture bug.
        guard let ui2C136Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-136: props.title is required")
        }
        guard let ui2C136BottomInset = c.bottomInset else {
            throw ViewRegistryError.unknownView("component.ui2.C-136: props.bottomInset is required")
        }
        return declareCase(
            MakeReadyUI.ViewerEndPage(title: ui2C136Title, bottomInset: ui2C136BottomInset),
            // C-136 §2, OQ-C-136-002: the page fills what it is given, here the recording's
            // 440 × 956 screen, with no outer padding.
            PreviewFrame(width: 440, height: 956, margin: 0, alignment: .top)
        )
    case "component.ui2.C-137":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-137: missing state.component")
        }
        // C-137 §4 (R-07): all five are required, so a nil is a fixture bug.
        guard let ui2C137Kind = c.kind.flatMap(MakeReadyUI.ActionSheetPreview.Kind.init(rawValue:)) else {
            throw ViewRegistryError.unknownView("component.ui2.C-137: props.kind must be addToPrayerList | write")
        }
        guard let ui2C137Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-137: props.title is required")
        }
        guard let ui2C137BodyText = c.bodyText else {
            throw ViewRegistryError.unknownView("component.ui2.C-137: props.bodyText is required")
        }
        guard let ui2C137Prompt = c.prompt else {
            throw ViewRegistryError.unknownView("component.ui2.C-137: props.prompt is required")
        }
        guard let ui2C137BottomInset = c.bottomInset else {
            throw ViewRegistryError.unknownView("component.ui2.C-137: props.bottomInset is required")
        }
        return declareCase(
            MakeReadyUI.ActionSheetPreview(
                kind: ui2C137Kind,
                title: ui2C137Title,
                bodyText: ui2C137BodyText,
                prompt: ui2C137Prompt,
                bottomInset: ui2C137BottomInset
            ),
            // C-137 §2: the panel fills what the host gives it; on the recording's 440 × 956 screen
            // its top edge rests 75 pt down, leaving 881. The host places it, so the capture shows
            // the panel alone at the top of the frame.
            PreviewFrame(width: 440, height: 881, margin: 0, alignment: .top)
        )
    case "component.ui2.C-138":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-138: missing state.component")
        }
        // C-138 §4 (R-07): `label` is required, so a nil is a fixture bug.
        guard let ui2C138Label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-138: props.label is required")
        }
        // C-138 §3: `label-only` needs a nil glyph, and a JSON null cannot be told from an absent
        // key, so a fixture names `plus-circle` where §3 draws it. An unknown name is a fixture bug.
        var ui2C138Glyph: MakeReadyUI.GlyphName?
        if let raw = c.glyph {
            guard let parsed = MakeReadyUI.GlyphName(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-138: unknown glyph \(raw)")
            }
            ui2C138Glyph = parsed
        }
        return declareCase(
            MakeReadyUI.InlineActionRow(label: ui2C138Label, glyph: ui2C138Glyph),
            // C-138 §1: the frozen crop's 336 wide row; no contract height beyond the view's own 44.
            PreviewFrame(width: 336)
        )
    case "component.ui2.C-139":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-139: missing state.component")
        }
        // C-139 §4 (R-07): `label` and `unit` are required, so a nil is a fixture bug.
        guard let ui2C139Label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-139: props.label is required")
        }
        guard let ui2C139Unit = c.unit else {
            throw ViewRegistryError.unknownView("component.ui2.C-139: props.unit is required")
        }
        return declareCase(
            MakeReadyUI.PinnedActionPill(label: ui2C139Label, unit: ui2C139Unit),
            // C-139 §2: the host supplies the width, 408 wu (408 × 46 at `unit` 1).
            PreviewFrame(width: 408 * ui2C139Unit)
        )
    case "component.ui2.C-140":
        // Out of line for the same stack-frame reason as C-083.
        return try buildUI2C140(fixture)
    case "component.ui2.C-005":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-005: missing state.component")
        }
        // C-005 §4 (R-07): `title` and `dateLabel` are required, so a nil is a fixture bug;
        // `preview` and `contextLabel` are optional values whose nil is a designed state.
        guard let ui2C005Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-005: props.title is required")
        }
        guard let ui2C005DateLabel = c.dateLabel else {
            throw ViewRegistryError.unknownView("component.ui2.C-005: props.dateLabel is required")
        }
        return declareCase(
            MakeReadyUI.NoteListRow(
                title: ui2C005Title,
                preview: c.preview,
                dateLabel: ui2C005DateLabel,
                contextLabel: c.contextLabel
            ),
            // C-005 §2: "fills the width it is given"; the master width is the page's 440 less
            // the page margins, as the neighbouring list rows take it.
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-008":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-008: missing state.component")
        }
        // C-008 §4 (R-07): `searchText` and `searchFocused` are required, so a nil is a fixture
        // bug; `searchEnabled` and `composeEmphasis` take §4's defaults (`true`, `.regular`).
        guard let ui2C008SearchText = c.searchText else {
            throw ViewRegistryError.unknownView("component.ui2.C-008: props.searchText is required")
        }
        guard let ui2C008SearchFocused = c.searchFocused else {
            throw ViewRegistryError.unknownView("component.ui2.C-008: props.searchFocused is required")
        }
        let ui2C008Emphasis = try c.composeEmphasis.map { raw -> MakeReadyUI.NotesBottomBar.ComposeEmphasis in
            guard let value = MakeReadyUI.NotesBottomBar.ComposeEmphasis(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-008: unknown composeEmphasis \(raw)")
            }
            return value
        } ?? .regular
        return declareCase(
            MakeReadyUI.NotesBottomBar(
                searchText: ui2C008SearchText,
                searchFocused: ui2C008SearchFocused,
                searchEnabled: c.searchEnabled ?? true,
                composeEmphasis: ui2C008Emphasis,
                // §4: "C-034 `editable: false` in the fixture", so `searchFocused` draws.
                editable: false
            ),
            // C-008 §2: "fills the width it is given"; the master width is the page's 440 less
            // the page margins, as C-005 beneath it takes it.
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-003":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-003: missing state.component")
        }
        // C-003 §4 (R-07): `glyph`, `active` and `accessibilityLabel` are required, so a nil is a
        // fixture bug; `onTap` is the view's no-op default. §3 `pressed` is ephemeral (R-02,
        // OQ-C-003-004) and renders at rest.
        guard let ui2C003GlyphRaw = c.glyph else {
            throw ViewRegistryError.unknownView("component.ui2.C-003: props.glyph is required")
        }
        guard let ui2C003Glyph = MakeReadyUI.GlyphName(rawValue: ui2C003GlyphRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-003: props.glyph \"\(ui2C003GlyphRaw)\" is not a library glyph")
        }
        guard let ui2C003Active = c.active else {
            throw ViewRegistryError.unknownView("component.ui2.C-003: props.active is required")
        }
        guard let ui2C003Label = c.accessibilityLabel else {
            throw ViewRegistryError.unknownView("component.ui2.C-003: props.accessibilityLabel is required")
        }
        return declareCase(
            MakeReadyUI.FormatStripButton(
                glyph: ui2C003Glyph,
                active: ui2C003Active,
                accessibilityLabel: ui2C003Label
            ),
            // C-003 §2: a fixed 37 × 37 box with no master width — it hugs its own size.
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "component.ui2.C-010":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-010: missing state.component")
        }
        // C-010 §4 (R-07): `title` is required, so a nil is a fixture bug.
        guard let ui2C010Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-010: props.title is required")
        }
        return declareCase(
            MakeReadyUI.NoteSectionHeader(title: ui2C010Title),
            // C-010 §2: "fills the width it is given"; the master width is the page's 440 less
            // the page margins, as C-005 beneath it takes it.
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-015":
        // C-015 §4: `onSelect` and `onDismiss` are the only props, both callbacks with no-op
        // defaults and no render effect, so the fixture carries no props to decode. §3 `default`
        // is the card alone; `row pressed` is ephemeral (R-02) and renders at rest.
        return declareCase(
            MakeReadyUI.ListStyleMenu(),
            // C-015 §2: it fills the width it is given (the format strip's, which is not built
            // yet); the master width is the page's 440 less the page margins, as the notes
            // siblings take it.
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-009":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-009: missing state.component")
        }
        // C-009 §4 (R-07): `editing` and `canUndo` are required, so a nil is a fixture bug;
        // `more` takes the contract's default `false` (D74); `onBack`, `onUndo`, `onDone` and
        // `onMore` are the view's no-op defaults. §3 `pressed` is ephemeral (R-02,
        // OQ-C-009-4) and renders at rest.
        guard let ui2C009Editing = c.editing else {
            throw ViewRegistryError.unknownView("component.ui2.C-009: props.editing is required")
        }
        guard let ui2C009CanUndo = c.canUndo else {
            throw ViewRegistryError.unknownView("component.ui2.C-009: props.canUndo is required")
        }
        return declareCase(
            MakeReadyUI.EditorNavChrome(
                editing: ui2C009Editing,
                canUndo: ui2C009CanUndo,
                more: c.more ?? false
            ),
            // C-009 §2: "fills the width it is given"; the master width is the page's 440 less
            // the page margins, as the notes siblings take it.
            PreviewFrame(width: 408)
        )
    case "screen.2.0.activities-player":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenActivitiesPlayer(fixture)
    case "screen.2.0.bible-reader":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenBibleReader(fixture)
    case "screen.2.0.bible-books":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenBibleBooks(fixture)
    case "screen.2.0.bible-chapters":
        return try buildScreenBibleChapters(fixture)
    case "screen.2.0.bible-verses":
        return try buildScreenBibleVerses(fixture)
    case "component.ui2.C-002":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-002: missing state.component")
        }
        // C-002 §4 (R-07): `activeStyles` and `listMenuPresented` are required, so a nil is a
        // fixture bug; `onToggle` and `onListMenu` are the view's no-op defaults.
        guard let ui2C002StylesRaw = c.activeStyles else {
            throw ViewRegistryError.unknownView("component.ui2.C-002: props.activeStyles is required")
        }
        var ui2C002Styles = Set<MakeReadyUI.InlineStyle>()
        for raw in ui2C002StylesRaw {
            guard let style = MakeReadyUI.InlineStyle(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-002: props.activeStyles \"\(raw)\" must be bold|italic|underline|strikethrough")
            }
            ui2C002Styles.insert(style)
        }
        guard let ui2C002ListMenuPresented = c.listMenuPresented else {
            throw ViewRegistryError.unknownView("component.ui2.C-002: props.listMenuPresented is required")
        }
        return declareCase(
            // C-002 §3 `list-menu-open`: the strip hides in place and C-015 draws over it. The
            // caller (C-001) presents C-015, so the capture stands in for it: the C-015 card,
            // as its §2 presentation places it — the strip's width, its bottom edge on the
            // strip's bottom edge — shown at rest (the open motion is not a capturable state).
            ZStack(alignment: .bottom) {
                MakeReadyUI.FormatStrip(
                    activeStyles: ui2C002Styles,
                    listMenuPresented: ui2C002ListMenuPresented
                )
                if ui2C002ListMenuPresented {
                    MakeReadyUI.ListStyleMenu()
                }
            },
            // C-002 §2 (revised 2026-11-21): the capsule hugs its 287 pt row, capped at the
            // width given; the frame is unchanged so the capture's canvas stays the same.
            PreviewFrame(width: 414)
        )
    default:
        return nil
    }
}

/// Part 12 of `buildCaptureView` — nil when `fixture.view` is not one of its cases.
@MainActor @inline(never)
private func buildCaptureViewPart12(_ fixture: CaptureFixture, authManager: AuthManager) throws -> AnyView? {
    switch fixture.view {
    case "component.ui2.C-001":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-001: missing state.component")
        }
        // C-001 §4 (R-07): text, selection, editing, listMenuPresented, topContentInset and
        // undoRequest are required, so a nil is a fixture bug; the callbacks are the view's no-op
        // defaults. §4 "Fixtures": `text` is N1 markdown, parsed here — the app's
        // NoteDocumentCodec is outside the view and not yet built.
        guard let ui2C001Markdown = c.text else {
            throw ViewRegistryError.unknownView("component.ui2.C-001: props.text is required")
        }
        guard let ui2C001SelectionRaw = c.selection?.stringValue else {
            throw ViewRegistryError.unknownView("component.ui2.C-001: props.selection is required (\"location,length\")")
        }
        guard let ui2C001Editing = c.editing else {
            throw ViewRegistryError.unknownView("component.ui2.C-001: props.editing is required")
        }
        guard let ui2C001ListMenuPresented = c.listMenuPresented else {
            throw ViewRegistryError.unknownView("component.ui2.C-001: props.listMenuPresented is required")
        }
        guard let ui2C001TopInset = c.topContentInset else {
            throw ViewRegistryError.unknownView("component.ui2.C-001: props.topContentInset is required")
        }
        guard let ui2C001UndoRequest = c.undoRequest else {
            throw ViewRegistryError.unknownView("component.ui2.C-001: props.undoRequest is required")
        }
        // OQ-C-001-9: `listRequest` is required; `listRequestStyle` is `ListStyle?`, so an absent
        // or null value is its nil.
        guard let ui2C001ListRequest = c.listRequest else {
            throw ViewRegistryError.unknownView("component.ui2.C-001: props.listRequest is required")
        }
        let ui2C001ListRequestStyle = c.listRequestStyle.flatMap { MakeReadyUI.ListStyle(rawValue: $0) }
        let ui2C001Text = ui2C001ParseNoteMarkdown(ui2C001Markdown)
        let ui2C001Selection = try ui2C001ResolveSelection(ui2C001SelectionRaw, in: ui2C001Text)
        return declareCase(
            MakeReadyUI.MarkdownTextEditor(
                text: ui2C001Text,
                selection: ui2C001Selection,
                editing: ui2C001Editing,
                listMenuPresented: ui2C001ListMenuPresented,
                topContentInset: ui2C001TopInset,
                undoRequest: ui2C001UndoRequest,
                listRequest: ui2C001ListRequest,
                listRequestStyle: ui2C001ListRequestStyle
            ),
            // C-001 §2: the editor fills what the caller gives it — here the recording's 440 × 956
            // Pro Max screen (01's source), with no outer padding (R-16).
            PreviewFrame(width: 440, height: 956, margin: 0, alignment: .top)
        )
    case "component.ui2.C-012":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-012: missing state.component")
        }
        // C-012 §4 (R-07): `samples` and `elapsed` are both required, so a nil is a fixture bug.
        guard let ui2C012Samples = c.samples else {
            throw ViewRegistryError.unknownView("component.ui2.C-012: props.samples is required")
        }
        guard let ui2C012Elapsed = c.elapsed else {
            throw ViewRegistryError.unknownView("component.ui2.C-012: props.elapsed is required")
        }
        return declareCase(
            // C-012 §4: `sampleTime` and `isRunning` default to 0 / false. §3 `scrolling` is a still
            // taken mid-interval (frozen progress); absent = the still stepped layout.
            MakeReadyUI.PlayheadWaveformView(
                samples: ui2C012Samples,
                elapsed: ui2C012Elapsed,
                sampleTime: c.sampleTime ?? 0,
                isRunning: c.isRunning ?? false
            )
            .stillProgress(c.progress ?? 1),
            // C-012 §1/§2: the frozen crop is the full 440 pt width with no margin; the height is
            // §2's 432.33 pt (a 400 pt pane), which the pane flexes to fill (OQ-C-012-6).
            PreviewFrame(width: 440, height: 1297.0 / 3.0, margin: 0, alignment: .top)
        )
    case "component.ui2.C-004":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-004: missing state.component")
        }
        // C-004 §4 (R-07): `elapsed`, `duration` and `dragging` are required, so a nil is a fixture
        // bug; `enabled` defaults to true (§4); the callbacks are the view's no-op defaults.
        guard let ui2C004Elapsed = c.elapsed else {
            throw ViewRegistryError.unknownView("component.ui2.C-004: props.elapsed is required")
        }
        guard let ui2C004Duration = c.duration?.doubleValue else {
            throw ViewRegistryError.unknownView("component.ui2.C-004: props.duration (seconds) is required")
        }
        guard let ui2C004Dragging = c.dragging else {
            throw ViewRegistryError.unknownView("component.ui2.C-004: props.dragging is required")
        }
        return declareCase(
            MakeReadyUI.ScrubTrack(
                elapsed: ui2C004Elapsed,
                duration: ui2C004Duration,
                dragging: ui2C004Dragging,
                enabled: c.enabled ?? true
            ),
            // C-004 §2 names no master width (width-driven): the 440 pt screen less the page
            // margin each side, as memo-detail will place it (default, unruled).
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-006":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-006: missing state.component")
        }
        // C-006 §4 (R-07): `title`, `durationLabel`, `dateLabel` and `preview` are required, so a
        // nil is a fixture bug; `onTap` is the view's no-op default. §3 encodes `preview` as the
        // case name, with `.transcript`'s text in `previewText`.
        guard let ui2C006Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-006: props.title is required")
        }
        guard let ui2C006Duration = c.durationLabel else {
            throw ViewRegistryError.unknownView("component.ui2.C-006: props.durationLabel is required")
        }
        guard let ui2C006Date = c.dateLabel else {
            throw ViewRegistryError.unknownView("component.ui2.C-006: props.dateLabel is required")
        }
        let ui2C006Preview: MakeReadyUI.MemoListRow.Preview
        switch c.preview {
        case "transcript":
            guard let text = c.previewText else {
                throw ViewRegistryError.unknownView("component.ui2.C-006: preview transcript needs props.previewText")
            }
            ui2C006Preview = .transcript(text)
        case "transcribing": ui2C006Preview = .transcribing
        case "audioOnly": ui2C006Preview = .audioOnly
        case "waitingToUpload": ui2C006Preview = .waitingToUpload
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-006: props.preview is required (\(c.preview ?? "nil"))")
        }
        return declareCase(
            MakeReadyUI.MemoListRow(
                title: ui2C006Title,
                durationLabel: ui2C006Duration,
                dateLabel: ui2C006Date,
                preview: ui2C006Preview
            ),
            // C-006 §2: "fills the width it is given"; the master width is the page's 440 less
            // the page margins, as C-005 beside it takes it.
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-014":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-014: missing state.component")
        }
        // C-014 §4 (R-07): `playing` is required, so a nil is a fixture bug; `enabled` defaults
        // to true (§4); the callbacks are the view's no-op defaults.
        guard let ui2C014Playing = c.playing else {
            throw ViewRegistryError.unknownView("component.ui2.C-014: props.playing is required")
        }
        return declareCase(
            MakeReadyUI.TransportControls(
                playing: ui2C014Playing,
                enabled: c.enabled ?? true
            ),
            // C-014 §2 names no master width (width-driven): the 440 pt screen less the page
            // margin each side, as memo-detail will place it under C-004 (default, unruled).
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-018":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-018: missing state.component")
        }
        // C-018 §4 (R-07): title, startTime, elapsed, samples, phase and menu are required, so a
        // nil is a fixture bug; the callbacks are the view's no-op defaults.
        guard let ui2C018Title = c.title, let ui2C018Start = c.startTime,
              let ui2C018Elapsed = c.elapsed, let ui2C018Samples = c.samples else {
            throw ViewRegistryError.unknownView("component.ui2.C-018: title, startTime, elapsed and samples are required")
        }
        let ui2C018Phase: MakeReadyUI.RecorderExpandedView.Phase
        switch c.phase {
        case "recording": ui2C018Phase = .recording
        case "paused": ui2C018Phase = .paused
        case "micDenied": ui2C018Phase = .micDenied
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-018: props.phase is required (\(c.phase ?? "nil"))")
        }
        let ui2C018Menu: MakeReadyUI.RecorderExpandedView.Menu
        switch c.menu {
        case "none": ui2C018Menu = .none
        case "actions": ui2C018Menu = .actions
        case "discardConfirm": ui2C018Menu = .discardConfirm
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-018: props.menu is required (\(c.menu ?? "nil"))")
        }
        return declareCase(
            MakeReadyUI.RecorderExpandedView(
                title: ui2C018Title,
                startTime: ui2C018Start,
                elapsed: ui2C018Elapsed,
                samples: ui2C018Samples,
                sampleTime: c.sampleTime ?? 0,
                isRunning: c.isRunning ?? false,
                phase: ui2C018Phase,
                menu: ui2C018Menu
            ),
            // C-018 §1/§2: the video's 440 pt width with no margin; the height is the detent's
            // 894 − 20 top − 34 safe area = 840 pt the component fills (OQ-C-018-4).
            PreviewFrame(width: 440, height: 840, margin: 0, alignment: .top)
        )
    case "component.ui2.C-141":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-141: missing state.component")
        }
        // C-141 §4 (R-07): `message` is required, so a nil is a fixture bug. `actionLabel` is
        // optional: nil is the message-only state. `onView` is left at its nil default.
        guard let ui2C141Message = c.message else {
            throw ViewRegistryError.unknownView("component.ui2.C-141: message is required")
        }
        return declareCase(
            MakeReadyUI.SavedToast(message: ui2C141Message, actionLabel: c.actionLabel),
            // C-141 §2 names no master width (width-driven, the host places it above the
            // TabBar): the 440 pt screen less the page margin each side (default, unruled).
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-011":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-011: missing state.component")
        }
        // C-011 §4 (R-07): `samples` is required, so a nil is a fixture bug.
        guard let ui2C011Samples = c.samples else {
            throw ViewRegistryError.unknownView("component.ui2.C-011: props.samples is required")
        }
        // C-011 §4: `sampleTime` and `isRunning` default to 0 / false. §2: a still's scroll
        // progress is frozen (the `scrolling` state is 0.5); absent = the resting layout.
        return declareCase(
            MakeReadyUI.LiveWaveformView(
                samples: ui2C011Samples,
                sampleTime: c.sampleTime ?? 0,
                isRunning: c.isRunning ?? false
            )
            .stillProgress(c.progress ?? 1),
            // C-011 §1: the frozen crop's bands are 418 × 80 pt with no margin (x 33–1287 px at
            // 3×); the 80 pt height is the view's own (§2 FL-1).
            PreviewFrame(width: 418, margin: 0)
        )
    case "component.ui2.C-017":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-017: missing state.component")
        }
        // C-017 §4 (R-07): title, elapsed and samples are required, so a nil is a fixture bug;
        // `onStop` is the view's no-op default.
        guard let ui2C017Title = c.title, let ui2C017Elapsed = c.elapsed,
              let ui2C017Samples = c.samples else {
            throw ViewRegistryError.unknownView("component.ui2.C-017: title, elapsed and samples are required")
        }
        return declareCase(
            MakeReadyUI.RecorderCompactView(
                title: ui2C017Title,
                elapsed: ui2C017Elapsed,
                samples: ui2C017Samples,
                sampleTime: c.sampleTime ?? ui2C017Elapsed,
                isRunning: c.isRunning ?? false,
                isReady: c.isReady ?? false
            ),
            // C-017 §2 Placement: the content box is 418 pt wide (3 pt in from each side of the
            // 424 pt sheet, C-011's band) with no margin; the 250 pt height is the view's own.
            PreviewFrame(width: 418, margin: 0)
        )
    case "component.ui2.C-016":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-016: missing state.component")
        }
        // C-016 §4 (R-07): expansion, title, startTime, elapsed, samples, phase and menu are
        // required, so a nil is a fixture bug; the callbacks are the view's no-op defaults.
        guard let ui2C016Expansion = c.expansion, let ui2C016Title = c.title,
              let ui2C016Start = c.startTime, let ui2C016Elapsed = c.elapsed,
              let ui2C016Samples = c.samples else {
            throw ViewRegistryError.unknownView("component.ui2.C-016: expansion, title, startTime, elapsed and samples are required")
        }
        let ui2C016Phase: MakeReadyUI.RecorderExpandedView.Phase
        switch c.phase {
        case "recording": ui2C016Phase = .recording
        case "paused": ui2C016Phase = .paused
        case "micDenied": ui2C016Phase = .micDenied
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-016: props.phase is required (\(c.phase ?? "nil"))")
        }
        let ui2C016Menu: MakeReadyUI.RecorderExpandedView.Menu
        switch c.menu {
        case "none": ui2C016Menu = .none
        case "actions": ui2C016Menu = .actions
        case "discardConfirm": ui2C016Menu = .discardConfirm
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-016: props.menu is required (\(c.menu ?? "nil"))")
        }
        return declareCase(
            MakeReadyUI.RecorderSheet(
                expansion: ui2C016Expansion,
                title: ui2C016Title,
                startTime: ui2C016Start,
                elapsed: ui2C016Elapsed,
                samples: ui2C016Samples,
                sampleTime: c.sampleTime ?? 0,
                isRunning: c.isRunning ?? false,
                isReady: c.isReady ?? false,
                phase: ui2C016Phase,
                menu: ui2C016Menu
            )
            // C-016 §2: the expanded top is "the container's safe-area top (62 on the capture
            // device)" and C-018 ends at "H − safe-area bottom" (34). The capture frame carries
            // no safe area of its own, so the device's is supplied here, at the call site.
            .safeAreaPadding(EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0)),
            // C-016 §1/§2: a full-screen presentation layer, so the frame is the video's
            // 440×956 pt screen with no margin; the black80 dim fills it behind the sheet.
            PreviewFrame(width: 440, height: 956, margin: 0)
        )
    case "component.ui2.C-142":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-142: missing state.component")
        }
        // C-142 §4 (R-07): `trailing`, `leading`, `onOpenSideChange`, `posedOffset` and
        // `posedCollapse` are defaulted (`[]`, `[]`, no-op, nil, nil); `openSide` is required but optional-valued, so an
        // absent key is its designed nil (closed). Each action's `tint` is a colour token row,
        // resolved to its generated member; `onAction` is the view's no-op default.
        func ui2C142Actions(_ raw: [CaptureSwipeAction]?, _ prop: String) throws -> [MakeReadyUI.SwipeActionsAction] {
            try (raw ?? []).map { a in
                guard let glyph = MakeReadyUI.GlyphName(rawValue: a.glyph) else {
                    throw ViewRegistryError.unknownView("component.ui2.C-142: props.\(prop) glyph \(a.glyph) is not in the library")
                }
                let tint: Color
                switch a.tint {
                case "color-error": tint = MakeReadyUI.Token.error
                case "color-warning": tint = MakeReadyUI.Token.warning
                case "color-accent": tint = MakeReadyUI.Token.accent
                case "color-success": tint = MakeReadyUI.Token.success
                default:
                    throw ViewRegistryError.unknownView("component.ui2.C-142: props.\(prop) tint \(a.tint) is not a mapped colour token")
                }
                return MakeReadyUI.SwipeActionsAction(label: a.label, glyph: glyph, tint: tint, fullSwipe: a.fullSwipe ?? false)
            }
        }
        let ui2C142Trailing = try ui2C142Actions(c.trailing?.swipeActions, "trailing")
        let ui2C142Leading = try ui2C142Actions(c.leading, "leading")
        let ui2C142OpenSide: MakeReadyUI.SwipeActionsSide?
        switch c.openSide {
        case nil: ui2C142OpenSide = nil
        case "trailing": ui2C142OpenSide = .trailing
        case "leading": ui2C142OpenSide = .leading
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-142: props.openSide must be leading|trailing or absent")
        }
        return declareCase(
            MakeReadyUI.SwipeActions(
                trailing: ui2C142Trailing,
                leading: ui2C142Leading,
                openSide: ui2C142OpenSide,
                posedOffset: c.posedOffset,
                posedCollapse: c.posedCollapse
            ) {
                // §4 `content` is a slot (R-08), not a fixture prop: the sample row is library-home's
                // first consumer, a C-005 NoteListRow, with C-005's own `full` preview strings.
                MakeReadyUI.NoteListRow(
                    title: "Sermon prep: Romans 8",
                    preview: "Start with verse 28 and work backwards to the context",
                    dateLabel: "2:16 PM",
                    contextLabel: "Sunday sermon recap"
                )
            },
            // C-142 §3: "Previews render at 408 pt wide (a library-home row: 440 pt device −
            // 2 × space-page-margin)".
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-013":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-013: missing state.component")
        }
        // C-013 §4 (R-07): `kind` and `size` are required, so a nil is a fixture bug; `onTap` is
        // the view's no-op default. §3 `pressed` is ephemeral (R-02, OQ-C-013-003) and has no
        // prop to set, so `video-record-pressed` renders the button at rest.
        let ui2C013Kind: MakeReadyUI.RecordButton.Kind
        switch c.kind {
        case "record": ui2C013Kind = .record
        case "stop": ui2C013Kind = .stop
        case "pause": ui2C013Kind = .pause
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-013: props.kind is required (\(c.kind ?? "nil"))")
        }
        let ui2C013Size: MakeReadyUI.RecordButton.Size
        switch c.size?.stringValue {
        case "memo": ui2C013Size = .memo
        case "video": ui2C013Size = .video
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-013: props.size is required (memo|video)")
        }
        // C-013 §2: a fixed-size circular control with no master width — it hugs its frame.
        return declareCase(
            MakeReadyUI.RecordButton(kind: ui2C013Kind, size: ui2C013Size),
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "component.ui2.C-144":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-144: missing state.component")
        }
        // C-144 §4 (R-07): `elapsed` is required, so a nil is a fixture bug. Reuses the existing
        // `elapsed: Double?` field (TimeInterval, seconds — same name, same type).
        guard let ui2C144Elapsed = c.elapsed else {
            throw ViewRegistryError.unknownView("component.ui2.C-144: props.elapsed is required")
        }
        // C-144 §2 Sizing: intrinsic both ways — the pill hugs its text; no master width.
        return declareCase(
            MakeReadyUI.TimerPill(elapsed: ui2C144Elapsed),
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "component.ui2.C-145":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-145: missing state.component")
        }
        // C-145 §4 (R-07): `length`, `segments` and `liveDuration` are required, so a nil is a
        // fixture bug; `lastSegmentMarked` defaults to false (the base look is unmarked).
        guard let ui2C145Length = c.length else {
            throw ViewRegistryError.unknownView("component.ui2.C-145: props.length is required")
        }
        guard let ui2C145Segments = c.segments else {
            throw ViewRegistryError.unknownView("component.ui2.C-145: props.segments is required")
        }
        guard let ui2C145Live = c.liveDuration else {
            throw ViewRegistryError.unknownView("component.ui2.C-145: props.liveDuration is required")
        }
        return declareCase(
            MakeReadyUI.SegmentedProgressBar(
                length: ui2C145Length,
                segments: ui2C145Segments,
                liveDuration: ui2C145Live,
                lastSegmentMarked: c.lastSegmentMarked ?? false
            ),
            // C-145 §2: the screen gives it the preview width − 2 × space-page-margin
            // (440 − 32 on the capture device).
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-147":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-147: missing state.component")
        }
        // C-147 §4 (R-07): `tool` is required, so a nil is a fixture bug; `value` defaults to nil,
        // `active` to false, `enabled` to true; `onTap` is the view's no-op default.
        let ui2C147Tool: MakeReadyUI.RailTool.Tool
        switch c.tool {
        case "flip": ui2C147Tool = .flip
        case "countdown": ui2C147Tool = .countdown
        case "length": ui2C147Tool = .length
        case "filters": ui2C147Tool = .filters
        case "teleprompter": ui2C147Tool = .teleprompter
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-147: props.tool is required (\(c.tool ?? "nil"))")
        }
        return declareCase(
            MakeReadyUI.RailTool(
                tool: ui2C147Tool,
                value: c.value,
                active: c.active ?? false,
                enabled: c.enabled ?? true
            ),
            // C-147 §2: width-driven, content trailing — the master width is C-146's slot column
            // plus the longest label; previewed at the rail's 160 pt so "Teleprompter" fits.
            PreviewFrame(width: 160)
        )
    case "component.ui2.C-146":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-146: missing state.component")
        }
        // C-146 §4 (R-07): `lengthValue` is required, so a nil is a fixture bug; `countdownValue`
        // defaults to nil (Off, D2), `lengthEnabled` to true, `filtersActive` and
        // `teleprompterActive` to false; the five closures are the view's no-op defaults.
        guard let ui2C146Length = c.lengthValue else {
            throw ViewRegistryError.unknownView("component.ui2.C-146: props.lengthValue is required")
        }
        return declareCase(
            MakeReadyUI.CameraRail(
                countdownValue: c.countdownValue,
                lengthValue: ui2C146Length,
                lengthEnabled: c.lengthEnabled ?? true,
                filtersActive: c.filtersActive ?? false,
                teleprompterActive: c.teleprompterActive ?? false
            ),
            // C-146 §2: width-driven, content trailing — the screen gives it room for the
            // longest label ("Teleprompter"); previewed at C-147's 160 pt.
            PreviewFrame(width: 160)
        )
    case "component.ui2.C-148":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-148: missing state.component")
        }
        // C-148 §4 (R-07): `value` and `phase` are both required, so a nil is a fixture bug.
        // The shared `value` field is `String?` (C-022/C-043/C-090's) and may not be retyped, so
        // the fixture carries C-148's Int as a numeric string, parsed here (the C-093 precedent).
        guard let ui2C148Raw = c.value, let ui2C148Value = Int(ui2C148Raw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-148: props.value (1…10) is required")
        }
        let ui2C148Phase: MakeReadyUI.CountdownNumerals.Phase
        switch c.phase {
        case "preRoll": ui2C148Phase = .preRoll
        case "ending": ui2C148Phase = .ending
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-148: props.phase (preRoll | ending) is required")
        }
        return declareCase(
            MakeReadyUI.CountdownNumerals(value: ui2C148Value, phase: ui2C148Phase),
            // C-148 §2: width-driven, one centred 180 pt line; previewed at the 440 pt screen's
            // width less the page margins (any width ≥ 240 holds "10").
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-149":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-149: missing state.component")
        }
        // C-149 §4 (R-07): `length` is required (1:00 is the container's default, not the view's),
        // so a nil is a fixture bug; `onChange` is the view's no-op default. C-145's `length`
        // field (Double, seconds) is reused — same name, same type.
        guard let ui2C149Length = c.length else {
            throw ViewRegistryError.unknownView("component.ui2.C-149: props.length (10…120 s) is required")
        }
        return declareCase(
            MakeReadyUI.LengthSlider(length: ui2C149Length),
            // C-149 §2: width-driven; the Length sheet insets it by space-page-margin, so it is
            // 440 − 2 × 16 = 408 wide on the capture device.
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-150":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-150: missing state.component")
        }
        // C-150 §4 (R-07): `selected`, `strength` and `thumbnails` are all required, so a nil is a
        // fixture bug; the three closures are the view's no-op defaults.
        guard let ui2C150Selected = c.selected?.stringValue.flatMap(ui2C150Look) else {
            throw ViewRegistryError.unknownView("component.ui2.C-150: props.selected (a Look case) is required")
        }
        guard let ui2C150Strength = c.strength, let ui2C150Sources = c.thumbnails else {
            throw ViewRegistryError.unknownView("component.ui2.C-150: props.strength and props.thumbnails are required")
        }
        return declareCase(
            MakeReadyUI.FilterStrip(
                selected: ui2C150Selected,
                strength: ui2C150Strength,
                thumbnails: ui2C150Thumbnails(ui2C150Sources)
            ),
            // C-150 §2: width-driven, laid over the bottom of the 440 pt preview edge to edge
            // (it insets its own rows by space-page-margin), so it is previewed full width.
            PreviewFrame(width: 440, marginEdges: .vertical)
        )
    case "component.ui2.C-151":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-151: missing state.component")
        }
        // C-151 §4 (R-07): `surface`, `script`, `textSize` and `speed` are required, so a nil is a
        // fixture bug; `scrollOffset` defaults to 0 (C-019's shared Double field, reused) and the
        // five closures are the view's no-op defaults.
        let ui2C151Surface: MakeReadyUI.TeleprompterBand.Surface
        switch c.surface {
        case "band": ui2C151Surface = .band
        case "panel": ui2C151Surface = .panel
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-151: props.surface (band | panel) is required")
        }
        guard let ui2C151Size = MakeReadyUI.TeleprompterBand.TextSize.allCases.first(where: { "\($0)" == c.textSize }) else {
            throw ViewRegistryError.unknownView("component.ui2.C-151: props.textSize (small | medium | large) is required")
        }
        guard let ui2C151Script = c.script, let ui2C151Speed = c.speed else {
            throw ViewRegistryError.unknownView("component.ui2.C-151: props.script and props.speed are required")
        }
        return declareCase(
            MakeReadyUI.TeleprompterBand(
                surface: ui2C151Surface,
                script: ui2C151Script,
                textSize: ui2C151Size,
                speed: ui2C151Speed,
                scrollOffset: CGFloat(c.scrollOffset ?? 0)
            ),
            // C-151 §2: width-driven. The band is "full width minus 2×16" over the 440 pt preview
            // (video-recorder §2c) and the panel is inset space-page-margin by its sheet, so both
            // are 408 wide on the capture device.
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-152":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-152: missing state.component")
        }
        // C-152 §4 (R-07): `feed`, `corners` and `overlay` are all required, so a nil is a fixture
        // bug. `.layer` has no fixture form (a capture has no live display layer).
        let ui2C152Feed: MakeReadyUI.CameraPreview<AnyView>.Feed
        switch c.feed?.kind {
        case "still":
            guard let raw = c.feed?.imageURL, let url = URL(string: raw),
                  let data = try? Data(contentsOf: url), let image = UIImage(data: data) else {
                throw ViewRegistryError.unknownView("component.ui2.C-152: props.feed.imageURL must load for .still")
            }
            ui2C152Feed = .still(Image(uiImage: image))
        case "none":
            ui2C152Feed = .none
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-152: props.feed.kind (still | none) is required")
        }
        let ui2C152Corners: MakeReadyUI.CameraPreview<AnyView>.Corners
        switch c.corners {
        case "square": ui2C152Corners = .square
        case "rounded": ui2C152Corners = .rounded
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-152: props.corners (square | rounded) is required")
        }
        guard let ui2C152Parts = c.overlay else {
            throw ViewRegistryError.unknownView("component.ui2.C-152: props.overlay is required ([] for an empty slot)")
        }
        let ui2C152Slot = try ui2C152Overlay(ui2C152Parts)
        return declareCase(
            MakeReadyUI.CameraPreview(feed: ui2C152Feed, corners: ui2C152Corners, overlay: { ui2C152Slot }),
            // C-152 §2: width-driven; the screen gives it the full 440 pt device width (Figma
            // node 3567:34789, 440×781), edge to edge.
            PreviewFrame(width: 440, marginEdges: .vertical)
        )
    case "component.ui2.C-153":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-153: missing state.component")
        }
        // C-153 §4 (R-07): every value is required, so a nil is a fixture bug; both closures are the
        // view's no-op defaults. `playing` is C-135's shared Bool field, reused.
        guard let ui2C153Playing = c.playing, let ui2C153Playhead = c.playheadMs,
              let ui2C153Duration = c.durationMs, let ui2C153Sources = c.filmstrip,
              let ui2C153Rows = c.tracks else {
            throw ViewRegistryError.unknownView("component.ui2.C-153: props.playing, playheadMs, durationMs, filmstrip and tracks are required")
        }
        let ui2C153Frames = try ui2C153Filmstrip(ui2C153Sources)
        return declareCase(
            MakeReadyUI.VideoEditorTimeline(
                playing: ui2C153Playing,
                playheadMs: ui2C153Playhead,
                durationMs: ui2C153Duration,
                filmstrip: ui2C153Frames,
                tracks: {
                    // C-153 §3: plain 44 pt bars, the full content width — C-154 owns the real look.
                    ForEach(0..<ui2C153Rows, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: MakeReadyUI.Token.Radius.card, style: .continuous)
                            .fill(MakeReadyUI.Token.white10)
                            .frame(height: 44)
                    }
                }
            ),
            // C-153 §2: width-driven, design width 440, edge to edge.
            PreviewFrame(width: 440, marginEdges: .vertical)
        )
    case "component.ui2.C-154":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-154: missing state.component")
        }
        // C-154 §4 (R-07): `kind` and `bars` are required; a nil `selectedID` selects none. The
        // closures are the view's no-op defaults.
        let ui2C154Kind: MakeReadyUI.VideoEditorLayerTrack.Kind
        switch c.kind {
        case "text": ui2C154Kind = .text
        case "captions": ui2C154Kind = .captions
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-154: props.kind (text | captions) is required")
        }
        guard let ui2C154Bars = c.bars else {
            throw ViewRegistryError.unknownView("component.ui2.C-154: props.bars is required")
        }
        let ui2C154Track = MakeReadyUI.VideoEditorLayerTrack(
            kind: ui2C154Kind,
            bars: ui2C154Bars.map { .init(id: $0.id, text: $0.text, startMs: $0.startMs, endMs: $0.endMs) },
            selectedID: c.selectedID
        )
        // C-154 §3: a 360 pt (9 s) track centred on the 440 design width.
        guard let ui2C154Off = c.__scrolledOff else {
            return declareCase(ui2C154Track, PreviewFrame(width: 360, marginEdges: .vertical))
        }
        // C-154 §3 `text-pinned`: off the leading edge of a component-wide scroll view, as C-153 lays it.
        return declareCase(
            ScrollView(.vertical) {
                ui2C154Track
                    .frame(width: 360)
                    .padding(.leading, -CGFloat(ui2C154Off))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            .frame(height: 44),
            PreviewFrame(width: 440, marginEdges: .vertical)
        )
    case "component.ui2.C-155":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-155: missing state.component")
        }
        // C-155 §4 (R-07): `transcribing` is required; both closures are the view's no-op defaults.
        guard let ui2C155Transcribing = c.transcribing else {
            throw ViewRegistryError.unknownView("component.ui2.C-155: props.transcribing is required")
        }
        return declareCase(
            MakeReadyUI.VideoEditorToolbar(transcribing: ui2C155Transcribing),
            // C-155 §3: the 440 design width, edge to edge.
            PreviewFrame(width: 440, marginEdges: .vertical)
        )
    case "component.ui2.C-156":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-156: missing state.component")
        }
        // C-156 §4 (R-07): every value is required; the three closures are the view's no-op defaults.
        guard let ui2C156Text = c.text, let ui2C156Start = c.startMs,
              let ui2C156End = c.endMs, let ui2C156CanSplit = c.canSplit else {
            throw ViewRegistryError.unknownView("component.ui2.C-156: props.text, startMs, endMs and canSplit are required")
        }
        return declareCase(
            MakeReadyUI.VideoEditorLayerToolbar(
                text: ui2C156Text,
                startMs: ui2C156Start,
                endMs: ui2C156End,
                canSplit: ui2C156CanSplit
            ),
            // C-156 §3: the 440 design width, edge to edge.
            PreviewFrame(width: 440, marginEdges: .vertical)
        )
    default:
        return nil
    }
}

/// Part 13 of `buildCaptureView` — nil when `fixture.view` is not one of its cases.
@MainActor @inline(never)
private func buildCaptureViewPart13(_ fixture: CaptureFixture, authManager: AuthManager) throws -> AnyView? {
    switch fixture.view {
    case "component.ui2.C-157":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-157: missing state.component")
        }
        // C-157 §4 (R-07): `canUndo` is required; the three closures are the view's no-op defaults.
        guard let ui2C157CanUndo = c.canUndo else {
            throw ViewRegistryError.unknownView("component.ui2.C-157: props.canUndo is required")
        }
        return declareCase(
            MakeReadyUI.VideoEditorTopBar(canUndo: ui2C157CanUndo),
            // C-157 §3: the 440 design width, edge to edge.
            PreviewFrame(width: 440, marginEdges: .vertical)
        )
    case "component.ui2.C-158":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-158: missing state.component")
        }
        // C-158 §4: no props. `frameAspect` is the harness's frame (§3), required.
        let ui2C158Size: CGSize
        switch c.frameAspect {
        case "9:16": ui2C158Size = CGSize(width: 247.5, height: 440)
        case "16:9": ui2C158Size = CGSize(width: 440, height: 247.5)
        default: throw ViewRegistryError.unknownView("component.ui2.C-158: frameAspect must be 9:16 or 16:9")
        }
        return declareCase(
            MakeReadyUI.UnsafeBandOverlay(),
            PreviewFrame(width: ui2C158Size.width, height: ui2C158Size.height, marginEdges: .vertical)
        )
    case "component.ui2.C-159":
        // C-159: no look props — the check hugs its own 32 × 32.
        return declareCase(
            MakeReadyUI.DoneCheck(),
            PreviewFrame(alignment: .leading, intrinsic: true)
        )
    case "component.ui2.C-160":
        // C-160 §4: no props — nothing to decode. §1 deviation 2: container-driven width, 408
        // is the designed width, so the call site fixes it.
        return declareCase(MakeReadyUI.AIProcessing(), PreviewFrame(width: 408))
    case "component.ui2.C-161":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-161: missing state.component")
        }
        // C-161 §4: `text`, `placeholder`, `mode` and `deletable` are required (no default), so a
        // nil is a fixture bug, not a value to guess. The nine callbacks keep their no-op defaults.
        guard let text = c.text, let placeholder = c.placeholder else {
            throw ViewRegistryError.unknownView("component.ui2.C-161: missing props.text or props.placeholder")
        }
        guard let modeRaw = c.mode, let mode = MakeReadyUI.AnswerRow.Mode(rawValue: modeRaw) else {
            throw ViewRegistryError.unknownView(
                "component.ui2.C-161: props.mode must be resting|editing|dragging|dropSlot|swiped|locked")
        }
        guard let deletable = c.deletable else {
            throw ViewRegistryError.unknownView("component.ui2.C-161: missing props.deletable")
        }
        // §2: width-driven; 408 in the set = 440 − 2 × space-page-margin.
        return declareCase(
            MakeReadyUI.AnswerRow(text: text, placeholder: placeholder, mode: mode, deletable: deletable),
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-162":
        // C-162 §4: no look props — `onEdit` keeps its no-op default. §2: width-driven; 408 is
        // the designed width (440 − 2 × space-page-margin), so the call site fixes it.
        return declareCase(MakeReadyUI.PollZeroState(), PreviewFrame(width: 408))
    case "component.ui2.C-163":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-163: missing state.component")
        }
        // C-163 §4 (R-07): `question`, `choice` and `answers` are required (no default), so a
        // nil is a fixture bug. `description` is a required-but-nullable parameter, so a
        // missing key is nil. `onEdit` keeps its no-op default.
        guard let question = c.question, let answers = c.answers else {
            throw ViewRegistryError.unknownView("component.ui2.C-163: missing props.question or props.answers")
        }
        guard let choiceRaw = c.choice, let choice = MakeReadyUI.PollActivityView.Choice(rawValue: choiceRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-163: props.choice must be one|several")
        }
        // §2: width-driven; "Designed width is 408" (440 − 2 × space-page-margin).
        return declareCase(
            MakeReadyUI.PollActivityView(
                question: question, description: c.description, choice: choice, answers: answers),
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-164":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-164: missing state.component")
        }
        // C-164 §4 (R-07): `title`, `helper` and `on` are required, so a nil is a fixture bug;
        // `enabled` defaults to true (§4); `onChange` is the view's no-op default.
        guard let title = c.title, let helper = c.helper, let on = c.on else {
            throw ViewRegistryError.unknownView("component.ui2.C-164: missing props.title, props.helper or props.on")
        }
        // §2: width-driven; the frozen symbol 3547:31611 is 440 wide.
        return declareCase(
            MakeReadyUI.ToggleField(title: title, helper: helper, on: on, enabled: c.enabled ?? true),
            PreviewFrame(width: 440)
        )
    case "component.ui2.C-165":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-165: missing state.component")
        }
        // C-165 §4 (R-07): `title` and `message` are both required (no default), so a nil is a
        // fixture bug, not a value to guess. No callbacks.
        guard let title = c.title, let message = c.message else {
            throw ViewRegistryError.unknownView("component.ui2.C-165: missing props.title or props.message")
        }
        // §2: width-driven; designed at 408 (440 − 2 × space-page-margin).
        return declareCase(
            MakeReadyUI.InlineNotice(title: title, message: message),
            PreviewFrame(width: 408)
        )
    case "screen.2.0.video-editor":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenVideoEditor(fixture)
    case "screen.2.0.video-naming":
        return try buildScreenVideoNaming(fixture)
    case "screen.2.0.poll-activity":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.poll-activity: missing state.component")
        }
        // §3 states by State alone: empty question + no answers = `zero`. A missing field takes
        // the `zero` sample. The canvas is the harness's (CaptureRunner's `screen.*` branch).
        return AnyView(MakeReadyUI.PollActivityScreen(
            state: .init(
                question: c.question ?? "",
                description: c.description ?? "",
                choice: c.choice ?? "one",
                answers: c.answers ?? [],
                // §2 Page ground and style: all three default nil = today's look. `style` reads
                // the widened `style` field's object shape (ink, accent, font).
                ground: c.ground,
                style: c.style?.flowTheme.flatMap { theme in
                    guard let ink = theme.ink, let accent = theme.accent, let font = theme.font else { return nil }
                    return MakeReadyUI.ActivityPageStyle(ink: ink, accent: accent, font: font)
                },
                selectedIndex: c.selectedIndex
            )
        ))
    case "screen.2.0.poll-editor":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.poll-editor: missing state.component")
        }
        // §3 states by State alone; a missing field takes the `empty` sample (a new poll). The
        // canvas is the harness's (CaptureRunner's `screen.*` branch).
        return AnyView(MakeReadyUI.PollEditorScreen(
            state: .init(
                question: c.question ?? "",
                description: c.description ?? "",
                answers: c.answers ?? ["", ""],
                choice: c.choice ?? "one",
                required: c.required ?? true,
                showResults: c.showResults ?? true,
                editingIndex: c.editingIndex ?? -1,
                swipedIndex: c.swipedIndex ?? -1,
                draggingIndex: c.draggingIndex ?? -1,
                responseCount: c.responseCount ?? 0
            )
        ))
    case "component.ui2.C-166":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-166: missing state.component")
        }
        // C-166 §4 (R-07): `title` is required (no default), so a nil is a fixture bug.
        // `description` is a required-but-nullable parameter, so a missing key is nil.
        // `onEdit` keeps its no-op default.
        guard let title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-166: missing props.title")
        }
        // §2: width-driven; "Designed width is 408" (440 − 2 × space-page-margin).
        // write-activity §9: `ground` and `style` default nil = today's look. `style` reads the
        // widened `style` field's object shape (ink, accent, font).
        return declareCase(
            MakeReadyUI.WriteActivityView(
                title: title,
                description: c.description,
                ground: c.ground,
                style: c.style?.flowTheme.flatMap { theme in
                    guard let ink = theme.ink, let accent = theme.accent, let font = theme.font else { return nil }
                    return MakeReadyUI.ActivityPageStyle(ink: ink, accent: accent, font: font)
                }
            ),
            PreviewFrame(width: 408)
        )
    case "screen.2.0.write-editor":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.write-editor: missing state.component")
        }
        // §3 states by State alone; a missing field takes the `empty` sample (a new write), and a
        // missing saved value is the form's own (no unsaved change). The canvas is the harness's
        // (CaptureRunner's `screen.*` branch).
        let title = c.title ?? ""
        let description = c.description ?? ""
        let required = c.required ?? true
        return AnyView(MakeReadyUI.WriteEditorScreen(
            state: .init(
                title: title,
                description: description,
                required: required,
                responseCount: c.responseCount ?? 0,
                focused: c.focused ?? false,
                savedTitle: c.savedTitle ?? title,
                savedDescription: c.savedDescription ?? description,
                savedRequired: c.savedRequired ?? required
            )
        ))
    case "screen.2.0.write-activity":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.write-activity: missing state.component")
        }
        // §3 states by State alone: an empty title = `zero`, an empty description =
        // `filled-no-description`. A missing field takes the `zero` sample. The canvas is the
        // harness's (CaptureRunner's `screen.*` branch).
        return AnyView(MakeReadyUI.WriteActivityScreen(
            state: .init(
                title: c.title ?? "",
                description: c.description ?? "",
                // §9 Lesson theme: both default nil = today's look. `style` reads the widened
                // `style` field's object shape (ink, accent, font).
                ground: c.ground,
                style: c.style?.flowTheme.flatMap { theme in
                    guard let ink = theme.ink, let accent = theme.accent, let font = theme.font else { return nil }
                    return MakeReadyUI.ActivityPageStyle(ink: ink, accent: accent, font: font)
                }
            )
        ))
    case "screen.2.0.youtube-activity":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.youtube-activity: missing state.component")
        }
        // §3 states by State alone: an empty title = `zero`, an empty duration =
        // `filled-no-duration`, an empty coverURL = `filled-cover-unresolved`. A missing field
        // takes the `zero` sample. The fixture names the cover by URL and the harness resolves the
        // bytes into the preview module's cache (the enrollment-home seam) — the view performs no
        // I/O. The canvas is the harness's (CaptureRunner's `screen.*` branch).
        let ui2YoutubeCoverURL = c.coverURL ?? ""
        if let url = URL(string: ui2YoutubeCoverURL), url.scheme != nil,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
        }
        return AnyView(MakeReadyUI.YoutubeActivityScreen(
            state: .init(
                title: c.title ?? "",
                channel: c.channel ?? "",
                duration: c.duration?.stringValue ?? "",
                coverURL: ui2YoutubeCoverURL,
                // §9: the page ground, a hex; absent = `color-background-alt`.
                ground: c.ground
            )
        ))
    case "screen.2.0.youtube-editor":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("screen.2.0.youtube-editor: missing state.component")
        }
        // §3 states by State alone: `status` is empty | checking | unusable | found; a missing
        // field takes the `empty` sample. The fixture names the cover by URL and the harness
        // resolves the bytes into the preview module's cache (the youtube-activity seam) — the
        // view performs no I/O. The canvas is the harness's (CaptureRunner's `screen.*` branch).
        let ui2YoutubeEditorCoverURL = c.coverURL ?? ""
        if let url = URL(string: ui2YoutubeEditorCoverURL), url.scheme != nil,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
        }
        guard let ui2YoutubeEditorStatus = MakeReadyUI.YoutubeEditorScreen.Status(rawValue: c.status ?? "empty") else {
            throw ViewRegistryError.unknownView("screen.2.0.youtube-editor: props.status must be empty|checking|unusable|found")
        }
        return AnyView(MakeReadyUI.YoutubeEditorScreen(
            state: .init(
                status: ui2YoutubeEditorStatus,
                link: c.link ?? "",
                title: c.title ?? "",
                channel: c.channel ?? "",
                duration: c.duration?.stringValue ?? "",
                coverURL: ui2YoutubeEditorCoverURL
            )
        ))
    case "component.ui2.C-168":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-168: missing state.component")
        }
        // C-168 §4 `image: Image?` — the fixture names the cover by URL and this case resolves
        // it, playing the caller (R-04 / R-19; the C-087 precedent). Absent is `nil`, the
        // `unresolved` state. A URL that is present but unreadable is a fixture bug.
        var ui2C168Image: Image?
        if let raw = c.image {
            guard let url = URL(string: raw), let data = try? Data(contentsOf: url),
                  let uiImage = UIImage(data: data) else {
                throw ViewRegistryError.unknownView("component.ui2.C-168: props.image \"\(raw)\" is not a readable image URL")
            }
            ui2C168Image = Image(uiImage: uiImage)
        }
        // §4 `duration: String? = nil` — the shared `duration` field's string branch; absent is
        // the contract's default (no badge).
        return declareCase(
            MakeReadyUI.VideoCover(image: ui2C168Image, duration: c.duration?.stringValue),
            // §2: width-driven; designed at 408 (440 − 2 × space-page-margin).
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-170":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-170: missing state.component")
        }
        // C-170 §4 (R-07): `label` and `glyph` are required, so a nil is a fixture bug; `glyph`
        // must name a library glyph. `onTap` is the view's no-op default.
        guard let ui2C170Label = c.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-170: props.label is required")
        }
        guard let ui2C170GlyphRaw = c.glyph else {
            throw ViewRegistryError.unknownView("component.ui2.C-170: props.glyph is required")
        }
        guard let ui2C170Glyph = MakeReadyUI.GlyphName(rawValue: ui2C170GlyphRaw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-170: props.glyph '\(ui2C170GlyphRaw)' is not a library glyph")
        }
        return declareCase(
            MakeReadyUI.DestructiveOutlineButton(label: ui2C170Label, glyph: ui2C170Glyph),
            // §2: fills the width it is given — 408 on youtube-editor (440 − 2 × page margin).
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-167":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-167: missing state.component")
        }
        // C-167 §4 (R-07): `title` and `channel` are required, so a nil is a fixture bug.
        // `cover` and `duration` are required-but-nullable: a missing key is nil (the
        // `cover-unresolved` / `no-duration` states). `onEdit` keeps its no-op default.
        guard let ui2C167Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-167: props.title is required")
        }
        guard let ui2C167Channel = c.channel else {
            throw ViewRegistryError.unknownView("component.ui2.C-167: props.channel is required")
        }
        // §4 `cover: Image?` — the fixture names the cover by URL and this case resolves it,
        // playing the caller (R-04 / R-19; the C-168 precedent). A URL that is present but
        // unreadable is a fixture bug.
        var ui2C167Cover: Image?
        if let raw = c.cover {
            guard let url = URL(string: raw), let data = try? Data(contentsOf: url),
                  let uiImage = UIImage(data: data) else {
                throw ViewRegistryError.unknownView("component.ui2.C-167: props.cover \"\(raw)\" is not a readable image URL")
            }
            ui2C167Cover = Image(uiImage: uiImage)
        }
        return declareCase(
            MakeReadyUI.YouTubeActivityView(
                cover: ui2C167Cover,
                title: ui2C167Title,
                channel: ui2C167Channel,
                // §4 `duration: String?` — the shared `duration` field's string branch.
                duration: c.duration?.stringValue
            ),
            // §2: width-driven; "Designed width is 408" (440 − 2 × space-page-margin).
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-169":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-169: missing state.component")
        }
        // C-169 §4 (R-07): `title` and `channel` are required, so a nil is a fixture bug.
        // `cover` and `duration` are required-but-nullable: a missing key is nil (the
        // `cover-unresolved` / `no-duration` states).
        guard let ui2C169Title = c.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-169: props.title is required")
        }
        guard let ui2C169Channel = c.channel else {
            throw ViewRegistryError.unknownView("component.ui2.C-169: props.channel is required")
        }
        // §4 `cover: Image?` — the fixture names the cover by URL and this case resolves it,
        // playing the caller (R-04 / R-19; the C-167 precedent). A URL that is present but
        // unreadable is a fixture bug.
        var ui2C169Cover: Image?
        if let raw = c.cover {
            guard let url = URL(string: raw), let data = try? Data(contentsOf: url),
                  let uiImage = UIImage(data: data) else {
                throw ViewRegistryError.unknownView("component.ui2.C-169: props.cover \"\(raw)\" is not a readable image URL")
            }
            ui2C169Cover = Image(uiImage: uiImage)
        }
        return declareCase(
            MakeReadyUI.VideoPreviewCard(
                cover: ui2C169Cover,
                title: ui2C169Title,
                channel: ui2C169Channel,
                // §4 `duration: String?` — the shared `duration` field's string branch.
                duration: c.duration?.stringValue
            ),
            // §2: width-driven; "Designed width is 408" (440 − 2 × space-page-margin).
            PreviewFrame(width: 408)
        )
    case "component.ui2.C-171":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-171: missing state.component")
        }
        // C-171 §4 (R-07): `title` and `detail` are required, so a nil is a fixture bug.
        // `coverImageURL` is required-but-nullable: a missing key is nil (the `placeholder`
        // and `no-program` states).
        guard let ui2C171Title = c.title, let ui2C171Detail = c.detail else {
            throw ViewRegistryError.unknownView("component.ui2.C-171: props.title and props.detail are required")
        }
        let ui2C171Cover = c.coverImageURL.flatMap(URL.init(string:))
        // Seed the cover synchronously so the snapshot's single layout pass can render it —
        // same mechanism and reason as the C-038 case.
        if let coverURL = ui2C171Cover, coverURL.scheme?.hasPrefix("http") == true,
           let data = try? Data(contentsOf: coverURL), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: coverURL)
        }
        return declareCase(
            MakeReadyUI.CalendarLessonCard(
                title: ui2C171Title,
                detail: ui2C171Detail,
                coverImageURL: ui2C171Cover
            ),
            // §2: width-driven; the day page's content width, 408 (440 − 2 × space-page-margin).
            PreviewFrame(width: 408)
        )
    case "screen.2.0.activity-sort":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenActivitySort(fixture)
    case "screen.2.0.lesson-preview":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenLessonPreview(fixture)
    case "screen.2.0.edit-lesson":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenEditLesson(fixture)
    default:
        return nil
    }
}

/// Part 14 of `buildCaptureView` — nil when `fixture.view` is not one of its cases.
@MainActor @inline(never)
private func buildCaptureViewPart14(_ fixture: CaptureFixture, authManager: AuthManager) throws -> AnyView? {
    switch fixture.view {
    case "component.ui2.C-173":
        guard let c = fixture.state?.component else {
            throw ViewRegistryError.unknownView("component.ui2.C-173: missing state.component")
        }
        // C-173 §4 (R-07): `theme`, `eyebrow`, `title`, `subtitle`, `background` and `mode` are
        // required — a nil or an unknown value is a fixture bug, not a value to guess. The three
        // styles default to an empty `TextStyle` (§4); `onTapText` is the view's no-op default.
        // cover-designs D1, D21, D22: any design id — one outside the 34-design catalogue draws as
        // `middle`; a retired `top` / `bottom` preview reads as `numeral` / `band`, exactly as the
        // app decodes a stored cover.
        let ui2C173Legacy: [String: MakeReadyUI.CoverTheme] = ["top": .numeral, "bottom": .band]
        guard let ui2C173Theme = c.theme.map({ ui2C173Legacy[$0] ?? MakeReadyUI.CoverTheme(rawValue: $0) }) else {
            throw ViewRegistryError.unknownView("component.ui2.C-173: props.theme is required (a CoverTheme id)")
        }
        guard let ui2C173Eyebrow = c.eyebrow, let ui2C173Title = c.title, let ui2C173Subtitle = c.subtitle else {
            throw ViewRegistryError.unknownView("component.ui2.C-173: props.eyebrow, title and subtitle are required (\"\" for an empty text)")
        }
        guard let ui2C173Ground = c.background else {
            throw ViewRegistryError.unknownView("component.ui2.C-173: props.background is required ({color, gradient?, image?, wash?})")
        }
        let ui2C173Mode: MakeReadyUI.CoverPage.Mode
        switch c.mode {
        case "player": ui2C173Mode = .player
        case "editor": ui2C173Mode = .editor
        case "thumbnail": ui2C173Mode = .thumbnail
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-173: props.mode must be player|editor|thumbnail")
        }
        // §4 `editingSlot` defaults to nil (nothing being edited); `onChangeText` is the view's
        // no-op default.
        let ui2C173EditingSlot: MakeReadyUI.CoverPage.Slot?
        switch c.editingSlot {
        case nil: ui2C173EditingSlot = nil
        case "eyebrow": ui2C173EditingSlot = .eyebrow
        case "title": ui2C173EditingSlot = .title
        case "subtitle": ui2C173EditingSlot = .subtitle
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-173: props.editingSlot must be eyebrow|title|subtitle")
        }
        return declareCase(
            MakeReadyUI.CoverPage(state: MakeReadyUI.CoverPage.State(
                theme: ui2C173Theme,
                eyebrow: ui2C173Eyebrow,
                // §4 (cover-designs D7, D20c): absent = shown, no day, not the day format.
                eyebrowVisible: c.eyebrowVisible ?? true,
                day: c.day?.intValue,
                eyebrowIsDay: c.eyebrowIsDay ?? false,
                title: ui2C173Title,
                subtitle: ui2C173Subtitle,
                subtitleVisible: c.subtitleVisible ?? true,
                eyebrowStyle: ui2C173TextStyle(c.eyebrowStyle),
                titleStyle: ui2C173TextStyle(c.titleStyle),
                subtitleStyle: ui2C173TextStyle(c.subtitleStyle),
                background: try ui2C173Background(ui2C173Ground),
                // §4 `lineArt` (line-art-editing D14): absent = the design's default drawing (none
                // outside the nineteen designs that have one), its `lineArtMore` after it
                // (lesson-theme-picker D33); [] = none.
                lineArt: try c.lineArt.map(ui2C173LineArt) ?? ui2C173DefaultLineArt(ui2C173Theme),
                mode: ui2C173Mode,
                editingSlot: ui2C173EditingSlot
            )),
            // §2: the page is the viewport — 440 × 956, the device, so no page margin (the C-091
            // precedent); the ground is the cover's own. A `thumbnail` fixture carries the smaller
            // frame it is drawn at in the harness keys `__frameWidth` / `__frameHeight`.
            PreviewFrame(width: CGFloat(c.__frameWidth ?? 440), height: CGFloat(c.__frameHeight ?? 956), margin: 0)
        )
    case "screen.2.0.cover-editor":
        // Out of line for the same stack-frame reason as C-083.
        return try buildScreenCoverEditor(fixture)
    case "component.ui2.C-174":
        // Out of line for the same stack-frame reason as C-083.
        return try buildUI2C174(fixture)
    case "component.ui2.C-175":
        // C-175 is a data type; §3's swatch grid is harness-only (nothing ships it).
        return try buildComponentC175(fixture)
    case "component.ui2.C-176":
        // Out of line for the same stack-frame reason as C-175.
        return try buildComponentC176(fixture)
    case "component.ui2.C-177":
        // Out of line for the same stack-frame reason as C-175.
        return try buildComponentC177(fixture)
    case "component.ui2.C-179":
        // Out of line for the same stack-frame reason as C-175.
        return try buildComponentC179(fixture)
    case "component.ui2.C-180":
        // Out of line for the same stack-frame reason as C-175.
        return try buildComponentC180(fixture)
    case "screen.2.0.lesson-theme-sheet":
        // Out of line for the same stack-frame reason as C-175.
        return try buildScreenLessonThemeSheet(fixture)
    default:
        return nil
    }
}

/// `screen.2.0.lesson-theme-sheet` — the Lesson theme sheet screen preview. See the case in
/// `buildCaptureViewPart14`.
@MainActor @inline(never)
private func buildScreenLessonThemeSheet(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.lesson-theme-sheet: missing state.component")
    }
    typealias Screen = MakeReadyUI.LessonThemeSheetScreen<AnyView>
    // A missing field takes this build's `At rest` sample (the preview linked to the frozen frame
    // 4953:13415), single-sourced on the screen's State. `State.rows` travels as three parallel
    // arrays — props are JSON-native, and `rows` is already another view's key.
    let sample = Screen.State.atRest
    let ids = c.rowIDs ?? sample.rows.map(\.id)
    let titles = c.rowTitles ?? sample.rows.map(\.title)
    let subtitles = c.rowSubtitles ?? sample.rows.map(\.subtitle)
    guard ids.count == titles.count, ids.count == subtitles.count else {
        throw ViewRegistryError.unknownView(
            "screen.2.0.lesson-theme-sheet: props.rowIDs, rowTitles and rowSubtitles are parallel arrays"
        )
    }
    // §3 state 5 (Row swiped) is ephemeral view state, so the harness poses it.
    let posed: Screen.Pose?
    switch (c.swipedRowID, c.swipedKind) {
    case let (rowID?, kind?): posed = .init(rowID: rowID, kind: kind)
    case (nil, nil): posed = nil
    default:
        throw ViewRegistryError.unknownView(
            "screen.2.0.lesson-theme-sheet: props.swipedRowID and props.swipedKind go together"
        )
    }
    // §3 state 6 (Menu open, F10 / D48): a C-036 FilterMenuOverlay passed through the `menu`
    // slot. `menu` names the dimension; the options are D25's closed lists (Tags has none of its
    // own in the spec, so it is not offered here).
    let menuOptions: [String]?
    switch c.menu {
    case nil: menuOptions = nil
    case "group": menuOptions = ["Church year", "Topics", "Scripture", "People", "Moods & places"]
    case "look": menuOptions = ["Light", "Dark", "Photo", "Bright"]
    default:
        throw ViewRegistryError.unknownView("screen.2.0.lesson-theme-sheet: props.menu must be group|look")
    }
    let screen = Screen(
        state: .init(
            query: c.query ?? sample.query,
            groupLabel: c.groupLabel,
            lookLabel: c.lookLabel,
            tagsLabel: c.tagsLabel,
            rows: ids.indices.map { .init(id: ids[$0], title: titles[$0], subtitle: subtitles[$0]) },
            markedID: c.markedID ?? sample.markedID,
            scrollTo: c.scrollTo,
            loadFailed: c.loadFailed ?? sample.loadFailed,
            emptyMessage: c.emptyMessage
        ),
        posed: posed,
        menu: {
            if let menuOptions {
                MakeReadyUI.FilterMenuOverlay(
                    options: menuOptions.map { MakeReadyUI.FilterMenuOverlay.Option(id: $0, label: $0) },
                    selectionMode: .single,
                    selectedIDs: []
                )
                .MakeReadyUI::filterMenuPresentation(isPresented: true)
            }
        },
        // §3 Captures: "`page` draws a plain coloured page".
        page: { _, _ in AnyView(MakeReadyUI.Token.layoutBackground) }
    )
    // The screen fills the container it is given, safe areas included (§2): the sheet's top is 70
    // below the DEVICE's top, as the frames draw it. CaptureRunner's `screen.*` canvas insets its
    // content by the top safe area and proposes no height, so this case hands the screen the
    // device's own frame and takes that inset back.
    // `FixtureDeviceMetrics`, never `CaptureDevice`: this file also compiles into the MakeReadyCapture
    // app, which doesn't link SnapshotTesting.
    let device = FixtureDeviceMetrics(fixture.devices.first)
    let size = device.size ?? CGSize(width: 440, height: 956)
    return AnyView(
        screen
            .frame(width: size.width, height: size.height)
            .padding(.top, -device.safeArea.top)
    )
}

/// `component.ui2.C-180` — C-180 LineArtPickerSheet. See the case in `buildCaptureViewPart14`.
@MainActor @inline(never)
private func buildComponentC180(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-180: missing state.component")
    }
    // C-180 §4 (R-07): `phase`, `search`, `tags` and `items` are required — a nil is a fixture
    // bug, not a value to guess. `activeTag` and `markedID` are required but nil-able (absent =
    // none). `visible` defaults true (§4); the seven callbacks take the view's no-op defaults.
    let phases: [String: MakeReadyUI.LineArtPickerSheet.Phase] = [
        "loading": .loading, "ready": .ready, "noMatch": .noMatch, "failed": .failed,
    ]
    guard let phase = c.phase.flatMap({ phases[$0] }) else {
        throw ViewRegistryError.unknownView("component.ui2.C-180: props.phase must be loading|ready|noMatch|failed")
    }
    guard let search = c.search, let tags = c.tags, let rows = c.items else {
        throw ViewRegistryError.unknownView("component.ui2.C-180: props.search, tags and items are required")
    }
    // Every `Item` field is required; a stroke's `tone`, `opacity`, `dash` and `fill` are optional
    // by C-179's contract.
    let items: [MakeReadyUI.LineArtPickerSheet.Item] = try rows.map { row in
        guard let id = row.id, let name = row.name, let w = row.w, let h = row.h, let strokes = row.strokes,
              let color = row.color, let ground = row.ground else {
            throw ViewRegistryError.unknownView(
                "component.ui2.C-180: every item needs id, name, w, h, strokes, color and ground")
        }
        return MakeReadyUI.LineArtPickerSheet.Item(
            id: id, name: name, w: w, h: h,
            strokes: try strokes.map { stroke in
                guard let d = stroke.d else {
                    throw ViewRegistryError.unknownView("component.ui2.C-180: every stroke needs d")
                }
                return MakeReadyUI.LineArtLayer.Stroke(
                    d: d, tone: stroke.tone, opacity: stroke.opacity, dash: stroke.dash, fill: stroke.fill)
            },
            color: color, ground: ground
        )
    }
    return declareCase(
        MakeReadyUI.LineArtPickerSheet(
            phase: phase,
            search: search,
            tags: tags,
            activeTag: c.activeTag,
            items: items,
            markedID: c.markedID,
            visible: c.visible ?? true
        )
        // §2: the layer fills the container, safe areas included; the capture frame has none, so
        // the device's bottom inset (34) is supplied here, as the C-174 case does.
        .safeAreaPadding(.bottom, 34),
        // §3 Preview ground: the sheet over a `color-layout-background` page (the PreviewFrame's
        // own ground), full screen — 440 × 956 with no margin.
        PreviewFrame(width: 440, height: 956, margin: 0)
    )
}

/// C-173 §4 `lineArt` — a design's default drawing, then its second drawing (`lineArtMore`,
/// lesson-theme-picker D33); none for a design without a default drawing.
@MainActor
private func ui2C173DefaultLineArt(_ theme: MakeReadyUI.CoverTheme) -> [MakeReadyUI.LineArtLayer.Item] {
    let design = MakeReadyUI.CoverDesign.of(theme)
    guard let first = design.lineArt else { return [] }
    return [first.item] + design.lineArtMore.map(\.item)
}

/// C-173 §4 `lineArt` — the fixture's rows as `LineArtLayer.Item`s (the type is C-179's). Every
/// `Item` field is required; a stroke's `tone`, `opacity`, `dash` and `fill` are optional by contract.
@MainActor
private func ui2C173LineArt(_ rows: [CaptureListItem]) throws -> [MakeReadyUI.LineArtLayer.Item] {
    try rows.map { row in
        guard let id = row.id, let name = row.name, let w = row.w, let h = row.h, let strokes = row.strokes,
              let color = row.color, let tones = row.tones, let x = row.center?.x, let y = row.center?.y,
              let width = row.width, let rotation = row.rotation else {
            throw ViewRegistryError.unknownView(
                "component.ui2.C-173: every lineArt item needs id, name, w, h, strokes, color, tones, center {x, y}, width and rotation")
        }
        return MakeReadyUI.LineArtLayer.Item(
            id: id, name: name, w: w, h: h,
            strokes: try strokes.map { stroke in
                guard let d = stroke.d else {
                    throw ViewRegistryError.unknownView("component.ui2.C-173: every lineArt stroke needs d")
                }
                return MakeReadyUI.LineArtLayer.Stroke(
                    d: d, tone: stroke.tone, opacity: stroke.opacity, dash: stroke.dash, fill: stroke.fill)
            },
            color: color, tones: tones, center: CGPoint(x: x, y: y), width: CGFloat(width), rotation: rotation
        )
    }
}

/// `component.ui2.C-179` — C-179 LineArtLayer. See the case in `buildCaptureViewPart14`.
@MainActor @inline(never)
private func buildComponentC179(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-179: missing state.component")
    }
    // C-179 §4 (R-07): `items` is required, and so is every `Item` field — a nil is a fixture bug,
    // not a value to guess. A stroke's `tone`, `opacity`, `dash` and `fill` are optional by contract.
    guard let rows = c.items else {
        throw ViewRegistryError.unknownView("component.ui2.C-179: props.items is required ([] draws nothing)")
    }
    let items: [MakeReadyUI.LineArtLayer.Item] = try rows.map { row in
        guard let id = row.id, let name = row.name, let w = row.w, let h = row.h, let strokes = row.strokes,
              let color = row.color, let tones = row.tones, let x = row.center?.x, let y = row.center?.y,
              let width = row.width, let rotation = row.rotation else {
            throw ViewRegistryError.unknownView(
                "component.ui2.C-179: every item needs id, name, w, h, strokes, color, tones, center {x, y}, width and rotation")
        }
        return MakeReadyUI.LineArtLayer.Item(
            id: id, name: name, w: w, h: h,
            strokes: try strokes.map { stroke in
                guard let d = stroke.d else {
                    throw ViewRegistryError.unknownView("component.ui2.C-179: every stroke needs d")
                }
                return MakeReadyUI.LineArtLayer.Stroke(
                    d: d, tone: stroke.tone, opacity: stroke.opacity, dash: stroke.dash, fill: stroke.fill)
            },
            color: color, tones: tones, center: CGPoint(x: x, y: y), width: CGFloat(width), rotation: rotation
        )
    }
    // §3 Preview ground: a 440 × 956 wu page at the device width, filled with
    // `color-layout-background` (the PreviewFrame's own ground), the layer its only content.
    return declareCase(
        MakeReadyUI.LineArtLayer(items: items),
        PreviewFrame(width: 440, height: 956, margin: 0)
    )
}

/// `component.ui2.C-174` — C-174 ThemeSheet. See the case in `buildCaptureViewPart14`.
@MainActor @inline(never)
private func buildUI2C174(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-174: missing state.component")
    }
    // C-174 §4 (R-07): `title`, `items` and the `card` slot are required; `markedID` is
    // required but nil-able (nil = no ring). `selectEnabled` defaults true; `visible` and the
    // four callbacks take the view's defaults (presented, no-ops).
    guard let ui2C174Title = c.title, let ui2C174Rows = c.items, let ui2C174Card = c.card else {
        throw ViewRegistryError.unknownView("component.ui2.C-174: props.title, items and card are required")
    }
    let ui2C174Items: [MakeReadyUI.ThemeSheet<AnyView>.Item] = try ui2C174Rows.map { row in
        guard let id = row.id, let title = row.title else {
            throw ViewRegistryError.unknownView("component.ui2.C-174: every item needs an id and a title")
        }
        return .init(id: id, title: title)
    }
    // §3 "Text activity themes" / "Bible activity themes": the cards are the app's own theme cards.
    if let kind = ui2C174Card.kind {
        let ui2C174Cards = try ui2C174ThemeCards(kind: kind, card: ui2C174Card, ids: ui2C174Items.map(\.id))
        return declareCase(
            MakeReadyUI.ThemeSheet<AnyView>(
                title: ui2C174Title,
                items: ui2C174Items,
                markedID: c.markedID,
                selectEnabled: c.selectEnabled ?? true
            ) { item in
                ui2C174Cards[item.id] ?? AnyView(EmptyView())
            }
            .safeAreaPadding(.bottom, 34),
            PreviewFrame(width: 440, height: 956, margin: 0)
        )
    }
    // The Card slot (§2, §5): each card is C-173 CoverPage of the sample lesson in the item's
    // design (cover-designs D3) — a photo design shows the cover's own image under the design's
    // wash (D4), a solid design its own colour.
    var ui2C174Image: MakeReadyUI.ActivityCanvas<AnyView>.Background.Image?
    if let raw = ui2C174Card.imageURL {
        guard let url = URL(string: raw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-174: props.card.imageURL is not a URL")
        }
        // Seed synchronously so the snapshot's single layout pass draws it (the C-091 mechanism).
        if url.scheme?.hasPrefix("http") == true,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let picture = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(picture, for: url)
        }
        ui2C174Image = .init(imageURL: url, focal: CGPoint(x: 0.5, y: 0.5))
    }
    let ui2C174Ground = try ui2C091Color("#1C1C1E")   // cover-designs D15: a new cover's ground
    var ui2C174Pages: [String: MakeReadyUI.CoverPage] = [:]
    for item in ui2C174Items {
        let theme = MakeReadyUI.CoverTheme(rawValue: item.id)
        let design = MakeReadyUI.CoverDesign.of(theme)
        let background: MakeReadyUI.ActivityCanvas<AnyView>.Background
        // A design with its own colour (the solid family, and line-art pathway and vine) draws it.
        if let solid = design.solidColor {
            background = .init(color: try ui2C091Color(solid), gradient: nil, image: nil, wash: nil)
        } else {
            background = .init(
                color: ui2C174Ground,
                gradient: nil,
                image: ui2C174Image,
                wash: try design.wash.map { .init(color: try ui2C091Color($0.color), opacity: $0.opacity) }
            )
        }
        ui2C174Pages[item.id] = MakeReadyUI.CoverPage(state: .init(
            theme: theme,
            eyebrow: ui2C174Card.eyebrow ?? "",
            day: ui2C174Card.day,
            eyebrowIsDay: ui2C174Card.eyebrowIsDay ?? false,
            title: ui2C174Card.title ?? "",
            subtitle: ui2C174Card.subtitle ?? "",
            background: background,
            // C-173 §2 (line-art-editing D29): a line-art design's card shows its default drawing.
            lineArt: design.lineArt.map { [$0.item] } ?? [],
            mode: .thumbnail,
            editingSlot: nil
        ))
    }
    return declareCase(
        MakeReadyUI.ThemeSheet<AnyView>(
            title: ui2C174Title,
            items: ui2C174Items,
            markedID: c.markedID,
            selectEnabled: c.selectEnabled ?? true
        ) { item in
            AnyView(ui2C174Pages[item.id])
        }
        // §2: the layer fills the container, safe areas included; the capture frame has none, so
        // the device's bottom inset (34) is supplied here, as the C-016 case does.
        .safeAreaPadding(.bottom, 34),
        // §1/§2: a full-screen presentation layer — the 440 × 956 pt screen with no margin; the
        // scrim fills it behind the sheet.
        PreviewFrame(width: 440, height: 956, margin: 0)
    )
}

/// C-174 §3 — the text-activity and Bible-activity theme cards, by item id: the app's own cards
/// (`TextThemeCard`, `FlowThemeCard`) of a sample page. The harness loads no stock photo, so a
/// photo theme draws its ground without one.
@MainActor
private func ui2C174ThemeCards(kind: String, card: CaptureUI2ThemeSheetCard, ids: [String]) throws -> [String: AnyView] {
    var cards: [String: AnyView] = [:]
    switch kind {
    case "text":
        // text-edit-in-place D10: a page with no text draws the themes' shared sample line.
        let empty = ActivityDocument(raw: .object([
            "schemaVersion": .number(1), "kind": .string("text"),
            "background": .object(["color": .string("#1C1C1E")]), "actions": .array([]),
            "content": .object(["type": .string("canvas"), "verticalAnchor": .string("center"), "objects": .array([])])
        ]))
        let page = ActivitiesEditorContainer.textThemeCardPage(empty, catalogue: .builtIn)
        for id in ids {
            let theme = id == ActivitiesEditorContainer.blankSlateItemID ? nil : MakeReady.TextTheme.named(id)
            guard theme != nil || id == ActivitiesEditorContainer.blankSlateItemID else {
                throw ViewRegistryError.unknownView("component.ui2.C-174: \(id) is not a text theme")
            }
            cards[id] = AnyView(TextThemeCard(state: TextThemeCard.state(theme, page: page, stock: [], media: [:])))
        }
    case "bible":
        guard let citation = card.title, let verse = card.subtitle else {
            throw ViewRegistryError.unknownView("component.ui2.C-174: a bible card needs title (citation) and subtitle (verse)")
        }
        let page = ActivityDocument(raw: .object([
            "schemaVersion": .number(1), "kind": .string("bible"),
            "background": .object(["color": .string("#FFFFFF")]),
            "content": .object([
                "type": .string("flow"), "verticalAlignment": .string("center"), "padding": .number(20),
                "blocks": .array([
                    .object(["id": .string("s1"), "kind": .string("scripture"), "text": .string(verse),
                             "font": .string("serif"), "weight": .number(400), "size": .number(18), "lineHeight": .number(1.4),
                             "color": .string("#111111"), "alignment": .string("left"), "startNumber": .number(16),
                             "verseNumbers": .string("gutter")]),
                    .object(["id": .string("c1"), "kind": .string("text"), "role": .string("citation"), "text": .string(citation),
                             "font": .string("sans"), "weight": .number(400), "size": .number(14), "color": .string("#111111"),
                             "alignment": .string("left")])
                ]),
                "passages": .array([])]),
            "actions": .array([])
        ]))
        for id in ids {
            guard let theme = MakeReady.BibleThemeCatalog.theme(id: id) else {
                throw ViewRegistryError.unknownView("component.ui2.C-174: \(id) is not a Bible theme")
            }
            cards[id] = AnyView(FlowThemeCard(state: FlowThemeCard.state(theme, page: page, stock: [], media: [:])))
        }
    default:
        throw ViewRegistryError.unknownView("component.ui2.C-174: props.card.kind must be text or bible")
    }
    return cards
}

/// `screen.2.0.cover-editor` — the Cover editor screen. See the case in `buildCaptureViewPart14`.
@MainActor @inline(never)
private func buildScreenCoverEditor(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.cover-editor: missing state.component")
    }
    // A missing field takes this build's `middle` sample, single-sourced on the screen's State.
    let sample = MakeReadyUI.CoverEditorScreen.State.middle
    let theme: MakeReadyUI.CoverTheme
    if let raw = c.theme {
        theme = MakeReadyUI.CoverTheme(rawValue: raw)   // D22: an unknown id draws as `middle`
    } else {
        theme = sample.theme
    }
    let selectedTool: MakeReadyUI.CoverEditorScreen.Tool?
    if let raw = c.selectedTool {
        guard let named = MakeReadyUI.CoverEditorScreen.Tool(rawValue: raw) else {
            throw ViewRegistryError.unknownView("screen.2.0.cover-editor: props.selectedTool must be font, colour, background, design, elements, lineArt, artwork or reset")
        }
        selectedTool = named
    } else {
        selectedTool = sample.selectedTool
    }
    // §3 `editingSlot` defaults to nil (nothing being edited: the idle strip).
    let editingSlot: MakeReadyUI.CoverPage.Slot?
    switch c.editingSlot {
    case nil: editingSlot = sample.editingSlot
    case "eyebrow": editingSlot = .eyebrow
    case "title": editingSlot = .title
    case "subtitle": editingSlot = .subtitle
    default:
        throw ViewRegistryError.unknownView("screen.2.0.cover-editor: props.editingSlot must be eyebrow, title or subtitle")
    }
    // §2: the page fills the whole screen, under the status bar and the home indicator, and the
    // strip sits `space-page-margin` above the bottom safe area. The canvas is the harness's
    // (CaptureRunner's `screen.*` branch), but `.sizeThatFits` proposes a zero height and the
    // page starts at the top of the screen: this screen fills the whole fixture device (the
    // activities-editor case's mechanism). Its insets are real safe areas, so the screen reads
    // them the way it does in the app, and the runner's top padding is undone.
    // §3 `lineArtGesture` (capture-only): absent = no pinned gesture. `id` is required; the rest default.
    var lineArtGesture: MakeReadyUI.LineArtGesture?
    if let pinned = c.lineArtGesture {
        guard let id = pinned.id else {
            throw ViewRegistryError.unknownView("screen.2.0.cover-editor: props.lineArtGesture needs id")
        }
        let guides: [MakeReadyUI.ActivityCanvasGuideSegment] = try (pinned.guides ?? []).map { guide in
            guard let fromX = guide.from?.x, let fromY = guide.from?.y, let toX = guide.to?.x, let toY = guide.to?.y else {
                throw ViewRegistryError.unknownView(
                    "screen.2.0.cover-editor: every lineArtGesture guide needs from {x, y} and to {x, y}")
            }
            return .init(from: CGPoint(x: fromX, y: fromY), to: CGPoint(x: toX, y: toY))
        }
        lineArtGesture = .init(id: id,
                               offset: CGSize(width: pinned.offset?.x ?? 0, height: pinned.offset?.y ?? 0),
                               guides: guides,
                               deleteTargetShown: pinned.deleteTargetShown ?? false)
    }
    let device = FixtureDeviceMetrics(fixture.devices.first)
    return AnyView(MakeReadyUI.CoverEditorScreen(
        state: .init(
            theme: theme,
            eyebrow: c.eyebrow ?? sample.eyebrow,
            title: c.title ?? sample.title,
            subtitle: c.subtitle ?? sample.subtitle,
            eyebrowStyle: ui2C173TextStyle(c.eyebrowStyle),
            titleStyle: ui2C173TextStyle(c.titleStyle),
            subtitleStyle: ui2C173TextStyle(c.subtitleStyle),
            background: try c.background.map(ui2C173Background) ?? sample.background,
            // §3 (C-173's inputs, D7, D20c): absent = shown, no day, not the day format.
            eyebrowVisible: c.eyebrowVisible ?? sample.eyebrowVisible,
            subtitleVisible: c.subtitleVisible ?? sample.subtitleVisible,
            day: c.day?.intValue ?? sample.day,
            eyebrowIsDay: c.eyebrowIsDay ?? sample.eyebrowIsDay,
            // §3 `lineArt`: absent = the design's default drawing (none outside the six line-art
            // designs), as the app reads a stored cover (line-art-editing D14); [] = none.
            lineArt: try c.lineArt.map(ui2C173LineArt)
                ?? MakeReadyUI.CoverDesign.of(theme).lineArt.map { [$0.item] } ?? [],
            selectedLineArtID: c.selectedLineArtID,
            lineArtToolEnabled: c.lineArtToolEnabled ?? sample.lineArtToolEnabled,
            designSwatches: c.designSwatches ?? sample.designSwatches,
            editingSlot: editingSlot,
            toolbarTone: c.toolbarTone.flatMap(MakeReadyUI.ToolbarTone.init(rawValue:)) ?? sample.toolbarTone,
            selectedTool: selectedTool,
            sizeValue: c.sizeValue.map { CGFloat($0) },
            lineArtGesture: lineArtGesture
        )
    )
    .safeAreaPadding(.top, device.safeArea.top)
    .safeAreaPadding(.bottom, device.safeArea.bottom)
    .frame(height: device.size?.height ?? 956)
    .padding(.top, -device.safeArea.top))
}

/// C-173 §4 `CoverPage.TextStyle` from a fixture's; absent = the empty style (§4 default).
private func ui2C173TextStyle(_ style: CaptureUI2CoverTextStyle?) -> MakeReadyUI.CoverPage.TextStyle {
    MakeReadyUI.CoverPage.TextStyle(font: style?.font, color: style?.color, size: style?.size.map { CGFloat($0) })
}

/// C-173 §4 `background` — C-091's type, decoded exactly as C-091's own case decodes it.
@MainActor
private func ui2C173Background(_ ground: CaptureUI2CanvasBackground) throws -> MakeReadyUI.ActivityCanvas<AnyView>.Background {
    var image: MakeReadyUI.ActivityCanvas<AnyView>.Background.Image?
    if let payload = ground.image {
        guard let url = URL(string: payload.imageURL) else {
            throw ViewRegistryError.unknownView("component.ui2.C-173: props.background.image.imageURL is not a URL")
        }
        // Seed the image synchronously so the snapshot's single layout pass can render it — the
        // C-091 case's mechanism. An unreachable URL leaves the cover on `background.color`.
        if url.scheme?.hasPrefix("http") == true,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let picture = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(picture, for: url)
        }
        image = .init(imageURL: url, focal: CGPoint(x: payload.focal.x, y: payload.focal.y))
    }
    var wash: MakeReadyUI.ActivityCanvas<AnyView>.Background.Wash?
    if let payload = ground.wash {
        wash = .init(color: try ui2C091Color(payload.color), opacity: payload.opacity)
    }
    var gradient: MakeReadyUI.ActivityCanvas<AnyView>.Background.Gradient?
    if let payload = ground.gradient {
        gradient = .init(
            base: try ui2C091Color(payload.base),
            hidden: payload.hidden ?? false,
            blobs: try payload.blobs.map { .init(x: $0.x, y: $0.y, r: $0.r, color: try ui2C091Color($0.color)) }
        )
    }
    return MakeReadyUI.ActivityCanvas<AnyView>.Background(
        color: try ui2C091Color(ground.color),
        gradient: gradient,
        image: image,
        wash: wash
    )
}

/// C-152's `overlay` slot content, placed as video-recorder §2c places it, relative to the
/// preview's own rect: C-144 TimerPill centred, top 20; C-013 video record / stop 80×80 centred,
/// bottom 6; C-013 video pause 54×54, leading 18, bottom 20.
private func ui2C152Overlay(_ parts: [CaptureUI2CameraOverlayPart]) throws -> AnyView {
    var placed: [AnyView] = []
    for part in parts {
        switch part.part {
        case "C-144":
            guard let elapsed = part.elapsed else {
                throw ViewRegistryError.unknownView("component.ui2.C-152: overlay C-144 needs elapsed")
            }
            placed.append(AnyView(
                MakeReadyUI.TimerPill(elapsed: elapsed)
                    .padding(.top, 20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            ))
        case "C-013":
            let kind: MakeReadyUI.RecordButton.Kind
            switch part.kind {
            case "record": kind = .record
            case "stop": kind = .stop
            case "pause": kind = .pause
            default:
                throw ViewRegistryError.unknownView("component.ui2.C-152: overlay C-013 needs kind (record | stop | pause)")
            }
            guard part.size == "video" else {
                throw ViewRegistryError.unknownView("component.ui2.C-152: overlay C-013 is size video (video-recorder §2c)")
            }
            if kind == .pause {
                placed.append(AnyView(
                    MakeReadyUI.RecordButton(kind: kind, size: .video)
                        .padding(.leading, 18)
                        .padding(.bottom, 20)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                ))
            } else {
                placed.append(AnyView(
                    MakeReadyUI.RecordButton(kind: kind, size: .video)
                        .padding(.bottom, 6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                ))
            }
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-152: overlay part \(part.part) is not C-144 or C-013")
        }
    }
    return AnyView(ZStack {
        ForEach(placed.indices, id: \.self) { placed[$0] }
    })
}

/// C-153 §4 `filmstrip`: each catalog URL as an image, loaded once however often it repeats.
private func ui2C153Filmstrip(_ sources: [String]) throws -> [Image] {
    var loaded: [String: UIImage] = [:]
    return try sources.map { raw in
        if let image = loaded[raw] { return Image(uiImage: image) }
        guard let url = URL(string: raw), let data = try? Data(contentsOf: url), let image = UIImage(data: data) else {
            throw ViewRegistryError.unknownView("component.ui2.C-153: props.filmstrip \(raw) must load")
        }
        loaded[raw] = image
        return Image(uiImage: image)
    }
}

private func ui2C150Look(_ raw: String) -> MakeReadyUI.FilterStrip.Look? {
    MakeReadyUI.FilterStrip.Look.allCases.first { "\($0)" == raw }
}

/// C-150 OQ-C-150-002: the container grades one still per look; the harness stands in for it,
/// loading each catalog URL and applying C-150 §2's Core Image grade table, so the swatches
/// differ as they will in the recorder. The view itself never runs Core Image (R-04).
private func ui2C150Thumbnails(_ sources: [String: String]) -> [MakeReadyUI.FilterStrip.Look: Image] {
    let context = CIContext()
    var out: [MakeReadyUI.FilterStrip.Look: Image] = [:]
    for (key, urlString) in sources {
        guard let look = ui2C150Look(key), let url = URL(string: urlString),
              let data = try? Data(contentsOf: url), let input = CIImage(data: data) else { continue }
        let graded = ui2C150Grade(input, look: look)
        guard let cg = context.createCGImage(graded, from: input.extent) else { continue }
        out[look] = Image(uiImage: UIImage(cgImage: cg))
    }
    return out
}

private func ui2C150Grade(_ image: CIImage, look: MakeReadyUI.FilterStrip.Look) -> CIImage {
    func apply(_ name: String, _ params: [String: Any] = [:]) -> CIImage {
        image.applyingFilter(name, parameters: params)
    }
    switch look {
    case .normal: return image
    case .vivid: return apply("CIColorControls", [kCIInputSaturationKey: 1.35, kCIInputContrastKey: 1.08])
    case .warm: return apply("CITemperatureAndTint", ["inputNeutral": CIVector(x: 6500, y: 0), "inputTargetNeutral": CIVector(x: 5000, y: 0)])
    case .cool: return apply("CITemperatureAndTint", ["inputNeutral": CIVector(x: 6500, y: 0), "inputTargetNeutral": CIVector(x: 8000, y: 0)])
    case .fade: return apply("CIPhotoEffectFade")
    case .chrome: return apply("CIPhotoEffectChrome")
    case .mono: return apply("CIPhotoEffectMono")
    case .noir: return apply("CIPhotoEffectNoir")
    }
}

/// C-001 fixture text: the N1 subset its §3 rows use — `# ` Title, `- ` bulleted, `1. ` numbered,
/// bare body paragraphs, and `**bold**`, `*italic*`, `~~strike~~`, `<u>underline</u>` inline.
/// The paragraph rules (Title live, numbering) are the view's own and re-run on display.
private func ui2C001ParseNoteMarkdown(_ markdown: String) -> AttributedString {
    var out = AttributedString()
    let lines = markdown.components(separatedBy: "\n")
    for (index, line) in lines.enumerated() {
        var content = Substring(line)
        var style = MakeReadyUI.NoteParagraphStyle.body
        if content.hasPrefix("# ") {
            style = .title
            content = content.dropFirst(2)
        } else if content.hasPrefix("- ") {
            style = .bulleted
            content = content.dropFirst(2)
        } else if let dot = content.firstIndex(of: "."), dot > content.startIndex,
                  content[content.startIndex..<dot].allSatisfy(\.isNumber),
                  content[content.index(after: dot)...].hasPrefix(" ") {
            style = .numbered
            content = content[content.index(dot, offsetBy: 2)...]
        }
        var paragraph = ui2C001ParseInline(String(content))
        if index < lines.count - 1 { paragraph.append(AttributedString("\n")) }
        paragraph[MakeReadyUI.NoteParagraphStyleAttribute.self] = style
        out.append(paragraph)
    }
    return out
}

private func ui2C001ParseInline(_ text: String) -> AttributedString {
    let markers: [(open: String, close: String, style: MakeReadyUI.InlineStyle)] = [
        ("**", "**", .bold), ("~~", "~~", .strikethrough), ("<u>", "</u>", .underline), ("*", "*", .italic),
    ]
    var out = AttributedString()
    var rest = Substring(text)
    var plain = ""
    while !rest.isEmpty {
        var matched = false
        for marker in markers where rest.hasPrefix(marker.open) {
            let afterOpen = rest.dropFirst(marker.open.count)
            guard let close = afterOpen.range(of: marker.close) else { continue }
            if !plain.isEmpty { out.append(AttributedString(plain)); plain = "" }
            var inner = ui2C001ParseInline(String(afterOpen[..<close.lowerBound]))
            for run in inner.runs {
                var styles = run[MakeReadyUI.NoteInlineStylesAttribute.self] ?? []
                styles.insert(marker.style)
                inner[run.range][MakeReadyUI.NoteInlineStylesAttribute.self] = styles
            }
            out.append(inner)
            rest = afterOpen[close.upperBound...]
            matched = true
            break
        }
        if !matched {
            plain.append(rest.removeFirst())
        }
    }
    if !plain.isEmpty { out.append(AttributedString(plain)) }
    return out
}

/// C-001 §3's selection cells, "location,length" in UTF-16 offsets: `location` is a number,
/// `end` (the end of the text), or a word whose first occurrence is meant (`bold,4`).
private func ui2C001ResolveSelection(_ raw: String, in text: AttributedString) throws -> NSRange {
    let parts = raw.split(separator: ",", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
    guard parts.count == 2, let length = Int(parts[1]) else {
        throw ViewRegistryError.unknownView("component.ui2.C-001: props.selection \"\(raw)\" must be \"location,length\"")
    }
    let string = String(text.characters) as NSString
    let location: Int
    if let number = Int(parts[0]) {
        location = number
    } else if parts[0] == "end" {
        location = string.length
    } else {
        let found = string.range(of: parts[0])
        guard found.location != NSNotFound else {
            throw ViewRegistryError.unknownView("component.ui2.C-001: props.selection word \"\(parts[0])\" is not in the text")
        }
        location = found.location
    }
    return NSRange(location: location, length: length)
}

/// A fixture device's screen size and safe area, read WITHOUT SnapshotTesting. ViewRegistry.swift also
/// compiles into the MakeReadyCapture app (the agent walk's UI-test host), which doesn't link
/// SnapshotTesting and so can't name `CaptureDevice` / `ViewImageConfig`. The values mirror
/// CaptureDevices.swift; an unknown or missing key reads as iphone-16-pro-max, as the cases did.
struct FixtureDeviceMetrics {
    let size: CGSize?
    let safeArea: UIEdgeInsets

    init(_ key: String?) {
        switch key {
        case "iphone-se":
            size = CGSize(width: 320, height: 568); safeArea = UIEdgeInsets(top: 20, left: 0, bottom: 0, right: 0)
        case "iphone-se-3":
            size = CGSize(width: 375, height: 667); safeArea = UIEdgeInsets(top: 20, left: 0, bottom: 0, right: 0)
        case "iphone-14":
            size = CGSize(width: 390, height: 844); safeArea = UIEdgeInsets(top: 47, left: 0, bottom: 34, right: 0)
        case "iphone-15-pro":
            size = CGSize(width: 393, height: 852); safeArea = UIEdgeInsets(top: 59, left: 0, bottom: 34, right: 0)
        default:
            size = CGSize(width: 440, height: 956); safeArea = UIEdgeInsets(top: 59, left: 0, bottom: 34, right: 0)
        }
    }
}

/// `screen.2.0.activities-player` — the Activity viewer screen preview. See the case in
/// `buildCaptureViewPart11`.
@MainActor @inline(never)
private func buildScreenActivitiesPlayer(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.activities-player: missing state.component")
    }
    // A missing scalar takes this build's `canvas-short` sample (§3's first state), single-sourced on
    // the screen's State; a missing list is empty and a missing sheet field "" (no sheet), as State's
    // own short-array rule reads them. The insets are the fixture device's, so every device renders
    // correctly.
    let sample = MakeReadyUI.ActivitiesPlayerScreen.State.canvasShort
    let device = FixtureDeviceMetrics(fixture.devices.first)
    let screenSize = device.size ?? CGSize(width: 440, height: 956)
    // C-135's presenter photos and C-091's page images: the harness resolves the bytes into the
    // preview module's cache, as the C-135 and C-091 cases do — the view performs no I/O.
    for string in (c.pagePresenterImageURLs ?? []) + (c.pageImageURLs ?? []) {
        if let url = URL(string: string), url.scheme?.hasPrefix("http") == true,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
        }
    }
    return AnyView(MakeReadyUI.ActivitiesPlayerScreen(
        state: .init(
            pageCount: c.pageCount ?? sample.pageCount,
            anchor: c.anchor ?? sample.anchor,
            drag: c.drag ?? sample.drag,
            activePage: c.activePage ?? sample.activePage,
            morphProgress: c.morphProgress ?? sample.morphProgress,
            thumbFraction: c.thumbFraction,
            railVisible: c.railVisible ?? sample.railVisible,
            topAction: c.topAction ?? sample.topAction,
            topInset: device.safeArea.top,
            bottomInset: device.safeArea.bottom,
            pageIndexes: c.pageIndexes ?? [],
            pageKinds: c.pageKinds ?? [],
            inner: c.inner ?? [],
            pageHeights: c.pageHeights ?? [],                // §3 Tall pages; missing = 956
            pageContentBottoms: (c.pageContentBottoms ?? []).map { $0.map { CGFloat($0) } },
            pageColorHexes: c.pageColorHexes ?? [],
            pageImageURLs: c.pageImageURLs ?? [],
            pageImageFocalXs: c.pageImageFocalXs ?? [],
            pageImageFocalYs: c.pageImageFocalYs ?? [],
            pageWashHexes: c.pageWashHexes ?? [],
            pageWashOpacities: c.pageWashOpacities ?? [],
            pageThemeIds: c.pageThemeIds ?? [],              // §59 (text themes)
            pageThemeTiers: c.pageThemeTiers ?? [],
            // §3 Line art on flow pages: each page's drawings, decoded as C-173's `lineArt` is.
            pageLineArt: try (c.pageLineArt ?? []).map(ui2C173LineArt),
            pageFlowThemes: (c.pageFlowThemes ?? []).map { $0.map(editorFlowTheme) },  // §60 (Bible themes)
            // §5 Page ground and style (poll, write, youtube): absent or null = none, today's look.
            pageGrounds: c.pageGrounds ?? [],
            pageStyles: (c.pageStyles ?? []).map { style in
                guard let ink = style?.ink, let accent = style?.accent, let font = style?.font else { return nil }
                return MakeReadyUI.ActivityPageStyle(ink: ink, accent: accent, font: font)
            },
            pageVerticalAnchors: c.pageVerticalAnchors ?? [],
            pageTitles: c.pageTitles ?? [],
            pageBodies: c.pageBodies ?? [],
            pagePlaceholders: c.pagePlaceholders ?? [],
            pageCaptionLines: c.pageCaptionLines ?? [],
            pagePresenterNames: c.pagePresenterNames ?? [],
            pagePresenterImageURLs: c.pagePresenterImageURLs ?? [],
            pagePresenterInitials: c.pagePresenterInitials ?? [],
            pageReferences: c.pageReferences ?? [],
            pageRemainingTimes: c.pageRemainingTimes ?? [],
            pageProgresses: c.pageProgresses ?? [],
            pagePlaying: c.pagePlaying ?? [],
            pageBuffering: c.pageBuffering ?? [],
            objectPages: c.objectPages ?? [],
            objectTexts: c.objectTexts ?? [],
            objectFonts: c.objectFonts ?? [],
            objectColors: c.objectColors ?? [],
            objectWeights: c.objectWeights ?? [],
            objectSizes: c.objectSizes ?? [],
            objectAlignments: c.objectAlignments ?? [],
            objectLabels: c.objectLabels ?? [],
            objectListStyles: c.objectListStyles ?? [],
            objectStartNumbers: c.objectStartNumbers ?? [],
            objectAnimations: c.objectAnimations ?? [],
            objectAnimationLoops: c.objectAnimationLoops ?? [],
            objectEffects: c.objectEffects ?? [],
            objectXs: c.objectXs ?? [],
            objectYs: c.objectYs ?? [],
            objectScales: c.objectScales ?? [],
            objectRotations: c.objectRotations ?? [],
            objectWidths: c.objectWidths ?? [],
            objectHeights: c.objectHeights ?? [],
            objectPageLaidOut: c.objectPageLaidOut ?? [],    // §3 Tall pages (the editor's key)
            // §3 Bible layout: line height, verse numbers and inset, per object.
            objectLineHeights: (c.objectLineHeights ?? []).map { $0.map { CGFloat($0) } },
            objectVerseNumbers: (c.objectVerseNumbers ?? []).map { name -> MakeReadyUI.CanvasTextObject.VerseNumbers in
                switch name {
                case "gutter": return .gutter
                case "hidden": return .hidden
                default: return .inline
                }
            },
            objectInsets: (c.objectInsets ?? []).map { $0.map { CGFloat($0) } },
            markObjects: c.markObjects ?? [],
            markStarts: c.markStarts ?? [],
            markEnds: c.markEnds ?? [],
            markKinds: c.markKinds ?? [],
            markHrefs: c.markHrefs ?? [],
            highlightObjects: c.highlightObjects ?? [],
            highlightStarts: c.highlightStarts ?? [],
            highlightEnds: c.highlightEnds ?? [],
            actionPages: c.actionPages ?? [],
            actionIDs: c.actionIDs ?? [],
            actionKinds: c.actionKinds ?? [],
            actionLabels: c.actionLabels ?? [],
            actionPlacements: c.actionPlacements ?? [],
            actionValues: c.actionValues ?? [],
            sheetKind: c.sheetKind ?? "",
            sheetTitle: c.sheetTitle ?? "",
            sheetBodyText: c.sheetBodyText ?? "",
            sheetPrompt: c.sheetPrompt ?? "",
            animationStart: nil,                      // §3: Reduce Motion's rest pose — a still
            loadFailed: c.loadFailed ?? sample.loadFailed  // §3 Load failed (the editor's key)
        ),
        // §2 Poll page: the `poll` state's stand-in for the container's view, single-sourced on the
        // screen; drawn only on a `poll` page.
        pollPage: { _ in MakeReadyUI.ActivitiesPlayerScreen.pollStandIn },
        // §2 Write page: the `write` states' stand-in for the container's view, single-sourced on
        // the screen; drawn only on a `write` page.
        writePage: { _ in MakeReadyUI.ActivitiesPlayerScreen.writeStandIn }
    )
    // The canvas is the harness's (CaptureRunner's `screen.*` branch), but `.sizeThatFits` proposes
    // a zero height and this full-screen stack starts at the screen's top (§2): it fills the whole
    // fixture device under the runner's status bar, and the runner's top padding is undone — the
    // activities-editor case's mechanism.
    .frame(width: screenSize.width, height: screenSize.height)
    .padding(.top, -device.safeArea.top))
}

/// `component.ui2.C-135` — C-135 VideoPage (out of line for the same stack-frame reason as C-083).
@MainActor @inline(never)
private func buildUI2C135(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-135: missing state.component")
    }
    // C-135 §4 (R-07): all are required, so a nil is a fixture bug. `presenterImageURL` and
    // `presenterInitials` are optional by type, where nil follows C-038's fallback chain.
    guard let captionLines = c.captionLines else {
        throw ViewRegistryError.unknownView("component.ui2.C-135: props.captionLines is required")
    }
    guard let presenterName = c.presenterName else {
        throw ViewRegistryError.unknownView("component.ui2.C-135: props.presenterName is required")
    }
    guard let reference = c.reference?.text else {
        throw ViewRegistryError.unknownView("component.ui2.C-135: props.reference must be a string")
    }
    guard let remainingTime = c.remainingTime else {
        throw ViewRegistryError.unknownView("component.ui2.C-135: props.remainingTime is required")
    }
    guard let progress = c.progress else {
        throw ViewRegistryError.unknownView("component.ui2.C-135: props.progress is required")
    }
    guard let playing = c.playing else {
        throw ViewRegistryError.unknownView("component.ui2.C-135: props.playing is required")
    }
    guard let buffering = c.buffering else {
        throw ViewRegistryError.unknownView("component.ui2.C-135: props.buffering is required")
    }
    guard let bottomInset = c.bottomInset else {
        throw ViewRegistryError.unknownView("component.ui2.C-135: props.bottomInset is required")
    }
    let imageURL = c.presenterImageURL.flatMap(URL.init(string:))
    // Seed the photo synchronously so the snapshot's single layout pass can render it — same
    // mechanism and same reason as the C-033 case.
    if let photoURL = imageURL, photoURL.scheme?.hasPrefix("http") == true,
       let data = try? Data(contentsOf: photoURL), let image = UIImage(data: data) {
        MakeReadyUI.Ui2ImageCache.shared.seed(image, for: photoURL)
    }
    return declareCase(
        MakeReadyUI.VideoPage(
            // C-135 §1 deviation 3: the slot is the host's, so the capture shows a flat mid-grey
            // stand-in, no token. The gradient and caption box read against it.
            video: { Color(red: 110 / 255, green: 112 / 255, blue: 114 / 255) },
            captionLines: captionLines,
            presenterName: presenterName,
            presenterImageURL: imageURL,
            presenterInitials: c.presenterInitials,
            reference: reference,
            remainingTime: remainingTime,
            progress: progress,
            playing: playing,
            buffering: buffering,
            bottomInset: bottomInset
        ),
        // C-135 §2, OQ-C-135-004: the page fills what it is given, here the recording's 440 × 956
        // screen, with no outer padding.
        PreviewFrame(width: 440, height: 956, margin: 0, alignment: .top)
    )
}

/// `screen.2.0.calendar-home` — the calendar-home screen preview. See the case in
/// `buildCaptureViewPart10`.
@MainActor @inline(never)
private func buildScreenCalendarHome(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.calendar-home: missing state.component")
    }
    // A missing field takes this build's `month-current` sample (§3 state 1; the screen has no
    // frozen frame), single-sourced on the screen's State.
    let sample = MakeReadyUI.CalendarHomeScreen.State.monthCurrent
    // The canvas is the harness's (CaptureRunner's `screen.*` branch) — the bare screen here.
    // Seed the lesson covers synchronously so the snapshot's single layout pass can render them —
    // same mechanism and reason as the C-038 / C-171 cases.
    for cover in c.eventCoverURLs ?? [] {
        if let coverURL = URL(string: cover), coverURL.scheme?.hasPrefix("http") == true,
           let data = try? Data(contentsOf: coverURL), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: coverURL)
        }
    }
    return AnyView(MakeReadyUI.CalendarHomeScreen(
        state: .init(
            mode: c.mode ?? sample.mode,
            origin: c.origin ?? sample.origin,
            now: c.now ?? sample.now,
            topMonth: c.topMonth ?? sample.topMonth,
            selectedDate: c.selectedDate ?? sample.selectedDate,
            query: c.query ?? sample.query,
            focused: c.focused ?? sample.focused,
            loading: c.loading ?? sample.loading,
            searchFetching: c.searchFetching ?? sample.searchFetching,
            searchFailed: c.searchFailed ?? sample.searchFailed,
            eventDates: c.eventDates ?? sample.eventDates,
            eventTitles: c.eventTitles ?? sample.eventTitles,
            eventTypes: c.eventTypes ?? sample.eventTypes,
            eventStarts: c.eventStarts ?? sample.eventStarts,
            eventEnds: c.eventEnds ?? sample.eventEnds,
            eventLocations: c.eventLocations ?? sample.eventLocations,
            eventURLs: c.eventURLs ?? sample.eventURLs,
            eventGroups: c.eventGroups ?? sample.eventGroups,
            eventRecurring: c.eventRecurring ?? sample.eventRecurring,
            eventProgramNames: c.eventProgramNames ?? sample.eventProgramNames,
            eventCoverURLs: c.eventCoverURLs ?? sample.eventCoverURLs,
            eventDayNumbers: c.eventDayNumbers ?? sample.eventDayNumbers
        )
    ))
}

/// `component.ui2.C-128` — C-128 DateRangePicker. See the case in `buildCaptureViewPart10`.
@MainActor @inline(never)
private func buildUI2C128(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-128: missing state.component")
    }
    // C-128 §4 (R-07): every value prop is required — a nil is a fixture bug, not a value to
    // guess — except `startDate`, whose nil IS "none chosen". The three callbacks are the view's
    // no-op defaults. Dates are yyyy-MM-dd in the device's time zone (the C-113 formatter), so a
    // start of day never shifts.
    func day(_ raw: String, _ prop: String) throws -> Date {
        guard let date = ui2C113DateFormatter.date(from: String(raw.prefix(10))) else {
            throw ViewRegistryError.unknownView("component.ui2.C-128: props.\(prop) \"\(raw)\" is not yyyy-MM-dd")
        }
        return date
    }
    func days(_ raw: [String]?, _ prop: String) throws -> Set<Date> {
        guard let raw else {
            throw ViewRegistryError.unknownView("component.ui2.C-128: props.\(prop) is required ([] = none)")
        }
        return Set(try raw.map { try day($0, prop) })
    }
    guard let lessonCount = c.lessonCount else {
        throw ViewRegistryError.unknownView("component.ui2.C-128: props.lessonCount is required")
    }
    guard let todayRaw = c.today?.stringValue else {
        throw ViewRegistryError.unknownView("component.ui2.C-128: props.today is required (yyyy-MM-dd)")
    }
    guard let enabledDays = c.enabledDays else {
        throw ViewRegistryError.unknownView("component.ui2.C-128: props.enabledDays is required (0 = Sun … 6 = Sat)")
    }
    guard let promptRaw = c.prompt else {
        throw ViewRegistryError.unknownView("component.ui2.C-128: props.prompt is required (none|override(d))")
    }
    // §3 writes the prompt as `none` or `override(yyyy-MM-dd)`.
    let prompt: MakeReadyUI.DateRangePicker.Prompt
    if promptRaw == "none" {
        prompt = .none
    } else if promptRaw.hasPrefix("override("), promptRaw.hasSuffix(")") {
        prompt = .override(try day(String(promptRaw.dropFirst(9).dropLast()), "prompt"))
    } else {
        throw ViewRegistryError.unknownView("component.ui2.C-128: props.prompt \"\(promptRaw)\" must be none|override(d)")
    }
    return declareCase(
        MakeReadyUI.DateRangePicker(
            lessonCount: lessonCount,
            today: try day(todayRaw, "today"),
            startDate: try c.startDate.map { try day($0, "startDate") },
            enabledDays: Set(enabledDays),
            overriddenDates: try days(c.overriddenDates, "overriddenDates"),
            existingLessonDates: try days(c.existingLessonDates, "existingLessonDates"),
            currentScheduleDates: try days(c.currentScheduleDates, "currentScheduleDates"),
            prompt: prompt
        ),
        // §1: the frozen raster is 440×713 (the full device width, no side margin); a scroll body
        // has no intrinsic height, so the frame pins both.
        PreviewFrame(width: 440, height: 713, margin: 0)
    )
}

/// `component.ui2.C-117` — C-117 CalendarEventBlock. See the case in `buildCaptureViewPart9`.
@MainActor @inline(never)
private func buildUI2C117(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-117: missing state.component")
    }
    // C-117 §4 (R-07): `title`, `detailKind`, `eventType`, `recurring` and `timeRangeText` are
    // required — a nil is a fixture bug, not a value to guess. `detail` defaults to nil (§4) and
    // `onTap` is the view's no-op default; the pressed dim is ephemeral (R-02), so it renders at rest.
    guard let ui2C117Title = c.title else {
        throw ViewRegistryError.unknownView("component.ui2.C-117: props.title is required")
    }
    guard let ui2C117KindRaw = c.detailKind,
          let ui2C117Kind = MakeReadyUI.CalendarEventBlock.DetailKind(rawValue: ui2C117KindRaw) else {
        throw ViewRegistryError.unknownView("component.ui2.C-117: props.detailKind is required (location|online|group)")
    }
    guard let ui2C117TypeRaw = c.eventType,
          let ui2C117Type = MakeReadyUI.EventIndicator.EventType(rawValue: ui2C117TypeRaw) else {
        throw ViewRegistryError.unknownView("component.ui2.C-117: props.eventType is required (lesson|meeting|online|deadline|social|other)")
    }
    guard let ui2C117Recurring = c.recurring else {
        throw ViewRegistryError.unknownView("component.ui2.C-117: props.recurring is required")
    }
    guard let ui2C117TimeRange = c.timeRangeText else {
        throw ViewRegistryError.unknownView("component.ui2.C-117: props.timeRangeText is required")
    }
    // §2: the block "fills the frame its parent gives (width and height)" — C-120's job. The §3
    // "Preview frame" column (372×20, 372×48, 184×46 …) rides in the harness keys
    // `__frameWidth` / `__frameHeight` (the C-091 precedent), not as §4 props.
    guard let ui2C117Width = c.__frameWidth, let ui2C117Height = c.__frameHeight else {
        throw ViewRegistryError.unknownView("component.ui2.C-117: __frameWidth / __frameHeight (the §3 preview frame) are required")
    }
    return declareCase(
        MakeReadyUI.CalendarEventBlock(
            title: ui2C117Title,
            detail: c.detail,
            detailKind: ui2C117Kind,
            eventType: ui2C117Type,
            recurring: ui2C117Recurring,
            timeRangeText: ui2C117TimeRange
        ),
        PreviewFrame(width: CGFloat(ui2C117Width), height: CGFloat(ui2C117Height), alignment: .leading)
    )
}

/// `component.ui2.C-115` — C-115 MonthGrid. See the case in `buildCaptureViewPart9`.
@MainActor @inline(never)
private func buildUI2C115(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-115: missing state.component")
    }
    // C-115 §4 (R-07): `month`, `today` and `days` are required — a nil is a fixture bug, not a
    // value to guess. `onSelectDate` is the view's no-op default.
    guard let ui2C115MonthRaw = c.month,
          let ui2C115Month = ui2C113DateFormatter.date(from: String(ui2C115MonthRaw.prefix(10))) else {
        throw ViewRegistryError.unknownView("component.ui2.C-115: props.month is required (yyyy-MM-dd)")
    }
    guard let ui2C115TodayRaw = c.today?.stringValue,
          let ui2C115Today = ui2C115DateTimeFormatter.date(from: ui2C115TodayRaw)
            ?? ui2C113DateFormatter.date(from: String(ui2C115TodayRaw.prefix(10))) else {
        throw ViewRegistryError.unknownView("component.ui2.C-115: props.today is required (yyyy-MM-ddTHH:mm:ss)")
    }
    // An empty `days` array decodes as CaptureDays' first array reading; `[]` = no indicators.
    guard let ui2C115DaysRaw = c.days else {
        throw ViewRegistryError.unknownView("component.ui2.C-115: props.days is required ([] = no indicators)")
    }
    let ui2C115Days = try (ui2C115DaysRaw.monthDays ?? []).map { entry -> MakeReadyUI.MonthGrid.DayEvents in
        let types = try entry.eventTypes.map { raw -> MakeReadyUI.EventIndicator.EventType in
            guard let type = MakeReadyUI.EventIndicator.EventType(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-115: props.days eventTypes \"\(raw)\" must be lesson|meeting|online|deadline|social|other")
            }
            return type
        }
        return MakeReadyUI.MonthGrid.DayEvents(day: entry.day, eventTypes: types)
    }
    return declareCase(
        MakeReadyUI.MonthGrid(month: ui2C115Month, today: ui2C115Today, days: ui2C115Days),
        // §2: "the full screen width, no side margin" — the C-114 precedent.
        PreviewFrame(width: 440, margin: 0)
    )
}

/// C-115 `today` is the screen's injected `now` — a local date-time, read in the device's time
/// zone like C-113's dates.
private let ui2C115DateTimeFormatter: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.calendar = Calendar(identifier: .gregorian)
    f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
    return f
}()

/// C-113 parses its `date` in the device's time zone — the view reads day-of-month and weekday
/// with a Gregorian calendar in the same zone, so a UTC midnight never shifts the day.
private let ui2C113DateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.calendar = Calendar(identifier: .gregorian)
    f.dateFormat = "yyyy-MM-dd"
    return f
}()

/// `screen.2.0.invite-qr` — the Invite QR screen. See the case in `buildCaptureViewPart9`.
@MainActor @inline(never)
private func buildScreenInviteQr(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.invite-qr: missing state.component")
    }
    // A missing field takes this build's `Populated` sample, single-sourced on the screen's
    // State — except `qrCode`, whose absence IS the blank plate (§3 Loading / failed).
    let sample = MakeReadyUI.InviteQrScreen.State.populated
    // The canvas is the harness's (CaptureRunner's `screen.*` branch) — the bare screen here.
    return AnyView(MakeReadyUI.InviteQrScreen(
        state: .init(
            code: c.code ?? sample.code,
            hintURL: c.hintURL ?? sample.hintURL,
            // A present `qrCode` is drawn as a real QR of the MakeReady site (CaptureQR); the
            // fixture's sample bitmap is too small to stay sharp at 280pt.
            qrCode: c.qrCode == nil ? nil : CaptureQR.dataURL(),
            copiedTarget: c.copiedTarget ?? sample.copiedTarget
        )
    ))
}

/// `component.ui2.C-111` — C-111 QRCodeImage. See the case in `buildCaptureViewPart9`.
@MainActor @inline(never)
private func buildUI2C111(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-111: missing state.component")
    }
    // C-111 §4 `image: Image?` — the fixture names the bitmap as the invite endpoints send it
    // (a `data:image/png;base64,…` URL) or by any readable URL, and this case decodes it,
    // playing the caller (R-04 / R-19; the C-087 precedent). Absent is `nil`, the `empty`
    // state. A value that is present but unreadable is a fixture bug.
    var ui2C111Image: Image?
    // Any sample is drawn as a real QR of the MakeReady site (CaptureQR), so every capture's
    // QR is sharp and scans to the same place.
    if c.image != nil, let qr = CaptureQR.image() {
        ui2C111Image = Image(uiImage: qr)
    } else if let raw = c.image {
        let data: Data?
        if raw.hasPrefix("data:"), let comma = raw.firstIndex(of: ",") {
            data = Data(base64Encoded: String(raw[raw.index(after: comma)...]))
        } else if let url = URL(string: raw) {
            data = try? Data(contentsOf: url)
        } else {
            data = nil
        }
        guard let data, let uiImage = UIImage(data: data) else {
            throw ViewRegistryError.unknownView("component.ui2.C-111: props.image is not a readable image")
        }
        ui2C111Image = Image(uiImage: uiImage)
    }
    return declareCase(
        MakeReadyUI.QRCodeImage(image: ui2C111Image),
        // C-111 §2: "At the designed size the caller gives it 280pt (invite-qr §2)" — the
        // master width; the view keeps itself square (R-16).
        PreviewFrame(width: 280)
    )
}

/// `screen.2.0.study-programs` — the study-programs screen preview. See the case in
/// `buildCaptureViewPart9`.
@MainActor @inline(never)
private func buildScreenStudyPrograms(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.study-programs: missing state.component")
    }
    // A missing field takes this build's `populated` sample (the preview linked to the frozen
    // frame `default`), single-sourced on the screen's State.
    let sample = MakeReadyUI.StudyProgramsScreen.State.populated
    let programCoverURLs = c.programCoverURLs ?? sample.programCoverURLs
    // C-059 covers: the fixture names each image by URL and the harness resolves the bytes into
    // the preview module's cache (the home-dashboard seam) — the view performs no I/O.
    for raw in programCoverURLs {
        if let url = URL(string: raw), url.scheme != nil,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
        }
    }
    // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
    // max(its height, the content's length), under the top safe area — the bare screen here.
    return AnyView(MakeReadyUI.StudyProgramsScreen(
        state: .init(
            searchText: c.searchText ?? sample.searchText,
            orgFilterVisible: c.orgFilterVisible ?? sample.orgFilterVisible,
            orgFilterLabel: c.orgFilterLabel ?? sample.orgFilterLabel,
            leaderFilterLabel: c.leaderFilterLabel ?? sample.leaderFilterLabel,
            orgOptions: c.orgOptions ?? sample.orgOptions,
            leaderOptions: c.leaderOptions ?? sample.leaderOptions,
            loading: c.loading ?? sample.loading,
            failed: c.failed ?? sample.failed,
            programTitles: c.programTitles ?? sample.programTitles,
            programDescriptions: c.programDescriptions ?? sample.programDescriptions,
            programEnrollmentCounts: c.programEnrollmentCounts ?? sample.programEnrollmentCounts,
            programLessonCounts: c.programLessonCounts ?? sample.programLessonCounts,
            programCoverURLs: programCoverURLs
        )
    ))
}

/// C-092 `marks` from a fixture's; `view` names the caller in the error.
private func ui2TextMarks(_ marks: [CaptureUI2TextMark], view: String) throws -> [MakeReadyUI.CanvasTextObject.Mark] {
    try marks.map { mark in
        let kind: MakeReadyUI.CanvasTextObject.Mark.Kind
        switch (mark.kind, mark.href) {
        case ("bold", _): kind = .bold
        case ("italic", _): kind = .italic
        case let ("link", href?): kind = .link(href: href)
        default:
            throw ViewRegistryError.unknownView("\(view): mark kind \"\(mark.kind)\" must be bold|italic|link (with href)")
        }
        return .init(start: mark.start, end: mark.end, kind: kind)
    }
}

/// activities-editor §41.1: one fixture block as the screen's; a missing field takes the screen's default.
func editorBlock(_ payload: CaptureEditorBlock) throws -> MakeReadyUI.ActivitiesEditorScreen.State.Block {
    var block = MakeReadyUI.ActivitiesEditorScreen.State.Block(
        id: payload.id, kind: payload.kind,
        frame: CGRect(x: payload.frame.x, y: payload.frame.y, width: payload.frame.width, height: payload.frame.height)
    )
    block.role = payload.role
    block.text = payload.text ?? block.text
    block.font = payload.font ?? block.font
    block.weight = payload.weight ?? block.weight
    block.size = payload.size.map { CGFloat($0) } ?? block.size
    block.lineHeight = payload.lineHeight.map { CGFloat($0) }
    block.color = payload.color ?? block.color
    block.alignment = payload.alignment ?? block.alignment
    block.startNumber = payload.startNumber ?? block.startNumber
    block.verseNumbers = payload.verseNumbers ?? block.verseNumbers
    block.marks = try ui2TextMarks(payload.marks ?? [], view: "screen.2.0.activities-editor")
    block.highlights = (payload.highlights ?? []).map { .init(start: $0.start, end: $0.end) }
    return block
}

/// activities-editor §47.6: one neighbour page; a missing field takes `idleEmpty`'s, in Preview.
@MainActor
private func editorPage(_ payload: CaptureEditorPage) throws -> MakeReadyUI.ActivitiesEditorScreen.State {
    var page = MakeReadyUI.ActivitiesEditorScreen.State.idleEmpty
    page.canvasContent = payload.canvasContent ?? page.canvasContent
    page.pageMode = payload.pageMode ?? "preview"
    page.blockPage = payload.blockPage ?? page.blockPage
    page.blocks = try (payload.blocks ?? []).map(editorBlock)
    page.pageColorHex = payload.pageColorHex ?? page.pageColorHex
    page.pageHeight = payload.pageHeight.map { CGFloat($0) } ?? page.pageHeight
    if let ends = payload.textContentExtent, ends.count == 2, ends[0] <= ends[1] {
        page.textContentExtent = CGFloat(ends[0])...CGFloat(ends[1])
    }
    page.objectTexts = payload.objectTexts ?? page.objectTexts
    page.objectFonts = payload.objectFonts ?? page.objectFonts
    page.objectColors = payload.objectColors ?? page.objectColors
    page.objectWeights = payload.objectWeights ?? page.objectWeights
    page.objectSizes = payload.objectSizes ?? page.objectSizes
    page.objectAlignments = payload.objectAlignments ?? page.objectAlignments
    page.objectXs = payload.objectXs ?? page.objectXs
    page.objectYs = payload.objectYs ?? page.objectYs
    page.objectWidths = payload.objectWidths ?? page.objectWidths
    page.objectHeights = payload.objectHeights ?? page.objectHeights
    // §59.2: the neighbour's theme and anchor.
    page.themeId = payload.themeId ?? page.themeId
    page.themeTier = payload.themeTier.flatMap(MakeReadyUI.TextTheme.Tier.init(rawValue:)) ?? page.themeTier
    page.verticalAnchor = payload.verticalAnchor == "top" ? .top : page.verticalAnchor
    // §60.1: the neighbour's own Bible theme.
    page.flowTheme = payload.flowTheme.map(editorFlowTheme) ?? page.flowTheme
    // §64.1: the neighbour's own drawings.
    page.lineArt = try payload.lineArt.map(ui2C173LineArt) ?? page.lineArt
    return page
}

/// activities-editor §60.6: a fixture flow theme as `FlowThemeStyle`; a missing field takes the
/// type's default.
func editorFlowTheme(_ payload: CaptureFlowTheme) -> MakeReadyUI.FlowThemeStyle {
    let base = MakeReadyUI.FlowThemeStyle()
    return MakeReadyUI.FlowThemeStyle(
        verseStyle: payload.verseStyle.flatMap(MakeReadyUI.FlowThemeStyle.VerseStyle.init(rawValue:)) ?? base.verseStyle,
        citePlacement: payload.citePlacement.flatMap(MakeReadyUI.FlowThemeStyle.CitePlacement.init(rawValue:))
            ?? base.citePlacement,
        ink: payload.ink ?? base.ink,
        accent: payload.accent ?? base.accent,
        badgeInk: payload.badgeInk ?? base.badgeInk,
        citeFont: payload.citeFont ?? base.citeFont,
        citeSmallCaps: payload.citeSmallCaps ?? base.citeSmallCaps,
        italic: payload.italic ?? base.italic,
        quoteMarks: payload.quoteMarks ?? base.quoteMarks,
        dropCap: payload.dropCap ?? base.dropCap,
        panelTop: payload.panelTop ?? base.panelTop,
        scrolls: payload.scrolls ?? base.scrolls,
        decorations: payload.decorations ?? base.decorations,
        panel: payload.panel,
        split: payload.split,
        band: payload.band,
        zone: payload.zone.map {
            MakeReadyUI.FlowThemeStyle.Zone(top: CGFloat($0.top), bottom: CGFloat($0.bottom),
                                            left: CGFloat($0.left), right: CGFloat($0.right))
        }
    )
}

/// `screen.2.0.activities-editor` — the Activity Editor screen preview. See the case in
/// `buildCaptureView`.
@MainActor @inline(never)
private func buildScreenActivitiesEditor(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.activities-editor: missing state.component")
    }
    // A missing field takes this build's `idleEmpty` sample (the frozen frame `blank-canvas`),
    // single-sourced on the screen's State.
    let sample = MakeReadyUI.ActivitiesEditorScreen.State.idleEmpty
    let pageImageURL = c.pageImageURL ?? sample.pageImageURL
    // §53.6: the filled YouTube page's cover, by URL — seeded the same way.
    let ui2ActivitiesEditorYoutubeCoverURL = c.coverURL ?? ""
    if let url = URL(string: ui2ActivitiesEditorYoutubeCoverURL), url.scheme != nil,
       MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
       let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
        MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
    }
    // Seed the page image synchronously so the snapshot's single layout pass can render it — the
    // C-091 case's mechanism. An unreachable URL leaves C-091 on its §2 placeholder base.
    if let url = URL(string: pageImageURL), url.scheme?.hasPrefix("http") == true,
       let data = try? Data(contentsOf: url), let picture = UIImage(data: data) {
        MakeReadyUI.Ui2ImageCache.shared.seed(picture, for: url)
    }
    // §14.1 `readOnly`: the poster is the page image — seeded the same way.
    let readOnlyPosterURL = c.readOnlyPosterURL ?? sample.readOnlyPosterURL
    if let url = URL(string: readOnlyPosterURL), url.scheme?.hasPrefix("http") == true,
       let data = try? Data(contentsOf: url), let picture = UIImage(data: data) {
        MakeReadyUI.Ui2ImageCache.shared.seed(picture, for: url)
    }
    // §35.1 `videoPending`: the poster frame — seeded the same way.
    let videoPendingPosterURL = c.videoPendingPosterURL.flatMap(URL.init(string:)) ?? sample.videoPendingPosterURL
    if let url = videoPendingPosterURL, url.scheme?.hasPrefix("http") == true,
       let data = try? Data(contentsOf: url), let picture = UIImage(data: data) {
        MakeReadyUI.Ui2ImageCache.shared.seed(picture, for: url)
    }
    // OQ-C-081-6: the chips' screenshots, seeded the same way (the screen reads the cache only).
    let slideImages = c.slideImages ?? sample.slideImages
    for raw in slideImages {
        if let url = URL(string: raw), url.scheme?.hasPrefix("http") == true,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let picture = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(picture, for: url)
        }
    }
    let gradient = c.gradient.map { payload in
        MakeReadyUI.ActivitiesEditorScreen.State.Gradient(
            base: payload.base,
            hidden: payload.hidden ?? false,
            blobs: payload.blobs.map { .init(x: $0.x, y: $0.y, r: $0.r, color: $0.color) }
        )
    }
    // The canvas is the harness's (CaptureRunner's `screen.*` branch), but `.sizeThatFits` proposes
    // a zero height and §2's page starts at the top of the screen: this screen fills the whole
    // fixture device, under the runner's status bar. Its top inset is a real safe area, so the
    // screen reads it the way it does in the app, and the runner's top padding is undone.
    // One device per fixture, as d2m records this screen.
    let device = FixtureDeviceMetrics(fixture.devices.first)
    let screenHeight = device.size?.height ?? 956
    // §41.1: the Bible page's stack and the text page's extent.
    let blocks = try c.blocks?.map(editorBlock)
    // §47.6: the neighbours a frozen swipe shows.
    let previousPage = try c.previousPage?.map(editorPage)
    let nextPage = try c.nextPage?.map(editorPage)
    let textContentExtent = c.textContentExtent.flatMap { ends -> ClosedRange<CGFloat>? in
        guard ends.count == 2, ends[0] <= ends[1] else { return nil }
        return CGFloat(ends[0])...CGFloat(ends[1])
    }
    return AnyView(MakeReadyUI.ActivitiesEditorScreen(
        state: .init(
            editorMode: c.editorMode ?? sample.editorMode,
            openTool: c.openTool ?? sample.openTool,
            showsHighlightTool: c.showsHighlightTool ?? sample.showsHighlightTool,
            showsEffectsTool: c.showsEffectsTool ?? sample.showsEffectsTool,
            showsEyedropper: c.showsEyedropper ?? sample.showsEyedropper,
            slideIDs: c.slideIDs ?? sample.slideIDs,
            slideLabels: c.slideLabels ?? sample.slideLabels,
            slideImages: slideImages,
            activeID: c.activeID ?? sample.activeID,
            objectTexts: c.objectTexts ?? sample.objectTexts,
            objectFonts: c.objectFonts ?? sample.objectFonts,
            objectColors: c.objectColors ?? sample.objectColors,
            objectWeights: c.objectWeights ?? sample.objectWeights,
            objectSizes: c.objectSizes ?? sample.objectSizes,
            objectAlignments: c.objectAlignments ?? sample.objectAlignments,
            objectListStyles: c.objectListStyles ?? sample.objectListStyles,
            objectStartNumbers: c.objectStartNumbers ?? sample.objectStartNumbers,
            objectXs: c.objectXs ?? sample.objectXs,
            objectYs: c.objectYs ?? sample.objectYs,
            objectScales: c.objectScales ?? sample.objectScales,
            objectRotations: c.objectRotations ?? sample.objectRotations,
            objectWidths: c.objectWidths ?? sample.objectWidths,
            objectHeights: c.objectHeights ?? sample.objectHeights,
            editingIndex: c.editingIndex ?? sample.editingIndex,
            pageColorHex: c.pageColorHex ?? sample.pageColorHex,
            pageImageURL: pageImageURL,
            pageImageFocalX: c.pageImageFocalX ?? sample.pageImageFocalX,
            pageImageFocalY: c.pageImageFocalY ?? sample.pageImageFocalY,
            pageWashHex: c.pageWashHex ?? sample.pageWashHex,
            pageWashOpacity: c.pageWashOpacity ?? sample.pageWashOpacity,
            verseTexts: c.verseTexts ?? sample.verseTexts,
            firstVerse: c.firstVerse ?? sample.firstVerse,
            highlightIDs: c.highlightIDs ?? sample.highlightIDs,
            highlightObjects: c.highlightObjects ?? sample.highlightObjects,
            highlightStarts: c.highlightStarts ?? sample.highlightStarts,
            highlightEnds: c.highlightEnds ?? sample.highlightEnds,
            selectedHighlightID: c.selectedHighlightID ?? sample.selectedHighlightID,
            actionIDs: c.actionIDs ?? sample.actionIDs,
            actionKinds: c.actionKinds ?? sample.actionKinds,
            actionLabels: c.actionLabels ?? sample.actionLabels,
            actionPlacements: c.actionPlacements ?? sample.actionPlacements,
            actionValues: c.actionValues ?? sample.actionValues,
            actionBodies: c.actionBodies ?? sample.actionBodies,
            centerGuide: c.centerGuide ?? sample.centerGuide,
            deleteTargetShown: c.deleteTargetShown ?? sample.deleteTargetShown,
            deleteTargetArmed: c.deleteTargetArmed ?? sample.deleteTargetArmed,
            saving: c.saving ?? sample.saving,
            saveFailed: c.saveFailed ?? sample.saveFailed,
            loadFailed: c.loadFailed ?? sample.loadFailed,
            canSave: c.canSave ?? sample.canSave,
            backgroundOption: c.backgroundOption ?? sample.backgroundOption,
            gradient: gradient ?? sample.gradient,
            palettes: c.palettes ?? sample.palettes,
            focusedActionField: c.focusedActionField ?? sample.focusedActionField,
            canvasContent: c.canvasContent ?? sample.canvasContent,
            unavailableTypes: c.unavailableTypes ?? sample.unavailableTypes,
            pendingType: c.pendingType ?? sample.pendingType,
            readOnlyKind: c.readOnlyKind ?? sample.readOnlyKind,
            readOnlyTitle: c.readOnlyTitle ?? sample.readOnlyTitle,
            readOnlyPosterURL: readOnlyPosterURL,
            videoPendingPosterURL: videoPendingPosterURL,
            replaceVideoMenuOpen: c.replaceVideoMenuOpen ?? sample.replaceVideoMenuOpen,
            videoOverlaySeed: c.videoOverlaySeed
                .flatMap(MakeReadyUI.ActivitiesEditorScreen.State.VideoOverlaySeed.init(rawValue:))
                ?? sample.videoOverlaySeed,
            deleteEverywhereEnabled: c.deleteEverywhereEnabled ?? sample.deleteEverywhereEnabled,
            deleteEverywhereNote: c.deleteEverywhereNote ?? sample.deleteEverywhereNote,
            deleteEverywhereOn: c.deleteEverywhereOn ?? sample.deleteEverywhereOn,
            videoPlaying: c.videoPlaying ?? sample.videoPlaying,
            videoElapsed: c.videoElapsed ?? sample.videoElapsed,
            videoDuration: c.videoDuration ?? sample.videoDuration,
            videoScrubberVisible: c.videoScrubberVisible ?? sample.videoScrubberVisible,
            reviewSaving: c.reviewSaving ?? sample.reviewSaving,
            coverTextEditing: c.coverTextEditing ?? sample.coverTextEditing,
            coverPreview: c.coverPreview ?? sample.coverPreview,
            previousIsCover: c.previousIsCover ?? sample.previousIsCover,
            youtubePreview: c.youtubePreview ?? sample.youtubePreview,
            coverEditing: c.coverEditing ?? sample.coverEditing,
            snapIndex: c.snapIndex ?? sample.snapIndex,
            objectIDs: c.objectIDs ?? sample.objectIDs,
            highlightingObjectID: c.highlightingObjectID ?? sample.highlightingObjectID,
            pageHeight: c.pageHeight.map { CGFloat($0) } ?? sample.pageHeight,
            toolbarTone: c.toolbarTone.flatMap(MakeReadyUI.ToolbarTone.init(rawValue:))
                ?? sample.toolbarTone,
            pageMode: c.pageMode ?? sample.pageMode,
            blockPage: c.blockPage ?? sample.blockPage,
            blocks: blocks ?? sample.blocks,
            selectedBlockID: c.selectedBlockID ?? sample.selectedBlockID,
            typingBlockID: c.typingBlockID ?? sample.typingBlockID,
            pagePadding: c.pagePadding.map { CGFloat($0) } ?? sample.pagePadding,
            pageVerticalAlignment: c.pageVerticalAlignment ?? sample.pageVerticalAlignment,
            canAddVerse: c.canAddVerse ?? sample.canAddVerse,
            canAddBlock: c.canAddBlock ?? sample.canAddBlock,
            textContentExtent: textContentExtent ?? sample.textContentExtent,
            objectLabels: c.objectLabels ?? sample.objectLabels,
            objectEffects: c.objectEffects ?? sample.objectEffects,
            previousPage: previousPage ?? sample.previousPage,
            nextPage: nextPage ?? sample.nextPage,
            previewSwipeOffset: c.previewSwipeOffset.map { CGFloat($0) } ?? sample.previewSwipeOffset,
            photoUploading: c.photoUploading ?? sample.photoUploading,
            // §59 (text themes).
            showsThemeTool: c.showsThemeTool ?? sample.showsThemeTool,
            themeId: c.themeId ?? sample.themeId,
            themeTier: c.themeTier.flatMap(MakeReadyUI.TextTheme.Tier.init(rawValue:)) ?? sample.themeTier,
            verticalAnchor: c.verticalAnchor == "top" ? .top : sample.verticalAnchor,
            placementLocked: c.placementLocked ?? sample.placementLocked,
            // §62 (text-edit-in-place).
            placeholder: c.placeholder ?? sample.placeholder,
            // §60 (Bible themes).
            flowTheme: c.flowTheme.map(editorFlowTheme) ?? sample.flowTheme,
            bibleThemed: c.bibleThemed ?? sample.bibleThemed,
            // §64 (line art on text pages): `[LineArtLayer.Item]`, decoded as C-173's `lineArt` is.
            lineArt: try c.lineArt.map(ui2C173LineArt) ?? sample.lineArt,
            selectedLineArtID: c.selectedLineArtID ?? sample.selectedLineArtID,
            lineArtToolEnabled: c.lineArtToolEnabled ?? sample.lineArtToolEnabled,
            designSwatches: c.designSwatches ?? sample.designSwatches
        ),
        // §35.5 `video-recorder-inline`: a stand-in in the slot — the real recorder is the
        // container's (the `video-recorder` screen), which this screen never draws.
        videoRecorder: {
            ZStack {
                Color.black
                Text(verbatim: "Video recorder")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.6))
            }
        },
        // §37.6 `poll-page`: a stand-in in the slot — the real poll page is the container's (the
        // `poll-activity` screen), which this screen never draws.
        pollPage: {
            ZStack {
                MakeReadyUI.Token.backgroundAlt
                Text(verbatim: "Poll page")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.6))
            }
        },
        // §38.5 `write-page`: a stand-in in the slot — the real write page is the container's (the
        // `write-activity` screen), which this screen never draws.
        writePage: {
            ZStack {
                MakeReadyUI.Token.backgroundAlt
                Text(verbatim: "Write page")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.6))
            }
        },
        // §39.6 `youtube-page`: a stand-in in the slot — the real page is the container's (the
        // `youtube-editor` screen); the editor's own header draws over it, as for poll and write.
        youtubePage: {
            if c.youtubePreview == true {
                // §53.6 `youtube-swipe-mid` / `-filled`: the container's real page — C-162's zero
                // state ("New YouTube", empty title) or a filled C-167 — from the shared fields.
                MakeReadyUI.YoutubeActivityScreen(state: .init(
                    title: c.title ?? "",
                    channel: c.channel ?? "",
                    duration: c.duration?.stringValue ?? "",
                    coverURL: ui2ActivitiesEditorYoutubeCoverURL
                ))
            } else {
                ZStack {
                    MakeReadyUI.Token.backgroundAlt
                    Text(verbatim: "YouTube page")
                        .font(.headline)
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
        },
        // §51.2: a stand-in for the container's cover, drawn as the incoming previous page.
        coverNeighbour: {
            ZStack {
                MakeReadyUI.Token.backgroundAlt
                Text(verbatim: "Cover")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.6))
            }
        },
        // §52.1 / §52.6: the container's cover, full screen — C-173 as the player draws it in Preview,
        // the `cover-editor` screen in Edit — with the same texts, so "DAY 1" and the title sit at the
        // same screen y in `cover-preview-full` and `cover-edit-full`.
        coverPage: {
            let cover = ui2ActivitiesEditorCoverSample
            if c.coverEditing == true || c.coverTextEditing == true {
                MakeReadyUI.CoverEditorScreen(state: cover)
            } else {
                MakeReadyUI.CoverPage(state: .init(
                    theme: cover.theme, eyebrow: cover.eyebrow, title: cover.title, subtitle: cover.subtitle,
                    background: cover.background, mode: .player, editingSlot: nil))
            }
        }
    )
    .safeAreaPadding(.top, device.safeArea.top)
    .frame(height: screenHeight)
    .padding(.top, -device.safeArea.top))
}

/// activities-editor §52.6: the cover the `coverPage` stand-in draws — `cover-editor`'s `middle`
/// sample with the eyebrow "DAY 1".
private let ui2ActivitiesEditorCoverSample: MakeReadyUI.CoverEditorScreen.State = {
    var cover = MakeReadyUI.CoverEditorScreen.State.middle
    cover.eyebrow = "DAY 1"
    return cover
}()

/// `screen.2.0.search-home` — the search-home screen preview. See the case in
/// `buildCaptureView`.
@MainActor @inline(never)
private func buildScreenSearchHome(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.search-home: missing state.component")
    }
    // A missing field takes this build's `recents-populated` sample (the preview linked to the
    // frozen frame `search-home`), single-sourced on the screen's State.
    let sample = MakeReadyUI.SearchHomeScreen.State.recentsPopulated
    // C-085 `imageURL`: the fixture names each photo by URL and the harness resolves the bytes into
    // the preview module's cache, as the C-038 case does — the view performs no I/O here. A missing
    // list is State's own default (no previews), so a preview without one stays on its glyph badges.
    let ui2SearchRecentImageURLs = (c.recentImageURLs ?? []).map { $0.flatMap(URL.init(string:)) }
    let ui2SearchResultImageURLs = (c.resultImageURLs ?? []).map { $0.flatMap(URL.init(string:)) }
    for case let url? in ui2SearchRecentImageURLs + ui2SearchResultImageURLs {
        if url.scheme?.hasPrefix("http") == true,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
        }
    }
    // The canvas is the harness's (CaptureRunner's `screen.*` branch) — the bare screen here.
    return AnyView(MakeReadyUI.SearchHomeScreen(
        state: .init(
            searchText: c.searchText ?? sample.searchText,
            typeFilterLabel: c.typeFilterLabel ?? sample.typeFilterLabel,
            orgFilterLabel: c.orgFilterLabel ?? sample.orgFilterLabel,
            groupFilterLabel: c.groupFilterLabel ?? sample.groupFilterLabel,
            leaderFilterLabel: c.leaderFilterLabel ?? sample.leaderFilterLabel,
            tagFilterLabel: c.tagFilterLabel ?? sample.tagFilterLabel,
            activeFilters: c.activeFilters ?? sample.activeFilters,
            recentKinds: c.recentKinds ?? sample.recentKinds,
            recentTitles: c.recentTitles ?? sample.recentTitles,
            recentDescriptions: c.recentDescriptions ?? sample.recentDescriptions,
            recentImageURLs: ui2SearchRecentImageURLs,
            resultKinds: c.resultKinds ?? sample.resultKinds,
            resultTitles: c.resultTitles ?? sample.resultTitles,
            resultDescriptions: c.resultDescriptions ?? sample.resultDescriptions,
            resultImageURLs: ui2SearchResultImageURLs
        )
    ))
}

/// `screen.2.0.enrollments-home` — the enrollments-home screen preview. See the case in
/// `buildCaptureView`.
@MainActor @inline(never)
private func buildScreenEnrollmentsHome(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.enrollments-home: missing state.component")
    }
    // A missing field takes this build's `populated` sample (the preview linked to the frozen
    // frame `default`), single-sourced on the screen's State.
    let sample = MakeReadyUI.EnrollmentsHomeScreen.State.populated
    let groupPhotoURLs = c.groupPhotoURLs ?? sample.groupPhotoURLs
    let programCoverURLs = c.programCoverURLs ?? sample.programCoverURLs
    // C-038 photos inside C-058 and C-059 covers: the fixture names each image by URL and the
    // harness resolves the bytes into the preview module's cache (the home-dashboard seam) —
    // the view performs no I/O.
    for raw in groupPhotoURLs + programCoverURLs {
        if let url = URL(string: raw), url.scheme != nil,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
        }
    }
    // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
    // max(its height, the content's length), under the top safe area — the bare screen here.
    return AnyView(MakeReadyUI.EnrollmentsHomeScreen(
        state: .init(
            searchText: c.searchText ?? sample.searchText,
            orgFilterLabel: c.orgFilterLabel ?? sample.orgFilterLabel,
            groupFilterLabel: c.groupFilterLabel ?? sample.groupFilterLabel,
            leaderFilterLabel: c.leaderFilterLabel ?? sample.leaderFilterLabel,
            statusFilterLabel: c.statusFilterLabel ?? sample.statusFilterLabel,
            loading: c.loading ?? sample.loading,
            failed: c.failed ?? sample.failed,
            groupNames: c.groupNames ?? sample.groupNames,
            groupLeaderNames: c.groupLeaderNames ?? sample.groupLeaderNames,
            groupPhotoURLs: groupPhotoURLs,
            programGroupIndexes: c.programGroupIndexes ?? sample.programGroupIndexes,
            programTitles: c.programTitles ?? sample.programTitles,
            programProgress: c.programProgress ?? sample.programProgress,
            programCompleteCounts: c.programCompleteCounts ?? sample.programCompleteCounts,
            programHours: c.programHours ?? sample.programHours,
            programEnrolledDates: c.programEnrolledDates ?? sample.programEnrolledDates,
            programCoverURLs: programCoverURLs,
            programDraftLabels: c.programDraftLabels ?? sample.programDraftLabels,
            programDraftStarters: c.programDraftStarters ?? sample.programDraftStarters,
            // enrollments-rail: an absent or unknown layout is the `list` every older preview is.
            programLayout: c.programLayout.flatMap(MakeReadyUI.EnrollmentsHomeScreen.State.Layout.init(rawValue:)) ?? .list,
            programMemberCounts: c.programMemberCounts ?? [],
            programDayCounts: (c.programDayCounts ?? []).map(String.init)
        )
    ))
}

/// `screen.2.0.edit-cover` — the edit-cover screen preview. See the case in
/// `buildCaptureView`.
@MainActor @inline(never)
private func buildScreenEditCover(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.edit-cover: missing state.component")
    }
    // A missing field takes this build's `default` sample (the preview linked to the frozen
    // frame `default`), single-sourced on the screen's State. `readoutDegrees` is optional on
    // purpose: nil is §3's "no readout".
    let sample = MakeReadyUI.EditCoverScreen<AnyView>.State.default
    // The canvas SLOT is the app's (`CoverFramingCanvas`, owner description item 4); the harness
    // stands in for it with the fixture's photo at the zoom floor — the smallest scale that covers
    // the whole 16:9 frame, centred ON the frame (§2 Image slot: no frame pixel shows the
    // background; the overflow is symmetric) — resolved here so the snapshot's single layout pass
    // has the bytes. No photo → an empty slot. The frame sits on the device midline (§2 Frame
    // position): iphone-16-pro-max's 956pt height ÷ 2, read in the case's own screen space below.
    var photo: UIImage?
    if let raw = c.imageURL, let url = URL(string: raw), url.scheme != nil,
       let data = try? Data(contentsOf: url) {
        photo = UIImage(data: data)
    }
    // §3 states 6–7: the member-avatar configuration (1:1 · circle · "Edit photo") rides on
    // three fixed-per-use inputs; a missing one takes the group-cover default.
    let aspect = CGFloat(c.aspect ?? 16.0 / 9.0)
    let mask: MakeReadyUI.EditCoverScreen<AnyView>.Mask = c.mask == "circle" ? .circle : .rectangle
    let screenSpace = "buildScreenEditCover.screen"
    let slot: AnyView = photo.map { image in
        AnyView(
            GeometryReader { proxy in
                let frameWidth = proxy.size.width - MakeReadyUI.Token.Space.pageMargin * 2
                let midY = 956 / 2 - proxy.frame(in: .named(screenSpace)).minY
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: frameWidth, height: frameWidth / aspect)
                    .position(x: proxy.size.width / 2, y: midY)
            }
        )
    } ?? AnyView(Color.clear)
    // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
    // max(its height, the content's length), under the top safe area — the bare screen here.
    // §2 Frame position centres the frame on the DEVICE midline, which the screen derives from
    // its safe-area insets; the `screen.*` canvas pads the top instead of insetting it and has
    // no bottom inset, so the case supplies iphone-16-pro-max's (CaptureDevices: safeArea top 59,
    // bottom 34) — the top as an inset pulled back over the runner's own 59pt padding.
    return AnyView(MakeReadyUI.EditCoverScreen<AnyView>(
        state: .init(
            showsGrid: c.showsGrid ?? sample.showsGrid,
            readoutDegrees: c.readoutDegrees,
            rotationDegrees: c.rotationDegrees ?? sample.rotationDegrees,
            saving: c.saving ?? sample.saving,
            doneEnabled: c.doneEnabled ?? sample.doneEnabled
        ),
        aspect: aspect,
        mask: mask,
        title: c.title ?? "Edit cover",
        canvas: { slot }
    )
    .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: 59) }
    .safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: 34) }
    // Named before the pull-back: the negative padding shrinks the outer view, so only the
    // inset view's origin is the screen's top (y0).
    .coordinateSpace(.named(screenSpace))
    .padding(.top, -59))
}

/// `screen.2.0.groups-detail` — the groups-detail screen preview. See the case in
/// `buildCaptureView`.
@MainActor @inline(never)
private func buildScreenGroupsDetail(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.groups-detail: missing state.component")
    }
    // A missing field takes this build's `populated` sample (the preview linked to the frozen
    // frame `default`), single-sourced on the screen's State.
    let sample = MakeReadyUI.GroupsDetailScreen.State.populated
    let coverURL = c.coverURL ?? sample.coverURL
    let lessonSlideImages = c.lessonSlideImages ?? sample.lessonSlideImages
    let memberPhotoURLs = c.memberPhotoURLs ?? sample.memberPhotoURLs
    let programCoverURLs = c.programCoverURLs ?? sample.programCoverURLs
    // C-087 cover, C-079 screenshots inside C-063, C-038 photos inside C-037 and C-059 covers:
    // the fixture names each image by URL (file:// or http[s]) and the harness resolves the
    // bytes into the preview module's cache (the home-dashboard seam) — the view performs no I/O.
    for raw in [coverURL] + lessonSlideImages.flatMap({ $0 }) + memberPhotoURLs + programCoverURLs {
        if let url = URL(string: raw), url.scheme != nil,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
        }
    }
    // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
    // max(its height, the content's length), under the top safe area — the bare screen here.
    return AnyView(MakeReadyUI.GroupsDetailScreen(
        state: .init(
            groupName: c.groupName ?? sample.groupName,
            coverURL: coverURL,
            leaderName: c.leaderName ?? sample.leaderName,
            createdLabel: c.createdLabel ?? sample.createdLabel,
            groupDescription: c.groupDescription ?? sample.groupDescription,
            visibility: c.visibility ?? sample.visibility,
            ageRange: c.ageRange ?? sample.ageRange,
            maximumMembers: c.maximumMembers ?? sample.maximumMembers,
            memberDirectoryAccess: c.memberDirectoryAccess ?? sample.memberDirectoryAccess,
            lessonTitles: c.lessonTitles ?? sample.lessonTitles,
            lessonProgramNames: c.lessonProgramNames ?? sample.lessonProgramNames,
            lessonMetaLabels: c.lessonMetaLabels ?? sample.lessonMetaLabels,
            lessonSlideImages: lessonSlideImages,
            lessonSlideLabels: c.lessonSlideLabels ?? sample.lessonSlideLabels,
            dayMonths: c.dayMonths ?? sample.dayMonths,
            dayWeekdays: c.dayWeekdays ?? sample.dayWeekdays,
            dayNumbers: c.dayNumbers ?? sample.dayNumbers,
            dayDateStates: c.dayDateStates ?? sample.dayDateStates,
            daySeries: c.daySeries ?? sample.daySeries,
            dayLine1s: c.dayLine1s ?? sample.dayLine1s,
            dayLine2s: c.dayLine2s ?? sample.dayLine2s,
            dayDetailsStates: c.dayDetailsStates ?? sample.dayDetailsStates,
            chartDates: c.chartDates ?? sample.chartDates,
            chartScheduled: c.chartScheduled ?? sample.chartScheduled,
            chartCompleted: c.chartCompleted ?? sample.chartCompleted,
            chartWindowStart: c.chartWindowStart ?? sample.chartWindowStart,
            chartWindowEnd: c.chartWindowEnd ?? sample.chartWindowEnd,
            chartToday: c.chartToday ?? sample.chartToday,
            memberNames: c.memberNames ?? sample.memberNames,
            memberPhotoURLs: memberPhotoURLs,
            memberJoinedLabels: c.memberJoinedLabels ?? sample.memberJoinedLabels,
            requestNames: c.requestNames ?? sample.requestNames,
            requestDates: c.requestDates ?? sample.requestDates,
            programTitles: c.programTitles ?? sample.programTitles,
            programDescriptions: c.programDescriptions ?? sample.programDescriptions,
            programEnrolledDates: c.programEnrolledDates ?? sample.programEnrolledDates,
            programCoverURLs: programCoverURLs,
            programDraftLabels: c.programDraftLabels ?? sample.programDraftLabels,
            programDraftStarters: c.programDraftStarters ?? sample.programDraftStarters,
            eventDates: c.eventDates ?? sample.eventDates,
            eventTexts: c.eventTexts ?? sample.eventTexts,
            eventHighlights: c.eventHighlights ?? sample.eventHighlights,
            eventTones: c.eventTones ?? sample.eventTones
        )
    ))
}

/// `screen.2.0.invites-home` — the invites-home screen preview. See the case in
/// `buildCaptureView`.
@MainActor @inline(never)
private func buildScreenInvitesHome(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.invites-home: missing state.component")
    }
    // A missing field takes this build's `populated` sample (the preview linked to the frozen
    // frame `default`), single-sourced on the screen's State.
    let sample = MakeReadyUI.InvitesHomeScreen.State.populated
    // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
    // max(its height, the content's length), under the top safe area — the bare screen here.
    return AnyView(MakeReadyUI.InvitesHomeScreen(
        state: .init(
            searchText: c.searchText ?? sample.searchText,
            orgFilterLabel: c.orgFilterLabel ?? sample.orgFilterLabel,
            groupFilterLabel: c.groupFilterLabel ?? sample.groupFilterLabel,
            leaderFilterLabel: c.leaderFilterLabel ?? sample.leaderFilterLabel,
            statusFilterLabel: c.statusFilterLabel ?? sample.statusFilterLabel,
            loading: c.loading ?? sample.loading,
            inviteRecipients: c.inviteRecipients ?? sample.inviteRecipients,
            inviteStatuses: c.inviteStatuses ?? sample.inviteStatuses,
            inviteGroupNames: c.inviteGroupNames ?? sample.inviteGroupNames,
            inviteDates: c.inviteDates ?? sample.inviteDates
        )
    ))
}

/// `screen.2.0.enrollment-home` — the enrollment-home screen preview. See the case in
/// `buildCaptureView`.
@MainActor @inline(never)
private func buildScreenEnrollmentHome(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.enrollment-home: missing state.component")
    }
    // A missing field takes this build's `populated` sample (the preview linked to the frozen
    // frame `default`), single-sourced on the screen's State.
    let sample = MakeReadyUI.EnrollmentHomeScreen.State.populated
    let coverURL = c.coverURL ?? sample.coverURL
    let lessonSlideImages = c.lessonSlideImages ?? sample.lessonSlideImages
    // C-087 cover and C-079 screenshots inside C-063: the fixture names each image by URL
    // (file:// or http[s]) and the harness resolves the bytes into the preview module's cache
    // (the home-dashboard seam) — the view itself performs no I/O.
    for raw in [coverURL] + lessonSlideImages.flatMap({ $0 }) {
        if let url = URL(string: raw), url.scheme != nil,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
        }
    }
    // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
    // max(its height, the content's length), under the top safe area — the bare screen here.
    return AnyView(MakeReadyUI.EnrollmentHomeScreen(
        state: .init(
            coverURL: coverURL,
            programName: c.programName ?? sample.programName,
            programDescription: c.programDescription ?? sample.programDescription,
            memberCount: c.memberCount ?? sample.memberCount,
            authorName: c.authorName ?? sample.authorName,
            enrolledLabel: c.enrolledLabel ?? sample.enrolledLabel,
            leaderName: c.leaderName ?? sample.leaderName,
            startMonth: c.startMonth ?? sample.startMonth,
            startWeekday: c.startWeekday ?? sample.startWeekday,
            startDay: c.startDay ?? sample.startDay,
            endMonth: c.endMonth ?? sample.endMonth,
            endWeekday: c.endWeekday ?? sample.endWeekday,
            endDay: c.endDay ?? sample.endDay,
            spanMonths: c.spanMonths ?? sample.spanMonths,
            spanDays: c.spanDays ?? sample.spanDays,
            dayMonths: c.dayMonths ?? sample.dayMonths,
            dayWeekdays: c.dayWeekdays ?? sample.dayWeekdays,
            dayNumbers: c.dayNumbers ?? sample.dayNumbers,
            dayDateStates: c.dayDateStates ?? sample.dayDateStates,
            dayPercents: c.dayPercents ?? sample.dayPercents,
            dayLine1s: c.dayLine1s ?? sample.dayLine1s,
            dayLine2s: c.dayLine2s ?? sample.dayLine2s,
            dayDetailsStates: c.dayDetailsStates ?? sample.dayDetailsStates,
            lessonNumbers: c.lessonNumbers ?? sample.lessonNumbers,
            lessonTitles: c.lessonTitles ?? sample.lessonTitles,
            lessonMetaLabels: c.lessonMetaLabels ?? sample.lessonMetaLabels,
            lessonProgress: c.lessonProgress ?? sample.lessonProgress,
            lessonSlideImages: lessonSlideImages,
            lessonSlideLabels: c.lessonSlideLabels ?? sample.lessonSlideLabels,
            // §3 `loading` / `failed` — the reused `loading` / `failed` fields.
            loading: c.loading ?? sample.loading,
            failed: c.failed ?? sample.failed
        )
    ))
}

/// `screen.2.0.invite-home` — the invite-home screen preview. See the case in
/// `buildCaptureView`.
@MainActor @inline(never)
private func buildScreenInviteHome(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.invite-home: missing state.component")
    }
    // A missing field takes this build's `unlinked` sample (the preview linked to the frozen
    // frame `default`), single-sourced on the screen's State.
    let sample = MakeReadyUI.InviteHomeScreen.State.unlinked
    let avatarURL = c.avatarURL ?? sample.avatarURL
    let groupPhotoURLs = c.groupPhotoURLs ?? sample.groupPhotoURLs
    // C-038 photos (the member block, and inside C-037): the fixture names each image by URL and
    // the harness resolves the bytes into the preview module's cache (the home-dashboard seam) —
    // the view itself performs no network.
    for raw in [avatarURL] + groupPhotoURLs {
        if let url = URL(string: raw), url.scheme?.hasPrefix("http") == true,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
        }
    }
    // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
    // max(its height, the content's length), under the top safe area — the bare screen here.
    return AnyView(MakeReadyUI.InviteHomeScreen(
        state: .init(
            phone: c.phone ?? sample.phone,
            memberLinked: c.memberLinked ?? sample.memberLinked,
            sentDate: c.sentDate ?? sample.sentDate,
            invitedBy: c.invitedBy ?? sample.invitedBy,
            memberName: c.memberName ?? sample.memberName,
            avatarURL: avatarURL,
            initials: c.initials ?? sample.initials,
            age: c.age ?? sample.age,
            role: c.role ?? sample.role,
            birthday: c.birthday ?? sample.birthday,
            joined: c.joined ?? sample.joined,
            groupTitles: c.groupTitles ?? sample.groupTitles,
            groupPhotoURLs: groupPhotoURLs,
            groupStatuses: c.groupStatuses ?? sample.groupStatuses,
            groupStatusDates: c.groupStatusDates ?? sample.groupStatusDates,
            eventDates: c.eventDates ?? sample.eventDates,
            eventTexts: c.eventTexts ?? sample.eventTexts,
            eventHighlights: c.eventHighlights ?? sample.eventHighlights,
            eventTones: c.eventTones ?? sample.eventTones
        )
    ))
}

/// `screen.2.0.study-program-home` — the study-program-home screen preview. See the case in
/// `buildCaptureView`.
@MainActor @inline(never)
private func buildScreenStudyProgramHome(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.study-program-home: missing state.component")
    }
    // A missing field takes this build's `populated` sample (the preview linked to the frozen
    // frame `default`), single-sourced on the screen's State.
    let sample = MakeReadyUI.StudyProgramHomeScreen.State.populated
    let coverURL = c.coverURL ?? sample.coverURL
    let enrollmentPhotoURLs = c.enrollmentPhotoURLs ?? sample.enrollmentPhotoURLs
    let lessonSlideImages = c.lessonSlideImages ?? sample.lessonSlideImages
    // C-087 cover, C-038 photos inside C-037 and C-079 screenshots inside C-063: the fixture
    // names each image by URL (file:// or http[s]) and the harness resolves the bytes into the
    // preview module's cache (the home-dashboard seam) — the view itself performs no I/O.
    for raw in [coverURL] + enrollmentPhotoURLs + lessonSlideImages.flatMap({ $0 }) {
        if let url = URL(string: raw), url.scheme != nil,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
        }
    }
    // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
    // max(its height, the content's length), under the top safe area — the bare screen here.
    return AnyView(MakeReadyUI.StudyProgramHomeScreen(
        state: .init(
            coverURL: coverURL,
            createdLabel: c.createdLabel ?? sample.createdLabel,
            authorName: c.authorName ?? sample.authorName,
            leaderName: c.leaderName ?? sample.leaderName,
            lessonCount: c.lessonCount ?? sample.lessonCount,
            programName: c.programName ?? sample.programName,
            programDescription: c.programDescription ?? sample.programDescription,
            visibility: c.visibility ?? sample.visibility,
            ageRange: c.ageRange ?? sample.ageRange,
            maximumMembers: c.maximumMembers ?? sample.maximumMembers,
            memberDirectoryAccess: c.memberDirectoryAccess ?? sample.memberDirectoryAccess,
            enrollmentNames: c.enrollmentNames ?? sample.enrollmentNames,
            enrollmentPhotoURLs: enrollmentPhotoURLs,
            enrollmentLeaders: c.enrollmentLeaders ?? sample.enrollmentLeaders,
            enrollmentMemberCounts: c.enrollmentMemberCounts ?? sample.enrollmentMemberCounts,
            dayCount: c.dayCount ?? sample.dayCount,
            activeDay: c.activeDay ?? sample.activeDay,
            lessonNumbers: c.lessonNumbers ?? sample.lessonNumbers,
            lessonTitles: c.lessonTitles ?? sample.lessonTitles,
            lessonDurations: c.lessonDurations ?? sample.lessonDurations,
            lessonSlideImages: lessonSlideImages,
            lessonSlideLabels: c.lessonSlideLabels ?? sample.lessonSlideLabels,
            lessonSlideGlyphs: c.lessonSlideGlyphs ?? sample.lessonSlideGlyphs,
            lessonSlideEnabled: c.lessonSlideEnabled ?? sample.lessonSlideEnabled,
            // §3 `Loading` / `Error` — the reused `loading` / `failed` fields.
            loading: c.loading ?? sample.loading,
            failed: c.failed ?? sample.failed,
            showsSortLessons: c.showsSortLessons ?? sample.showsSortLessons,
            lessonSortEnabled: c.lessonSortEnabled ?? sample.lessonSortEnabled,
            lessonThemeNames: c.lessonThemeNames ?? sample.lessonThemeNames,
            lessonThemeColors: c.lessonThemeColors ?? sample.lessonThemeColors
        )
    ))
}

/// `component.ui2.C-087` — C-087 CoverImage. See the case in `buildCaptureView`.
@MainActor @inline(never)
private func buildUI2C087(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-087: missing state.component")
    }
    // C-087 §4 `image: Image?` — the fixture names the cover by URL and this case resolves
    // it, playing the caller (R-04 / R-19; the C-079 precedent). Absent is `nil`, the
    // `No cover` state. A URL that is present but unreadable is a fixture bug.
    var ui2C087Image: Image?
    if let raw = c.image {
        guard let url = URL(string: raw), let data = try? Data(contentsOf: url),
              let uiImage = UIImage(data: data) else {
            throw ViewRegistryError.unknownView("component.ui2.C-087: props.image \"\(raw)\" is not a readable image URL")
        }
        ui2C087Image = Image(uiImage: uiImage)
    }
    return declareCase(
        MakeReadyUI.CoverImage(image: ui2C087Image),
        // C-087 §2: "408 on the 440 frame" — the master width. Margin and ground live
        // here (R-16).
        PreviewFrame(width: 408)
    )
}

@MainActor @inline(never)
private func buildScreenActivityNew(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.activity-new: missing state.component")
    }
    // A missing field takes this build's `populated` sample (the preview linked to the frozen
    // frame `default`), single-sourced on the screen's State.
    let sample = MakeReadyUI.ActivityNewScreen.State.populated
    // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
    // max(its height, the content's length), under the top safe area — the bare screen here.
    return AnyView(MakeReadyUI.ActivityNewScreen(
        state: .init(
            slideIDs: c.slideIDs ?? sample.slideIDs,
            slideLabels: c.slideLabels ?? sample.slideLabels,
            activeID: c.activeID ?? sample.activeID,
            pendingType: c.pendingType ?? sample.pendingType,
            unavailableTypes: c.unavailableTypes ?? sample.unavailableTypes,
            createFailed: c.createFailed ?? sample.createFailed
        )
    ))
}

/// C-026 fixture dates: `yyyy-MM-dd` read as UTC, matching how DualSeriesBarChart formats its
/// tick labels — so a fixture date renders as the day it names in any simulator zone.
private let ui2ChartDateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = TimeZone(secondsFromGMT: 0)
    f.dateFormat = "yyyy-MM-dd"
    return f
}()

/// `component.ui2.C-083` — C-083 TabBarButton. See the case in `buildCaptureView`.
@MainActor @inline(never)
private func buildUI2C083(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-083: missing state.component")
    }
    // C-083 §4: `glyph`, `accessibilityLabel` and `active` are required (R-07), so a nil is
    // a fixture bug; `glyph` must be a library glyph. `onTap` is a no-op in the view.
    guard let ui2C083GlyphRaw = c.glyph else {
        throw ViewRegistryError.unknownView("component.ui2.C-083: missing props.glyph")
    }
    guard let ui2C083Glyph = MakeReadyUI.GlyphName(rawValue: ui2C083GlyphRaw) else {
        throw ViewRegistryError.unknownView("component.ui2.C-083: props.glyph \"\(ui2C083GlyphRaw)\" is not a library glyph")
    }
    guard let ui2C083Label = c.accessibilityLabel else {
        throw ViewRegistryError.unknownView("component.ui2.C-083: missing props.accessibilityLabel")
    }
    guard let ui2C083Active = c.active else {
        throw ViewRegistryError.unknownView("component.ui2.C-083: missing props.active")
    }
    return declareCase(
        MakeReadyUI.TabBarButton(
            glyph: ui2C083Glyph,
            accessibilityLabel: ui2C083Label,
            active: ui2C083Active
        ),
        // C-083 §2: minimum width 54 (16 + 22 + 16) — the designed symbol width. Margin
        // and ground live here (R-16).
        PreviewFrame(width: 54)
    )
}

@MainActor @inline(never)
private func buildUI2C085(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-085: missing state.component")
    }
    // C-085 §4: `kind`, `title` and `trailing` are required (R-07), so a nil is a fixture bug;
    // `description` and `imageURL` default to nil. `onTap` / `onRemove` are no-ops in a still capture.
    // `book` carries its §4 `dotToken` (a colour token's member name), so it is built from
    // `props.dotToken`; every plain case decodes by name.
    let ui2C085Kind: MakeReadyUI.SearchResultRow.Kind
    if c.kind == "book" {
        guard let dotToken = c.dotToken else {
            throw ViewRegistryError.unknownView("component.ui2.C-085: kind book needs props.dotToken")
        }
        ui2C085Kind = .book(dotToken: dotToken)
    } else if let kind = c.kind.flatMap(MakeReadyUI.SearchResultRow.Kind.init(rawValue:)) {
        ui2C085Kind = kind
    } else {
        throw ViewRegistryError.unknownView(
            "component.ui2.C-085: props.kind must be member|media|program|group|lesson|event|post|photo|book|verse")
    }
    guard let ui2C085Title = c.title else {
        throw ViewRegistryError.unknownView("component.ui2.C-085: props.title is required")
    }
    guard let ui2C085Trailing = c.trailing?.stringValue.flatMap(MakeReadyUI.SearchResultRow.Trailing.init(rawValue:)) else {
        throw ViewRegistryError.unknownView("component.ui2.C-085: props.trailing must be remove|none")
    }
    // Seed the image synchronously, same mechanism and same reason as the C-033 case. A URL that
    // cannot load (`photo-with-failed-image`) is not seeded, so the row shows its §2 fallback.
    let ui2C085ImageURL = c.imageURL.flatMap(URL.init(string:))
    if let photoURL = ui2C085ImageURL, photoURL.scheme?.hasPrefix("http") == true,
       let data = try? Data(contentsOf: photoURL), let image = UIImage(data: data) {
        MakeReadyUI.Ui2ImageCache.shared.seed(image, for: photoURL)
    }
    return declareCase(
        MakeReadyUI.SearchResultRow(
            kind: ui2C085Kind,
            title: ui2C085Title,
            description: c.description,
            imageURL: ui2C085ImageURL,
            trailing: ui2C085Trailing
        ),
        // C-085 §1: the instance is 408 wide on search-home — the master width. Margin and
        // ground live here (R-16).
        PreviewFrame(width: 408)
    )
}

@MainActor @inline(never)
private func buildUI2C086(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-086: missing state.component")
    }
    // C-086 §4: `pendingType` is required but optional-typed — a missing key is `nil`
    // (interactive, §3 default); a present one must be an ActivityType case. `onSelect` is a
    // no-op in a still capture. Out of line for the same stack-frame reason as C-083.
    let ui2C086Pending: MakeReadyUI.ActivityTypeGrid.ActivityType?
    if let raw = c.pendingType {
        guard let type = MakeReadyUI.ActivityTypeGrid.ActivityType(rawValue: raw) else {
            throw ViewRegistryError.unknownView(
                "component.ui2.C-086: props.pendingType must be bibleVerse|text|video|youtube|write|poll")
        }
        ui2C086Pending = type
    } else {
        ui2C086Pending = nil
    }
    // C-086 §4: `unavailableTypes` defaults to `[]`; every name must be an ActivityType case.
    let ui2C086Unavailable = try (c.unavailableTypes ?? []).map { raw -> MakeReadyUI.ActivityTypeGrid.ActivityType in
        guard let type = MakeReadyUI.ActivityTypeGrid.ActivityType(rawValue: raw) else {
            throw ViewRegistryError.unknownView(
                "component.ui2.C-086: props.unavailableTypes entries must be bibleVerse|text|video|youtube|write|poll")
        }
        return type
    }
    return declareCase(
        MakeReadyUI.ActivityTypeGrid(pendingType: ui2C086Pending, unavailableTypes: Set(ui2C086Unavailable)),
        // C-086 §2: "Designed at 408 wide" — the master width; the height (556) follows from
        // it. Margin and ground live here (R-16).
        PreviewFrame(width: 408)
    )
}

/// `component.ui2.C-088` — C-088 SectionDivider. See the case in `buildCaptureView`.
@MainActor @inline(never)
private func buildUI2C088(_ fixture: CaptureFixture) throws -> AnyView {
    // C-088 §4: no props, so `state.component` carries nothing to decode and is not required.
    // Out of line for the same stack-frame reason as C-083.
    declareCase(
        MakeReadyUI.SectionDivider(),
        // C-088 §2: "408 pt on study-program-home" — the master width. Margin and ground live
        // here (R-16).
        PreviewFrame(width: 408)
    )
}

/// `component.ui2.C-089` — C-089 InviteStatusRow. Out of line for the same stack-frame reason
/// as C-083.
@MainActor @inline(never)
private func buildUI2C089(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-089: missing state.component")
    }
    // C-089 §4: `recipient`, `status`, `groupName` and `date` are required with no default
    // (R-07) — a nil is a fixture bug, not a value to guess. `onTap` is a no-op in the view.
    guard let ui2C089Recipient = c.recipient else {
        throw ViewRegistryError.unknownView("component.ui2.C-089: props.recipient is required")
    }
    guard let ui2C089StatusRaw = c.status,
          let ui2C089Status = MakeReadyUI.InviteStatusRow.Status(rawValue: ui2C089StatusRaw) else {
        throw ViewRegistryError.unknownView("component.ui2.C-089: props.status must be sent|requested|accepted|rejected|expired")
    }
    guard let ui2C089GroupName = c.groupName else {
        throw ViewRegistryError.unknownView("component.ui2.C-089: props.groupName is required")
    }
    guard let ui2C089Date = c.date?.string else {
        throw ViewRegistryError.unknownView("component.ui2.C-089: props.date is required")
    }
    return declareCase(
        MakeReadyUI.InviteStatusRow(
            recipient: ui2C089Recipient,
            status: ui2C089Status,
            groupName: ui2C089GroupName,
            date: ui2C089Date
        ),
        // C-089 §2: "fills the width it is given (408 in the frame)" — the master width.
        // Margin and ground live here (R-16).
        PreviewFrame(width: 408)
    )
}

/// `screen.2.0.home-kpi-picker` — the home-kpi-picker screen preview. Out of line for the same
/// stack-frame reason as C-083: it composes C-090 KPIPickerRow, whose body type is deep.
@MainActor @inline(never)
private func buildScreenHomeKpiPicker(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.home-kpi-picker: missing state.component")
    }
    // A missing field takes this build's `populated` sample (the preview linked to the frozen
    // frame `design-14`), single-sourced on the screen's State.
    let sample = MakeReadyUI.HomeKpiPickerScreen.State.populated
    // The canvas is the harness's (CaptureRunner's `screen.*` branch) — the bare screen here.
    return AnyView(MakeReadyUI.HomeKpiPickerScreen(
        state: .init(
            kpiNames: c.kpiNames ?? sample.kpiNames,
            kpiDescriptions: c.kpiDescriptions ?? sample.kpiDescriptions,
            kpiSeries: c.kpiSeries ?? sample.kpiSeries,
            kpiAverageLabels: c.kpiAverageLabels ?? sample.kpiAverageLabels,
            kpiValues: c.kpiValues ?? sample.kpiValues,
            kpiTrendDirections: c.kpiTrendDirections ?? sample.kpiTrendDirections,
            kpiTrendPolarities: c.kpiTrendPolarities ?? sample.kpiTrendPolarities,
            kpiTrendLabels: c.kpiTrendLabels ?? sample.kpiTrendLabels
        )
    ))
}

/// `screen.2.0.login` — the Login screen preview (D5: Screens/Auth/LoginScreen.swift). Out of
/// line with the other screen cases so its type metadata resolves without the inline builder's
/// Debug stack frame beneath it.
@MainActor @inline(never)
private func buildScreenLogin(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.login: missing state.component")
    }
    // A missing field takes this build's `idle` sample (the preview linked to the frozen frame
    // `default`), single-sourced on the screen's State.
    let sample = MakeReadyUI.LoginScreen.State.idle
    // The canvas is the harness's (CaptureRunner's `screen.*` branch) — the bare screen here.
    return AnyView(MakeReadyUI.LoginScreen(
        state: .init(
            authenticating: c.authenticating ?? sample.authenticating,
            errorMessage: c.errorMessage ?? sample.errorMessage
        )
    ))
}

/// `component.ui2.C-090` — the KPIPickerRow preview. Out of line for the same stack-frame
/// reason as C-083: it composes C-023 RailCard, whose body type is deep.
@MainActor @inline(never)
private func buildUI2C090(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-090: missing state.component")
    }
    // C-090 §4: every prop is required (R-07) except `averageLabel` (nil = average line only)
    // and `onAdd` (no-op default in the view) — a nil anywhere else is a fixture bug, not a
    // value to guess. All nine names already decode on `CaptureComponent` under the
    // contract's own names and types (C-023 / C-024 added them), so no field was added.
    guard let ui2C090Name = c.name else {
        throw ViewRegistryError.unknownView("component.ui2.C-090: props.name is required")
    }
    guard let ui2C090Description = c.description else {
        throw ViewRegistryError.unknownView("component.ui2.C-090: props.description is required")
    }
    guard let ui2C090Series = c.series else {
        throw ViewRegistryError.unknownView("component.ui2.C-090: props.series is required")
    }
    guard let ui2C090Value = c.value else {
        throw ViewRegistryError.unknownView("component.ui2.C-090: props.value is required")
    }
    // `trendDirection` / `trendPolarity` take C-077's value sets, cited by §4: an unknown
    // value throws rather than rendering a plausible arrow.
    guard let ui2C090DirectionRaw = c.trendDirection,
          let ui2C090Direction = MakeReadyUI.TrendIndicator.Direction(rawValue: ui2C090DirectionRaw) else {
        throw ViewRegistryError.unknownView("component.ui2.C-090: props.trendDirection must be up|down|neutral")
    }
    guard let ui2C090PolarityRaw = c.trendPolarity,
          let ui2C090Polarity = MakeReadyUI.TrendIndicator.Polarity(rawValue: ui2C090PolarityRaw) else {
        throw ViewRegistryError.unknownView(
            "component.ui2.C-090: props.trendPolarity must be positive|negative|neutral"
        )
    }
    guard let ui2C090TrendLabel = c.trendLabel else {
        throw ViewRegistryError.unknownView("component.ui2.C-090: props.trendLabel is required")
    }
    return declareCase(
        MakeReadyUI.KPIPickerRow(
            name: ui2C090Name,
            description: ui2C090Description,
            series: ui2C090Series,
            averageLabel: c.averageLabel,
            value: ui2C090Value,
            trendDirection: ui2C090Direction,
            trendPolarity: ui2C090Polarity,
            trendLabel: ui2C090TrendLabel
        ),
        // C-090 §2: "On home-kpi-picker the row gets the list's inner width (page − 32 = 408
        // on the 440pt reference device)" — the master width. Margin and ground live here
        // (R-16); the row itself is transparent (note 2026-10-06T13:07:44.019Z).
        PreviewFrame(width: 408)
    )
}

/// `component.ui2.C-104` — the AuthProviderButton preview. Out of line as every case since
/// C-083 is (the stack-frame reason): it composes C-076 ActivitySpinner.
@MainActor @inline(never)
private func buildUI2C104(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-104: missing state.component")
    }
    // C-104 §4: `provider` is required (R-07) — a nil is a fixture bug, not a value to guess —
    // and takes the enum's one case; `loading` defaults to false (the design shows the idle
    // tile); `onTap` is the view's no-op default. §3 `pressed` is ephemeral (R-02) and has no
    // prop to set, so `google-pressed` renders the tile at rest, as C-082's does.
    guard let ui2C104ProviderRaw = c.provider else {
        throw ViewRegistryError.unknownView("component.ui2.C-104: props.provider is required")
    }
    let ui2C104Provider: MakeReadyUI.AuthProviderButton.Provider
    switch ui2C104ProviderRaw {
    case "google": ui2C104Provider = .google
    default:
        throw ViewRegistryError.unknownView("component.ui2.C-104: props.provider must be google")
    }
    return declareCase(
        MakeReadyUI.AuthProviderButton(provider: ui2C104Provider, loading: c.loading ?? false)
            // C-076 inside: the drawn frame is phase 0; with animations off its spin lands
            // back on phase 0, as C-076's own case does.
            .transaction { $0.disablesAnimations = true },
        // C-104 §2: intrinsic 96×96 on both axes — no master width; the call site supplies the
        // page margin and the ground only (R-16), centred as login §2 centres the stack.
        PreviewFrame(intrinsic: true)
    )
}

/// `component.ui2.C-102` — the IconButton preview. Out of line for the same stack-frame reason
/// as C-083.
@MainActor @inline(never)
private func buildUI2C102(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-102: missing state.component")
    }
    // C-102 §4 (R-07): `glyph`, `tone`, `style`, `selected` and `accessibilityLabel` are
    // required — a nil is a fixture bug, not a value to guess. `isDisabled` defaults to false
    // (SPEC D9); `onTap` is the view's no-op default. §3 `pressed` is ephemeral (R-02, OQ-C-102-5) and has no prop to set, so it
    // renders at rest, as C-082's does. Every prop reuses an existing field under §4's name.
    guard let ui2C102GlyphRaw = c.glyph else {
        throw ViewRegistryError.unknownView("component.ui2.C-102: props.glyph is required")
    }
    guard let ui2C102Glyph = MakeReadyUI.GlyphName(rawValue: ui2C102GlyphRaw) else {
        throw ViewRegistryError.unknownView("component.ui2.C-102: props.glyph \"\(ui2C102GlyphRaw)\" is not a library glyph")
    }
    guard let ui2C102Tone = c.tone.flatMap(MakeReadyUI.IconButton.Tone.init(rawValue:)) else {
        throw ViewRegistryError.unknownView("component.ui2.C-102: props.tone must be default|destructive")
    }
    guard let ui2C102Style = c.style?.stringValue.flatMap(MakeReadyUI.IconButton.Style.init(rawValue:)) else {
        throw ViewRegistryError.unknownView("component.ui2.C-102: props.style must be outlined|plain")
    }
    guard let ui2C102Selected = c.selected?.boolValue else {
        throw ViewRegistryError.unknownView("component.ui2.C-102: props.selected is required")
    }
    guard let ui2C102Label = c.accessibilityLabel else {
        throw ViewRegistryError.unknownView("component.ui2.C-102: props.accessibilityLabel is required")
    }
    return declareCase(
        MakeReadyUI.IconButton(
            glyph: ui2C102Glyph,
            tone: ui2C102Tone,
            style: ui2C102Style,
            selected: ui2C102Selected,
            accessibilityLabel: ui2C102Label,
            isDisabled: c.isDisabled ?? false
        ),
        // No master width: §2 fixes the control at 34×34 and the host positions it, so the
        // call site adds only the page margin and the ground (R-16).
        PreviewFrame(intrinsic: true)
    )
}

/// `component.ui2.C-092` — the CanvasTextObject preview. Out of line for the same stack-frame
/// reason as C-083.
@MainActor @inline(never)
private func buildUI2C092(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-092: missing state.component")
    }
    // C-092 §4 (R-07): `text`, `size` and `editing` are required — a nil is a fixture bug,
    // not a value to guess. Every other prop takes the contract's default; the callbacks are the
    // view's no-ops.
    guard let ui2C092Text = c.text else {
        throw ViewRegistryError.unknownView("component.ui2.C-092: props.text is required")
    }
    let ui2C092Font: MakeReadyUI.CanvasTextObject.Font
    switch c.font {
    case "display": ui2C092Font = .display
    case nil, "sans": ui2C092Font = .sans
    case "serif": ui2C092Font = .serif
    case "mono": ui2C092Font = .mono
    case "classic": ui2C092Font = .classic
    default:
        throw ViewRegistryError.unknownView("component.ui2.C-092: props.font must be display|sans|serif|mono|classic")
    }
    let ui2C092Mode: MakeReadyUI.CanvasTextObject.Mode
    switch c.mode {
    case nil, "editor": ui2C092Mode = .editor
    case "viewer": ui2C092Mode = .viewer
    case let other?:
        throw ViewRegistryError.unknownView("component.ui2.C-092: props.mode \"\(other)\" must be editor|viewer")
    }
    let ui2C092Weight: MakeReadyUI.CanvasTextObject.Weight
    switch c.weight {
    case nil, "bold": ui2C092Weight = .bold
    case "medium": ui2C092Weight = .medium
    case "regular": ui2C092Weight = .regular
    case let other?:
        throw ViewRegistryError.unknownView("component.ui2.C-092: props.weight \"\(other)\" must be regular|medium|bold")
    }
    let ui2C092Marks = try ui2TextMarks(c.marks ?? [], view: "component.ui2.C-092")
    guard let ui2C092Size = c.size?.doubleValue else {
        throw ViewRegistryError.unknownView("component.ui2.C-092: props.size (points) is required")
    }
    guard let ui2C092Editing = c.editing else {
        throw ViewRegistryError.unknownView("component.ui2.C-092: props.editing is required")
    }
    // `color` arrives as a token row name (the §3 rows cite `color-text-primary`) or a #rrggbb
    // swatch value (C-096's per-screen literals); absent = the contract's `Token.textPrimary`.
    let ui2C092Color: Color
    switch c.color {
    case nil, "color-text-primary": ui2C092Color = MakeReadyUI.Token.textPrimary
    case let raw?:
        let hex = raw.hasPrefix("#") ? String(raw.dropFirst()) : raw
        guard hex.count == 6, let rgb = UInt32(hex, radix: 16) else {
            throw ViewRegistryError.unknownView("component.ui2.C-092: props.color \"\(raw)\" must be color-text-primary or #rrggbb")
        }
        ui2C092Color = Color(
            red: Double((rgb >> 16) & 0xff) / 255,
            green: Double((rgb >> 8) & 0xff) / 255,
            blue: Double(rgb & 0xff) / 255
        )
    }
    let ui2C092Alignment: MakeReadyUI.CanvasTextObject.Alignment
    switch c.alignment {
    case nil, "center": ui2C092Alignment = .center
    case "left": ui2C092Alignment = .left
    case "right": ui2C092Alignment = .right
    case let other?:
        throw ViewRegistryError.unknownView("component.ui2.C-092: props.alignment \"\(other)\" must be center|left|right")
    }
    let ui2C092Label: MakeReadyUI.CanvasTextObject.Label
    switch c.label {
    case nil, "none": ui2C092Label = .none
    case "solidDark": ui2C092Label = .solidDark
    case "solidLight": ui2C092Label = .solidLight
    case let other?:
        throw ViewRegistryError.unknownView("component.ui2.C-092: props.label \"\(other)\" must be none|solidDark|solidLight")
    }
    let ui2C092ListStyle: MakeReadyUI.CanvasTextObject.ListStyle
    switch c.listStyle {
    case nil, "none": ui2C092ListStyle = .none
    case "bullet": ui2C092ListStyle = .bullet
    case "numbered": ui2C092ListStyle = .numbered
    case "bibleVerse": ui2C092ListStyle = .bibleVerse
    case let other?:
        throw ViewRegistryError.unknownView("component.ui2.C-092: props.listStyle \"\(other)\" must be none|bullet|numbered|bibleVerse")
    }
    let ui2C092VerseNumbers: MakeReadyUI.CanvasTextObject.VerseNumbers
    switch c.verseNumbers {
    case nil, "inline": ui2C092VerseNumbers = .inline
    case "gutter": ui2C092VerseNumbers = .gutter
    case "hidden": ui2C092VerseNumbers = .hidden
    case let other?:
        throw ViewRegistryError.unknownView("component.ui2.C-092: props.verseNumbers \"\(other)\" must be gutter|hidden|inline")
    }
    let ui2C092AnimationKind: MakeReadyUI.CanvasTextObject.Animation.Kind
    switch c.animation {
    case nil, "none": ui2C092AnimationKind = .none
    case "typewriter": ui2C092AnimationKind = .typewriter
    case "pop": ui2C092AnimationKind = .pop
    case "jump": ui2C092AnimationKind = .jump
    case let other?:
        throw ViewRegistryError.unknownView("component.ui2.C-092: props.animation \"\(other)\" must be none|typewriter|pop|jump")
    }
    let ui2C092Effect: MakeReadyUI.CanvasTextObject.Effect
    switch c.effect {
    case nil, "none": ui2C092Effect = .none
    case "sparkle": ui2C092Effect = .sparkle
    case "neon": ui2C092Effect = .neon
    case "shimmer": ui2C092Effect = .shimmer
    case "pixel": ui2C092Effect = .pixel
    case let other?:
        throw ViewRegistryError.unknownView("component.ui2.C-092: props.effect \"\(other)\" must be none|sparkle|neon|shimmer|pixel")
    }
    let ui2C092Reference = c.reference.map { r in
        MakeReadyUI.CanvasTextObject.Reference(
            start: .init(
                book: r.start.book, chapter: r.start.chapter, verse: r.start.verse,
                isPartial: r.start.isPartial ?? false
            ),
            end: r.end.map {
                .init(book: $0.book, chapter: $0.chapter, verse: $0.verse, isPartial: $0.isPartial ?? false)
            }
        )
    }
    var ui2C092Transform = MakeReadyUI.CanvasTextObject.Transform.identity
    if let t = c.transform {
        if let p = t.position { ui2C092Transform.position = CGPoint(x: p.x, y: p.y) }
        if let scale = t.scale { ui2C092Transform.scale = scale }
        if let rotation = t.rotation { ui2C092Transform.rotation = .degrees(rotation) }
        ui2C092Transform.width = t.width.map { CGFloat($0) }
    }
    // §4 `highlights`: UTF-16 offsets, passed straight through (the view clamps them, D7).
    let ui2C092Highlights: [MakeReadyUI.CanvasTextObject.TextRange] = (c.highlights ?? []).map {
        .init(start: $0.start, end: $0.end, note: nil)
    }
    // §4 `animationStart`: the host's clock. The harness key says how long it has been running.
    let ui2C092Start = c.animationElapsed.map { Date().addingTimeInterval(-$0) }
    // A committed object's scale and rotation draw outside its layout box (§2 Transform); the
    // call site gives the turned block room so the capture does not clip it.
    let ui2C092Turned = !ui2C092Editing && !(c.pageLaidOut ?? false) && ui2C092Transform != .identity
    return declareCase(
        MakeReadyUI.CanvasTextObject(
            text: ui2C092Text,
            mode: ui2C092Mode,
            font: ui2C092Font,
            weight: ui2C092Weight,
            size: CGFloat(ui2C092Size),
            lineHeight: c.lineHeight.map { CGFloat($0) },
            color: ui2C092Color,
            alignment: ui2C092Alignment,
            label: ui2C092Label,
            listStyle: ui2C092ListStyle,
            startNumber: c.startNumber ?? 1,
            verseNumbers: ui2C092VerseNumbers,
            reference: ui2C092Reference,
            marks: ui2C092Marks,
            animation: .init(kind: ui2C092AnimationKind, loop: c.animationLoop ?? false),
            animationStart: ui2C092Start,
            effect: ui2C092Effect,
            transform: ui2C092Transform,
            pageLaidOut: c.pageLaidOut ?? false,
            editing: ui2C092Editing,
            isLocked: c.isLocked ?? false,
            isHighlighting: c.isHighlighting ?? false,
            highlights: ui2C092Highlights
        )
        .padding(.vertical, ui2C092Turned ? CGFloat(ui2C092Size) * ui2C092Transform.scale * 1.5 : 0),
        // C-092 §2 Width & wrapping: with `transform.width` nil the block fills C-091's edit slot,
        // 392 wu on the 440 canvas (FLAGGED LITERAL — the 24 wu inset is C-091's). The master width, margin and ground live here (R-16).
        PreviewFrame(width: 392)
    )
}

/// `component.ui2.C-093` — the TextSizeSlider preview. Out of line for the same stack-frame reason
/// as C-083.
@MainActor @inline(never)
private func buildUI2C093(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-093: missing state.component")
    }
    // C-093 §4: `value` is required (R-07 — the frame's 50 % is sample state, §1 deviation 1), so a
    // nil is a fixture bug, not a value to guess. `onChange` is the view's no-op default.
    // The shared `value` field is `String?` (C-022/C-043/C-090's) and may not be retyped, so the
    // fixture carries C-093's CGFloat as a numeric string, parsed here.
    guard let ui2C093Raw = c.value, let ui2C093Value = Double(ui2C093Raw) else {
        throw ViewRegistryError.unknownView("component.ui2.C-093: props.value (0…1) is required")
    }
    return declareCase(
        MakeReadyUI.TextSizeSlider(value: CGFloat(ui2C093Value)),
        // C-093 §2: the frame is 20 × 263.5pt, intrinsic — the master width is the track's own.
        PreviewFrame(width: 20, height: 263.5)
    )
}

/// `component.ui2.C-084` — the TabBar preview. Out of line for the same stack-frame reason as
/// C-083.
@MainActor @inline(never)
private func buildUI2C084(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-084: missing state.component")
    }
    // C-084 §4: `selected` is required but optional-typed. A missing or null value is `nil`,
    // the none-selected state. Any other value must be a `Tab` case. `onSelect` and `onAdd`
    // are no-ops in the view.
    let ui2C084Selected: MakeReadyUI.TabBar.Tab?
    switch c.selected?.stringValue {
    case nil: ui2C084Selected = nil
    case "home": ui2C084Selected = .home
    case "calendar": ui2C084Selected = .calendar
    case "search": ui2C084Selected = .search
    case "profile": ui2C084Selected = .profile
    case let other?:
        throw ViewRegistryError.unknownView("component.ui2.C-084: props.selected \"\(other)\" must be home|calendar|search|profile|null")
    }
    return AnyView(
        MakeReadyUI.TabBar(selected: ui2C084Selected)
        // C-084 §2: 440 on the capture device, the master width. OQ-C-084-003: the bar owns
        // its own pageMargin insets and fill, so there is no extra call-site margin. A 440 bar
        // plus a 16pt margin would overflow the 440pt device.
        .frame(width: 440)
        .frame(maxWidth: .infinity)
        .background(MakeReadyUI.Token.layoutBackground)
    )
}

@MainActor @inline(never)
private func buildUI2C037(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-037: missing state.component")
    }
    // C-037 §4: `subject`, `title`, `detail` and `trailing` are required (no contract
    // default), so a nil is a fixture bug. `description`/`count`/`imageURL`/`initials`
    // default to nil and `chips` to []; `onTap` (nil = inert) and `onCancel` (no-op) have no
    // render effect in a still capture.
    let ui2C037Subject: MakeReadyUI.ListResultRow.Subject
    switch c.subject {
    case "member": ui2C037Subject = .member
    case "group": ui2C037Subject = .group
    case "program": ui2C037Subject = .program
    default:
        throw ViewRegistryError.unknownView("component.ui2.C-037: props.subject must be member|group|program")
    }
    guard let ui2C037Title = c.title else {
        throw ViewRegistryError.unknownView("component.ui2.C-037: props.title is required")
    }
    let ui2C037Detail: MakeReadyUI.ListResultRow.Detail
    switch c.detail {
    case "text": ui2C037Detail = .text
    case "chips": ui2C037Detail = .chips
    default:
        throw ViewRegistryError.unknownView("component.ui2.C-037: props.detail must be text|chips")
    }
    let ui2C037Trailing: MakeReadyUI.ListResultRow.Trailing
    switch c.trailing?.stringValue {
    case "chevron": ui2C037Trailing = .chevron
    case "cancel": ui2C037Trailing = .cancel
    case "none": ui2C037Trailing = .none
    default:
        throw ViewRegistryError.unknownView("component.ui2.C-037: props.trailing must be chevron|cancel|none")
    }
    // C-037 §4 `selection` defaults to `.none` (the list form); "`trailing` must be `none` when
    // `selection ≠ none`", so any other pairing is a fixture bug.
    let ui2C037Selection: MakeReadyUI.ListResultRow.Selection
    switch c.selection?.stringValue ?? "none" {
    case "none": ui2C037Selection = .none
    case "unselected": ui2C037Selection = .unselected
    case "selected": ui2C037Selection = .selected
    default:
        throw ViewRegistryError.unknownView("component.ui2.C-037: props.selection must be none|unselected|selected")
    }
    if ui2C037Selection != .none, ui2C037Trailing != .none {
        throw ViewRegistryError.unknownView("component.ui2.C-037: props.trailing must be none when selection is not none")
    }
    // Each `chips` entry is a C-043 MetaChip's own §4 props, spelled as C-043 §4 spells them
    // (`state`, `labelPosition`) with C-043's defaults (C-037 §4; OQ-C-037-002).
    var ui2C037Chips: [MakeReadyUI.ListResultRow.Chip] = []
    for (index, item) in (c.chips ?? []).enumerated() {
        guard let value = item.value else {
            throw ViewRegistryError.unknownView("component.ui2.C-037: chips[\(index)].value is required")
        }
        // C-043 §4 renamed `purple` → `accent` (OQ-C-043-5) and `align: left|right` →
        // `labelPosition: trailing|leading` (OQ-C-043-1); C-037 §4 now spells it `labelPosition`.
        let state: MakeReadyUI.MetaChip.State
        switch item.state ?? "default" {
        case "default": state = .default
        case "accent", "purple": state = .accent
        case "complete": state = .complete
        case "highlighted": state = .highlighted
        case "muted": state = .muted
        default:
            throw ViewRegistryError.unknownView(
                "component.ui2.C-037: chips[\(index)].state must be default|accent|complete|highlighted|muted")
        }
        let labelPosition: MakeReadyUI.MetaChip.LabelPosition
        switch item.labelPosition ?? "trailing" {
        case "trailing": labelPosition = .trailing
        case "leading": labelPosition = .leading
        default:
            throw ViewRegistryError.unknownView(
                "component.ui2.C-037: chips[\(index)].labelPosition must be trailing|leading")
        }
        ui2C037Chips.append(.init(value: value, label: item.label, state: state, labelPosition: labelPosition))
    }
    // Seed the photo synchronously so the snapshot's single layout pass can render it —
    // same mechanism and same reason as the C-033 / C-038 / C-054 cases above.
    let ui2C037ImageURL = c.imageURL.flatMap(URL.init(string:))
    if let photoURL = ui2C037ImageURL, photoURL.scheme?.hasPrefix("http") == true,
       let data = try? Data(contentsOf: photoURL), let image = UIImage(data: data) {
        MakeReadyUI.Ui2ImageCache.shared.seed(image, for: photoURL)
    }
    return declareCase(
        MakeReadyUI.ListResultRow(
            subject: ui2C037Subject,
            title: ui2C037Title,
            detail: ui2C037Detail,
            description: c.description,
            count: c.count,
            chips: ui2C037Chips,
            trailing: ui2C037Trailing,
            selection: ui2C037Selection,
            imageURL: ui2C037ImageURL,
            initials: c.initials
        ),
        // C-037 deviation 1 (OQ-C-037-5): "the row fills its container; width is not a
        // variant (the sheet's 382 vs consumers' 408 is the sheet cell)" — the consumers'
        // 408 is the master width; width, margin and ground live here.
        PreviewFrame(width: 408)
    )
}


/// `component.ui2.C-091` — the ActivityCanvas preview. Out of line for the same stack-frame reason
/// as C-083.
@MainActor @inline(never)
private func buildUI2C091(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-091: missing state.component")
    }
    // C-091 §4 (R-07): `background`, `mode` and `content` are required — a nil is a fixture bug,
    // not a value to guess. Every other prop takes its §4 default; the callbacks are the view's no-ops.
    guard let ui2C091Ground = c.background else {
        throw ViewRegistryError.unknownView("component.ui2.C-091: props.background is required ({color, image?, wash?})")
    }
    var ui2C091Image: MakeReadyUI.ActivityCanvas<AnyView>.Background.Image?
    if let image = ui2C091Ground.image {
        guard let url = URL(string: image.imageURL) else {
            throw ViewRegistryError.unknownView("component.ui2.C-091: props.background.image.imageURL is not a URL")
        }
        // Seed the image synchronously so the snapshot's single layout pass can render it — same
        // mechanism and same reason as the C-033 / C-037 cases. An unreachable URL leaves the
        // canvas on `background.color`, which is the contract's own until-resolved look.
        if url.scheme?.hasPrefix("http") == true,
           let data = try? Data(contentsOf: url), let picture = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(picture, for: url)
        }
        ui2C091Image = .init(imageURL: url, focal: CGPoint(x: image.focal.x, y: image.focal.y))
    }
    var ui2C091Wash: MakeReadyUI.ActivityCanvas<AnyView>.Background.Wash?
    if let wash = ui2C091Ground.wash {
        ui2C091Wash = .init(color: try ui2C091Color(wash.color), opacity: wash.opacity)
    }
    // §4 `background.gradient` (default nil): `hidden` absent = false (the app's own decoding).
    var ui2C091Gradient: MakeReadyUI.ActivityCanvas<AnyView>.Background.Gradient?
    if let gradient = ui2C091Ground.gradient {
        ui2C091Gradient = .init(
            base: try ui2C091Color(gradient.base),
            hidden: gradient.hidden ?? false,
            blobs: try gradient.blobs.map { .init(x: $0.x, y: $0.y, r: $0.r, color: try ui2C091Color($0.color)) }
        )
    }
    let ui2C091Background = MakeReadyUI.ActivityCanvas<AnyView>.Background(
        color: try ui2C091Color(ui2C091Ground.color),
        gradient: ui2C091Gradient,
        image: ui2C091Image,
        wash: ui2C091Wash
    )
    let ui2C091Mode: MakeReadyUI.ActivityCanvas<AnyView>.Mode
    switch c.mode {
    case "idle": ui2C091Mode = .idle
    case "editing": ui2C091Mode = .editing
    case "highlighting": ui2C091Mode = .highlighting
    case "manipulating": ui2C091Mode = .manipulating
    case "viewer": ui2C091Mode = .viewer
    default:
        throw ViewRegistryError.unknownView("component.ui2.C-091: props.mode must be idle|editing|highlighting|manipulating|viewer")
    }
    let ui2C091DeleteTarget: MakeReadyUI.ActivityCanvas<AnyView>.DeleteTarget?
    switch c.deleteTarget {
    case nil: ui2C091DeleteTarget = nil
    case "visible": ui2C091DeleteTarget = .visible
    case "armed": ui2C091DeleteTarget = .armed
    case let other?:
        throw ViewRegistryError.unknownView("component.ui2.C-091: props.deleteTarget \"\(other)\" must be visible|armed")
    }
    let ui2C091Anchor: MakeReadyUI.ActivityCanvas<AnyView>.VerticalAnchor
    switch c.verticalAnchor {
    case nil, "center": ui2C091Anchor = .center
    case "top": ui2C091Anchor = .top
    case let other?:
        throw ViewRegistryError.unknownView("component.ui2.C-091: props.verticalAnchor \"\(other)\" must be center|top")
    }
    var ui2C091Extent: ClosedRange<CGFloat>?
    if let extent = c.contentExtent {
        guard extent.count == 2, extent[0] <= extent[1] else {
            throw ViewRegistryError.unknownView("component.ui2.C-091: props.contentExtent must be [top, bottom]")
        }
        ui2C091Extent = CGFloat(extent[0])...CGFloat(extent[1])
    }
    let ui2C091Handles = c.widthHandles.map { handles in
        MakeReadyUI.ActivityCanvas<AnyView>.WidthHandles(
            frame: CGRect(x: handles.frame.x, y: handles.frame.y, width: handles.frame.width, height: handles.frame.height),
            rotation: .degrees(handles.rotation ?? 0)
        )
    }
    guard let ui2C091Children = c.content?.children else {
        throw ViewRegistryError.unknownView("component.ui2.C-091: props.content is required ([] for an empty slot)")
    }
    let ui2C091Slot = try ui2C091Children.enumerated().map { index, child in
        try ui2C091Child(child, index: index)
    }
    // §2 Sizing: V, the viewport height the screen gives the canvas, is carried in `__frameHeight`.
    guard let ui2C091Height = c.__frameHeight else {
        throw ViewRegistryError.unknownView("component.ui2.C-091: __frameHeight (the viewport height) is required")
    }
    return declareCase(
        MakeReadyUI.ActivityCanvas<AnyView>(
            background: ui2C091Background,
            mode: ui2C091Mode,
            content: {
                AnyView(ZStack(alignment: .topLeading) {
                    ForEach(Array(ui2C091Slot.enumerated()), id: \.offset) { _, child in child }
                })
            },
            centerGuide: c.centerGuide ?? false,
            deleteTarget: ui2C091DeleteTarget,
            verticalAnchor: ui2C091Anchor,
            contentExtent: ui2C091Extent,
            reservedZones: c.reservedZones ?? false,
            pinnedAction: c.pinnedAction ?? false,
            widthHandles: ui2C091Handles,
            scrollOffset: CGFloat(c.scrollOffset ?? 0)
        ),
        // C-091 §2: 440 wide on the edit frames — the device width, so no page margin (the
        // C-084 precedent); the ground is the canvas's own.
        PreviewFrame(width: 440, height: CGFloat(ui2C091Height), margin: 0)
    )
}

/// One `content` child of C-091, built through its own registry view with its own §4 props and
/// placed where the screen places it.
@MainActor
private func ui2C091Child(_ child: CaptureUI2CanvasChild, index: Int) throws -> AnyView {
    let at = CGPoint(x: child.x ?? 0, y: child.y ?? 0)
    switch child.component {
    case "C-092":
        guard let text = child.text, let size = child.size, let editing = child.editing else {
            throw ViewRegistryError.unknownView("component.ui2.C-091: content[\(index)] C-092 needs text, size, editing")
        }
        let font: MakeReadyUI.CanvasTextObject.Font
        switch child.font {
        case "display": font = .display
        case nil, "sans": font = .sans
        case "serif": font = .serif
        case "mono": font = .mono
        case "classic": font = .classic
        default:
            throw ViewRegistryError.unknownView("component.ui2.C-091: content[\(index)] C-092 font must be display|sans|serif|mono|classic")
        }
        var transform = MakeReadyUI.CanvasTextObject.Transform.identity
        if let t = child.transform {
            if let p = t.position { transform.position = CGPoint(x: p.x, y: p.y) }
            if let scale = t.scale { transform.scale = scale }
            if let rotation = t.rotation { transform.rotation = .degrees(rotation) }
            transform.width = t.width.map { CGFloat($0) }
        }
        let alignment: MakeReadyUI.CanvasTextObject.Alignment
        switch child.alignment {
        case nil, "center": alignment = .center
        case "left": alignment = .left
        case "right": alignment = .right
        case let other?:
            throw ViewRegistryError.unknownView("component.ui2.C-091: content[\(index)] C-092 alignment \"\(other)\" must be center|left|right")
        }
        let listStyle: MakeReadyUI.CanvasTextObject.ListStyle
        switch child.listStyle {
        case nil, "none": listStyle = .none
        case "bullet": listStyle = .bullet
        case "numbered": listStyle = .numbered
        case "bibleVerse": listStyle = .bibleVerse
        case let other?:
            throw ViewRegistryError.unknownView("component.ui2.C-091: content[\(index)] C-092 listStyle \"\(other)\" must be none|bullet|numbered|bibleVerse")
        }
        let highlights: [MakeReadyUI.CanvasTextObject.TextRange] = (child.highlights ?? []).map {
            .init(start: $0.start, end: $0.end, note: nil)
        }
        let objectMode: MakeReadyUI.CanvasTextObject.Mode
        switch child.mode {
        case nil, "editor": objectMode = .editor
        case "viewer": objectMode = .viewer
        case let other?:
            throw ViewRegistryError.unknownView("component.ui2.C-091: content[\(index)] C-092 mode \"\(other)\" must be editor|viewer")
        }
        let object = MakeReadyUI.CanvasTextObject(
            text: text,
            mode: objectMode,
            font: font,
            size: CGFloat(size),
            alignment: alignment,
            listStyle: listStyle,
            transform: transform,
            editing: editing,
            highlights: highlights
        )
        if editing {
            // The edit slot: the screen's x / y / width (§2 layer 4).
            return AnyView(object.frame(width: child.width.map { CGFloat($0) }).offset(x: at.x, y: at.y))
        }
        // A committed object sits at its own transform's centre (C-092 never offsets itself).
        return AnyView(object.frame(width: child.width.map { CGFloat($0) }).position(transform.position))
    case "C-093":
        guard let value = child.value else {
            throw ViewRegistryError.unknownView("component.ui2.C-091: content[\(index)] C-093 needs value")
        }
        // §2 layer 2: fixed screen furniture — `x` / `y` are against the viewport.
        return AnyView(MakeReadyUI.ActivityCanvasViewportFixed { MakeReadyUI.TextSizeSlider(value: CGFloat(value)).offset(x: at.x, y: at.y) })
    case "C-102":
        guard let raw = child.glyph, let glyph = MakeReadyUI.GlyphName(rawValue: raw),
              let tone = child.tone.flatMap(MakeReadyUI.IconButton.Tone.init(rawValue:)),
              let style = child.style.flatMap(MakeReadyUI.IconButton.Style.init(rawValue:)),
              let selected = child.selected, let label = child.accessibilityLabel else {
            throw ViewRegistryError.unknownView("component.ui2.C-091: content[\(index)] C-102 needs glyph, tone, style, selected, accessibilityLabel")
        }
        return AnyView(
            MakeReadyUI.ActivityCanvasViewportFixed {
                MakeReadyUI.IconButton(glyph: glyph, tone: tone, style: style, selected: selected, accessibilityLabel: label)
                    .offset(x: at.x, y: at.y)
            }
        )
    case "C-105":
        guard let label = child.label else {
            throw ViewRegistryError.unknownView("component.ui2.C-091: content[\(index)] C-105 needs label")
        }
        let leading = try child.leadingGlyph.map { raw -> MakeReadyUI.GlyphName in
            guard let name = MakeReadyUI.GlyphName(rawValue: raw) else {
                throw ViewRegistryError.unknownView("component.ui2.C-091: content[\(index)] C-105 leadingGlyph \"\(raw)\" is not a library glyph")
            }
            return name
        }
        return AnyView(MakeReadyUI.ActivityCanvasViewportFixed { MakeReadyUI.Button(label: label, leadingGlyph: leading).offset(x: at.x, y: at.y) })
    default:
        throw ViewRegistryError.unknownView("component.ui2.C-091: content[\(index)].component must be C-092|C-093|C-102|C-105")
    }
}

/// C-091 `background` colours in a fixture: the tokens §2 names, or a #rrggbb swatch.
private func ui2C091Color(_ raw: String) throws -> Color {
    switch raw {
    case "color-background-alt": return MakeReadyUI.Token.backgroundAlt
    case "color-activity-slide-placeholder": return MakeReadyUI.Token.activitySlidePlaceholder
    default:
        guard let swatch = ui2C091Hex(raw) else {
            throw ViewRegistryError.unknownView("component.ui2.C-091: colour \"\(raw)\" must be a §2 token name or #rrggbb")
        }
        return swatch
    }
}

/// A #rrggbb swatch → Color, without `Color(hex:)` (reserved for Colors.swift).
private func ui2C091Hex(_ raw: String) -> Color? {
    let hex = raw.hasPrefix("#") ? String(raw.dropFirst()) : raw
    guard hex.count == 6, let rgb = UInt32(hex, radix: 16) else { return nil }
    return Color(
        red: Double((rgb >> 16) & 0xff) / 255,
        green: Double((rgb >> 8) & 0xff) / 255,
        blue: Double(rgb & 0xff) / 255
    )
}


private func makeUI2ChartDate(_ raw: String?) -> Date? {
    guard let raw else { return nil }
    return ui2ChartDateFormatter.date(from: raw)
}


/// `screen.2.0.request-detail` — the request-detail screen preview. Routed from
/// `buildCaptureView` (out of line for the same stack-frame reason as C-083).
@MainActor @inline(never)
private func buildScreenRequestDetail(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.request-detail: missing state.component")
    }
    // A missing field takes this build's `pending` sample (the preview linked to the frozen
    // frame `default`), single-sourced on the screen's State.
    let sample = MakeReadyUI.RequestDetailScreen.State.pending
    let groupPhotoURL = c.groupPhotoURL ?? sample.groupPhotoURL
    // C-038 photo inside C-037: the fixture names the image by URL and the harness resolves the
    // bytes into the preview module's cache (the home-dashboard seam) — the view performs no I/O.
    if let url = URL(string: groupPhotoURL), url.scheme?.hasPrefix("http") == true,
       MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
       let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
        MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
    }
    // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
    // max(its height, the content's length), under the top safe area — the bare screen here.
    return AnyView(MakeReadyUI.RequestDetailScreen(
        state: .init(
            phone: c.phone ?? sample.phone,
            requestDate: c.requestDate ?? sample.requestDate,
            requestTime: c.requestTime ?? sample.requestTime,
            groupName: c.groupName ?? sample.groupName,
            groupPhotoURL: groupPhotoURL,
            status: c.status ?? sample.status,
            statusDate: c.statusDate ?? sample.statusDate,
            loading: c.loading ?? sample.loading,
            eventDates: c.eventDates ?? sample.eventDates,
            eventTexts: c.eventTexts ?? sample.eventTexts,
            eventHighlights: c.eventHighlights ?? sample.eventHighlights,
            responding: c.responding ?? sample.responding
        )
    ))
}

/// `screen.2.0.enrollment-select-group` — the enrollment-select-group screen preview. Routed
/// from `buildCaptureViewPart10` (out of line for the same stack-frame reason as C-083).
@MainActor @inline(never)
private func buildScreenEnrollmentSelectGroup(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.enrollment-select-group: missing state.component")
    }
    // A missing field takes this build's `selected` sample (the preview linked to the frozen
    // frame `group-selected`), single-sourced on the screen's State.
    let sample = MakeReadyUI.EnrollmentSelectGroupScreen.State.selected
    let photoURLs = c.groupPhotoURLs ?? sample.groupPhotoURLs
    // C-038 photos inside C-037: the fixture names each image by URL and the harness resolves the
    // bytes into the preview module's cache (the home-dashboard seam) — the view performs no I/O.
    for raw in photoURLs {
        if let url = URL(string: raw), url.scheme?.hasPrefix("http") == true,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
        }
    }
    // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
    // max(its height, the content's length), under the top safe area — the bare screen here.
    return AnyView(MakeReadyUI.EnrollmentSelectGroupScreen(
        state: .init(
            searchText: c.searchText ?? sample.searchText,
            orgFilterVisible: c.orgFilterVisible ?? sample.orgFilterVisible,
            orgFilterLabel: c.orgFilterLabel ?? sample.orgFilterLabel,
            leaderFilterLabel: c.leaderFilterLabel ?? sample.leaderFilterLabel,
            groupNames: c.groupNames ?? sample.groupNames,
            groupPhotoURLs: photoURLs,
            groupLeaderNames: c.groupLeaderNames ?? sample.groupLeaderNames,
            groupMemberCounts: c.groupMemberCounts ?? sample.groupMemberCounts,
            groupEnrollmentCounts: c.groupEnrollmentCounts ?? sample.groupEnrollmentCounts,
            selectedIndex: c.selectedIndex ?? sample.selectedIndex,
            loading: c.loading ?? sample.loading,
            failed: c.failed ?? sample.failed,
            groupUnavailable: c.groupUnavailable ?? sample.groupUnavailable
        )
    ))
}

/// `screen.2.0.enrollment-select-program` — the enrollment program-picker screen preview.
@MainActor @inline(never)
private func buildScreenEnrollmentSelectProgram(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.enrollment-select-program: missing state.component")
    }
    // A missing field takes this build's `selected` sample (the preview linked to the frozen
    // frame `program-selected`), single-sourced on the screen's State.
    let sample = MakeReadyUI.EnrollmentSelectProgramScreen.State.selected
    let coverURLs = c.programCoverURLs ?? sample.programCoverURLs
    // C-038 covers inside C-037: the fixture names each image by URL and the harness resolves the
    // bytes into the preview module's cache (the home-dashboard seam) — the view performs no I/O.
    for raw in coverURLs {
        if let url = URL(string: raw), url.scheme?.hasPrefix("http") == true,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
        }
    }
    // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
    // max(its height, the content's length), under the top safe area — the bare screen here.
    return AnyView(MakeReadyUI.EnrollmentSelectProgramScreen(
        state: .init(
            searchText: c.searchText ?? sample.searchText,
            orgFilterVisible: c.orgFilterVisible ?? sample.orgFilterVisible,
            orgFilterLabel: c.orgFilterLabel ?? sample.orgFilterLabel,
            leaderFilterLabel: c.leaderFilterLabel ?? sample.leaderFilterLabel,
            programTitles: c.programTitles ?? sample.programTitles,
            programCoverURLs: coverURLs,
            programCreatedLabels: c.programCreatedLabels ?? sample.programCreatedLabels,
            programDayCounts: c.programDayCounts ?? sample.programDayCounts,
            programCompletedCounts: c.programCompletedCounts ?? sample.programCompletedCounts,
            selectedIndex: c.selectedIndex ?? sample.selectedIndex,
            loading: c.loading ?? sample.loading,
            programUnavailable: c.programUnavailable ?? sample.programUnavailable
        )
    ))
}

/// `screen.2.0.enrollment-select-invite-time` — the enrollment invite-time picker screen preview.
@MainActor @inline(never)
private func buildScreenEnrollmentSelectInviteTime(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.enrollment-select-invite-time: missing state.component")
    }
    // A missing field takes this build's `set` sample (§3 state 2, the frame `default`'s 07:00),
    // single-sourced on the screen's State.
    let sample = MakeReadyUI.EnrollmentSelectInviteTimeScreen.State.set
    // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
    // max(its height, the content's length), under the top safe area — the bare screen here.
    return AnyView(MakeReadyUI.EnrollmentSelectInviteTimeScreen(
        state: .init(smsTime: c.smsTime ?? sample.smsTime)
    ))
}

/// `screen.2.0.enrollment-select-sync` — the enrollment sync-picker screen preview. Routed from
/// `buildCaptureViewPart10` (out of line for the same stack-frame reason as C-083).
@MainActor @inline(never)
private func buildScreenEnrollmentSelectSync(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.enrollment-select-sync: missing state.component")
    }
    // A missing field takes this build's `stay-in-sync` sample (the preview linked to the frozen
    // frame `stay-in-sync`), single-sourced on the screen's State.
    let sample = MakeReadyUI.EnrollmentSelectSyncScreen.State.stayInSync
    // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
    // max(its height, the content's length), under the top safe area — the bare screen here.
    return AnyView(MakeReadyUI.EnrollmentSelectSyncScreen(
        state: .init(syncMode: c.syncMode ?? sample.syncMode)
    ))
}

/// `screen.2.0.enrollment-select-access` — the enrollment accessibility-picker screen preview.
/// Routed from `buildCaptureViewPart10` (out of line for the same stack-frame reason as C-083).
@MainActor @inline(never)
private func buildScreenEnrollmentSelectAccess(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.enrollment-select-access: missing state.component")
    }
    // A missing field takes this build's `one-at-a-time` sample (the preview linked to the frozen
    // frame `one-at-a-time`), single-sourced on the screen's State.
    let sample = MakeReadyUI.EnrollmentSelectAccessScreen.State.oneAtATime
    // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
    // max(its height, the content's length), under the top safe area — the bare screen here.
    return AnyView(MakeReadyUI.EnrollmentSelectAccessScreen(
        state: .init(lessonAccess: c.lessonAccess ?? sample.lessonAccess)
    ))
}

/// `screen.2.0.enrollment-select-schedule` — the enrollment schedule-picker screen preview.
/// Routed from `buildCaptureViewPart10` (out of line for the same stack-frame reason as C-083).
@MainActor @inline(never)
private func buildScreenEnrollmentSelectSchedule(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.enrollment-select-schedule: missing state.component")
    }
    // A missing field takes this build's `no-start` sample (the preview linked to the frozen
    // frame `date-range`), single-sourced on the screen's State.
    let sample = MakeReadyUI.EnrollmentSelectScheduleScreen.State.noStart
    // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
    // max(its height, the content's length), under the top safe area — the bare screen here.
    return AnyView(MakeReadyUI.EnrollmentSelectScheduleScreen(
        state: .init(
            programChosen: c.programChosen ?? sample.programChosen,
            lessonCount: c.lessonCount ?? sample.lessonCount,
            today: c.today?.stringValue ?? sample.today,
            startDate: c.startDate ?? sample.startDate,
            enabledDays: c.enabledDays?.indices ?? sample.enabledDays,
            overriddenDates: c.overriddenDates ?? sample.overriddenDates,
            existingLessonDates: c.existingLessonDates ?? sample.existingLessonDates,
            prompt: c.prompt ?? sample.prompt
        )
    ))
}

/// `component.ui2.C-127` — C-127 ScheduleSummaryFooter. See the case in `buildCaptureViewPart10`.
@MainActor @inline(never)
private func buildUI2C127(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-127: missing state.component")
    }
    // C-127 §4 (R-07): `enabledDays` is required — a nil is a fixture bug, not a value to guess.
    // `dateRange` is `ClosedRange<Date>?` whose nil IS "no start date" (§3 `no-start`), read as
    // C-128 reads `startDate`: a null (or §3's literal "nil") is nil, otherwise §3's own spelling
    // `yyyy-MM-dd...yyyy-MM-dd`. Dates read in the device's time zone (the C-113 formatter), so a
    // start of day never shifts. `onEnabledDaysChange` is the view's no-op default.
    var dateRange: ClosedRange<Date>?
    if let rangeRaw = c.dateRange, rangeRaw != "nil" {
        let ends = rangeRaw.components(separatedBy: "...")
        guard ends.count == 2,
              let start = ui2C113DateFormatter.date(from: ends[0]),
              let end = ui2C113DateFormatter.date(from: ends[1]),
              start <= end else {
            throw ViewRegistryError.unknownView("component.ui2.C-127: props.dateRange \"\(rangeRaw)\" is not yyyy-MM-dd...yyyy-MM-dd")
        }
        dateRange = start...end
    }
    guard let enabledRaw = c.enabledDays else {
        throw ViewRegistryError.unknownView("component.ui2.C-127: props.enabledDays is required (weekday names)")
    }
    let weekdays = MakeReadyUI.ScheduleSummaryFooter.Weekday.allCases
    let enabledDays = Set(try enabledRaw.map { index -> MakeReadyUI.ScheduleSummaryFooter.Weekday in
        guard weekdays.indices.contains(index) else {
            throw ViewRegistryError.unknownView("component.ui2.C-127: props.enabledDays has an index outside 0…6")
        }
        return weekdays[index]
    })
    return declareCase(
        MakeReadyUI.ScheduleSummaryFooter(dateRange: dateRange, enabledDays: enabledDays),
        // C-127 §1: the frozen raster is 440×94 — the footer's 320-wide row centred in the full
        // device width, with the screen's 16pt inset (page margin) on every side.
        PreviewFrame(width: 408)
    )
}

/// `component.ui2.C-125` — C-125 EnrollmentProgressHeader. See the case in `buildCaptureViewPart10`.
@MainActor @inline(never)
private func buildUI2C125(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-125: missing state.component")
    }
    // C-125 §4 (R-07): `completedSteps` and `totalSteps` are required — a nil is a fixture bug,
    // not a value to guess. `groupName`, `groupImageURL` and `groupInitials` are optional types
    // whose nil is meaningful (no group / no photo / no initials).
    guard let completedSteps = c.completedSteps else {
        throw ViewRegistryError.unknownView("component.ui2.C-125: props.completedSteps is required")
    }
    guard let totalSteps = c.totalSteps else {
        throw ViewRegistryError.unknownView("component.ui2.C-125: props.totalSteps is required")
    }
    let groupImageURL = c.groupImageURL.flatMap(URL.init(string:))
    // Seed the photo synchronously so the snapshot's single layout pass can render it —
    // same mechanism and same reason as the C-038 case.
    if let photoURL = groupImageURL, photoURL.scheme?.hasPrefix("http") == true,
       MakeReadyUI.Ui2ImageCache.shared.image(for: photoURL) == nil,
       let data = try? Data(contentsOf: photoURL), let image = UIImage(data: data) {
        MakeReadyUI.Ui2ImageCache.shared.seed(image, for: photoURL)
    }
    return declareCase(
        MakeReadyUI.EnrollmentProgressHeader(
            groupName: c.groupName,
            groupImageURL: groupImageURL,
            groupInitials: c.groupInitials,
            completedSteps: completedSteps,
            totalSteps: totalSteps
        ),
        // C-125 §2: "full width (376 in every design)"; height intrinsic (287).
        PreviewFrame(width: 376)
    )
}

/// `component.ui2.C-123` — C-123 TaskDisc. See the case in `buildCaptureViewPart10`.
@MainActor @inline(never)
private func buildUI2C123(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-123: missing state.component")
    }
    // C-123 §4 (R-07): `look` is required — a nil is a fixture bug, not a value to guess. Each
    // case's associated values are required too, except `photo`'s `imageURL`, whose nil IS the
    // unresolved look (OQ-C-123-001).
    guard let raw = c.look else {
        throw ViewRegistryError.unknownView("component.ui2.C-123: props.look is required")
    }
    func need(_ value: String?, _ label: String) throws -> String {
        guard let value else {
            throw ViewRegistryError.unknownView("component.ui2.C-123: look.\(label) is required for kind \(raw.kind)")
        }
        return value
    }
    let look: MakeReadyUI.TaskDisc.Look
    switch raw.kind {
    case "glyph":
        let name = try need(raw.glyph, "glyph")
        guard let glyph = MakeReadyUI.GlyphName(rawValue: name) else {
            throw ViewRegistryError.unknownView("component.ui2.C-123: look.glyph \"\(name)\" is not a library glyph")
        }
        look = .glyph(glyph)
    case "check":
        look = .check
    case "photo":
        let imageURL = raw.imageURL.flatMap(URL.init(string:))
        // Seed the photo synchronously so the snapshot's single layout pass can render it —
        // same mechanism and same reason as the C-038 case.
        if let photoURL = imageURL, photoURL.scheme?.hasPrefix("http") == true,
           MakeReadyUI.Ui2ImageCache.shared.image(for: photoURL) == nil,
           let data = try? Data(contentsOf: photoURL), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: photoURL)
        }
        look = .photo(imageURL: imageURL)
    case "date":
        guard let today = raw.today else {
            throw ViewRegistryError.unknownView("component.ui2.C-123: look.today is required for kind date")
        }
        look = .date(weekday: try need(raw.weekday, "weekday"), month: try need(raw.month, "month"),
                     day: try need(raw.day, "day"), today: today)
    case "time":
        look = .time(time: try need(raw.time, "time"), period: try need(raw.period, "period"))
    case "syncOn":
        look = .syncOn
    case "syncOff":
        look = .syncOff
    case "all":
        look = .all
    case "one":
        look = .one
    default:
        throw ViewRegistryError.unknownView("component.ui2.C-123: look.kind \"\(raw.kind)\" is not a §4 case")
    }
    return declareCase(
        MakeReadyUI.TaskDisc(look: look),
        // C-123 §2: the disc states its own 64×64 size — it hugs its content, no master width.
        PreviewFrame(alignment: .leading, intrinsic: true)
    )
}

/// `component.ui2.C-124` — C-124 ChecklistStepRow. See the case in `buildCaptureViewPart10`.
@MainActor @inline(never)
private func buildUI2C124(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-124: missing state.component")
    }
    // C-124 §4: `disc`, `title`, `description` and `status` are required — a nil is a fixture
    // bug, not a value to guess. `disabled` and `onTap` take R-03's defaults.
    guard let raw = c.disc else {
        throw ViewRegistryError.unknownView("component.ui2.C-124: props.disc is required")
    }
    guard let title = c.title else {
        throw ViewRegistryError.unknownView("component.ui2.C-124: props.title is required")
    }
    guard let description = c.description else {
        throw ViewRegistryError.unknownView("component.ui2.C-124: props.description is required")
    }
    guard let rawStatus = c.status, let status = MakeReadyUI.ChecklistStepRow.Status(rawValue: rawStatus) else {
        throw ViewRegistryError.unknownView("component.ui2.C-124: props.status must be todo | done")
    }
    return declareCase(
        MakeReadyUI.ChecklistStepRow(
            disc: try decodeUI2TaskDiscLook(raw, key: "component.ui2.C-124", prop: "disc"),
            title: title,
            description: description,
            status: status,
            // C-124 §4 `disabled`: R-03's `false` default when absent (CaptureFixture's C-047 field).
            disabled: c.disabled ?? false
        ),
        // C-124 §2: "fills the width it is given (408 in the frame)".
        PreviewFrame(width: 408)
    )
}

/// C-123 §4 `TaskDisc.Look` from its fixture encoding (`{"kind": "<case>", …}`) — the same
/// decoding `buildUI2C123` does inline, for a consumer that passes the look through (C-124 `disc`).
@MainActor
private func decodeUI2TaskDiscLook(_ raw: CaptureUI2TaskDiscLook, key: String, prop: String) throws -> MakeReadyUI.TaskDisc.Look {
    func need(_ value: String?, _ label: String) throws -> String {
        guard let value else {
            throw ViewRegistryError.unknownView("\(key): \(prop).\(label) is required for kind \(raw.kind)")
        }
        return value
    }
    switch raw.kind {
    case "glyph":
        let name = try need(raw.glyph, "glyph")
        guard let glyph = MakeReadyUI.GlyphName(rawValue: name) else {
            throw ViewRegistryError.unknownView("\(key): \(prop).glyph \"\(name)\" is not a library glyph")
        }
        return .glyph(glyph)
    case "check":
        return .check
    case "photo":
        let imageURL = raw.imageURL.flatMap(URL.init(string:))
        // Seed the photo synchronously so the snapshot's single layout pass can render it —
        // same mechanism and same reason as the C-038 / C-123 cases.
        if let photoURL = imageURL, photoURL.scheme?.hasPrefix("http") == true,
           MakeReadyUI.Ui2ImageCache.shared.image(for: photoURL) == nil,
           let data = try? Data(contentsOf: photoURL), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: photoURL)
        }
        return .photo(imageURL: imageURL)
    case "date":
        guard let today = raw.today else {
            throw ViewRegistryError.unknownView("\(key): \(prop).today is required for kind date")
        }
        return .date(weekday: try need(raw.weekday, "weekday"), month: try need(raw.month, "month"),
                     day: try need(raw.day, "day"), today: today)
    case "time":
        return .time(time: try need(raw.time, "time"), period: try need(raw.period, "period"))
    case "syncOn":
        return .syncOn
    case "syncOff":
        return .syncOff
    case "all":
        return .all
    case "one":
        return .one
    default:
        throw ViewRegistryError.unknownView("\(key): \(prop).kind \"\(raw.kind)\" is not a C-123 §4 case")
    }
}

/// `screen.2.0.groups-enroll-program` — the Enrollment checklist screen preview. Routed from
/// `buildCaptureViewPart10` (out of line for the same stack-frame reason as C-083).
@MainActor @inline(never)
private func buildScreenGroupsEnrollProgram(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.groups-enroll-program: missing state.component")
    }
    // A missing field takes this build's `empty` sample (§3's first state, 0/6), single-sourced
    // on the screen's State.
    let sample = MakeReadyUI.GroupsEnrollProgramScreen.State.empty
    // The canvas is the harness's (CaptureRunner's `screen.*` branch): devices[0]'s width ×
    // max(its height, the content's length), under the top safe area — the bare screen here.
    // C-109 renders settled in captures (§4: `animated` false in capture).
    return AnyView(MakeReadyUI.GroupsEnrollProgramScreen(
        state: .init(
            phase: c.phase ?? sample.phase,
            groupName: c.groupName ?? sample.groupName,
            groupInitials: c.groupInitials ?? sample.groupInitials,
            groupImageURL: c.groupImageURL ?? sample.groupImageURL,
            groupCreatedOn: c.groupCreatedOn ?? sample.groupCreatedOn,
            groupActiveMembers: c.groupActiveMembers ?? sample.groupActiveMembers,
            programName: c.programName ?? sample.programName,
            programDescription: c.programDescription ?? sample.programDescription,
            programImageURL: c.programImageURL ?? sample.programImageURL,
            scheduleStartWeekday: c.scheduleStartWeekday ?? sample.scheduleStartWeekday,
            scheduleStartMonth: c.scheduleStartMonth ?? sample.scheduleStartMonth,
            scheduleStartDay: c.scheduleStartDay ?? sample.scheduleStartDay,
            scheduleStartToday: c.scheduleStartToday ?? sample.scheduleStartToday,
            scheduleWeekdays: c.scheduleWeekdays ?? sample.scheduleWeekdays,
            scheduleEndDate: c.scheduleEndDate ?? sample.scheduleEndDate,
            smsTime: c.smsTime ?? sample.smsTime,
            syncMode: c.syncMode ?? sample.syncMode,
            lessonAccess: c.lessonAccess ?? sample.lessonAccess,
            groupIneligibleMessage: c.groupIneligibleMessage ?? sample.groupIneligibleMessage,
            scheduleWarningMessage: c.scheduleWarningMessage ?? sample.scheduleWarningMessage
        ),
        confirmationAnimated: false,
        // §3 `discardable`: a non-nil `onDiscard` draws the Discard enrollment button.
        onDiscard: c.discardable == true ? {} : nil
    ))
}

/// `screen.2.0.video-editor` — the Video Editor screen preview. See the case in `buildCaptureViewPart13`.
@MainActor @inline(never)
private func buildScreenVideoEditor(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.video-editor: missing state.component")
    }
    typealias Editor = MakeReadyUI.VideoEditorScreen.State
    func bad(_ what: String) -> ViewRegistryError {
        ViewRegistryError.unknownView("screen.2.0.video-editor: props.\(what) is not a known value")
    }
    func style(_ s: CaptureUI2EditorStyle) throws -> Editor.Style {
        guard let label = Editor.Style.Label(rawValue: s.label),
              let alignment = Editor.Style.Alignment(rawValue: s.alignment) else { throw bad("style") }
        return .init(font: s.font, weight: s.weight, size: s.size, color: s.color, label: label, alignment: alignment)
    }
    let sample = Editor()
    guard let captions = Editor.Captions(rawValue: c.captions ?? "none") else { throw bad("captions") }
    guard let confirm = Editor.Confirm(rawValue: c.confirm ?? "none") else { throw bad("confirm") }
    guard let openTool = Editor.Tool(rawValue: c.openTool ?? "") else { throw bad("openTool") }
    let layers: [Editor.Layer] = try (c.layers ?? []).map { layer in
        guard let kind = Editor.Layer.Kind(rawValue: layer.kind) else { throw bad("layers.kind") }
        return .init(
            id: layer.id, kind: kind, text: layer.text, style: try style(layer.style),
            centre: CGPoint(x: layer.centreX, y: layer.centreY), scale: layer.scale ?? 1,
            rotation: layer.rotation ?? 0, startMs: layer.startMs, endMs: layer.endMs
        )
    }
    let textTool = try c.textTool.map {
        Editor.TextTool(text: $0.text, style: try style($0.style), stylePanels: $0.stylePanels)
    }
    // The still and the filmstrip, resolved into the preview module's cache — the view performs no network.
    for raw in (c.filmstrip ?? []) + [c.stillImageURL ?? ""] where !raw.isEmpty {
        guard let url = URL(string: raw), MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
              let data = try? Data(contentsOf: url), let image = UIImage(data: data) else { continue }
        MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
    }
    return AnyView(MakeReadyUI.VideoEditorScreen(state: .init(
        layers: layers,
        selectedID: c.selectedID,
        playheadMs: c.playheadMs ?? sample.playheadMs,
        durationMs: c.durationMs ?? sample.durationMs,
        playing: c.playing ?? sample.playing,
        frameAspectRatio: c.frameAspectRatio ?? sample.frameAspectRatio,
        filmstrip: c.filmstrip ?? sample.filmstrip,
        stillImageURL: c.stillImageURL ?? sample.stillImageURL,
        canUndo: c.canUndo ?? sample.canUndo,
        canSplit: c.canSplit ?? sample.canSplit,
        captions: captions,
        captionsReason: c.captionsReason ?? sample.captionsReason,
        limitMessage: c.limitMessage ?? sample.limitMessage,
        textTool: textTool,
        confirm: confirm,
        openTool: openTool,
        manipulatingID: c.manipulatingID ?? sample.manipulatingID
    )))
}

/// Namespace for the capture registry's introspection.
enum ViewRegistry {
    /// Every top-level key `buildCaptureView` renders (SPEC D30: 2.0 only).
    static let registeredKeys: [String] = [
        "component.ui2.C-037",
        "component.ui2.C-083",
        "component.ui2.C-084",
        "component.ui2.C-085",
        "component.ui2.C-086",
        "component.ui2.C-088",
        "component.ui2.C-089",
        "component.ui2.C-090",
        "component.ui2.C-092",
        "component.ui2.C-093",
        "component.ui2.C-104",
        "screen.2.0.home-kpi-picker",
        "screen.2.0.login",
        "screen.2.0.request-detail",
        "component.ui2.C-045",
        "component.ui2.C-040",
        "component.ui2.C-024",
        "component.ui2.C-021",
        "component.ui2.C-026",
        "component.ui2.C-034",
        "component.ui2.C-008",
        "component.ui2.C-029",
        "component.ui2.C-030",
        "component.ui2.C-019",
        "component.ui2.C-042",
        "component.ui2.C-066",
        "component.ui2.C-033",
        "component.ui2.C-046",
        "component.ui2.C-038",
        "component.ui2.C-062",
        "component.ui2.C-053",
        "component.ui2.C-027",
        "component.ui2.C-022",
        "component.ui2.C-052",
        "component.ui2.C-057",
        "component.ui2.C-035",
        "component.ui2.C-064",
        "component.ui2.C-047",
        "component.ui2.C-048",
        "component.ui2.C-039",
        "component.ui2.C-028",
        "component.ui2.C-049",
        "component.ui2.C-077",
        "component.ui2.C-051",
        "component.ui2.C-050",
        "component.ui2.C-078",
        "component.ui2.C-070",
        "component.ui2.C-071",
        "component.ui2.C-023",
        "component.ui2.C-031",
        "component.ui2.C-068",
        "component.ui2.C-043",
        "component.ui2.C-076",
        "component.ui2.C-020",
        "screen.2.0.edit-text-single-field",
        "screen.2.0.edit-option-field",
        "screen.2.0.edit-options-custom-field",
        "screen.2.0.edit-text-multi-field",
        "component.ui2.C-032",
        "component.ui2.C-054",
        "component.ui2.C-060",
        "component.ui2.C-079",
        "component.ui2.C-067",
        "component.ui2.C-080",
        "screen.2.0.home-dashboard",
        "component.ui2.C-061",
        "screen.2.0.create-study-program",
        "screen.2.0.create-group",
        "screen.2.0.invite-member",
        "component.ui2.C-065",
        "component.ui2.C-082",
        "component.ui2.C-055",
        "component.ui2.C-059",
        "component.ui2.C-063",
        "component.ui2.C-081",
        "screen.2.0.members-profile",
        "component.ui2.C-036",
        "screen.2.0.members-home",
        "screen.2.0.groups-home",
        "component.ui2.C-058",
        "screen.2.0.activity-new",
        "component.ui2.C-087",
        "screen.2.0.study-program-home",
        "screen.2.0.invite-home",
        "screen.2.0.enrollment-home",
        "screen.2.0.invites-home",
        "screen.2.0.groups-detail",
        "screen.2.0.enrollments-home",
        "screen.2.0.search-home",
        "screen.2.0.activities-editor",
        "screen.2.0.activities-player",
        "screen.2.0.edit-cover",
        "component.ui2.C-102",
        "component.ui2.C-105",
        "component.ui2.C-091",
        "component.ui2.C-095",
        "component.ui2.C-096",
        "component.ui2.C-097",
        "component.ui2.C-094",
        "component.ui2.C-106",
        "component.ui2.C-108",
        "component.ui2.C-107",
        "component.ui2.C-109",
        "component.ui2.C-069",
        "component.ui2.C-110",
        "screen.2.0.study-programs",
        "component.ui2.C-111",
        "screen.2.0.invite-qr",
        "component.ui2.C-114",
        "component.ui2.C-112",
        "component.ui2.C-113",
        "component.ui2.C-115",
        "component.ui2.C-116",
        "component.ui2.C-117",
        "component.ui2.C-118",
        "component.ui2.C-119",
        "component.ui2.C-120",
        "component.ui2.C-121",
        "component.ui2.C-122",
        "component.ui2.C-128",
        "component.ui2.C-126",
        "component.ui2.C-127",
        "screen.2.0.calendar-home",
        "screen.2.0.enrollment-select-group",
        "screen.2.0.enrollment-select-program",
        "screen.2.0.enrollment-select-invite-time",
        "screen.2.0.enrollment-select-sync",
        "screen.2.0.enrollment-select-access",
        "screen.2.0.enrollment-select-schedule",
        "component.ui2.C-125",
        "component.ui2.C-123",
        "component.ui2.C-124",
        "screen.2.0.groups-enroll-program",
        "component.ui2.C-129",
        "screen.2.0.media-home",
        "component.ui2.C-130",
        "component.ui2.C-131",
        "component.ui2.C-132",
        "screen.2.0.library-home",
        "screen.2.0.note-editor",
        "screen.2.0.memo-detail",
        "component.ui2.C-015",
        "screen.2.0.video-detail",
        "component.ui2.C-161",
        "component.ui2.C-162",
        "component.ui2.C-163",
        "screen.2.0.poll-activity",
        "component.ui2.C-165",
        "component.ui2.C-164",
        "screen.2.0.poll-editor",
        "screen.2.0.write-editor",
        "component.ui2.C-166",
        "screen.2.0.write-activity",
        "component.ui2.C-168",
        "component.ui2.C-170",
        "component.ui2.C-167",
        "component.ui2.C-169",
        "screen.2.0.youtube-activity",
        "screen.2.0.youtube-editor",
        "component.ui2.C-171",
        "screen.2.0.activity-sort",
        "screen.2.0.lesson-preview",
        "screen.2.0.edit-lesson",
        "component.ui2.C-173",
        "screen.2.0.cover-editor",
        "component.ui2.C-174",
        "component.ui2.C-176",
        "component.ui2.C-177",
        "screen.2.0.lesson-theme-sheet",
    ]
}

/// `component.ui2.C-130` — C-130 FilterRail. See the case in `buildCaptureViewPart10`.
@MainActor @inline(never)
private func buildUI2C130(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-130: missing state.component")
    }
    // C-130 §4 (R-07): `chips` is the required slot. The fixture lists it as C-035 entries
    // (`type · active · label`, §4 "Fixture (capture)"); each entry renders one C-035 FilterChip,
    // with C-035's own value set for `type` — an unrecognised one throws, as C-035's case does.
    guard let raw = c.chips, !raw.isEmpty else {
        throw ViewRegistryError.unknownView("component.ui2.C-130: props.chips is required and never empty")
    }
    let chips: [(type: MakeReadyUI.FilterChip.ChipType, active: Bool, label: String)] =
        try raw.enumerated().map { index, entry in
            guard let typeRaw = entry.type,
                  let type = MakeReadyUI.FilterChip.ChipType(rawValue: typeRaw),
                  type != .font else {
                throw ViewRegistryError.unknownView("component.ui2.C-130: chips[\(index)].type must be Menu|Button")
            }
            guard let active = entry.active, let label = entry.label else {
                throw ViewRegistryError.unknownView("component.ui2.C-130: chips[\(index)] needs active and label")
            }
            return (type, active, label)
        }
    // §2: the rail fills the width it is given and its 16pt inset is inside its scroll content,
    // so it is captured full-bleed at the 440 device width (no horizontal page margin; the C-106
    // ChipStrip precedent).
    return declareCase(
        MakeReadyUI.FilterRail {
            // No per-chip `.ui2Element` here: the name is ambiguous in this file (MakeReady and
            // MakeReadyUI both declare it), so the chips are named by C-035 itself.
            ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in
                MakeReadyUI.FilterChip(type: chip.type, active: chip.active, label: chip.label)
            }
        },
        PreviewFrame(width: 440, marginEdges: .vertical, alignment: .leading)
    )
}

/// `component.ui2.C-131` — C-131 SearchFilterHeader. See the case in `buildCaptureViewPart10`.
@MainActor @inline(never)
private func buildUI2C131(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-131: missing state.component")
    }
    // C-131 §4 (R-07): `query`, `placeholder`, `placement` and `chips` are required — a nil is a
    // fixture bug, not a value to guess. `onQueryChange` and `onSearchActiveChange` have no render
    // effect and take no-ops.
    guard let query = c.query else {
        throw ViewRegistryError.unknownView("component.ui2.C-131: props.query is required")
    }
    guard let placeholder = c.placeholder else {
        throw ViewRegistryError.unknownView("component.ui2.C-131: props.placeholder is required")
    }
    // §4 `placement` (nested in the generic view, so it is chosen in the call's own context).
    let underShellTopNav: Bool
    switch c.placement {
    case "underShellTopNav": underShellTopNav = true
    case "underScreenHeader": underShellTopNav = false
    default:
        throw ViewRegistryError.unknownView("component.ui2.C-131: props.placement must be underShellTopNav|underScreenHeader")
    }
    // §4 "Fixture (capture)": `chips` as `type · active · label` entries, one C-035 per entry —
    // decoded exactly as C-130's case does.
    guard let raw = c.chips, !raw.isEmpty else {
        throw ViewRegistryError.unknownView("component.ui2.C-131: props.chips is required and never empty")
    }
    let chips: [(type: MakeReadyUI.FilterChip.ChipType, active: Bool, label: String)] =
        try raw.enumerated().map { index, entry in
            guard let typeRaw = entry.type,
                  let type = MakeReadyUI.FilterChip.ChipType(rawValue: typeRaw),
                  type != .font else {
                throw ViewRegistryError.unknownView("component.ui2.C-131: chips[\(index)].type must be Menu|Button")
            }
            guard let active = entry.active, let label = entry.label else {
                throw ViewRegistryError.unknownView("component.ui2.C-131: chips[\(index)] needs active and label")
            }
            return (type, active, label)
        }
    return declareCase(
        MakeReadyUI.SearchFilterHeader(
            query: query,
            onQueryChange: { _ in },
            placeholder: placeholder,
            placement: underShellTopNav ? .underShellTopNav : .underScreenHeader,
            material: c.material ?? true                       // §4: omitted = true (D80)
        ) {
            ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in
                MakeReadyUI.FilterChip(type: chip.type, active: chip.active, label: chip.label)
            }
        },
        // §2: the header fills the full 440 screen width and owns its side insets and material
        // (the R-16 carve-out), so it is captured full-bleed (the C-130 precedent: vertical
        // specimen margin only).
        PreviewFrame(width: 440, marginEdges: .vertical, alignment: .leading)
    )
}

/// `component.ui2.C-129` — C-129 MediaBrowser. See the case in `buildCaptureViewPart10`.
@MainActor @inline(never)
private func buildUI2C129(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-129: missing state.component")
    }
    // C-129 §4 (R-07): `image`, `imageGeneration` and `level` are required, so a nil is a fixture
    // bug, not a value to guess. Every other prop takes §4's default (`hiddenItemID` nil,
    // `frozen` false, `scrollToNewestToken` 0, `timeZone` .current, `refreshing` false), and every
    // callback takes the view's no-op default.
    guard let rawImage = c.image,
          let imageData = rawImage.data(using: .utf8),
          let imageURLs = try? JSONDecoder().decode([String: String].self, from: imageData) else {
        throw ViewRegistryError.unknownView("component.ui2.C-129: props.image is required (a JSON object of image key → catalog URL)")
    }
    guard let generation = c.imageGeneration else {
        throw ViewRegistryError.unknownView("component.ui2.C-129: props.imageGeneration is required")
    }
    guard let rawLevel = c.level, let level = MakeReadyUI.MediaBrowser.Level(rawValue: rawLevel) else {
        throw ViewRegistryError.unknownView("component.ui2.C-129: props.level must be five | eight | fourteen | thirty")
    }
    let timeZone: TimeZone
    if let identifier = c.timeZone {
        guard let zone = TimeZone(identifier: identifier) else {
            throw ViewRegistryError.unknownView("component.ui2.C-129: props.timeZone \"\(identifier)\" is not a time zone")
        }
        timeZone = zone
    } else {
        timeZone = .current
    }
    // Load the catalog images synchronously so the snapshot's single layout pass draws them. This
    // is the C-033 photo-seeding reason: an async load cannot finish inside that pass. The view
    // only ever sees the resolved `image` closure (R-04).
    var images: [String: UIImage] = [:]
    for (key, urlString) in imageURLs {
        guard let url = URL(string: urlString), url.scheme?.hasPrefix("http") == true,
              let data = try? Data(contentsOf: url), let picture = UIImage(data: data) else { continue }
        images[key] = picture
    }
    return declareCase(
        MakeReadyUI.MediaBrowser(
            items: UI2C129SampleLibrary.items,
            // A sample item's id is "<image key>-<NNNN>", so the lookup strips the counter.
            image: { id in
                guard let dash = id.lastIndex(of: "-") else { return nil }
                return images[String(id[..<dash])]
            },
            imageGeneration: generation,
            level: level,
            hiddenItemID: c.hiddenItemID,
            frozen: c.frozen ?? false,
            scrollToNewestToken: c.scrollToNewestToken ?? 0,
            timeZone: timeZone,
            refreshing: c.refreshing ?? false
        ),
        // §2: the grid runs edge to edge and its height is the host's. The frame is the
        // reference recording's 440×956 pt screen, with no margin.
        PreviewFrame(width: 440, height: 956, margin: 0)
    )
}

/// C-129 §3's preview library, built here because ~2,000 items are too many for a preview's
/// props. Per the owner (reference §6): the 13 catalog portraits repeat in a fixed shuffle (never
/// a plain 1–13 loop), and the dates run Jan 2025 → Oct 2026 in UTC, enough items for `thirty` to
/// fill the screen. The month sizes are chosen so that, at rest at the newest end, `fourteen`
/// shows two pills mid push-off and `five` ends on a short row (3 of 5). Deterministic: the same
/// ids every run (the `viewer-open` preview hides "matt-murdock-2041").
private enum UI2C129SampleLibrary {
    static let imageKeys = [
        "barry-allen", "bruce-banner", "bruce-wayne", "clark-kent", "guy-gardner", "hal-jordan",
        "logan", "luke-cage", "matt-murdock", "peter-parker", "steven-strange", "tony-stark",
        "wade-wilson",
    ]
    /// Items per month, Jan 2025 → Oct 2026.
    static let monthCounts = [
        88, 74, 102, 95, 81, 110, 97, 69, 104, 91, 86, 118,
        79, 93, 84, 107, 99, 72, 112, 90, 96, 101,
    ]

    static let labelFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "MMM d, yyyy"
        return f
    }()

    static let items: [MakeReadyUI.MediaBrowser.Item] = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        var dates: [Date] = []
        for (offset, count) in monthCounts.enumerated() {
            let year = 2025 + offset / 12
            let month = offset % 12 + 1
            guard let first = calendar.date(from: DateComponents(year: year, month: month, day: 1, hour: 8)),
                  let days = calendar.range(of: .day, in: .month, for: first)?.count else { continue }
            for k in 0..<count {
                let day = (k * days) / count
                let seconds = (k * 3779) % 36000
                dates.append(first.addingTimeInterval(TimeInterval(day * 86_400 + seconds)))
            }
        }
        // Fixed shuffle: an LCG pick that never repeats the previous image.
        var seed = 12_345
        var previous = -1
        var result: [MakeReadyUI.MediaBrowser.Item] = []
        for (index, date) in dates.enumerated() {
            var pick = 0
            repeat {
                seed = (seed &* 1_103_515_245 &+ 12_345) % 2_147_483_648
                pick = (seed >> 16) % imageKeys.count
            } while pick == previous
            previous = pick
            result.append(MakeReadyUI.MediaBrowser.Item(
                id: "\(imageKeys[pick])-\(String(format: "%04d", index))",
                date: date,
                accessibilityLabel: "Photo, \(labelFormatter.string(from: date))"
            ))
        }
        // OQ-C-129-002 / reference §6: at least one video duration and one favourite at `five`.
        let n = result.count
        func badge(_ index: Int, duration: String? = nil, favorite: Bool = false) {
            let old = result[index]
            result[index] = MakeReadyUI.MediaBrowser.Item(
                id: old.id,
                date: old.date,
                accessibilityLabel: duration == nil ? old.accessibilityLabel
                    : old.accessibilityLabel.replacingOccurrences(of: "Photo", with: "Video"),
                duration: duration ?? old.duration,
                favorite: favorite || old.favorite
            )
        }
        badge(n - 2, duration: "0:35")
        badge(n - 9, duration: "2:22")
        badge(n - 4, favorite: true)
        badge(n - 12, favorite: true)
        return result
    }()
}

/// `screen.2.0.media-home` — the media-home screen preview. See the case beside `component.ui2.C-129`.
@MainActor @inline(never)
private func buildScreenMediaHome(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.media-home: missing state.component")
    }
    // A missing field takes this build's `loaded` sample (§3), single-sourced on the screen's State.
    let sample = MakeReadyUI.MediaHomeScreen.State.loaded
    let phase: MakeReadyUI.MediaHomeScreen.State.Phase
    if let raw = c.phase {
        guard let parsed = MakeReadyUI.MediaHomeScreen.State.Phase(rawValue: raw) else {
            throw ViewRegistryError.unknownView("screen.2.0.media-home: props.phase must be loading | loaded | empty | noResults | failed")
        }
        phase = parsed
    } else {
        phase = sample.phase
    }
    // §3b: `presentation` — dated (default) | collection.
    var presentation = MakeReadyUI.MediaHomeScreen.Presentation.dated
    if let raw = c.presentation {
        guard let parsed = MakeReadyUI.MediaHomeScreen.Presentation(rawValue: raw) else {
            throw ViewRegistryError.unknownView("screen.2.0.media-home: props.presentation must be dated | collection")
        }
        presentation = parsed
    }
    let photoURLs = c.photoURLs ?? sample.photoURLs
    // Seed the preview module's image cache synchronously so the snapshot's single layout pass
    // draws the tiles (the C-033 / C-129 photo-seeding reason). The view only reads the cache.
    for raw in Set(photoURLs) where !raw.isEmpty {
        guard let url = URL(string: raw), url.scheme?.hasPrefix("http") == true,
              MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
              let data = try? Data(contentsOf: url), let image = UIImage(data: data) else { continue }
        MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
    }
    return AnyView(MakeReadyUI.MediaHomeScreen(
        state: .init(
            phase: phase,
            searchText: c.searchText ?? sample.searchText,
            selectedTags: c.selectedTags ?? sample.selectedTags,
            selectedLeaders: c.selectedLeaders ?? sample.selectedLeaders,
            timeOption: c.timeOption ?? sample.timeOption,
            photoURLs: photoURLs,
            photoDates: c.photoDates ?? sample.photoDates,
            photoTitles: c.photoTitles ?? sample.photoTitles,
            hiddenItemID: c.hiddenItemID,
            frozen: c.frozen ?? false,
            refreshing: c.refreshing ?? false,
            sourceLabel: c.sourceLabel,
            sourceActive: c.sourceActive ?? false,
            dateLabelVisible: c.dateLabelVisible,
            searchFocused: c.focused ?? false,            // capture state searchActiveEmpty
            presentation: presentation
        )
    )
    // The harness proposes no height; the screen fills its host, so the capture gives it the
    // device height (956) less the 59pt top inset it draws. (Was the screen's own minHeight, which
    // on device overflowed the space under the TopNav and pushed the row off screen.)
    .frame(minHeight: 897, alignment: .top))
}

/// `component.ui2.C-140` — C-140 BibleVerseReader. See the case in `buildCaptureViewPart11`.
@MainActor @inline(never)
private func buildUI2C140(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-140: missing state.component")
    }
    // C-140 §4 (R-07): every value prop is required, so a nil is a fixture bug — except the two
    // optionals (`selection`, `scrollToVerse`), whose nil is the contract's "none".
    guard let heading = c.chapterHeading else {
        throw ViewRegistryError.unknownView("component.ui2.C-140: props.chapterHeading is required")
    }
    guard let verses = c.verses else {
        throw ViewRegistryError.unknownView("component.ui2.C-140: props.verses is required")
    }
    guard let usedRanges = c.usedRanges else {
        throw ViewRegistryError.unknownView("component.ui2.C-140: props.usedRanges is required")
    }
    guard let copyright = c.copyright else {
        throw ViewRegistryError.unknownView("component.ui2.C-140: props.copyright is required")
    }
    guard let hasPrevious = c.hasPreviousChapter, let hasNext = c.hasNextChapter else {
        throw ViewRegistryError.unknownView("component.ui2.C-140: props.hasPreviousChapter / hasNextChapter are required")
    }
    if c.selection != nil && c.selection?.verseSelection == nil {
        throw ViewRegistryError.unknownView("component.ui2.C-140: props.selection must be a {startVerse, startOffset, endVerse, endOffset} object")
    }
    let range = { (s: CaptureUI2VerseSelection) in
        MakeReadyUI.BibleVerseReader.Selection(
            startVerse: s.startVerse, startOffset: s.startOffset, endVerse: s.endVerse, endOffset: s.endOffset
        )
    }
    return declareCase(
        MakeReadyUI.BibleVerseReader(
            chapterHeading: heading,
            verses: verses.map { MakeReadyUI.BibleVerseReader.Verse(number: $0.number, text: $0.text) },
            selection: c.selection?.verseSelection.map(range),
            usedRanges: usedRanges.map(range),
            copyright: copyright,
            scrollToVerse: c.scrollToVerse,
            hasPreviousChapter: hasPrevious,
            hasNextChapter: hasNext
        ),
        // C-140 §2: the screen insets the reader by `space-page-margin`, so it is 408 wide on the
        // 440 device; it owns its scroll, so its height is what it is given — the bible-reader
        // body under its header and chip row, 760 (no contract height; default, unruled).
        PreviewFrame(width: 408, height: 760)
    )
}

/// `screen.2.0.bible-reader` — the Bible reader screen preview. See the case in
/// `buildCaptureViewPart11`.
@MainActor @inline(never)
private func buildScreenBibleReader(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.bible-reader: missing state.component")
    }
    if c.selection != nil && c.selection?.verseSelection == nil {
        throw ViewRegistryError.unknownView("screen.2.0.bible-reader: props.selection must be a {startVerse, startOffset, endVerse, endOffset} object")
    }
    // A missing field takes this build's `populated` sample (§3's second state), single-sourced
    // on the screen's State. The canvas is the harness's (CaptureRunner's `screen.*` branch).
    let sample = MakeReadyUI.BibleReaderScreen.State.populated
    let range = { (s: CaptureUI2VerseSelection) in
        MakeReadyUI.BibleVerseReader.Selection(
            startVerse: s.startVerse, startOffset: s.startOffset, endVerse: s.endVerse, endOffset: s.endOffset
        )
    }
    return AnyView(MakeReadyUI.BibleReaderScreen(
        state: .init(
            title: c.title ?? sample.title,
            translationCode: c.translationCode ?? sample.translationCode,
            translationLabel: c.translationLabel ?? sample.translationLabel,
            translationCodes: c.translationCodes ?? sample.translationCodes,
            translationNames: c.translationNames ?? sample.translationNames,
            chapterHeading: c.chapterHeading ?? sample.chapterHeading,
            verses: c.verses.map { $0.map { MakeReadyUI.BibleVerseReader.Verse(number: $0.number, text: $0.text) } }
                ?? sample.verses,
            selection: c.selection?.verseSelection.map(range),
            usedRanges: c.usedRanges.map { $0.map(range) } ?? sample.usedRanges,
            copyright: c.copyright ?? sample.copyright,
            scrollToVerse: c.scrollToVerse,
            hasPreviousChapter: c.hasPreviousChapter ?? sample.hasPreviousChapter,
            hasNextChapter: c.hasNextChapter ?? sample.hasNextChapter,
            loading: c.loading ?? sample.loading,
            failed: c.failed ?? sample.failed,
            canSelect: c.canSelect ?? sample.canSelect
        )
    ))
}

/// `screen.2.0.bible-books` — the Bible books screen preview. See the case in
/// `buildCaptureViewPart11`.
@MainActor @inline(never)
private func buildScreenBibleBooks(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.bible-books: missing state.component")
    }
    // A missing field takes this build's `browse` sample (§3's first state), single-sourced on the
    // screen's State. The canvas is the harness's (CaptureRunner's `screen.*` branch).
    let sample = MakeReadyUI.BibleBooksScreen.State.browse
    return AnyView(MakeReadyUI.BibleBooksScreen(
        state: .init(
            translationCode: c.translationCode ?? sample.translationCode,
            translationLabel: c.translationLabel ?? sample.translationLabel,
            translationCodes: c.translationCodes ?? sample.translationCodes,
            translationNames: c.translationNames ?? sample.translationNames,
            query: c.query ?? sample.query,
            searchFocused: c.searchFocused ?? sample.searchFocused,
            oldTestamentNumbers: c.oldTestamentNumbers ?? sample.oldTestamentNumbers,
            oldTestamentLabels: c.oldTestamentLabels ?? sample.oldTestamentLabels,
            oldTestamentFills: c.oldTestamentFills ?? sample.oldTestamentFills,
            newTestamentNumbers: c.newTestamentNumbers ?? sample.newTestamentNumbers,
            newTestamentLabels: c.newTestamentLabels ?? sample.newTestamentLabels,
            newTestamentFills: c.newTestamentFills ?? sample.newTestamentFills,
            usedBooks: c.usedBooks ?? sample.usedBooks,
            recents: c.recents ?? sample.recents,
            bookResultNumbers: c.bookResultNumbers ?? sample.bookResultNumbers,
            bookResultNames: c.bookResultNames ?? sample.bookResultNames,
            bookResultDescriptions: c.bookResultDescriptions ?? sample.bookResultDescriptions,
            bookResultFills: c.bookResultFills ?? sample.bookResultFills,
            verseResultTitles: c.verseResultTitles ?? sample.verseResultTitles,
            verseResultDescriptions: c.verseResultDescriptions ?? sample.verseResultDescriptions,
            searching: c.searching ?? sample.searching,
            searchEmpty: c.searchEmpty ?? sample.searchEmpty
        )
    ))
}

/// `screen.2.0.bible-chapters` — the Bible chapters screen preview. See the case in
/// `buildCaptureViewPart11`.
@MainActor @inline(never)
private func buildScreenBibleChapters(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.bible-chapters: missing state.component")
    }
    // A missing field takes this build's `populated` sample (§3's only state), single-sourced on
    // the screen's State. The canvas is the harness's (CaptureRunner's `screen.*` branch).
    let sample = MakeReadyUI.BibleChaptersScreen.State.populated
    return AnyView(MakeReadyUI.BibleChaptersScreen(
        state: .init(
            title: c.title ?? sample.title,
            chapterCount: c.chapterCount ?? sample.chapterCount,
            usedChapters: c.usedChapters ?? sample.usedChapters
        )
    ))
}

/// `screen.2.0.bible-verses` — the Bible verses screen preview. See the case in
/// `buildCaptureViewPart11`.
@MainActor @inline(never)
private func buildScreenBibleVerses(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.bible-verses: missing state.component")
    }
    // A missing field takes this build's `populated` sample, single-sourced on the screen's
    // State. The canvas is the harness's (CaptureRunner's `screen.*` branch).
    let sample = MakeReadyUI.BibleVersesScreen.State.populated
    return AnyView(MakeReadyUI.BibleVersesScreen(
        state: .init(
            title: c.title ?? sample.title,
            verseCount: c.verseCount ?? sample.verseCount,
            usedVerses: c.usedVerses ?? sample.usedVerses,
            loading: c.loading ?? sample.loading
        )
    ))
}

/// `screen.2.0.video-naming` — the Video naming screen preview. See the case in
/// `buildCaptureViewPart13`.
@MainActor @inline(never)
private func buildScreenVideoNaming(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.video-naming: missing state.component")
    }
    // A missing field takes this build's `generating` sample (§3 1), single-sourced on the
    // screen's State. The canvas is the harness's (CaptureRunner's `screen.*` branch).
    let sample = MakeReadyUI.VideoNamingScreen.State.generating
    guard let aiState = MakeReadyUI.AISuggestionsBlock.State(rawValue: c.aiState ?? sample.aiState.rawValue) else {
        throw ViewRegistryError.unknownView("screen.2.0.video-naming: props.aiState is not a known value")
    }
    return AnyView(MakeReadyUI.VideoNamingScreen(
        state: .init(
            title: c.title ?? sample.title,
            titlePlaceholder: c.titlePlaceholder ?? sample.titlePlaceholder,
            description: c.description ?? sample.description,
            aiState: aiState,
            promptCopy: c.promptCopy ?? sample.promptCopy,
            pairs: c.pairs?.map { .init(title: $0.title, description: $0.description) } ?? sample.pairs
        )
    ))
}

/// `screen.2.0.activity-sort` — the Activity sort screen preview. See the case in
/// `buildCaptureViewPart13`.
@MainActor @inline(never)
private func buildScreenActivitySort(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.activity-sort: missing state.component")
    }
    // A missing field takes this build's `rest` sample, single-sourced on the screen's State.
    // The canvas is the harness's (CaptureRunner's `screen.*` branch).
    let sample = MakeReadyUI.ActivitySortScreen.State.rest
    let itemImages = c.itemImages ?? sample.itemImages
    // C-079's pictures: the harness resolves the bytes into the preview module's cache.
    for raw in itemImages {
        if let url = URL(string: raw), url.scheme != nil,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
        }
    }
    let posed: MakeReadyUI.ActivitySortScreen.Pose?
    switch (c.liftedIndex, c.hoverSlot) {
    case let (lifted?, slot?): posed = .init(liftedIndex: lifted, hoverSlot: slot)
    case (nil, nil): posed = nil
    default:
        throw ViewRegistryError.unknownView("screen.2.0.activity-sort: props.liftedIndex and props.hoverSlot go together")
    }
    return AnyView(MakeReadyUI.ActivitySortScreen(
        state: .init(
            itemIDs: c.itemIDs ?? sample.itemIDs,
            itemImages: itemImages,
            itemGlyphs: c.itemGlyphs ?? sample.itemGlyphs,
            itemLabels: c.itemLabels ?? sample.itemLabels,
            saving: c.saving ?? sample.saving,
            saveEnabled: c.saveEnabled ?? sample.saveEnabled,
            dragEnabled: c.dragEnabled ?? sample.dragEnabled,
            title: c.title ?? sample.title,
            itemCaptions: c.itemCaptions ?? sample.itemCaptions,
            slotCaptions: c.slotCaptions ?? sample.slotCaptions
        ),
        posed: posed
    ))
}

/// `screen.2.0.edit-lesson` — the Edit lesson screen preview. See the case in
/// `buildCaptureViewPart13`.
@MainActor @inline(never)
private func buildScreenEditLesson(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.edit-lesson: missing state.component")
    }
    // A missing field takes this build's `cover-off` sample, single-sourced on
    // `EditLessonFixture.state()`. The canvas is the harness's (CaptureRunner's `screen.*` branch).
    let sample = MakeReadyUI.EditLessonFixture.state()
    return AnyView(MakeReadyUI.EditLessonScreen(
        state: .init(
            title: c.title ?? sample.title,
            label: c.label ?? sample.label,
            placeholder: c.placeholder ?? sample.placeholder,
            text: c.text ?? sample.text,
            loadedValue: c.loadedValue ?? sample.loadedValue,
            focused: c.focused ?? sample.focused,
            saving: c.saving ?? sample.saving,
            coverOn: c.coverOn ?? sample.coverOn,
            coverToggleEnabled: c.coverToggleEnabled ?? sample.coverToggleEnabled,
            errorMessage: c.errorMessage ?? sample.errorMessage
        )
    ))
}

/// `screen.2.0.lesson-preview` — the Lesson preview screen. See the case in
/// `buildCaptureViewPart13`.
@MainActor @inline(never)
private func buildScreenLessonPreview(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("screen.2.0.lesson-preview: missing state.component")
    }
    // A missing field takes this build's `middle page` sample, single-sourced on the screen's State.
    // The canvas is the harness's (CaptureRunner's `screen.*` branch).
    let sample = MakeReadyUI.LessonPreviewScreen.State.middlePage
    let pageImages = c.pageImages ?? sample.pageImages
    // C-079's pictures: the harness resolves the bytes into the preview module's cache.
    for raw in pageImages {
        if let url = URL(string: raw), url.scheme != nil,
           MakeReadyUI.Ui2ImageCache.shared.image(for: url) == nil,
           let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            MakeReadyUI.Ui2ImageCache.shared.seed(image, for: url)
        }
    }
    let posed: MakeReadyUI.LessonPreviewScreen.Pose?
    switch (c.dragAxis, c.dragTranslation) {
    case let ("horizontal"?, travel?): posed = .init(axis: .horizontal, translation: CGFloat(travel))
    case let ("vertical"?, travel?): posed = .init(axis: .vertical, translation: CGFloat(travel))
    case (nil, nil): posed = nil
    default:
        throw ViewRegistryError.unknownView(
            "screen.2.0.lesson-preview: props.dragAxis (horizontal | vertical) and props.dragTranslation go together"
        )
    }
    return AnyView(MakeReadyUI.LessonPreviewScreen(
        state: .init(
            title: c.title ?? sample.title,
            dayLabel: c.dayLabel ?? sample.dayLabel,
            pageImages: pageImages,
            pageGlyphs: c.pageGlyphs ?? sample.pageGlyphs,
            pageLabels: c.pageLabels ?? sample.pageLabels,
            pageIndex: c.pageIndex ?? sample.pageIndex,
            hasPrevious: c.hasPrevious ?? sample.hasPrevious,
            hasNext: c.hasNext ?? sample.hasNext
        ),
        posed: posed
    ))
}

// MARK: - C-175 TextTheme — the §3 swatch grid (harness only)

/// `component.ui2.C-175` — C-175 TextTheme has no visual states (§3); its previews draw the 24
/// recipes as a swatch grid, one state per tier. See the case in `buildCaptureViewPart14`.
@MainActor @inline(never)
private func buildComponentC175(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-175: missing state.component")
    }
    // §3: `tier` is the state's only prop and has no default — a nil is a fixture bug.
    guard let raw = c.tier, let tier = MakeReadyUI.TextTheme.Tier(rawValue: raw) else {
        throw ViewRegistryError.unknownView("component.ui2.C-175: props.tier must be short, medium or long")
    }
    // §3 Swatch: 4 columns × 6 rows, 8 pt gaps, a 16 pt margin — the frame's page margin.
    return declareCase(
        UI2TextThemeSwatchGrid(tier: tier, width: 408),
        PreviewFrame(width: 408)
    )
}

/// C-175 §3 Swatch grid: every `TextTheme.catalogue` entry as a 440 × 956 page scaled to its cell.
/// Decorations are not drawn (C-176's previews own them). Unannotated: `ui2Element` is declared
/// in both the app and MakeReadyUI, so a harness-side call is ambiguous.
private struct UI2TextThemeSwatchGrid: View {
    let tier: MakeReadyUI.TextTheme.Tier
    let width: CGFloat

    // FLAGGED LITERAL — C-175 §3 Swatch: 4 columns, 8 pt gaps.
    private static let columns = 4
    private static let gap: CGFloat = 8

    var body: some View {
        let cell = (width - Self.gap * CGFloat(Self.columns - 1)) / CGFloat(Self.columns)
        let themes = MakeReadyUI.TextTheme.catalogue
        let rowStarts: [Int] = Array(stride(from: 0, to: themes.count, by: Self.columns))
        VStack(alignment: .leading, spacing: Self.gap) {
            ForEach(rowStarts, id: \.self) { start in
                swatchRow(themes, start: start, cell: cell)
            }
        }
        .frame(width: width, alignment: .leading)
    }

    private func swatchRow(_ themes: [MakeReadyUI.TextTheme], start: Int, cell: CGFloat) -> some View {
        let end: Int = min(start + Self.columns, themes.count)
        let indices: [Int] = Array(start..<end)
        return HStack(spacing: Self.gap) {
            ForEach(indices, id: \.self) { index in
                UI2TextThemeSwatch(theme: themes[index], tier: tier, width: cell)
            }
        }
    }
}

/// One §3 swatch: ground, wash, then the theme's `name` set in the theme's type for `tier`, in
/// `zone` inset by `panelInset`; short and medium centred in the zone, long at its top (D4).
private struct UI2TextThemeSwatch: View {
    let theme: MakeReadyUI.TextTheme
    let tier: MakeReadyUI.TextTheme.Tier
    let width: CGFloat

    private var scale: CGFloat { width / 440 }
    private var pageSize: CGSize { CGSize(width: width, height: 956 * scale) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ground
            text
        }
        .frame(width: pageSize.width, height: pageSize.height, alignment: .topLeading)
        .clipped()
    }

    @ViewBuilder private var ground: some View {
        switch theme.background {
        case .solid(let color):
            hex(color)
        case .window(let color, _):
            hex(color)
        case .gradient(let base, let blobs):
            ZStack(alignment: .topLeading) {
                hex(base)
                MakeReadyUI.ActivityBlobGradient(
                    gradient: MakeReadyUI.ActivityCanvasGradient(
                        base: hex(base),
                        hidden: false,
                        blobs: blobs.map { .init(x: $0.x, y: $0.y, r: $0.r, color: hex($0.color)) }
                    ),
                    pageSize: pageSize
                )
            }
        case .photo(_, let washOpacity):
            ZStack {
                // FLAGGED LITERAL — C-175 §3: #5A6470 photo placeholder, the harness loads no stock photo.
                hex("#5A6470")
                if let washOpacity { Color.black.opacity(washOpacity) }
            }
        case .tint(_, let washColor):
            ZStack {
                // FLAGGED LITERAL — C-175 §3: #5A6470 photo placeholder, the harness loads no stock photo.
                hex("#5A6470")
                hex(washColor).opacity(MakeReadyUI.TextTheme.tintWashOpacity)
            }
        }
    }

    private var text: some View {
        let box = theme.zone.insetBy(dx: theme.panelInset, dy: theme.panelInset)
        let size = theme.size(tier) * scale
        let key = fontKey
        let weight = fontWeight
        let natural = key.naturalLineHeight(weight: weight, size: size)
        let centred = theme.alignment(tier) == "center"
        let face: SwiftUI.Font = key.face(weight: weight, italic: theme.italic, size: size)
        let label: Text = Text(cased(theme.name)).font(face)
        return label
            .foregroundStyle(hex(theme.ink))
            .lineSpacing(max(size * theme.lineHeight(tier) - natural, 0))
            .multilineTextAlignment(centred ? .center : .leading)
            .frame(width: box.width * scale, alignment: centred ? .center : .leading)
            .frame(height: box.height * scale, alignment: tier == .long ? .top : .center)
            .offset(x: box.minX * scale, y: box.minY * scale)
    }

    private func cased(_ string: String) -> String {
        switch theme.textCase(tier) {
        case .none: return string
        case .upper: return string.uppercased()
        case .lower: return string.lowercased()
        }
    }

    private var fontKey: MakeReadyUI.CanvasTextObject.Font {
        switch theme.font {
        case "display": return .display
        case "serif": return .serif
        case "mono": return .mono
        case "classic": return .classic
        default: return .sans
        }
    }

    private var fontWeight: MakeReadyUI.CanvasTextObject.Weight {
        switch theme.weight {
        case 700: return .bold
        case 500: return .medium
        default: return .regular
        }
    }

    private func hex(_ raw: String) -> Color {
        ui2C091Hex(raw) ?? .clear
    }
}

// MARK: - C-176 TextThemeDecorations

/// `component.ui2.C-176` — C-176 TextThemeDecorations over its §3 preview ground. See the case in
/// `buildCaptureViewPart14`.
@MainActor @inline(never)
private func buildComponentC176(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-176: missing state.component")
    }
    // C-176 §4 (R-07): `theme`, `tier` and `contentHeight` are all required — a nil or an unknown
    // value is a fixture bug, not a value to guess.
    guard let id = c.theme, let theme = MakeReadyUI.TextTheme.named(id) else {
        throw ViewRegistryError.unknownView("component.ui2.C-176: props.theme must be a C-175 catalogue id")
    }
    guard let raw = c.tier, let tier = MakeReadyUI.TextTheme.Tier(rawValue: raw) else {
        throw ViewRegistryError.unknownView("component.ui2.C-176: props.tier must be short, medium or long")
    }
    guard let contentHeight = c.contentHeight else {
        throw ViewRegistryError.unknownView("component.ui2.C-176: props.contentHeight is required (440 units)")
    }
    // §3 Preview ground: the page is the viewport — 440 × 956 on the device, no page margin (the
    // C-173 precedent). The ground is the capture case's, never the view's.
    return declareCase(
        ZStack(alignment: .topLeading) {
            UI2TextThemePreviewGround(theme: theme)
            MakeReadyUI.TextThemeDecorations(theme: theme, tier: tier, contentHeight: CGFloat(contentHeight))
        },
        PreviewFrame(width: 440, height: 956, margin: 0)
    )
}

// MARK: - C-177 FlowThemeStyle

/// `component.ui2.C-177` — C-177's `FlowThemeLayers`, the layers alone, over its §3 preview ground.
/// See the case in `buildCaptureViewPart14`.
@MainActor @inline(never)
private func buildComponentC177(_ fixture: CaptureFixture) throws -> AnyView {
    guard let c = fixture.state?.component else {
        throw ViewRegistryError.unknownView("component.ui2.C-177: missing state.component")
    }
    // C-177 §4 (R-07): `style` and `pageHeight` are required; `content` and `bandCitation` are
    // optional (nil = no panel, no band citation). A missing style field takes FlowThemeStyle's
    // own default (Blank slate's), as §4 states.
    guard let payload = c.style?.flowTheme else {
        throw ViewRegistryError.unknownView("component.ui2.C-177: props.style must be a FlowThemeStyle object")
    }
    guard let pageHeight = c.pageHeight else {
        throw ViewRegistryError.unknownView("component.ui2.C-177: props.pageHeight is required (page units, ≥ 956)")
    }
    let content = c.content?.rect.map { CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height) }
    // §3 Preview ground: the theme's solid colour, or a tint / photo theme's tint colour — the
    // capture case's, never the view's. The page is the viewport, 440 × 956, no page margin (the
    // C-176 precedent).
    return declareCase(
        ZStack(alignment: .topLeading) {
            c.background.flatMap { ui2C091Hex($0.color) } ?? Color.clear
            MakeReadyUI.FlowThemeLayers(
                style: editorFlowTheme(payload),
                pageHeight: CGFloat(pageHeight),
                content: content,
                bandCitation: c.bandCitation
            )
        },
        PreviewFrame(width: 440, height: 956, margin: 0)
    )
}

/// C-176 §3 Preview ground: the theme's solid colour; photo and tint themes the proof's `.bg-m*`
/// stand-in plus the wash; gradient themes their base colour; Window its photo stand-in (C-176
/// paints the base colour around the arch, OQ-C-176-3).
private struct UI2TextThemePreviewGround: View {
    let theme: MakeReadyUI.TextTheme

    var body: some View {
        switch theme.background {
        case .solid(let color):
            hex(color)
        case .gradient(let base, _):
            hex(base)
        case .window(_, let stockID):
            standIn(stockID)
        case .photo(let stockID, let washOpacity):
            ZStack {
                standIn(stockID)
                if let washOpacity { Color.black.opacity(washOpacity) }
            }
        case .tint(let stockID, let washColor):
            ZStack {
                standIn(stockID)
                hex(washColor).opacity(MakeReadyUI.TextTheme.tintWashOpacity)
            }
        }
    }

    /// FLAGGED LITERAL — C-176 §3: the proof's `.bg-m*` photo stand-ins (design-proof.html :241-245),
    /// m1 ridge · m2 river · m3 lake · m5 milkyway (D14); the harness loads no stock photo.
    private func standIn(_ stockID: String) -> LinearGradient {
        let stops: [(String, CGFloat)]
        switch stockID {
        case "ridge": stops = [("#9FB7C9", 0), ("#6F9A6A", 0.55), ("#2F5A2C", 1)]
        case "river": stops = [("#8FB1D8", 0), ("#CFD8DE", 0.40), ("#2F4D3A", 1)]
        case "lake": stops = [("#141A3A", 0), ("#2A3566", 0.60), ("#0D1226", 1)]
        default: stops = [("#0F1226", 0), ("#3A2A4F", 0.60), ("#1A1424", 1)]
        }
        return LinearGradient(
            stops: stops.map { Gradient.Stop(color: hex($0.0), location: $0.1) },
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private func hex(_ raw: String) -> Color {
        ui2C091Hex(raw) ?? .clear
    }
}
