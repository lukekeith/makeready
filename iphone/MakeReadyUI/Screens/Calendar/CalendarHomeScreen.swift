//
//  CalendarHomeScreen.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from screen calendar-home in d2m (§2 layout, §3 states, §4 components).
//  §5 endpoints, cited only — this view calls none: API-GAP GET /api/calendar/events?start&end ·
//  API-GAP GET /api/calendar/search?q&limit&cursor
//  PREVIEW ONLY: referenced by no app screen, route, tab, flag or navigation case.
//

import SwiftUI
import UIKit

/// Calendar Home — the root-level Calendar tab, modelled on Apple Calendar's Month view: a
/// continuous month grid, a tapped date opening one day under a week strip, day/week paging,
/// Today, and event search (§1). Three modes — `month`, `day(date)`, `search` (§3) — over the
/// app-level C-084 TabBar (§2.1). A root tab page: no title bar in `month`; in `day` the C-040
/// PageHeader `backAndLink` (owner ruling, 2026-12-08).
struct CalendarHomeScreen: View {

    /// One §3 state's inputs. Every §3 state is reachable by these alone. The events are the
    /// fixture source's answer for the rendered state (§5 fixture set F), as parallel arrays —
    /// one entry per `CalendarEvent` — because the preview's props are JSON; the screen does
    /// §5's mapping to component props itself.
    struct State {
        /// §3 mode: `month`, `day` or `search`.
        var mode: String
        /// §3: "`search` remembers its origin mode" — `month` or `day`.
        var origin: String
        /// The injected `now`, `yyyy-MM-dd'T'HH:mm` local (§3: 2026-10-20 22:42).
        var now: String
        /// `month`: the month whose section top sits under the header, `yyyy-MM`.
        var topMonth: String
        /// `day`: the selected date, `yyyy-MM-dd`.
        var selectedDate: String
        /// `search`: the C-034 query.
        var query: String
        /// `search`: C-034 `focused`.
        var focused: Bool
        /// §3 undesigned `loading`: first load, no cache.
        var loading: Bool
        /// §3 undesigned `search-fetching`.
        var searchFetching: Bool
        /// §3 undesigned `search-error`.
        var searchFailed: Bool
        // ── §5 CalendarEvent, one entry per event ──
        /// `localDate`, `yyyy-MM-dd`.
        var eventDates: [String]
        var eventTitles: [String]
        /// `type`, lowercased (= C-112 EventType raw values).
        var eventTypes: [String]
        /// `startTime` `HH:mm`; "" = null = all-day (§5 contract: `isAllDay` when start is null).
        var eventStarts: [String]
        /// `endTime` `HH:mm`; "" for all-day.
        var eventEnds: [String]
        /// `locationName`; "" = null.
        var eventLocations: [String]
        /// `externalUrl`; "" = null.
        var eventURLs: [String]
        /// `groupName`.
        var eventGroups: [String]
        /// `isRecurring`.
        var eventRecurring: [Bool]
        // ── §5 calendar-lessons D5/D8: three additive per-event arrays, defaulting to [] so every
        // existing preview, fixture and `CalendarHomeMapper` compiles unchanged ──
        /// `programName`; "" = null.
        var eventProgramNames: [String] = []
        /// `programCoverImageUrl`; "" = null.
        var eventCoverURLs: [String] = []
        /// `dayNumber`; 0 = null.
        var eventDayNumbers: [Int] = []
        /// §3 state 13 `day-lessons-expanded`: the day page opens with "+N more" already tapped.
        var lessonsExpanded: Bool = false
    }

    let state: State
    // §3 actions that leave the screen — each an on<Verb> closure with R-03's no-op default.
    var onOpenEvent: (String) -> Void = { _ in }        // §3 C-117 / C-118 tap (D7)
    var onSearch: (String) -> Void = { _ in }           // §3 query typing → the search source
    var onSelectTab: (TabBar.Tab) -> Void = { _ in }    // §3 C-084 other tabs (shell-tabs)
    var onAdd: () -> Void = {}                          // §6 C-084 Add (shell-tabs)

    // R-31 ephemeral UI, seeded from `State`: the mode machine (§3.2), the day shown, the
    // timeline's top minute, the month scroll and the query as typed.
    @SwiftUI.State private var mode: Mode
    @SwiftUI.State private var origin: Mode
    @SwiftUI.State private var selectedDate: Date
    @SwiftUI.State private var topMinute: Int
    @SwiftUI.State private var anchorMonth: Date
    @SwiftUI.State private var visibleMonth: Date
    /// §2.1 Today action, `month`: the C-021 arrow toward today's month — up when it is above the
    /// top-most visible month, down when below, nil when its section is in the month body. Seeded
    /// from the anchor at rest; the UIKit month body reports it as the scroll moves.
    @SwiftUI.State private var monthTodayArrow: GlyphButton.Glyph?
    /// §2.2 item 4: the bridged UIKit month body. A plain class outside SwiftUI's dependency
    /// tracking — its scroll offset changes every frame and re-runs nothing here.
    @SwiftUI.State private var monthBody = MonthBodyController()
    /// §3.2 the snapshot-slice curtain in flight (nil at rest), and its 0 (closed) → 1 (open) progress.
    @SwiftUI.State private var curtain: Curtain?
    @SwiftUI.State private var curtainProgress: CGFloat = 0
    @SwiftUI.State private var listPosition = ScrollPosition()
    @SwiftUI.State private var query: String
    @SwiftUI.State private var focused: Bool
    @SwiftUI.State private var allDayExpanded = false
    /// §3.2 "+N more": the day page's lesson stack shows every card. Collapses on any day change.
    @SwiftUI.State private var lessonsExpanded = false
    @SwiftUI.State private var pageDrag: CGFloat = 0
    @SwiftUI.State private var stripDrag: CGFloat = 0
    /// A WeekStrip-driven day change in flight: the timeline keeps showing `timelineHold` (the day
    /// it left) while `timelineIncoming` slides in from side `timelineSide` (+1 right, −1 left).
    @SwiftUI.State private var timelineHold: Date?
    @SwiftUI.State private var timelineIncoming: Date?
    @SwiftUI.State private var timelineSide = 0
    @SwiftUI.State private var timelineSlide: CGFloat = 0
    @SwiftUI.State private var pageWidth: CGFloat = 0
    /// The body region's laid-out height (#10): the region fills what the app offers instead of
    /// the reference device's 813, and the pinned sub-regions below derive from it. Starts at the
    /// reference value so the first pass (and a zero-height capture pass) lays out as designed.
    @SwiftUI.State private var regionHeight: CGFloat = Geometry.region

    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        state: State,
        onOpenEvent: @escaping (String) -> Void = { _ in },
        onSearch: @escaping (String) -> Void = { _ in },
        onSelectTab: @escaping (TabBar.Tab) -> Void = { _ in },
        onAdd: @escaping () -> Void = {}
    ) {
        self.state = state
        self.onOpenEvent = onOpenEvent
        self.onSearch = onSearch
        self.onSelectTab = onSelectTab
        self.onAdd = onAdd
        let now = Self.parse(state.now, Self.nowFormatter) ?? Date(timeIntervalSince1970: 1_700_000_000)
        let selected = Self.parse(state.selectedDate, Self.dayFormatter) ?? Self.calendar.startOfDay(for: now)
        let top = Self.parse(state.topMonth, Self.monthKeyFormatter) ?? Self.monthStart(of: now)
        let events = Self.events(of: state)
        // Parsed and indexed once per `state`, never per frame: the month grids and day pages read
        // only their own month's or day's slice.
        self.now = now
        self.events = events
        self.eventsByDay = Dictionary(grouping: events) { $0.day }
        self.daysByMonth = Dictionary(grouping: events) { Self.monthStart(of: $0.day) }.mapValues { inMonth in
            let byDay = Dictionary(grouping: inMonth) { Self.calendar.component(.day, from: $0.day) }
            return byDay.keys.sorted().map { day in
                MonthGrid.DayEvents(day: day, eventTypes: Self.sorted(byDay[day] ?? []).map(\.type))
            }
        }
        // What the UIKit month body's cells draw from: it reconfigures its cells only when this moves.
        var fingerprint = Hasher()
        fingerprint.combine(state.now)
        fingerprint.combine(state.loading)
        fingerprint.combine(state.eventDates)
        fingerprint.combine(state.eventTypes)
        self.monthFingerprint = fingerprint.finalize()
        _mode = SwiftUI.State(initialValue: Mode(rawValue: state.mode) ?? .month)
        _origin = SwiftUI.State(initialValue: Mode(rawValue: state.origin) ?? .month)
        _selectedDate = SwiftUI.State(initialValue: selected)
        _topMinute = SwiftUI.State(initialValue: Self.defaultTopMinute(for: selected, events: events, now: now))
        _anchorMonth = SwiftUI.State(initialValue: top)
        _visibleMonth = SwiftUI.State(initialValue: top)
        _monthTodayArrow = SwiftUI.State(initialValue: Self.restingTodayArrow(top: top, now: now))
        _query = SwiftUI.State(initialValue: state.query)
        _focused = SwiftUI.State(initialValue: state.focused)
        _lessonsExpanded = SwiftUI.State(initialValue: state.lessonsExpanded)
    }

    // MARK: - Model

    private enum Mode: String { case month, day, search }

    /// §5 `CalendarEvent`, as the screen reads it.
    private struct Event {
        let id: String
        let day: Date
        let title: String
        let type: EventIndicator.EventType
        /// Minute of day; nil = all-day.
        let start: Int?
        let end: Int?
        let location: String?
        let url: String?
        let group: String
        let recurring: Bool
        /// §5 `programName` (nil = null), `programCoverImageUrl` (nil = null), `dayNumber` (0 = null).
        let programName: String?
        let coverURL: URL?
        let dayNumber: Int
        var allDay: Bool { start == nil }
        /// §2.3 item 6a: a lesson draws as a lesson card, never as a C-120 chip or block.
        var isLesson: Bool { type == .lesson }
        /// D14: "An end earlier than its start splits at midnight."
        var overnight: Bool { if let start, let end { end < start } else { false } }
    }

    /// One C-121 row: an event on one day (an overnight event gives two, D14).
    private struct ResultRow {
        let event: Event
        let day: Date
        let timing: CalendarEventRow.Timing
    }

    private struct ResultGroup {
        let day: Date
        let rows: [ResultRow]
    }

    // MARK: - §2 geometry the screen owns

    private enum Geometry {
        // GAP — calendar-home §2.1: control row "y 62–106" on the 440×956 canvas, less the
        // device's 59 pt top inset the harness draws (02-design's "safe-area top + 6" disagrees
        // with its own 62; the measured y wins).
        static let controlTop: CGFloat = 3
        // GAP — calendar-home §2.1: control row "44 tall", no sizing token.
        static let controlHeight: CGFloat = 44
        static var controlBottom: CGFloat { controlTop + controlHeight }
        // GAP — calendar-home §2.2: title band from the control row (y 106) to the weekday
        // header (y 168), title baseline y 155 → 13 pt above the band bottom.
        static let titleBand: CGFloat = 62
        static let titleBaselineInset: CGFloat = 13
        // GAP — calendar-home §2.2: weekday header "y 168–187" (18 letters + hairline).
        static let monthHeader: CGFloat = 19
        // GAP — calendar-home §2.2/§2.3: body "to y 872" = TabBar top, less the 59 pt inset.
        // The reference device's value only: the live region fills what it is offered (#10) and
        // `regionHeight` carries the measured height; this seeds it and the static placement math.
        static let region: CGFloat = 813
        // GAP — calendar-home §2.2: month body "y 187 to y 872".
        static let monthBody: CGFloat = 685
        // GAP — calendar-home §2.3: pinned day header, control row bottom (y 106) → timeline
        // top (y 219): letters centred y 124, strip y 132–176, hairlines y 183 / 218, subtitle
        // centred y 201.
        static let dayHeader: CGFloat = 113
        static let dayLettersTop: CGFloat = 9
        static let dayStripTop: CGFloat = 26
        static let dayHairline1: CGFloat = 77
        static let dayHairline2: CGFloat = 112
        // GAP — calendar-home §2.3: DayTimeline "viewport y 219–872 (653 pt)".
        static let dayViewport: CGFloat = 653
        // GAP — calendar-home §2.4: "a `color-layout-background` band … from y 0 to y 117".
        static let searchBand: CGFloat = 58
        // GAP — calendar-home §2.4: results list "y 118–872".
        static let listTop: CGFloat = 59
        static let listHeight: CGFloat = 754
        // GAP — calendar-home §2.4: C-076 "24 pt below the field"; C-122 "120 pt below".
        static let spinnerGap: CGFloat = 24
        static let emptyStateGap: CGFloat = 120
        // GAP — calendar-home §2.4: results "day header band 40 tall".
        static let resultHeader: CGFloat = 40
        // GAP — calendar-home §2.4: C-121 row "52 tall" (its contract's height).
        static let resultRow: CGFloat = 52
        // FLAGGED LITERAL — calendar-home §2.5 FL-4: 31 pt after a group's last row, no token.
        static let groupGap: CGFloat = 31
        // FLAGGED LITERAL — C-115 §2: month section "27 + rows × 69" (the grid's own geometry,
        // repeated here to place a month's section top).
        static let monthLabelBand: CGFloat = 27
        static let weekRow: CGFloat = 69
        // FLAGGED LITERAL — C-120 §2: "minute m at y = 8 + m × 50/60", canvas 1216.
        static let timelinePadding: CGFloat = 8
        static let pointsPerMinute: CGFloat = 50.0 / 60.0
        static let timelineCanvas: CGFloat = 1216
        // GAP — calendar-home §3.2: page commit "past 35 % of the width or at > 300 pt/s".
        static let commitFraction: CGFloat = 0.35
        static let commitVelocity: CGFloat = 300
    }

    /// FLAGGED LITERAL — calendar-home §2.5 FL-5: motion values with no token (02-design §7, as
    /// amended 2026-12-07).
    private enum Motion {
        // FL-5: curtain spring "0.6 s, damping 0.8, initial velocity 0.5" — UIKit's spring terms;
        // bounce = 1 − damping, and the velocity is relative to the 0 → 1 curtain progress.
        static let curtain = Animation.interpolatingSpring(duration: 0.6, bounce: 0.2, initialVelocity: 0.5)
        static let page = Animation.easeOut(duration: 0.3)
        // FL-5: "the collapse 0.5 s" — the exact reverse of the expand's spring.
        static let collapse = Animation.interpolatingSpring(duration: 0.5, bounce: 0.2, initialVelocity: 0.5)
        static let title = Animation.easeInOut(duration: 0.15)
        static let todayScroll = Animation.easeInOut(duration: 0.35)
        /// The same 0.35 s, for the UIKit month body's scroll (ease-in-out there too).
        static let todayScrollDuration: TimeInterval = 0.35
        static let searchOpen = Animation.easeOut(duration: 0.25)
        static let searchClose = Animation.easeOut(duration: 0.2)
        static let resultToDay = Animation.easeInOut(duration: 0.25)
        static let crossfade = Animation.easeInOut(duration: 0.2)
        // FL-5: "lesson stack expand 0.25 s ease-out" (proposed default, as search open).
        static let lessonsExpand = Animation.easeOut(duration: 0.25)
    }

    /// FLAGGED LITERAL — calendar-home §2.5 FL-1: large title Bold 32 / 38, no type token.
    private static let titleStyle = DesignTextStyle(weight: .bold, size: 32, lineHeight: 38, tracking: 0)
    /// FLAGGED LITERAL — calendar-home §2.5 FL-2: day subtitle Semibold 15, no type token.
    private static let subtitleStyle = DesignTextStyle(weight: .semibold, size: 15, lineHeight: nil, tracking: 0)
    /// FLAGGED LITERAL — calendar-home §2.5 FL-3: results day header Semibold 13, no type token.
    private static let resultHeaderStyle = DesignTextStyle(weight: .semibold, size: 13, lineHeight: nil, tracking: 0)

    // MARK: - §2 copy

    private static let searchPlaceholder = "Search events"
    private static let todayLabel = "Today"
    private static let noResultsTitle = "No Results"
    private static let noResultsMessage = "Check the spelling or try a new search."
    private static let unavailableTitle = "Search unavailable"
    private static let unavailableMessage = "Check your connection and try again."
    /// §3.2: "Debounce 300 ms, minimum 2 characters."
    private static let minimumQueryLength = 2

    // MARK: - Derived

    private let now: Date
    private var today: Date { Self.calendar.startOfDay(for: now) }
    private let events: [Event]
    /// Events keyed by their day (start of day).
    private let eventsByDay: [Date: [Event]]
    /// C-115 `days` keyed by month start.
    private let daysByMonth: [Date: [MonthGrid.DayEvents]]
    /// Changes when anything the month body's cells draw changes (`now`, `loading`, the events).
    private let monthFingerprint: Int

    private func dayEvents(_ day: Date) -> [Event] { eventsByDay[Self.calendar.startOfDay(for: day)] ?? [] }

    /// §3.2: "Below 2 the body is the one it came from."
    private var isQuerying: Bool { mode == .search && query.count >= Self.minimumQueryLength }

    /// The fixture source's answer: word-AND over title and location (§5 contract matching).
    private var searchResults: [ResultGroup] {
        let words = query.lowercased().split(separator: " ").map(String.init)
        let matches = events.filter { event in
            let haystack = "\(event.title) \(event.location ?? "")".lowercased()
            return words.allSatisfy { haystack.contains($0) }
        }
        var rows: [ResultRow] = []
        for event in Self.sorted(matches) {
            if event.overnight {
                // §5: "`continues` on the start day …, `ends` on the next day".
                rows.append(ResultRow(event: event, day: event.day, timing: .continues))
                rows.append(ResultRow(event: event, day: Self.addDays(1, to: event.day), timing: .ends))
            } else {
                rows.append(ResultRow(event: event, day: event.day, timing: event.allDay ? .allDay : .timed))
            }
        }
        let days = rows.map(\.day).reduce(into: [Date]()) { if !$0.contains($1) { $0.append($1) } }.sorted()
        return days.map { day in ResultGroup(day: day, rows: rows.filter { $0.day == day }) }
    }

    private enum Region { case month, day, cleared, results }

    private var bodyKind: Region {
        switch mode {
        case .month: return .month
        case .day: return .day
        case .search:
            if !isQuerying || state.searchFetching { return origin == .day ? .day : .month }
            if state.searchFailed || searchResults.isEmpty { return .cleared }
            return .results
        }
    }

    // MARK: - Body (§2 top → bottom)

    var body: some View {
        // D22: no ScrollView at the root — the canvas is the device; the month body, the
        // timeline and the results list scroll inside their own pinned regions (§2.2–§2.4).
        // #10: the page takes exactly the height it is offered — no reference-device 813 region,
        // so a shorter phone (402×874) never overflows and gets centred off both edges.
        CalendarHomeFill {
            VStack(spacing: 0) {
                ZStack(alignment: .top) {
                    if bodyKind == .month || bodyKind == .day {
                        // §2.2 the month body stays alive under the day page (scroll kept, and the
                        // collapse snapshots it there); hidden while the curtain's slices stand in.
                        monthMode
                            .opacity(curtain == nil ? 1 : 0)
                            .allowsHitTesting(bodyKind == .month)
                            .accessibilityHidden(bodyKind != .month)
                            .transition(.opacity)
                    }
                    if bodyKind == .day {
                        // §3.2: the day content fades in (and out) underneath the curtain's slices.
                        dayMode
                            .background(Token.layoutBackground)
                            .opacity(curtain == nil ? 1 : curtainProgress)
                            .transition(.opacity)
                    }
                    if let curtain { curtainSlices(curtain) }
                    if bodyKind == .cleared { clearedBody.transition(.opacity) }
                    if bodyKind == .results { resultsList.transition(.opacity) }
                    if mode == .search && state.searchFetching && isQuerying { fetchingSpinner }
                    if mode == .search { searchChrome } else { controlRow }
                }
                // minHeight 0: the region takes exactly what the TabBar leaves. Without it the frame
                // never shrinks below its content, which is sized from the 813 seed — so on a phone
                // offering less (17 Pro Max: 810) the region kept 813 and pushed C-084 3 pt off the
                // bottom edge (agent walk round 2).
                .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
                .clipped()
                // §7.1: "Gestures are ignored until the spring settles."
                .allowsHitTesting(curtain == nil)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { regionHeight = $0 }

                // §2.1: C-084 pinned bottom, Calendar selected; re-tapping Calendar is a no-op here.
                TabBar(selected: .calendar, onSelect: { if $0 != .calendar { onSelectTab($0) } }, onAdd: onAdd)
                    .ui2Element("C-084 TabBar")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .background(Token.layoutBackground)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { pageWidth = $0 }
        // §3.2 "Day change while expanded": the lesson stack collapses whenever the shown day
        // changes (page, strip tap, strip swipe, Today), and stays expanded on the same day.
        .onChange(of: selectedDate) { lessonsExpanded = false }
        .onChange(of: curtain) { old, new in
            // §3.2 curtain, phase 2: the slices are on screen (phase 1, `expand` / `collapse`), so
            // now they run as one spring — apart (expand) or back together (collapse).
            guard old == nil, let new else { return }
            if new.expanding {
                withAnimation(Motion.curtain, completionCriteria: .logicallyComplete) {
                    curtainProgress = 1
                } completion: {
                    curtain = nil
                }
            } else {
                withAnimation(Motion.collapse, completionCriteria: .logicallyComplete) {
                    curtainProgress = 0
                } completion: {
                    mode = .month
                    curtain = nil
                }
            }
        }
    }

    // MARK: §2.2–§2.4 pinned sub-region heights, derived from the live region (#10)

    /// §2.2 month body: the region less what sits above it (813 − 685 on the reference device).
    private var monthBodyHeight: CGFloat { max(regionHeight - (Geometry.region - Geometry.monthBody), 0) }
    /// §2.3 timeline viewport: the region less the control row and day header (813 − 653).
    private var dayViewportHeight: CGFloat { max(regionHeight - (Geometry.region - Geometry.dayViewport), 0) }
    /// §2.4 results list: the region less the search band (813 − 754).
    private var listHeight: CGFloat { max(regionHeight - (Geometry.region - Geometry.listHeight), 0) }

    // MARK: §2.1 Control row (`month`) / C-040 day header (`day`)

    /// §2.1: the month control row, or in `day` the C-040 PageHeader in its place. §3.2: the day
    /// header fades in with the curtain, taking the month row's place, and out with the collapse.
    private var controlRow: some View {
        ZStack(alignment: .top) {
            if mode != .day || curtain != nil {
                monthControlRow
                    .opacity(mode == .day ? 1 - curtainProgress : 1)
                    .allowsHitTesting(mode != .day)
            }
            if mode == .day {
                dayPageHeader
                    .opacity(curtain == nil ? 1 : curtainProgress)
                    .transition(.opacity)
            }
        }
    }

    /// §2.1 `month`: left slot empty (or the undesigned first-load C-076), the Today action alone
    /// in the right slot, trailing edge at the page margin. No Search control (owner ruling: not
    /// needed for now) and no Add control (owner ruling, 2026-10-21).
    private var monthControlRow: some View {
        HStack(spacing: Token.Space.elementGap) {
            if state.loading {
                // §3 undesigned `loading`: C-076 in the left slot until the first range arrives.
                ActivitySpinner()
                    .ui2Element("C-076 ActivitySpinner")
            }
            Spacer(minLength: 0)
            todayAction(arrow: monthTodayArrow)
        }
        .padding(.horizontal, Token.Space.pageMargin)
        .frame(height: Geometry.controlHeight)
        .padding(.top, Geometry.controlTop)
    }

    /// §2.1 `day`: C-040 `backAndLink` — the C-021 back glyph, the selected date's full month name
    /// centred, and the trailing "Today" with its arrow as `trailingGlyph`. The 56 pt bar is
    /// centred on the control row's 44 pt band, so its centreline is the month row's (y 84).
    private var dayPageHeader: some View {
        PageHeader(
            style: .backAndLink,
            title: Self.monthNameFormatter.string(from: selectedDate),
            showTitle: true,
            rightButtons: [],
            trailingLabel: Self.todayLabel,
            trailingGlyph: dayTodayArrow,
            onLeading: collapse,
            onDone: goToToday
        )
        .ui2Element("C-040 PageHeader")
        .frame(height: Geometry.controlHeight)
        .padding(.top, Geometry.controlTop)
    }

    /// §2.1 Today action, `day`: up when today is before the selected date, down when after, none
    /// when the selected date is today.
    private var dayTodayArrow: GlyphButton.Glyph? {
        let selected = Self.calendar.startOfDay(for: selectedDate)
        if selected == today { return nil }
        return today < selected ? .arrowUp : .arrowDown
    }

    /// §2.1 Today action, `month`: "Today" in `color-accent`, `type-nav-action` (Regular 14 / 24 —
    /// C-040's trailing text-action anatomy, not C-049), no underline, then the C-021 arrow as
    /// decoration. The whole action is the one tap target; the arrow takes no touches of its own.
    private func todayAction(arrow: GlyphButton.Glyph?) -> some View {
        SwiftUI.Button(action: goToToday) {
            HStack(spacing: 0) {
                Text(Self.todayLabel)
                    .designTextStyle(Token.TypeStyle.navAction)
                    .foregroundStyle(Token.accent)
                    .lineLimit(1)
                    .fixedSize()
                    .frame(minHeight: Token.TypeStyle.navAction.lineHeight)
                if let arrow {
                    // C-021 at its own 24 pt, right after the label (the vector's box is the gap).
                    GlyphButton(glyph: arrow)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)               // §3.3: the arrow is decorative
                        .ui2Element("C-021 GlyphButton")
                }
            }
            .frame(minHeight: Geometry.controlHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Self.todayLabel)                     // §3.3: labelled "Today"
        .ui2Element("Today action")
    }

    /// The month Today arrow at rest with `top`'s section top under the header: up when today's
    /// month is above it, none when today's month section starts inside the month body, else down.
    private static func restingTodayArrow(top: Date, now: Date) -> GlyphButton.Glyph? {
        let todayMonth = monthStart(of: now)
        if todayMonth < top { return .arrowUp }
        var y: CGFloat = 0
        var month = top
        while month < todayMonth {
            y += sectionHeight(of: month)
            month = calendar.date(byAdding: .month, value: 1, to: month) ?? todayMonth
        }
        return y < Geometry.monthBody ? nil : .arrowDown
    }

    // MARK: §2.2 Month mode

    private var monthMode: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: Geometry.controlBottom)
            titleBand(for: visibleMonth)
            // §2.2: C-114 `hairline: true`; title and header are opaque, the grid scrolls under.
            WeekdayHeader(hairline: true)
                .ui2Element("C-114 WeekdayHeader", when: bodyKind == .month)
                .frame(height: Geometry.monthHeader, alignment: .top)
            monthScroll
                .frame(height: monthBodyHeight)
        }
    }

    /// §2.2: the top-most month's full name, Bold 32 / 38 at x 16, baseline 8 pt below the
    /// control row; the year follows in `color-text-secondary` when not the current year (D2).
    private func titleBand(for month: Date) -> some View {
        ZStack(alignment: Alignment(horizontal: .leading, vertical: .lastTextBaseline)) {
            Color.clear
                .frame(height: Geometry.titleBand)
                .alignmentGuide(.lastTextBaseline) { $0.height - Geometry.titleBaselineInset }
            titleText(for: month)
                .designTextStyle(Self.titleStyle)
                .lineLimit(1)
                .id(month)
                .transition(.opacity)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(height: Geometry.titleBand)
        .padding(.horizontal, Token.Space.pageMargin)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func titleText(for month: Date) -> Text {
        let name = Text(Self.monthNameFormatter.string(from: month)).foregroundStyle(Token.white100)
        guard !Self.calendar.isDate(month, equalTo: now, toGranularity: .year) else { return name }
        let year = Text(Self.yearFormatter.string(from: month)).foregroundStyle(Token.textSecondary)
        return Text("\(name) \(year)")
    }

    /// §2.2 item 4 Month body: a UIKit `UICollectionView` bridged in — cell reuse, a diffable data
    /// source, a custom 7-column layout, one section per month, months loaded and trimmed around the
    /// viewport within D8's ±24-month range (extended by 12 near an end).
    private var monthScroll: some View {
        MonthBodyView(
            controller: monthBody,
            anchorMonth: anchorMonth,
            now: now,
            fingerprint: monthFingerprint,
            days: { state.loading ? [] : monthDays($0) },
            onSelectDate: expand,
            onVisibleMonth: { month in
                // §3.2: the title crossfades (0.15 s) when the top-most month changes.
                if month != visibleMonth { withAnimation(motion(Motion.title)) { visibleMonth = month } }
            },
            // §3.2: "The Today action's arrow follows the scroll (§2.1)."
            onTodayArrow: { arrow in if arrow != monthTodayArrow { monthTodayArrow = arrow } }
        )
        .overlay(alignment: .top) { monthAnnotations }
    }

    /// The month sections on screen at rest, as element-map rects only (the capture's hit-test
    /// oracle cannot see into the UIKit cells). Clear, untouchable, and absent outside month mode.
    @ViewBuilder
    private var monthAnnotations: some View {
        if bodyKind == .month {
            VStack(spacing: 0) {
                ForEach(Array(restingMonths.enumerated()), id: \.offset) { position, month in
                    Color.clear
                        .frame(height: Self.sectionHeight(of: month))
                        .ui2Element(position == 0 ? "C-115 MonthGrid" : "C-115 MonthGrid \(position + 1)")
                }
            }
            .frame(height: monthBodyHeight, alignment: .top)
            .clipped()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// The anchor month and the months after it that reach into the body at rest.
    private var restingMonths: [Date] {
        var months: [Date] = []
        var top: CGFloat = 0
        var month = Self.monthStart(of: anchorMonth)
        while top < monthBodyHeight, months.count < 4 {
            months.append(month)
            top += Self.sectionHeight(of: month)
            month = Self.calendar.date(byAdding: .month, value: 1, to: month) ?? month
        }
        return months
    }

    /// §5: "C-115 `days`: per day, all-day first, then `startTime`, then `title`."
    private func monthDays(_ month: Date) -> [MonthGrid.DayEvents] {
        daysByMonth[Self.monthStart(of: month)] ?? []
    }

    // MARK: §3.2 / 02-design §7.1 (as amended 2026-12-07) the snapshot-slice curtain

    /// Snapshots the month mode (title band, C-114 and the month body as it stands) and cuts it at
    /// the bottom of `date`'s week row. Nil when that row is not on screen.
    private func makeCurtain(for date: Date, expanding: Bool) -> Curtain? {
        let header = VStack(spacing: 0) {
            titleBand(for: Self.monthStart(of: expanding ? visibleMonth : date))
            WeekdayHeader(hairline: true)
                .frame(height: Geometry.monthHeader, alignment: .top)
        }
        .frame(width: pageWidth)
        .background(Token.layoutBackground)
        .environment(\.displayScale, displayScale)
        let renderer = ImageRenderer(content: header)
        renderer.scale = displayScale
        let headerHeight = Geometry.titleBand + Geometry.monthHeader
        guard let headerImage = renderer.uiImage,
              let rowBottom = monthBody.rowBottom(of: date),
              let slices = monthBody.slices(header: headerImage, headerHeight: headerHeight,
                                           cutAt: headerHeight + rowBottom, fresh: !expanding)
        else { return nil }
        return Curtain(top: slices.top, bottom: slices.bottom, sliceTop: Geometry.controlBottom,
                       split: headerHeight + rowBottom, expanding: expanding)
    }

    /// §3.2: the top slice (title band, C-114, the rows down to the tapped one) slides up off screen
    /// and the bottom slice slides down off screen, as `curtainProgress` runs 0 → 1. The pinned
    /// control row draws above them and does not move.
    private func curtainSlices(_ curtain: Curtain) -> some View {
        let splitY = curtain.sliceTop + curtain.split
        return ZStack(alignment: .top) {
            Image(uiImage: curtain.top)
                .resizable()
                .frame(width: curtain.top.size.width, height: curtain.top.size.height)
                .offset(y: curtain.sliceTop - curtainProgress * splitY)
            Image(uiImage: curtain.bottom)
                .resizable()
                .frame(width: curtain.bottom.size.width, height: curtain.bottom.size.height)
                .offset(y: splitY + curtainProgress * max(regionHeight - splitY, 0))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: §2.3 Day mode

    private var dayMode: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: Geometry.controlBottom)
            dayHeader
            dayTimeline
                .frame(height: dayViewportHeight)
        }
    }

    private var dayHeader: some View {
        ZStack(alignment: .top) {
            // §2.3: C-114 `hairline: false`, letters centred y 124.
            WeekdayHeader(hairline: false)
                .ui2Element("C-114 WeekdayHeader")
                .padding(.top, Geometry.dayLettersTop)
            // §2.3: C-116 numerals centred y 154, row y 132–176; the strip tracks a drag (§3.2).
            // C-116 §5: "While the strip is dragged, the screen lays out previous / current / next
            // instances side by side" — one continuous bar that tracks the finger and snaps a week.
            HStack(spacing: 0) {
                ForEach(-1...1, id: \.self) { offset in
                    let strip = WeekStrip(
                        week: Self.addDays(7 * offset, to: selectedDate), selected: selectedDate, today: now,
                        onSelectDate: { page(to: $0, keepOffset: true) },
                        onNextWeek: { pageWeek(by: 1) },
                        onPreviousWeek: { pageWeek(by: -1) }
                    )
                    .frame(width: pageWidth)
                    if offset == 0 { strip.ui2Element("C-116 WeekStrip") } else { strip.accessibilityHidden(true) }
                }
            }
            .offset(x: stripDrag - pageWidth)
            .frame(width: pageWidth, alignment: .leading)
            .padding(.top, Geometry.dayStripTop)
            .horizontalPan(onChanged: { stripDrag = $0.translation }, onEnded: stripEnded)
            hairline
                .padding(.top, Geometry.dayHairline1)
            // §2.3: subtitle "EEEE – MMM d, yyyy", centred y 201, between the hairlines.
            Text(Self.subtitleFormatter.string(from: selectedDate))
                .designTextStyle(Self.subtitleStyle)
                .foregroundStyle(Token.white100)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(height: Geometry.dayHairline2 - Geometry.dayHairline1 - 1)
                .offset(x: pageDrag)
                .padding(.top, Geometry.dayHairline1 + 1)
            hairline
                .padding(.top, Geometry.dayHairline2)
        }
        .frame(height: Geometry.dayHeader, alignment: .top)
        .clipped()
    }

    /// §2.3: "One page per day; neighbouring pages are laid out at ±width for the horizontal drag."
    private var dayTimeline: some View {
        HStack(spacing: 0) {
            ForEach(-1...1, id: \.self) { offset in
                let day = timelineDay(at: offset)
                // §2.3 item 6a / 7: each page carries its own day's lesson stack, pinned above the
                // hours; C-120's viewport is what the stack leaves (y 219 + H to 872).
                VStack(spacing: 0) {
                    lessonStack(day, current: offset == 0)
                    let page = dayPage(day, current: offset == 0)
                        .frame(maxHeight: .infinity)
                    if offset == 0 { page.ui2Element("C-120 DayTimeline") } else { page }
                }
                .frame(width: pageWidth)
                .accessibilityHidden(offset != 0)
            }
        }
        .offset(x: pageDrag + timelineSlide - pageWidth)
        .frame(width: pageWidth, alignment: .leading)
        .clipped()
        .horizontalPan(onChanged: { pageDrag = $0.translation }, onEnded: pageEnded)
    }

    /// The day on the pager page at `offset` (−1, 0, +1): the selected day and its neighbours, or —
    /// while a WeekStrip change slides in — the day being left at the centre and the new day on the
    /// side it comes from.
    private func timelineDay(at offset: Int) -> Date {
        let centre = timelineHold ?? selectedDate
        if offset != 0, offset == timelineSide, let incoming = timelineIncoming { return incoming }
        return Self.addDays(offset, to: centre)
    }

    /// A day change confirmed on the WeekStrip (a date tap or a week swipe): the timeline slides the
    /// new day in from the matching side — a later day from the right, an earlier one from the left —
    /// then re-centres on it. Call it in the same update that sets `selectedDate`.
    private func slideTimeline(from old: Date, to new: Date) {
        guard pageWidth > 0, !Self.calendar.isDate(old, inSameDayAs: new) else { return }
        let side = new > old ? 1 : -1
        withTransaction(Self.instant) {
            timelineHold = old
            timelineIncoming = new
            timelineSide = side
            timelineSlide = 0
        }
        withAnimation(motion(Motion.page)) {
            timelineSlide = -CGFloat(side) * pageWidth
        } completion: {
            // A later slide may have replaced this one; only the latest re-centres.
            guard timelineIncoming == new else { return }
            withTransaction(Self.instant) {
                timelineHold = nil
                timelineIncoming = nil
                timelineSide = 0
                timelineSlide = 0
            }
        }
    }

    /// One C-120 page. Only the current page writes back; its neighbours just show their day.
    private func dayPage(_ day: Date, current: Bool) -> DayTimeline {
        DayTimeline(
            timedEvents: timedEvents(on: day),
            allDayEvents: allDayEvents(on: day),
            allDayExpanded: allDayExpanded,
            onAllDayExpandedChange: { if current { allDayExpanded = $0 } },
            nowMinute: Self.calendar.isDate(day, inSameDayAs: now) ? Self.minute(of: now) : nil,
            topMinute: topMinute,
            onTopMinuteChange: { if current { topMinute = $0 } },
            onOpenEvent: onOpenEvent,
            onNextDay: { if current { page(by: 1) } },
            onPreviousDay: { if current { page(by: -1) } }
        )
    }

    private func timedEvents(on day: Date) -> [DayTimeline.TimedEvent] {
        let previous = Self.addDays(-1, to: day)
        // Only this day's events and the day before's overnight ones can draw here (D14).
        return (dayEvents(day) + dayEvents(previous).filter(\.overnight)).compactMap { event -> DayTimeline.TimedEvent? in
            // §5: lessons are excluded from C-120's timed blocks (they draw in the lesson stack).
            guard !event.isLesson, let start = event.start, let end = event.end else { return nil }
            let (detailKind, detail) = Self.detail(of: event)
            let range = "\(Self.timeText(start)) to \(Self.timeText(end))"
            // D14: an overnight event draws on its own day to 12 AM and on the next from 12 AM.
            let span: (Int, Int)?
            if Self.calendar.isDate(event.day, inSameDayAs: day) {
                span = (start, event.overnight ? 1440 : end)
            } else if event.overnight && Self.calendar.isDate(event.day, inSameDayAs: previous) {
                span = (0, end)
            } else {
                span = nil
            }
            guard let span else { return nil }
            return DayTimeline.TimedEvent(
                id: event.id, title: event.title, detail: detail, detailKind: detailKind,
                eventType: event.type, recurring: event.recurring,
                startMinute: span.0, endMinute: span.1, timeRangeText: range
            )
        }
    }

    private func allDayEvents(on day: Date) -> [DayTimeline.AllDayEvent] {
        // §5: lessons are excluded from C-120's all-day row (they draw in the lesson stack).
        Self.sorted(dayEvents(day).filter { $0.allDay && !$0.isLesson })
            .map { DayTimeline.AllDayEvent(id: $0.id, title: $0.title, eventType: $0.type) }
    }

    // MARK: §2.3 item 6a Lesson stack (calendar-lessons D1–D4, D6)

    /// §3.2 "Lesson order": by line 1, then group name, then input order — plain string `<`.
    private func lessons(on day: Date) -> [Event] {
        let indexed = Array(dayEvents(day).filter(\.isLesson).enumerated())
        return indexed.sorted { lhs, rhs in
            let a = Self.lessonLines(of: lhs.element).0, b = Self.lessonLines(of: rhs.element).0
            if a != b { return a < b }
            if lhs.element.group != rhs.element.group { return lhs.element.group < rhs.element.group }
            return lhs.offset < rhs.offset
        }.map(\.element)
    }

    /// §2.3 item 6a: one C-171 per lesson, stacked with no gap; collapsed (more than 2) it shows the
    /// first 2 and "+N more". Absent when the day has no lessons. Only the current page expands.
    @ViewBuilder
    private func lessonStack(_ day: Date, current: Bool) -> some View {
        let all = lessons(on: day)
        if !all.isEmpty {
            let expanded = current && lessonsExpanded
            let shown = expanded ? all : Array(all.prefix(Self.collapsedLessons))
            let hidden = all.count - shown.count
            let stack = VStack(alignment: .leading, spacing: 0) {
                ForEach(shown.indices, id: \.self) { index in
                    let lines = Self.lessonLines(of: shown[index])
                    CalendarLessonCard(title: lines.0, detail: lines.1, coverImageURL: shown[index].coverURL)
                        // GAP — calendar-home §2.3 item 6a: the stack owns the card's frame (C-171
                        // §2); page margins either side, `space-element-gap` above and below.
                        .padding(.horizontal, Token.Space.pageMargin)
                        .padding(.vertical, Token.Space.elementGap)
                        .ui2Element(index == 0 ? "C-171 CalendarLessonCard" : "C-171 CalendarLessonCard \(index + 1)")
                }
                if hidden > 0 {
                    moreLessonsAction(hidden, enabled: current)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if expanded {
                // §2.3 item 6a (owner ruling, 2026-12-08): expanded, H = min(natural height, cap);
                // past the cap the stack scrolls vertically inside it, independent of the timeline.
                // The ScrollView hugs its content (fixedSize) up to the cap, so a stack that fits
                // keeps its natural height and does not scroll.
                ScrollView(.vertical) { stack }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(maxHeight: lessonStackCap)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                // §2.3 item 6a: collapsed, natural height, no scrolling.
                stack
            }
        }
    }

    /// §2.3 item 6a: the expanded stack's cap, `0.6 × (region − 160)` (392 pt on the reference
    /// device), so the hour grid always keeps at least 40 % of the day viewport.
    private var lessonStackCap: CGFloat { Self.lessonStackCapShare * dayViewportHeight }

    /// §2.3 item 6a (owner ruling, 2026-12-08): the expanded stack's share of the day viewport.
    private static let lessonStackCapShare: CGFloat = 0.6

    /// §2.3 item 6a "+N more": a screen-owned text action in the Today action's look
    /// (`color-accent`, Regular 14, no underline), left-aligned at x 16. §3.4: "N more lessons".
    private func moreLessonsAction(_ count: Int, enabled: Bool) -> some View {
        SwiftUI.Button {
            withAnimation(motion(Motion.lessonsExpand)) { lessonsExpanded = true }
        } label: {
            Text("+\(count) more")
                .designTextStyle(Token.TypeStyle.navAction)
                .foregroundStyle(Token.accent)
                .lineLimit(1)
                .fixedSize()
                .frame(minHeight: Token.TypeStyle.navAction.lineHeight)
                .padding(.vertical, Token.Space.elementGap)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(enabled)
        .padding(.horizontal, Token.Space.pageMargin)
        .accessibilityLabel("\(count) more lessons")
        .ui2Element("+N more")
    }

    /// §3.2 "+N more": collapsed, the stack shows the first 2 cards (calendar-lessons D2).
    private static let collapsedLessons = 2

    private static func lessonLines(of event: Event) -> (String, String) {
        lessonLines(programName: event.programName, title: event.title, dayNumber: event.dayNumber, group: event.group)
    }

    /// §5 Lesson card text (calendar-lessons D3, D6): with a program name, line 1 = the program name
    /// and line 2 = "Day <n> · <group>"; with none, line 1 = the event title and line 2 = the group
    /// alone when the day number is 0, else "Day <n> · <group>".
    static func lessonLines(programName: String?, title: String, dayNumber: Int, group: String) -> (String, String) {
        let dayLine = "Day \(dayNumber) · \(group)"
        if let programName, !programName.isEmpty { return (programName, dayLine) }
        return (title, dayNumber == 0 ? group : dayLine)
    }

    // MARK: §2.4 Search mode

    private var searchChrome: some View {
        VStack(spacing: 0) {
            // §2.4: "C-034 SearchField alone … x 16–424 … There is no second button to the
            // right of it."
            SearchField(
                text: query,
                placeholder: Self.searchPlaceholder,
                focused: focused,
                onChange: { query = $0; onSearch($0) },
                onClear: clearOrCloseSearch,
                showsClearWhenEmpty: true
            )
            .ui2Element("C-034 SearchField")
            .padding(.horizontal, Token.Space.pageMargin)
            .frame(height: Geometry.controlHeight)
            .padding(.top, Geometry.controlTop)
            Spacer(minLength: 0)
        }
        .frame(height: Geometry.searchBand, alignment: .top)
        .frame(maxWidth: .infinity)
        .background(Token.layoutBackground)
        .transition(.move(edge: .trailing).combined(with: .opacity))
    }

    /// §2.4: "fetching → unchanged body + C-076 centred horizontally, 24 pt below the field".
    private var fetchingSpinner: some View {
        ActivitySpinner()
            .ui2Element("C-076 ActivitySpinner")
            .padding(.top, Geometry.controlBottom + Geometry.spinnerGap)
    }

    /// §2.4: "0 results → body cleared; C-122 centred with its top 120 pt below the field".
    private var clearedBody: some View {
        VStack(spacing: 0) {
            CalendarEmptyState(
                title: state.searchFailed ? Self.unavailableTitle : Self.noResultsTitle,
                message: state.searchFailed ? Self.unavailableMessage : Self.noResultsMessage
            )
            .ui2Element("C-122 CalendarEmptyState")
            .padding(.top, Geometry.controlBottom + Geometry.emptyStateGap)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Token.layoutBackground)
    }

    /// §2.4 Results list: grouped by day ascending, scrolled so the first event on or after
    /// today is at the top (§3 state 10).
    private var resultsList: some View {
        let groups = searchResults
        let offsets = groups.reduce(into: [CGFloat(0)]) { $0.append(($0.last ?? 0) + Self.groupHeight($1)) }
        let content = offsets.last ?? 0
        let target = groups.firstIndex { $0.day >= today }.map { offsets[$0] } ?? 0
        // GAP — calendar-home §3 state 10: the first event on or after today "is at the list's
        // top"; the tail is padded so the list can scroll that far.
        let tail = max(listHeight - (content - target), 0)
        let range = max(content + tail - listHeight, 0)
        // Row numbering for the part highlights, running across groups.
        let firstRow = groups.reduce(into: [0]) { $0.append(($0.last ?? 0) + $1.rows.count) }
        return VStack(spacing: 0) {
            Color.clear.frame(height: Geometry.listTop)
            ScrollView(.vertical) {
                VStack(spacing: 0) {
                    ForEach(groups.indices, id: \.self) { groupIndex in
                        let group = groups[groupIndex]
                        resultHeader(group.day)
                        ForEach(group.rows.indices, id: \.self) { rowIndex in
                            let row = group.rows[rowIndex]
                            let number = firstRow[groupIndex] + rowIndex + 1
                            resultRow(row)
                                .ui2Element(number == 1 ? "C-121 CalendarEventRow" : "C-121 CalendarEventRow \(number)")
                        }
                        Color.clear.frame(height: Geometry.groupGap)
                    }
                    Color.clear.frame(height: tail)
                }
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .scrollPosition($listPosition)
            .defaultScrollAnchor(UnitPoint(x: 0, y: range > 0 ? min(target / range, 1) : 0), for: .initialOffset)
            .frame(height: listHeight)
        }
    }

    /// §2.4: "a day header band 40 tall … Semibold 13 `color-white-50` at x 16 … a 1 px
    /// `color-white-10` hairline across its full width at the bottom".
    private func resultHeader(_ day: Date) -> some View {
        VStack(spacing: 0) {
            Text(Self.subtitleFormatter.string(from: day))
                .designTextStyle(Self.resultHeaderStyle)
                .foregroundStyle(Token.white50)
                .lineLimit(1)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(.horizontal, Token.Space.pageMargin)
            hairline
        }
        .frame(height: Geometry.resultHeader)
        .accessibilityAddTraits(.isHeader)
    }

    private func resultRow(_ row: ResultRow) -> some View {
        let (detailKind, detail) = Self.detail(of: row.event)
        return CalendarEventRow(
            title: row.event.title,
            detail: detail,
            detailKind: detailKind,
            eventType: row.event.type,
            timing: row.timing,
            startTime: row.event.start.map(Self.timeText),
            endTime: row.event.end.map(Self.timeText),
            past: row.day < today,
            onTap: { openResult(row) }
        )
    }

    /// §2.3 / §2.4: the screen's 1 px `color-white-10` rules (OQ-calendar-home-003).
    private var hairline: some View {
        Token.white10
            .frame(maxWidth: .infinity)
            .frame(height: 1 / displayScale)
    }

    // MARK: - §3.2 Interactions

    private func motion(_ animation: Animation) -> Animation {
        // §3.2: "With Reduce Motion on, every spring or slide becomes a 0.2 s crossfade".
        reduceMotion ? Motion.crossfade : animation
    }

    /// §3.2 Tap a date: the snapshot-slice curtain expand, one spring (02-design §7.1 as amended) —
    /// the month is snapshotted and cut under the tapped week, the top slice slides up and the bottom
    /// slice down off screen, and the day fades in underneath. Phase 1 (here, no animation) puts the
    /// slices up over the day at opacity 0; phase 2 (`onChange(of: curtain)`) runs the spring.
    /// Reduce Motion keeps the plain crossfade.
    private func expand(_ date: Date) {
        guard curtain == nil else { return }
        let next = reduceMotion ? nil : makeCurtain(for: date, expanding: true)
        selectedDate = date
        topMinute = Self.defaultTopMinute(for: date, events: dayEvents(date), now: now)
        allDayExpanded = false
        lessonsExpanded = false     // §3.2: curtain re-entry collapses the lesson stack
        guard let next else {
            withAnimation(motion(Motion.curtain)) { mode = .day }
            return
        }
        withTransaction(Self.instant) {
            curtainProgress = 0
            curtain = next
            mode = .day
        }
    }

    /// Ends a slide without animating the reset, so the pager re-centres on the new page seamlessly.
    private static var instant: Transaction {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        return transaction
    }

    /// §3.2 C-040 leading back glyph (`onLeading`): the snapshot-slice collapse, the exact reverse of the expand (0.5 s). The
    /// month body under the day page is first positioned with the selected date's month section top
    /// under the header, then snapshotted and cut at the selected week; the slices slide back in.
    private func collapse() {
        guard curtain == nil else { return }
        let month = Self.monthStart(of: selectedDate)
        monthBody.scroll(to: month, animated: false)
        let next = reduceMotion ? nil : makeCurtain(for: selectedDate, expanding: false)
        guard let next else {
            withAnimation(motion(Motion.collapse)) {
                anchorMonth = month
                visibleMonth = month
                mode = .month
            }
            return
        }
        withTransaction(Self.instant) {
            anchorMonth = month
            visibleMonth = month
            curtainProgress = 1
            curtain = next
        }
    }

    /// §3.2 day paging: content drag, strip tap. Within a week the `topMinute` is kept.
    private func page(to date: Date, keepOffset: Bool) {
        let old = selectedDate
        let sameWeek = Self.calendar.isDate(date, equalTo: old, toGranularity: .weekOfYear)
        withAnimation(motion(Motion.page)) {
            selectedDate = date
            pageDrag = 0
            if !(keepOffset && sameWeek) { topMinute = Self.defaultTopMinute(for: date, events: events, now: now) }
        }
        slideTimeline(from: old, to: date)
    }

    /// §7.2 page by one day: the neighbour page (laid out at ±width) slides in, then the pager
    /// re-centres on it with no animation.
    private func page(by days: Int) {
        let date = Self.addDays(days, to: selectedDate)
        let sameWeek = Self.calendar.isDate(date, equalTo: selectedDate, toGranularity: .weekOfYear)
        withAnimation(motion(Motion.page)) {
            pageDrag = -CGFloat(days) * pageWidth
        } completion: {
            withTransaction(Self.instant) {
                selectedDate = date
                pageDrag = 0
                if !sameWeek { topMinute = Self.defaultTopMinute(for: date, events: dayEvents(date), now: now) }
            }
        }
    }

    /// §3.2 strip drag: "the selection moves to the same weekday … opens at the default anchor".
    /// The neighbouring week (laid out at ±width) slides in, then the bar re-centres on it.
    private func pageWeek(by weeks: Int) {
        let old = selectedDate
        let date = Self.addDays(7 * weeks, to: old)
        withAnimation(motion(Motion.page)) {
            stripDrag = -CGFloat(weeks) * pageWidth
        } completion: {
            withTransaction(Self.instant) {
                selectedDate = date
                stripDrag = 0
                topMinute = Self.defaultTopMinute(for: date, events: dayEvents(date), now: now)
            }
            // The week is confirmed; now the day's events follow it in from the same side.
            slideTimeline(from: old, to: date)
        }
    }

    // Both strips are sideways only, so a vertical drag on them scrolls the page
    // (HorizontalScrolling.swift).
    private func pageEnded(_ value: HorizontalPanValue) {
        switch commit(value) {
        case 1: page(by: 1)        // §3.2: "Left = next day."
        case -1: page(by: -1)
        default: withAnimation(motion(Motion.page)) { pageDrag = 0 }
        }
    }

    private func stripEnded(_ value: HorizontalPanValue) {
        switch commit(value) {
        case 1: pageWeek(by: 1)
        case -1: pageWeek(by: -1)
        default: withAnimation(motion(Motion.page)) { stripDrag = 0 }
        }
    }

    /// §3.2: "commits past 35 % of the width or at > 300 pt/s" — 1 next, −1 previous, 0 none.
    private func commit(_ value: HorizontalPanValue) -> Int {
        let width = pageWidth
        let dx = value.translation
        let velocity = value.velocity
        if dx < -width * Geometry.commitFraction || velocity < -Geometry.commitVelocity { return 1 }
        if dx > width * Geometry.commitFraction || velocity > Geometry.commitVelocity { return -1 }
        return 0
    }

    /// §3.2 Today: month → scroll (animated within ±1 screen height, else a jump); day → page.
    private func goToToday() {
        switch mode {
        case .month:
            // Always an eased scroll to today's month (owner, 2026-12-08); from further than two
            // screens it starts two screens short, on the side it comes from. Reduce Motion jumps.
            monthBody.scroll(to: Self.monthStart(of: today), animated: !reduceMotion,
                             duration: Motion.todayScrollDuration)
        case .day:
            if Self.calendar.isDate(today, equalTo: selectedDate, toGranularity: .weekOfYear) {
                page(to: today, keepOffset: true)
            } else {
                withAnimation(Motion.crossfade) {
                    selectedDate = today
                    topMinute = Self.defaultTopMinute(for: today, events: events, now: now)
                }
            }
        case .search:
            // §3.2: "Scrolls the list back to the first event on or after today."
            let groups = searchResults
            let target = groups.prefix { $0.day < today }.reduce(CGFloat(0)) { $0 + Self.groupHeight($1) }
            withAnimation(motion(Motion.todayScroll)) { listPosition.scrollTo(y: target) }
        }
    }

    /// §3 parked: no control calls this while search mode has no trigger (owner ruling).
    private func openSearch() {
        withAnimation(motion(Motion.searchOpen)) {
            origin = mode
            mode = .search
            focused = true
        }
    }

    /// §3.2 C-034 clear x: query non-empty → "Clears the text; the field stays focused";
    /// query empty → "Dismisses search".
    private func clearOrCloseSearch() {
        if query.isEmpty {
            closeSearch()
        } else {
            query = ""
            onSearch("")
        }
    }

    /// §3.2 C-034 clear x, query empty: "The originating body shows exactly as left, and the
    /// control row … restores".
    private func closeSearch() {
        withAnimation(motion(Motion.searchClose)) {
            query = ""
            focused = false
            mode = origin
        }
    }

    /// §3.2 C-121 row tap: "enter `day(row date)` with a 0.25 s crossfade … The event's start
    /// sits at 25 % of the viewport."
    private func openResult(_ row: ResultRow) {
        withAnimation(motion(Motion.resultToDay)) {
            query = ""
            focused = false
            selectedDate = row.day
            topMinute = row.event.start.map { Self.topMinute(placing: $0, at: 0.25) }
                ?? Self.defaultTopMinute(for: row.day, events: events, now: now)
            mode = .day
        }
    }

    // MARK: - §3.3 Day scroll anchor (D10)

    private static func defaultTopMinute(for day: Date, events: [Event], now: Date) -> Int {
        if calendar.isDate(day, inSameDayAs: now) {
            // "Today → the current time at 70 % of the 653 pt viewport, clamped".
            return topMinute(placing: minute(of: now), at: 0.7)
        }
        // "Any other day → anchor minute min(300, earliest timed start − 60), clamped ≥ 0 …
        // topMinute = anchor − 49" (OQ-calendar-home-001).
        // §3.3: "Lesson events do not count as timed events for this anchor."
        let starts = events.filter { !$0.isLesson && calendar.isDate($0.day, inSameDayAs: day) }.compactMap(\.start)
        let anchor = max(min(300, (starts.min() ?? 360) - 60), 0)
        return max(anchor - 49, 0)
    }

    /// The `topMinute` that puts `minute` at `fraction` of the viewport, clamped to C-120's range.
    private static func topMinute(placing minute: Int, at fraction: CGFloat) -> Int {
        let y = Geometry.timelinePadding + CGFloat(minute) * Geometry.pointsPerMinute
        let range = Geometry.timelineCanvas - Geometry.dayViewport
        let offset = min(max(y - fraction * Geometry.dayViewport, 0), range)
        return Int((offset / Geometry.pointsPerMinute).rounded())
    }

    // MARK: - §5 mapping

    private static func events(of state: State) -> [Event] {
        state.eventDates.indices.compactMap { index in
            guard let day = parse(state.eventDates[index], dayFormatter) else { return nil }
            func value(_ values: [String]) -> String? {
                index < values.count && !values[index].isEmpty ? values[index] : nil
            }
            return Event(
                id: "event-\(index + 1)",
                day: day,
                title: value(state.eventTitles) ?? "",
                type: value(state.eventTypes).flatMap(EventIndicator.EventType.init(rawValue:)) ?? .other,
                start: value(state.eventStarts).flatMap(minute(of:)),
                end: value(state.eventEnds).flatMap(minute(of:)),
                location: value(state.eventLocations),
                url: value(state.eventURLs),
                group: value(state.eventGroups) ?? "",
                recurring: index < state.eventRecurring.count && state.eventRecurring[index],
                programName: value(state.eventProgramNames),
                coverURL: value(state.eventCoverURLs).flatMap(URL.init(string:)),
                dayNumber: index < state.eventDayNumbers.count ? state.eventDayNumbers[index] : 0
            )
        }
    }

    /// "all-day first, then `startTime`, then `title`".
    private static func sorted(_ events: [Event]) -> [Event] {
        events.sorted {
            if $0.day != $1.day { return $0.day < $1.day }
            if $0.allDay != $1.allDay { return $0.allDay }
            if ($0.start ?? 0) != ($1.start ?? 0) { return ($0.start ?? 0) < ($1.start ?? 0) }
            return $0.title < $1.title
        }
    }

    /// §5 `detailKind` / `detail`: online (URL host, else location) · location · group.
    private static func detail(of event: Event) -> (CalendarEventBlock.DetailKind, String?) {
        if event.url != nil || event.type == .online {
            return (.online, event.url.flatMap { URL(string: $0)?.host } ?? event.location)
        }
        if let location = event.location { return (.location, location) }
        return (.group, event.group)
    }

    private static func groupHeight(_ group: ResultGroup) -> CGFloat {
        Geometry.resultHeader + CGFloat(group.rows.count) * Geometry.resultRow + Geometry.groupGap
    }

    private static func sectionHeight(of month: Date) -> CGFloat {
        let first = monthStart(of: month)
        let column = calendar.component(.weekday, from: first) - 1
        let days = calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        let rows = (column + days + 6) / 7
        return Geometry.monthLabelBand + CGFloat(rows) * Geometry.weekRow
    }

    // MARK: - Dates (D9: Gregorian, Sunday first)

    private static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 1
        return c
    }()

    private static func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.calendar = calendar
        f.dateFormat = format
        return f
    }

    private static let nowFormatter = formatter("yyyy-MM-dd'T'HH:mm")
    private static let dayFormatter = formatter("yyyy-MM-dd")
    private static let monthKeyFormatter = formatter("yyyy-MM")
    private static let monthNameFormatter = formatter("MMMM")
    private static let yearFormatter = formatter("yyyy")
    /// §2.3 / §2.4: "`EEEE – MMM d, yyyy`, en dash".
    private static let subtitleFormatter = formatter("EEEE – MMM d, yyyy")
    /// §5: times "h:mm a".
    private static let clockFormatter = formatter("h:mm a")

    private static func parse(_ text: String, _ formatter: DateFormatter) -> Date? { formatter.date(from: text) }

    private static func monthStart(of date: Date) -> Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
    }

    private static func addDays(_ days: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: days, to: date) ?? date
    }

    private static func minute(of date: Date) -> Int {
        calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
    }

    /// `HH:mm` → minute of day.
    private static func minute(of text: String) -> Int? {
        let parts = text.split(separator: ":").compactMap { Int($0) }
        return parts.count == 2 ? parts[0] * 60 + parts[1] : nil
    }

    private static func timeText(_ minute: Int) -> String {
        let base = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let date = calendar.date(byAdding: .minute, value: minute % 1440, to: base) ?? base
        return clockFormatter.string(from: date)
    }
}

// MARK: - §2.2 item 4 the UIKit month body

/// The curtain's two slices of the month-mode snapshot (§3.2 as amended 2026-12-07).
private struct Curtain: Equatable {
    let id = UUID()
    /// The title band, C-114 and every row down to and including the tapped one.
    let top: UIImage
    /// Everything below the tapped row.
    let bottom: UIImage
    /// The snapshot's top in the body region (the control row's bottom).
    let sliceTop: CGFloat
    /// The cut, from the snapshot's top (= the top slice's height).
    let split: CGFloat
    /// true: the expand (slices part); false: the collapse (slices close).
    let expanding: Bool

    static func == (lhs: Curtain, rhs: Curtain) -> Bool { lhs.id == rhs.id }
}

private extension View {
    /// An element-map annotation only while `condition` holds (the month body stays alive under
    /// the day page, where its parts are not on screen).
    @ViewBuilder
    func ui2Element(_ name: String, when condition: Bool) -> some View {
        if condition { ui2Element(name) } else { self }
    }
}

/// Bridges the controller's collection view into the screen.
private struct MonthBodyView: UIViewRepresentable {
    let controller: MonthBodyController
    let anchorMonth: Date
    let now: Date
    let fingerprint: Int
    let days: (Date) -> [MonthGrid.DayEvents]
    let onSelectDate: (Date) -> Void
    let onVisibleMonth: (Date) -> Void
    let onTodayArrow: (GlyphButton.Glyph?) -> Void

    func makeUIView(context: Context) -> UICollectionView {
        controller.configure(now: now, fingerprint: fingerprint, days: days,
                             onSelectDate: onSelectDate, onVisibleMonth: onVisibleMonth,
                             onTodayArrow: onTodayArrow)
        controller.start(at: anchorMonth)
        return controller.collectionView
    }

    func updateUIView(_ uiView: UICollectionView, context: Context) {
        controller.configure(now: now, fingerprint: fingerprint, days: days,
                             onSelectDate: onSelectDate, onVisibleMonth: onVisibleMonth,
                             onTodayArrow: onTodayArrow)
    }
}

/// The month body: a `UICollectionView` with cell reuse, a diffable data source and a custom
/// 7-column layout, one section per month. Only months near the viewport are loaded; more are
/// added as the scroll nears an end and the far ones are trimmed. The cells draw the C-113 /
/// C-115 design: each date is a C-113 MonthDayCell, each section's label band and row
/// separators are C-115's geometry and tokens.
private final class MonthBodyController: NSObject, UICollectionViewDelegate {

    /// One loaded month's items: its label band, then its dates.
    enum Item: Hashable {
        case band(Date)
        case day(Date)
    }

    private enum Loading {
        /// Months loaded around the anchor at the start, each side.
        static let initialSpan = 6
        /// Months added per load at an end.
        static let chunk = 6
        /// Most months alive at once; the far end is trimmed past this.
        static let maxLoaded = 24
        /// D8: "extended by 12 when within 3 months of an end".
        static let rangeExtension = 12
        static let rangeMargin = 3
    }

    private static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 1
        return c
    }()

    let layout = MonthBodyLayout()
    private(set) lazy var collectionView: MonthBodyCollectionView = makeCollectionView()
    private var dataSource: UICollectionViewDiffableDataSource<Date, Item>?

    private var now = Date()
    private var fingerprint: Int?
    private var days: (Date) -> [MonthGrid.DayEvents] = { _ in [] }
    private var onSelectDate: (Date) -> Void = { _ in }
    private var onVisibleMonth: (Date) -> Void = { _ in }
    private var onTodayArrow: (GlyphButton.Glyph?) -> Void = { _ in }

    /// D8: the range, in months from today's month (±24, extended by 12 near an end).
    private var rangeLower = -CalendarHomeMonthRange.months
    private var rangeUpper = CalendarHomeMonthRange.months
    /// The loaded months, ascending.
    private var months: [Date] = []
    private var pendingAnchor: Date?
    private var reportedMonth: Date?
    private var reportedArrow: GlyphButton.Glyph?
    private var hasReportedArrow = false
    private var adjusting = false

    func configure(now: Date, fingerprint: Int, days: @escaping (Date) -> [MonthGrid.DayEvents],
                   onSelectDate: @escaping (Date) -> Void, onVisibleMonth: @escaping (Date) -> Void,
                   onTodayArrow: @escaping (GlyphButton.Glyph?) -> Void) {
        self.now = now
        self.days = days
        self.onSelectDate = onSelectDate
        self.onVisibleMonth = onVisibleMonth
        self.onTodayArrow = onTodayArrow
        guard fingerprint != self.fingerprint else { return }
        let first = self.fingerprint == nil
        self.fingerprint = fingerprint
        guard !first, let dataSource else { return }
        var snapshot = dataSource.snapshot()
        snapshot.reconfigureItems(snapshot.itemIdentifiers)
        dataSource.apply(snapshot, animatingDifferences: false)
    }

    /// Loads the months around `anchor` and places its section top under the header on the first
    /// layout (§3.1: "Scrolled so <month>'s section top sits under the header").
    func start(at anchor: Date) {
        _ = collectionView
        let month = monthStart(anchor)
        load(around: month)
        pendingAnchor = month
    }

    // MARK: Taps (Today, the curtain)

    /// Scrolls `month`'s section top under the header — animated (`duration`, ease-in-out) when it
    /// is loaded and within ±1 screen height, else an instant jump.
    func scroll(to month: Date, animated: Bool, duration: TimeInterval = 0) {
        stopGlide()
        let month = monthStart(month)
        let wasLoaded = months.contains(month)
        let from = collectionView.contentOffset.y
        let fromMonth = reportedMonth
        if !wasLoaded { load(around: month) }
        collectionView.layoutIfNeeded()
        guard let target = sectionTop(of: month) else { return }
        guard animated, collectionView.bounds.height > 0 else {
            setOffset(target)
            return
        }
        // Owner, 2026-12-08: Today always scrolls there with easing. Further than `glideReach`
        // away, it first jumps (unseen) to `glideReach` short of the target on the side it comes
        // from, then glides the rest — a short eased scroll in the right direction, never a jump.
        let reach = collectionView.bounds.height * Glide.reachScreens
        let downward: Bool
        if wasLoaded {
            downward = target > from
        } else {
            downward = (fromMonth ?? month) < month
        }
        var start = wasLoaded ? from : target + (downward ? -reach : reach)
        if abs(target - start) > reach { start = target + (downward ? -reach : reach) }
        start = min(max(start, 0), max(collectionView.contentSize.height - collectionView.bounds.height, 0))
        setOffset(start)
        let screens = abs(target - start) / collectionView.bounds.height
        glide = GlideState(month: month, start: start, startTime: CACurrentMediaTime(), lastSet: start,
                           duration: min(max(duration, Glide.minDuration) + Double(screens) * Glide.perScreen,
                                         Glide.maxDuration))
        let link = CADisplayLink(target: self, selector: #selector(stepGlide(_:)))
        link.add(to: .main, forMode: .common)
        glideLink = link
    }

    // MARK: Today glide (a display-link scroll, so real cells draw on every frame)

    private enum Glide {
        // FLAGGED LITERAL — calendar-home §2.5 FL-5 (owner, 2026-12-08): Today glide distance,
        // duration and per-screen growth; no motion token.
        static let reachScreens: CGFloat = 2
        static let minDuration: TimeInterval = 0.35
        static let perScreen: TimeInterval = 0.1
        static let maxDuration: TimeInterval = 0.6
    }

    private struct GlideState {
        let month: Date
        var start: CGFloat
        let startTime: CFTimeInterval
        var lastSet: CGFloat
        let duration: TimeInterval
    }

    private var glide: GlideState?
    private var glideLink: CADisplayLink?

    @objc private func stepGlide(_ link: CADisplayLink) {
        guard var state = glide else { return stopGlide() }
        // A touch takes over the scroll.
        if collectionView.isTracking { return stopGlide() }
        // Loading months at an end shifts the offset; shift the glide's start with it.
        let shift = collectionView.contentOffset.y - state.lastSet
        state.start += shift
        guard let target = sectionTop(of: state.month) else { return stopGlide() }
        let t = min((link.targetTimestamp - state.startTime) / state.duration, 1)
        let eased = t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2       // ease-in-out (cubic)
        let y = state.start + (target - state.start) * CGFloat(eased)
        state.lastSet = y
        glide = state
        setOffset(y)
        if t >= 1 { stopGlide() }
    }

    private func stopGlide() {
        glideLink?.invalidate()
        glideLink = nil
        glide = nil
    }

    private func sectionTop(of month: Date) -> CGFloat? {
        months.firstIndex(of: month).flatMap { layout.sectionTop($0) }
    }

    private func setOffset(_ y: CGFloat) {
        collectionView.contentOffset = CGPoint(x: 0, y: y)
        collectionView.layoutIfNeeded()
    }

    /// The bottom of `date`'s week row, in the body's visible coordinates (0 = the body's top).
    func rowBottom(of date: Date) -> CGFloat? {
        guard let section = months.firstIndex(of: monthStart(date)),
              let frame = layout.dayFrame(section: section, day: Self.calendar.component(.day, from: date))
        else { return nil }
        let bottom = frame.maxY - collectionView.contentOffset.y
        guard bottom > 0 else { return nil }
        // A row cut off at the body's bottom cuts at the body's bottom.
        return min(bottom, collectionView.bounds.height)
    }

    /// The month-mode snapshot — `header` (the title band and C-114, drawn by SwiftUI) over the body
    /// as it stands — cut at `cut` points from its top. `fresh` renders pending updates first (the
    /// collapse, after a scroll made under the day page).
    func slices(header: UIImage, headerHeight: CGFloat, cutAt cut: CGFloat,
                fresh: Bool) -> (top: UIImage, bottom: UIImage)? {
        let width = collectionView.bounds.width
        let bodySize = collectionView.bounds.size
        guard width > 0, bodySize.height > 0 else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = collectionView.traitCollection.displayScale
        format.opaque = true
        let size = CGSize(width: width, height: headerHeight + bodySize.height)
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor(Token.layoutBackground).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            header.draw(in: CGRect(x: 0, y: 0, width: width, height: headerHeight))
            collectionView.drawHierarchy(in: CGRect(origin: CGPoint(x: 0, y: headerHeight), size: bodySize),
                                         afterScreenUpdates: fresh)
        }
        guard let cgImage = image.cgImage else { return nil }
        let scale = image.scale
        let cutPixels = (cut * scale).rounded()
        let topRect = CGRect(x: 0, y: 0, width: CGFloat(cgImage.width), height: cutPixels)
        let bottomRect = CGRect(x: 0, y: cutPixels, width: CGFloat(cgImage.width),
                                height: CGFloat(cgImage.height) - cutPixels)
        guard let top = cgImage.cropping(to: topRect), let bottom = cgImage.cropping(to: bottomRect) else { return nil }
        return (UIImage(cgImage: top, scale: scale, orientation: .up),
                UIImage(cgImage: bottom, scale: scale, orientation: .up))
    }

    // MARK: Setup

    private func makeCollectionView() -> MonthBodyCollectionView {
        let view = MonthBodyCollectionView(frame: .zero, collectionViewLayout: layout)
        view.backgroundColor = .clear
        view.showsVerticalScrollIndicator = false
        view.showsHorizontalScrollIndicator = false
        view.alwaysBounceHorizontal = false
        view.contentInsetAdjustmentBehavior = .never
        // Taps are C-113's own (`onTap`), not the collection view's selection.
        view.allowsSelection = false
        view.delegate = self
        view.onLayout = { [weak self] in self?.placePendingAnchor() }
        layout.months = { [weak self] in self?.months ?? [] }

        let dayCell = UICollectionView.CellRegistration<UICollectionViewCell, Date> { [weak self] cell, _, date in
            guard let self else { return }
            let types = self.eventTypes(on: date)
            let isToday = Self.calendar.isDate(date, inSameDayAs: self.now)
            cell.contentConfiguration = UIHostingConfiguration {
                MonthDayCell(date: date, today: isToday, eventTypes: types, onTap: { [weak self] in
                    self?.onSelectDate(date)
                })
            }
            .margins(.all, 0)
        }
        let bandCell = UICollectionView.CellRegistration<UICollectionViewCell, Date> { [weak self] cell, _, month in
            guard let self else { return }
            let current = Self.calendar.isDate(month, equalTo: self.now, toGranularity: .month)
            let column = Self.calendar.component(.weekday, from: month) - 1
            cell.contentConfiguration = UIHostingConfiguration {
                MonthBandLabel(month: month, isCurrentMonth: current, firstColumn: column)
            }
            .margins(.all, 0)
        }
        dataSource = UICollectionViewDiffableDataSource<Date, Item>(collectionView: view) { view, indexPath, item in
            switch item {
            case .band(let month): view.dequeueConfiguredReusableCell(using: bandCell, for: indexPath, item: month)
            case .day(let date): view.dequeueConfiguredReusableCell(using: dayCell, for: indexPath, item: date)
            }
        }
        return view
    }

    private func eventTypes(on date: Date) -> [EventIndicator.EventType] {
        let day = Self.calendar.component(.day, from: date)
        return days(monthStart(date)).first { $0.day == day }?.eventTypes ?? []
    }

    private func placePendingAnchor() {
        guard let anchor = pendingAnchor, collectionView.bounds.height > 0,
              let section = months.firstIndex(of: anchor), let top = layout.sectionTop(section) else { return }
        pendingAnchor = nil
        collectionView.contentOffset = CGPoint(x: 0, y: top)
        reportVisibleMonth()
    }

    // MARK: Loading and trimming

    private func monthStart(_ date: Date) -> Date {
        Self.calendar.date(from: Self.calendar.dateComponents([.year, .month], from: date)) ?? date
    }

    private func offset(of month: Date) -> Int {
        Self.calendar.dateComponents([.month], from: monthStart(now), to: month).month ?? 0
    }

    private func month(at offset: Int) -> Date {
        Self.calendar.date(byAdding: .month, value: offset, to: monthStart(now)) ?? now
    }

    /// D8: widen the range by 12 when `offset` comes within 3 months of an end.
    private func extendRange(toward offset: Int) {
        while offset - rangeLower < Loading.rangeMargin { rangeLower -= Loading.rangeExtension }
        while rangeUpper - offset < Loading.rangeMargin { rangeUpper += Loading.rangeExtension }
    }

    private func load(around month: Date) {
        let center = offset(of: month)
        extendRange(toward: center)
        let lower = max(center - Loading.initialSpan, rangeLower)
        let upper = min(center + Loading.initialSpan, rangeUpper)
        months = (lower...upper).map(month(at:))
        apply()
    }

    private func apply() {
        var snapshot = NSDiffableDataSourceSnapshot<Date, Item>()
        for month in months {
            snapshot.appendSections([month])
            let count = Self.calendar.range(of: .day, in: .month, for: month)?.count ?? 30
            let dates = (0..<count).compactMap { Self.calendar.date(byAdding: .day, value: $0, to: month) }
            snapshot.appendItems([.band(month)] + dates.map(Item.day), toSection: month)
        }
        layout.invalidateLayout()
        dataSource?.apply(snapshot, animatingDifferences: false)
    }

    private func stackHeight(of months: ArraySlice<Date>) -> CGFloat {
        months.reduce(0) { $0 + MonthBodyLayout.sectionHeight(of: $1) }
    }

    /// Adds months at an end the scroll nears, and trims the far end past `maxLoaded`.
    private func loadAndTrim() {
        guard !adjusting, pendingAnchor == nil, let first = months.first, let last = months.last else { return }
        let view = collectionView
        let y = view.contentOffset.y
        let height = view.bounds.height
        let contentHeight = stackHeight(of: months[...])
        adjusting = true
        defer { adjusting = false }

        if y + height * 2 > contentHeight {
            let lastOffset = offset(of: last)
            extendRange(toward: lastOffset)
            let upper = min(lastOffset + Loading.chunk, rangeUpper)
            if upper > lastOffset {
                months.append(contentsOf: (lastOffset + 1...upper).map(month(at:)))
                let excess = months.count - Loading.maxLoaded
                var removed: CGFloat = 0
                if excess > 0 {
                    removed = stackHeight(of: months.prefix(excess))
                    months.removeFirst(excess)
                }
                apply()
                view.layoutIfNeeded()
                if removed > 0 { view.contentOffset.y -= removed }
            }
        } else if y < height {
            let firstOffset = offset(of: first)
            extendRange(toward: firstOffset)
            let lower = max(firstOffset - Loading.chunk, rangeLower)
            if lower < firstOffset {
                let added = (lower...firstOffset - 1).map(month(at:))
                months.insert(contentsOf: added, at: 0)
                let excess = months.count - Loading.maxLoaded
                if excess > 0 { months.removeLast(excess) }
                apply()
                view.layoutIfNeeded()
                view.contentOffset.y += stackHeight(of: added[...])
            }
        }
    }

    // MARK: Visible month

    /// §3.2: "the section containing the point 1 pt below the header's bottom edge".
    private func reportVisibleMonth() {
        let y = collectionView.contentOffset.y + 1
        var top: CGFloat = 0
        var visible = months.first
        for month in months {
            if top > y { break }
            visible = month
            top += MonthBodyLayout.sectionHeight(of: month)
        }
        guard let visible else { return }
        reportTodayArrow(top: visible)
        guard visible != reportedMonth else { return }
        reportedMonth = visible
        onVisibleMonth(visible)
    }

    /// calendar-home §2.1 Today action, `month`: up when today's month is above the top-most
    /// visible month, none when its section is in the viewport, down when below it.
    private func reportTodayArrow(top visible: Date) {
        let todayMonth = monthStart(now)
        let arrow: GlyphButton.Glyph?
        if todayMonth < visible {
            arrow = .arrowUp
        } else if let section = months.firstIndex(of: todayMonth), let top = layout.sectionTop(section) {
            arrow = top < collectionView.contentOffset.y + collectionView.bounds.height ? nil : .arrowDown
        } else {
            arrow = .arrowDown                              // not loaded: beyond the loaded months
        }
        guard !hasReportedArrow || arrow != reportedArrow else { return }
        hasReportedArrow = true
        reportedArrow = arrow
        onTodayArrow(arrow)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard pendingAnchor == nil else { return }
        loadAndTrim()
        reportVisibleMonth()
    }
}

/// D8's base range, months either side of today (calendar-home §2.2 item 4).
private enum CalendarHomeMonthRange {
    // GAP — calendar-home §3.2 / §2.2: range "±24 months from today" (D8).
    static let months = 24
}

/// Runs a hook after each layout pass (the first one places the anchor month).
private final class MonthBodyCollectionView: UICollectionView {
    var onLayout: () -> Void = {}

    override func layoutSubviews() {
        super.layoutSubviews()
        onLayout()
    }
}

/// The custom 7-column layout (C-115 §2 geometry): per month a 27 pt label band, then week rows
/// 69 pt tall split into `width / 7` columns, Sunday first — only the month's own dates, row 1 from
/// the 1st's column — and a 1 px separator along the top of every row spanning only its dates.
private final class MonthBodyLayout: UICollectionViewLayout {

    private enum Geometry {
        // FLAGGED LITERAL — C-115 §2: label band "27 pt tall" (02-design §4.3), no token.
        static let labelBand: CGFloat = 27
        // FLAGGED LITERAL — C-115 §2: week rows "each 69 pt tall" (02-design §4.1), no token.
        static let rowHeight: CGFloat = 69
        /// D9: "Sunday first".
        static let columns = 7
    }

    private static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 1
        return c
    }()

    /// The loaded months, ascending — the sections, in order.
    var months: () -> [Date] = { [] }

    private var itemAttributes: [IndexPath: UICollectionViewLayoutAttributes] = [:]
    private var separatorAttributes: [IndexPath: UICollectionViewLayoutAttributes] = [:]
    private var sectionTops: [CGFloat] = []
    private var contentHeight: CGFloat = 0

    override init() {
        super.init()
        register(MonthSeparatorView.self, forDecorationViewOfKind: MonthSeparatorView.kind)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        register(MonthSeparatorView.self, forDecorationViewOfKind: MonthSeparatorView.kind)
    }

    /// §2: "Height = 27 + rows × 69", rows = ceil((col of 1st + days in month) / 7).
    static func sectionHeight(of month: Date) -> CGFloat {
        let column = calendar.component(.weekday, from: month) - 1
        let days = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        let rows = (column + days + Geometry.columns - 1) / Geometry.columns
        return Geometry.labelBand + CGFloat(rows) * Geometry.rowHeight
    }

    func sectionTop(_ section: Int) -> CGFloat? {
        prepareIfNeeded()
        return section < sectionTops.count ? sectionTops[section] : nil
    }

    func dayFrame(section: Int, day: Int) -> CGRect? {
        prepareIfNeeded()
        return itemAttributes[IndexPath(item: day, section: section)]?.frame
    }

    private var needsPrepare = true

    private func prepareIfNeeded() {
        if needsPrepare || sectionTops.count != months().count { prepare() }
    }

    override func invalidateLayout() {
        super.invalidateLayout()
        needsPrepare = true
    }

    override func prepare() {
        super.prepare()
        needsPrepare = false
        itemAttributes.removeAll()
        separatorAttributes.removeAll()
        sectionTops.removeAll()
        let width = collectionView?.bounds.width ?? 0
        let colW = width / CGFloat(Geometry.columns)
        let hairline = 1 / max(collectionView?.traitCollection.displayScale ?? 1, 1)
        var y: CGFloat = 0
        for (section, month) in months().enumerated() {
            sectionTops.append(y)
            let band = UICollectionViewLayoutAttributes(forCellWith: IndexPath(item: 0, section: section))
            band.frame = CGRect(x: 0, y: y, width: width, height: Geometry.labelBand)
            itemAttributes[band.indexPath] = band
            let firstColumn = Self.calendar.component(.weekday, from: month) - 1
            let count = Self.calendar.range(of: .day, in: .month, for: month)?.count ?? 30
            let rowsTop = y + Geometry.labelBand
            for day in 1...count {
                let index = firstColumn + day - 1
                let attributes = UICollectionViewLayoutAttributes(forCellWith: IndexPath(item: day, section: section))
                attributes.frame = CGRect(x: CGFloat(index % Geometry.columns) * colW,
                                          y: rowsTop + CGFloat(index / Geometry.columns) * Geometry.rowHeight,
                                          width: colW, height: Geometry.rowHeight)
                itemAttributes[attributes.indexPath] = attributes
            }
            let rows = (firstColumn + count + Geometry.columns - 1) / Geometry.columns
            for row in 0..<rows {
                // C-115 §2 Separator: "along the top of every week row, spanning only the columns
                // holding this month's dates in that row".
                let start = row * Geometry.columns
                let firstCol = max(firstColumn - start, 0)
                let lastCol = min(firstColumn + count - 1 - start, Geometry.columns - 1)
                let separator = UICollectionViewLayoutAttributes(
                    forDecorationViewOfKind: MonthSeparatorView.kind, with: IndexPath(item: row, section: section))
                separator.frame = CGRect(x: CGFloat(firstCol) * colW, y: rowsTop + CGFloat(row) * Geometry.rowHeight,
                                         width: CGFloat(lastCol - firstCol + 1) * colW, height: hairline)
                separator.zIndex = -1
                separatorAttributes[separator.indexPath] = separator
            }
            y += Self.sectionHeight(of: month)
        }
        contentHeight = y
    }

    override var collectionViewContentSize: CGSize {
        CGSize(width: collectionView?.bounds.width ?? 0, height: contentHeight)
    }

    override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? {
        itemAttributes.values.filter { $0.frame.intersects(rect) }
            + separatorAttributes.values.filter { $0.frame.intersects(rect) }
    }

    override func layoutAttributesForItem(at indexPath: IndexPath) -> UICollectionViewLayoutAttributes? {
        itemAttributes[indexPath]
    }

    override func layoutAttributesForDecorationView(ofKind elementKind: String,
                                                    at indexPath: IndexPath) -> UICollectionViewLayoutAttributes? {
        elementKind == MonthSeparatorView.kind ? separatorAttributes[indexPath] : nil
    }

    override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool {
        newBounds.width != collectionView?.bounds.width
    }
}

/// C-115 §2 Separator: "1 px `color-white-10`".
private final class MonthSeparatorView: UICollectionReusableView {
    static let kind = "calendar-home.month-separator"

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(Token.white10)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        backgroundColor = UIColor(Token.white10)
    }
}

/// C-115 §2 Label band, drawn by each section's band cell: "3-letter month (`MMM`, \"Oct\")" in
/// `type-title-tile`, `color-negative` in `today`'s month, centred over the 1st's column, baseline
/// 6 pt above the band bottom.
private struct MonthBandLabel: View {
    let month: Date
    let isCurrentMonth: Bool
    let firstColumn: Int

    private enum Geometry {
        // FLAGGED LITERAL — C-115 §2: label band "27 pt tall" (02-design §4.3), no token.
        static let labelBand: CGFloat = 27
        // FLAGGED LITERAL — C-115 §2: label "baseline 6 pt above the band bottom" (OQ-C-115-1).
        static let labelBaselineInset: CGFloat = 6
        static let columns: CGFloat = 7
    }

    private static let labelFormatter: DateFormatter = {
        let f = DateFormatter()
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 1
        f.calendar = calendar
        f.dateFormat = "MMM"
        return f
    }()

    var body: some View {
        GeometryReader { proxy in
            let colW = proxy.size.width / Geometry.columns
            ZStack(alignment: Alignment(horizontal: .leading, vertical: .lastTextBaseline)) {
                Color.clear
                    .frame(height: Geometry.labelBand)
                    .alignmentGuide(.lastTextBaseline) { $0.height - Geometry.labelBaselineInset }
                Text(verbatim: Self.labelFormatter.string(from: month))
                    .designTextStyle(Token.TypeStyle.titleTile)
                    .foregroundStyle(isCurrentMonth ? Token.negative : Token.white100)
                    .lineLimit(1)
                    .fixedSize()
                    .frame(width: colW)
                    .offset(x: CGFloat(firstColumn) * colW)
            }
            .frame(width: proxy.size.width, height: Geometry.labelBand, alignment: .leading)
        }
        .frame(height: Geometry.labelBand)
        .accessibilityHidden(true)
    }
}

// MARK: - Page frame

/// Takes the height it is offered. With none offered (the capture's sizing pass proposes zero)
/// it states the reference device's page height — a fallback, never a floor (the video-editor
/// `VideoEditorFill` precedent).
private struct CalendarHomeFill: Layout {
    /// GAP — calendar-home §2: the page's content height on the reference device (body region 813
    /// + C-084 84 = the 956 canvas less its 59 top inset, iphone-16-pro-max); no device-size
    /// token. Used only when no height is proposed.
    private static let pageHeight: CGFloat = 897

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let height = proposal.height ?? 0
        return CGSize(
            width: proposal.width ?? 0,
            height: height > 0 && height.isFinite ? height : Self.pageHeight
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}

// MARK: - Sample states (the preview props, written as Swift — §5 fixture set F)

extension CalendarHomeScreen.State {
    /// §3 state "month-current".
    static let monthCurrent = Self(
        mode: "month", origin: "month", now: "2026-10-20T22:42", topMonth: "2026-10",
        selectedDate: "2026-10-20", query: "", focused: false,
        loading: false, searchFetching: false, searchFailed: false,
        eventDates: [
            "2026-10-01",
            "2026-10-02",
            "2026-10-05",
            "2026-10-05",
            "2026-10-06",
            "2026-10-08",
            "2026-10-09",
            "2026-10-09",
            "2026-10-09",
            "2026-10-09",
            "2026-10-12",
            "2026-10-12",
            "2026-10-15",
            "2026-10-19",
            "2026-10-19",
            "2026-10-20",
            "2026-10-23",
            "2026-10-23",
            "2026-10-23",
            "2026-10-23",
            "2026-10-23",
            "2026-10-26",
            "2026-10-27",
            "2026-10-27",
            "2026-10-27",
            "2026-10-31",
            "2026-11-02",
            "2026-11-03",
            "2026-11-03",
            "2026-11-06",
            "2026-11-06",
            "2026-11-06",
            "2026-11-09",
            "2026-11-09",
            "2026-11-09",
            "2026-11-09",
            "2026-11-13",
            "2026-11-13",
            "2026-11-16",
            "2026-11-20",
            "2026-11-20",
            "2026-11-23",
            "2026-11-27"
        ],
        eventTitles: [
            "Meeting 1",
            "Other 1",
            "Lesson 1",
            "Meeting 2",
            "Online 1",
            "Lesson 1",
            "Lesson 1",
            "Meeting 2",
            "Online 3",
            "Deadline 4",
            "Meeting 1",
            "Online 2",
            "Social 1",
            "Lesson 1",
            "Meeting 2",
            "Daily team sync",
            "Lesson 1",
            "Meeting 2",
            "Online 3",
            "Deadline 4",
            "Social 5",
            "Lesson 1",
            "Lesson 1",
            "Social 2",
            "Other 3",
            "Social 1",
            "Meeting 1",
            "Lesson 1",
            "Meeting 2",
            "Lesson 1",
            "Meeting 2",
            "Online 3",
            "Lesson 1",
            "Meeting 2",
            "Online 3",
            "Deadline 4",
            "Meeting 1",
            "Online 2",
            "Lesson 1",
            "Meeting 1",
            "Online 2",
            "Lesson 1",
            "Social 1"
        ],
        eventTypes: [
            "meeting",
            "other",
            "lesson",
            "meeting",
            "online",
            "lesson",
            "lesson",
            "meeting",
            "online",
            "deadline",
            "meeting",
            "online",
            "social",
            "lesson",
            "meeting",
            "meeting",
            "lesson",
            "meeting",
            "online",
            "deadline",
            "social",
            "lesson",
            "lesson",
            "social",
            "other",
            "social",
            "meeting",
            "lesson",
            "meeting",
            "lesson",
            "meeting",
            "online",
            "lesson",
            "meeting",
            "online",
            "deadline",
            "meeting",
            "online",
            "lesson",
            "meeting",
            "online",
            "lesson",
            "social"
        ],
        eventStarts: [
            "09:00",
            "09:00",
            "09:00",
            "10:00",
            "09:00",
            "09:00",
            "09:00",
            "10:00",
            "11:00",
            "12:00",
            "09:00",
            "10:00",
            "09:00",
            "09:00",
            "10:00",
            "09:47",
            "09:00",
            "10:00",
            "11:00",
            "12:00",
            "13:00",
            "09:00",
            "09:00",
            "10:00",
            "11:00",
            "09:00",
            "09:00",
            "09:00",
            "10:00",
            "09:00",
            "10:00",
            "11:00",
            "09:00",
            "10:00",
            "11:00",
            "12:00",
            "09:00",
            "10:00",
            "09:00",
            "09:00",
            "10:00",
            "09:00",
            "09:00"
        ],
        eventEnds: [
            "10:00",
            "10:00",
            "10:00",
            "11:00",
            "10:00",
            "10:00",
            "10:00",
            "11:00",
            "12:00",
            "13:00",
            "10:00",
            "11:00",
            "10:00",
            "10:00",
            "11:00",
            "10:13",
            "10:00",
            "11:00",
            "12:00",
            "13:00",
            "14:00",
            "10:00",
            "10:00",
            "11:00",
            "12:00",
            "10:00",
            "10:00",
            "10:00",
            "11:00",
            "10:00",
            "11:00",
            "12:00",
            "10:00",
            "11:00",
            "12:00",
            "13:00",
            "10:00",
            "11:00",
            "10:00",
            "10:00",
            "11:00",
            "10:00",
            "10:00"
        ],
        eventLocations: [
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            ""
        ],
        eventURLs: [
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            ""
        ],
        eventGroups: [
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Leadership Team",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults"
        ],
        eventRecurring: [
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            true,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false
        ]
    )

    /// §3 state "month-next-year".
    static let monthNextYear = Self(
        mode: "month", origin: "month", now: "2026-10-20T22:42", topMonth: "2027-04",
        selectedDate: "2026-10-20", query: "", focused: false,
        loading: false, searchFetching: false, searchFailed: false,
        eventDates: [
            "2027-04-01",
            "2027-04-05",
            "2027-04-05",
            "2027-04-08",
            "2027-04-12",
            "2027-04-15",
            "2027-04-15",
            "2027-04-15",
            "2027-04-19",
            "2027-04-19",
            "2027-04-22",
            "2027-04-26",
            "2027-04-26",
            "2027-04-26",
            "2027-04-26",
            "2027-05-03",
            "2027-05-10"
        ],
        eventTitles: [
            "Lesson 1",
            "Lesson 1",
            "Meeting 2",
            "Online 1",
            "Meeting 1",
            "Lesson 1",
            "Meeting 2",
            "Deadline 3",
            "Lesson 1",
            "Meeting 2",
            "Social 1",
            "Lesson 1",
            "Meeting 2",
            "Online 3",
            "Deadline 4",
            "Lesson 1",
            "Meeting 1"
        ],
        eventTypes: [
            "lesson",
            "lesson",
            "meeting",
            "online",
            "meeting",
            "lesson",
            "meeting",
            "deadline",
            "lesson",
            "meeting",
            "social",
            "lesson",
            "meeting",
            "online",
            "deadline",
            "lesson",
            "meeting"
        ],
        eventStarts: [
            "09:00",
            "09:00",
            "10:00",
            "09:00",
            "09:00",
            "09:00",
            "10:00",
            "11:00",
            "09:00",
            "10:00",
            "09:00",
            "09:00",
            "10:00",
            "11:00",
            "12:00",
            "09:00",
            "09:00"
        ],
        eventEnds: [
            "10:00",
            "10:00",
            "11:00",
            "10:00",
            "10:00",
            "10:00",
            "11:00",
            "12:00",
            "10:00",
            "11:00",
            "10:00",
            "10:00",
            "11:00",
            "12:00",
            "13:00",
            "10:00",
            "10:00"
        ],
        eventLocations: [
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            ""
        ],
        eventURLs: [
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            ""
        ],
        eventGroups: [
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults"
        ],
        eventRecurring: [
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false
        ]
    )

    /// §3 state "month-dense".
    static let monthDense = Self(
        mode: "month", origin: "month", now: "2026-10-20T22:42", topMonth: "2026-09",
        selectedDate: "2026-10-20", query: "", focused: false,
        loading: false, searchFetching: false, searchFailed: false,
        eventDates: [
            "2026-09-01",
            "2026-09-01",
            "2026-09-02",
            "2026-09-02",
            "2026-09-03",
            "2026-09-04",
            "2026-09-04",
            "2026-09-04",
            "2026-09-04",
            "2026-09-06",
            "2026-09-07",
            "2026-09-07",
            "2026-09-09",
            "2026-09-09",
            "2026-09-09",
            "2026-09-10",
            "2026-09-11",
            "2026-09-11",
            "2026-09-11",
            "2026-09-11",
            "2026-09-11",
            "2026-09-16",
            "2026-09-16",
            "2026-09-16",
            "2026-09-16",
            "2026-09-21",
            "2026-09-21",
            "2026-09-28",
            "2026-09-28",
            "2026-09-30",
            "2026-09-30",
            "2026-09-30",
            "2026-09-30",
            "2026-10-01",
            "2026-10-02",
            "2026-10-05",
            "2026-10-05",
            "2026-10-06",
            "2026-10-08",
            "2026-10-09",
            "2026-10-09",
            "2026-10-09",
            "2026-10-09",
            "2026-10-12",
            "2026-10-12",
            "2026-10-15",
            "2026-10-19",
            "2026-10-19",
            "2026-10-20",
            "2026-10-23",
            "2026-10-23",
            "2026-10-23",
            "2026-10-23",
            "2026-10-23",
            "2026-10-26",
            "2026-10-27",
            "2026-10-27",
            "2026-10-27",
            "2026-10-31"
        ],
        eventTitles: [
            "Lesson 1",
            "Meeting 2",
            "Lesson 1",
            "Online 2",
            "Meeting 1",
            "Lesson 1",
            "Meeting 2",
            "Online 3",
            "Deadline 4",
            "Other 1",
            "Meeting 1",
            "Social 2",
            "Lesson 1",
            "Online 2",
            "Meeting 3",
            "Meeting 1",
            "Lesson 1",
            "Meeting 2",
            "Online 3",
            "Deadline 4",
            "Social 5",
            "Lesson 1",
            "Meeting 2",
            "Online 3",
            "Deadline 4",
            "Meeting 1",
            "Online 2",
            "Lesson 1",
            "Meeting 2",
            "Lesson 1",
            "Meeting 2",
            "Online 3",
            "Social 4",
            "Meeting 1",
            "Other 1",
            "Lesson 1",
            "Meeting 2",
            "Online 1",
            "Lesson 1",
            "Lesson 1",
            "Meeting 2",
            "Online 3",
            "Deadline 4",
            "Meeting 1",
            "Online 2",
            "Social 1",
            "Lesson 1",
            "Meeting 2",
            "Daily team sync",
            "Lesson 1",
            "Meeting 2",
            "Online 3",
            "Deadline 4",
            "Social 5",
            "Lesson 1",
            "Lesson 1",
            "Social 2",
            "Other 3",
            "Social 1"
        ],
        eventTypes: [
            "lesson",
            "meeting",
            "lesson",
            "online",
            "meeting",
            "lesson",
            "meeting",
            "online",
            "deadline",
            "other",
            "meeting",
            "social",
            "lesson",
            "online",
            "meeting",
            "meeting",
            "lesson",
            "meeting",
            "online",
            "deadline",
            "social",
            "lesson",
            "meeting",
            "online",
            "deadline",
            "meeting",
            "online",
            "lesson",
            "meeting",
            "lesson",
            "meeting",
            "online",
            "social",
            "meeting",
            "other",
            "lesson",
            "meeting",
            "online",
            "lesson",
            "lesson",
            "meeting",
            "online",
            "deadline",
            "meeting",
            "online",
            "social",
            "lesson",
            "meeting",
            "meeting",
            "lesson",
            "meeting",
            "online",
            "deadline",
            "social",
            "lesson",
            "lesson",
            "social",
            "other",
            "social"
        ],
        eventStarts: [
            "09:00",
            "10:00",
            "09:00",
            "10:00",
            "09:00",
            "09:00",
            "10:00",
            "11:00",
            "12:00",
            "09:00",
            "09:00",
            "10:00",
            "09:00",
            "10:00",
            "11:00",
            "09:00",
            "09:00",
            "10:00",
            "11:00",
            "12:00",
            "13:00",
            "09:00",
            "10:00",
            "11:00",
            "12:00",
            "09:00",
            "10:00",
            "09:00",
            "10:00",
            "09:00",
            "10:00",
            "11:00",
            "12:00",
            "09:00",
            "09:00",
            "09:00",
            "10:00",
            "09:00",
            "09:00",
            "09:00",
            "10:00",
            "11:00",
            "12:00",
            "09:00",
            "10:00",
            "09:00",
            "09:00",
            "10:00",
            "09:47",
            "09:00",
            "10:00",
            "11:00",
            "12:00",
            "13:00",
            "09:00",
            "09:00",
            "10:00",
            "11:00",
            "09:00"
        ],
        eventEnds: [
            "10:00",
            "11:00",
            "10:00",
            "11:00",
            "10:00",
            "10:00",
            "11:00",
            "12:00",
            "13:00",
            "10:00",
            "10:00",
            "11:00",
            "10:00",
            "11:00",
            "12:00",
            "10:00",
            "10:00",
            "11:00",
            "12:00",
            "13:00",
            "14:00",
            "10:00",
            "11:00",
            "12:00",
            "13:00",
            "10:00",
            "11:00",
            "10:00",
            "11:00",
            "10:00",
            "11:00",
            "12:00",
            "13:00",
            "10:00",
            "10:00",
            "10:00",
            "11:00",
            "10:00",
            "10:00",
            "10:00",
            "11:00",
            "12:00",
            "13:00",
            "10:00",
            "11:00",
            "10:00",
            "10:00",
            "11:00",
            "10:13",
            "10:00",
            "11:00",
            "12:00",
            "13:00",
            "14:00",
            "10:00",
            "10:00",
            "11:00",
            "12:00",
            "10:00"
        ],
        eventLocations: [
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            ""
        ],
        eventURLs: [
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            ""
        ],
        eventGroups: [
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Leadership Team",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults"
        ],
        eventRecurring: [
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            true,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false
        ]
    )

    /// Owner preview "day-past" (covers §3 state day-past) — the owner's props, kept.
    static let dayPast = Self(
        mode: "day", origin: "day", now: "2026-10-20T22:42", topMonth: "2026-07",
        selectedDate: "2026-07-29", query: "", focused: false,
        loading: false, searchFetching: false, searchFailed: false,
        eventDates: [
            "2026-07-29",
            "2026-07-29"
        ],
        eventTitles: [
            "Daily team sync",
            "Luke & Scott"
        ],
        eventTypes: [
            "meeting",
            "meeting"
        ],
        eventStarts: [
            "09:47",
            "13:02"
        ],
        eventEnds: [
            "10:13",
            "13:59"
        ],
        eventLocations: [
            "",
            "Three Forks Steakhouse"
        ],
        eventURLs: [
            "",
            ""
        ],
        eventGroups: [
            "Leadership Team",
            "Young Adults"
        ],
        eventRecurring: [
            true,
            true
        ]
    )

    /// §3 state "day-today".
    static let dayToday = Self(
        mode: "day", origin: "day", now: "2026-10-20T22:42", topMonth: "2026-10",
        selectedDate: "2026-10-20", query: "", focused: false,
        loading: false, searchFetching: false, searchFailed: false,
        eventDates: [
            "2026-10-20"
        ],
        eventTitles: [
            "Daily team sync"
        ],
        eventTypes: [
            "meeting"
        ],
        eventStarts: [
            "09:47"
        ],
        eventEnds: [
            "10:13"
        ],
        eventLocations: [
            ""
        ],
        eventURLs: [
            ""
        ],
        eventGroups: [
            "Leadership Team"
        ],
        eventRecurring: [
            true
        ]
    )

    /// Owner preview "day-overlap" (covers §3 state day-overlap) — the owner's props, kept.
    static let dayOverlap = Self(
        mode: "day", origin: "day", now: "2026-10-20T22:42", topMonth: "2026-07",
        selectedDate: "2026-07-31", query: "", focused: false,
        loading: false, searchFetching: false, searchFailed: false,
        eventDates: [
            "2026-07-31",
            "2026-07-31"
        ],
        eventTitles: [
            "Daily Inspiration",
            "Group Meeting"
        ],
        eventTypes: [
            "meeting",
            "meeting"
        ],
        eventStarts: [
            "07:30",
            "10:02"
        ],
        eventEnds: [
            "08:00",
            "10:58"
        ],
        eventLocations: [
            "",
            "Starbucks"
        ],
        eventURLs: [
            "",
            ""
        ],
        eventGroups: [
            "Leadership Team",
            "Young Adults"
        ],
        eventRecurring: [
            true,
            true
        ]
    )

    /// §3 state "day-allday".
    static let dayAllday = Self(
        mode: "day", origin: "day", now: "2026-10-20T22:42", topMonth: "2026-07",
        selectedDate: "2026-07-22", query: "", focused: false,
        loading: false, searchFetching: false, searchFailed: false,
        eventDates: [
            "2026-07-22",
            "2026-07-22"
        ],
        eventTitles: [
            "Team offsite",
            "Daily team sync"
        ],
        eventTypes: [
            "lesson",
            "meeting"
        ],
        eventStarts: [
            "",
            "09:47"
        ],
        eventEnds: [
            "",
            "10:13"
        ],
        eventLocations: [
            "",
            ""
        ],
        eventURLs: [
            "",
            ""
        ],
        eventGroups: [
            "Young Adults",
            "Leadership Team"
        ],
        eventRecurring: [
            false,
            true
        ]
    )

    /// §3 state "day-lesson-one" (calendar-lessons, §5 fixture set F lesson days).
    static let dayLessonOne = Self(
        mode: "day", origin: "day", now: "2026-10-20T22:42", topMonth: "2026-12",
        selectedDate: "2026-12-02", query: "", focused: false,
        loading: false, searchFetching: false, searchFailed: false,
        eventDates: [
            "2026-12-02"
        ],
        eventTitles: [
            "Day 14: Gospel of John"
        ],
        eventTypes: [
            "lesson"
        ],
        eventStarts: [
            "08:00"
        ],
        eventEnds: [
            ""
        ],
        eventLocations: [""],
        eventURLs: [""],
        eventGroups: [
            "Tuesday Men's Group"
        ],
        eventRecurring: [false],
        eventProgramNames: [
            "Gospel of John"
        ],
        eventCoverURLs: [
            "http://localhost:5961/api/projects/makeready/images/john-well-conversation"
        ],
        eventDayNumbers: [14]
    )

    /// §3 state "day-lessons-collapsed" (calendar-lessons, §5 fixture set F lesson days).
    static let dayLessonsCollapsed = Self(
        mode: "day", origin: "day", now: "2026-10-20T22:42", topMonth: "2026-12",
        selectedDate: "2026-12-03", query: "", focused: false,
        loading: false, searchFetching: false, searchFailed: false,
        eventDates: [
            "2026-12-03",
            "2026-12-03",
            "2026-12-03",
            "2026-12-03",
            "2026-12-03"
        ],
        eventTitles: [
            "Day 3: Foundations of Faith",
            "Day 14: Gospel of John",
            "Day 6: Gospel of John",
            "Day 2: Psalms of Ascent",
            "Daily team sync"
        ],
        eventTypes: [
            "lesson",
            "lesson",
            "lesson",
            "lesson",
            "meeting"
        ],
        eventStarts: [
            "08:00",
            "08:00",
            "08:00",
            "08:00",
            "09:47"
        ],
        eventEnds: [
            "",
            "",
            "",
            "",
            "10:13"
        ],
        eventLocations: ["", "", "", "", ""],
        eventURLs: ["", "", "", "", ""],
        eventGroups: [
            "Young Adults",
            "Tuesday Men's Group",
            "Young Adults",
            "Leadership Team",
            "Leadership Team"
        ],
        eventRecurring: [false, false, false, false, true],
        eventProgramNames: [
            "Foundations of Faith",
            "Gospel of John",
            "Gospel of John",
            "Psalms of Ascent",
            ""
        ],
        eventCoverURLs: [
            "http://localhost:5961/api/projects/makeready/images/genesis-creation-animals",
            "http://localhost:5961/api/projects/makeready/images/john-vine-branches",
            "http://localhost:5961/api/projects/makeready/images/john-lazarus-called",
            "http://localhost:5961/api/projects/makeready/images/psalms-shepherd-valley",
            ""
        ],
        eventDayNumbers: [3, 14, 6, 2, 0]
    )

    /// §3 state "day-lessons-expanded" (calendar-lessons, §5 fixture set F lesson days).
    static let dayLessonsExpanded = Self(
        mode: "day", origin: "day", now: "2026-10-20T22:42", topMonth: "2026-12",
        selectedDate: "2026-12-03", query: "", focused: false,
        loading: false, searchFetching: false, searchFailed: false,
        eventDates: [
            "2026-12-03",
            "2026-12-03",
            "2026-12-03",
            "2026-12-03",
            "2026-12-03"
        ],
        eventTitles: [
            "Day 3: Foundations of Faith",
            "Day 14: Gospel of John",
            "Day 6: Gospel of John",
            "Day 2: Psalms of Ascent",
            "Daily team sync"
        ],
        eventTypes: [
            "lesson",
            "lesson",
            "lesson",
            "lesson",
            "meeting"
        ],
        eventStarts: [
            "08:00",
            "08:00",
            "08:00",
            "08:00",
            "09:47"
        ],
        eventEnds: [
            "",
            "",
            "",
            "",
            "10:13"
        ],
        eventLocations: ["", "", "", "", ""],
        eventURLs: ["", "", "", "", ""],
        eventGroups: [
            "Young Adults",
            "Tuesday Men's Group",
            "Young Adults",
            "Leadership Team",
            "Leadership Team"
        ],
        eventRecurring: [false, false, false, false, true],
        eventProgramNames: [
            "Foundations of Faith",
            "Gospel of John",
            "Gospel of John",
            "Psalms of Ascent",
            ""
        ],
        eventCoverURLs: [
            "http://localhost:5961/api/projects/makeready/images/genesis-creation-animals",
            "http://localhost:5961/api/projects/makeready/images/john-vine-branches",
            "http://localhost:5961/api/projects/makeready/images/john-lazarus-called",
            "http://localhost:5961/api/projects/makeready/images/psalms-shepherd-valley",
            ""
        ],
        eventDayNumbers: [3, 14, 6, 2, 0],
        lessonsExpanded: true
    )

    /// §3 state "day-lessons-twelve-expanded" (owner ruling 2026-12-08, §5 fixture set F Thu Dec 10
    /// 2026): twelve lessons, so the expanded stack hits the cap and scrolls inside it.
    static let dayLessonsTwelveExpanded = Self(
        mode: "day", origin: "day", now: "2026-10-20T22:42", topMonth: "2026-12",
        selectedDate: "2026-12-10", query: "", focused: false,
        loading: false, searchFetching: false, searchFailed: false,
        eventDates: [
            "2026-12-10",
            "2026-12-10",
            "2026-12-10",
            "2026-12-10",
            "2026-12-10",
            "2026-12-10",
            "2026-12-10",
            "2026-12-10",
            "2026-12-10",
            "2026-12-10",
            "2026-12-10",
            "2026-12-10",
            "2026-12-10"
        ],
        eventTitles: [
            "Day 1: Foundations of Faith",
            "Day 2: Foundations of Faith",
            "Day 3: Foundations of Faith",
            "Day 4: Foundations of Faith",
            "Day 5: Gospel of John",
            "Day 6: Gospel of John",
            "Day 7: Gospel of John",
            "Day 8: Gospel of John",
            "Day 9: Psalms of Ascent",
            "Day 10: Psalms of Ascent",
            "Day 11: Psalms of Ascent",
            "Day 12: Psalms of Ascent",
            "Daily team sync"
        ],
        eventTypes: [
            "lesson",
            "lesson",
            "lesson",
            "lesson",
            "lesson",
            "lesson",
            "lesson",
            "lesson",
            "lesson",
            "lesson",
            "lesson",
            "lesson",
            "meeting"
        ],
        eventStarts: [
            "08:00",
            "08:00",
            "08:00",
            "08:00",
            "08:00",
            "08:00",
            "08:00",
            "08:00",
            "08:00",
            "08:00",
            "08:00",
            "08:00",
            "09:47"
        ],
        eventEnds: [
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "10:13"
        ],
        eventLocations: ["", "", "", "", "", "", "", "", "", "", "", "", ""],
        eventURLs: ["", "", "", "", "", "", "", "", "", "", "", "", ""],
        eventGroups: [
            "Young Adults",
            "Tuesday Men's Group",
            "Leadership Team",
            "Thursday Women's Group",
            "Young Adults",
            "Tuesday Men's Group",
            "Leadership Team",
            "Thursday Women's Group",
            "Young Adults",
            "Tuesday Men's Group",
            "Leadership Team",
            "Thursday Women's Group",
            "Leadership Team"
        ],
        eventRecurring: [false, false, false, false, false, false, false, false, false, false, false, false, true],
        eventProgramNames: [
            "Foundations of Faith",
            "Foundations of Faith",
            "Foundations of Faith",
            "Foundations of Faith",
            "Gospel of John",
            "Gospel of John",
            "Gospel of John",
            "Gospel of John",
            "Psalms of Ascent",
            "Psalms of Ascent",
            "Psalms of Ascent",
            "Psalms of Ascent",
            ""
        ],
        eventCoverURLs: [
            "http://localhost:5961/api/projects/makeready/images/genesis-noah-releases-dove",
            "http://localhost:5961/api/projects/makeready/images/genesis-noah-cares-animals",
            "http://localhost:5961/api/projects/makeready/images/genesis-ark-rainbow",
            "http://localhost:5961/api/projects/makeready/images/genesis-abram-stars",
            "http://localhost:5961/api/projects/makeready/images/john-well-conversation",
            "http://localhost:5961/api/projects/makeready/images/john-vine-branches",
            "http://localhost:5961/api/projects/makeready/images/john-lazarus-called",
            "http://localhost:5961/api/projects/makeready/images/john-foot-washing",
            "http://localhost:5961/api/projects/makeready/images/psalms-tree-water",
            "http://localhost:5961/api/projects/makeready/images/psalms-shepherd-valley",
            "http://localhost:5961/api/projects/makeready/images/psalms-lament-night",
            "http://localhost:5961/api/projects/makeready/images/psalms-creation-praise",
            ""
        ],
        eventDayNumbers: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 0],
        lessonsExpanded: true
    )

    /// §3 state "day-lesson-no-cover" (calendar-lessons, §5 fixture set F lesson days).
    static let dayLessonNoCover = Self(
        mode: "day", origin: "day", now: "2026-10-20T22:42", topMonth: "2026-12",
        selectedDate: "2026-12-09", query: "", focused: false,
        loading: false, searchFetching: false, searchFailed: false,
        eventDates: [
            "2026-12-09"
        ],
        eventTitles: [
            "Day 2: Psalms of Ascent"
        ],
        eventTypes: [
            "lesson"
        ],
        eventStarts: [
            "08:00"
        ],
        eventEnds: [
            ""
        ],
        eventLocations: [""],
        eventURLs: [""],
        eventGroups: [
            "Leadership Team"
        ],
        eventRecurring: [false],
        eventProgramNames: [
            "Psalms of Ascent"
        ],
        eventCoverURLs: [
            ""
        ],
        eventDayNumbers: [2]
    )

    /// §3 state "search-focused-empty".
    static let searchFocusedEmpty = Self(
        mode: "search", origin: "month", now: "2026-10-20T22:42", topMonth: "2026-10",
        selectedDate: "2026-10-20", query: "", focused: true,
        loading: false, searchFetching: false, searchFailed: false,
        eventDates: [
            "2026-10-01",
            "2026-10-02",
            "2026-10-05",
            "2026-10-05",
            "2026-10-06",
            "2026-10-08",
            "2026-10-09",
            "2026-10-09",
            "2026-10-09",
            "2026-10-09",
            "2026-10-12",
            "2026-10-12",
            "2026-10-15",
            "2026-10-19",
            "2026-10-19",
            "2026-10-20",
            "2026-10-23",
            "2026-10-23",
            "2026-10-23",
            "2026-10-23",
            "2026-10-23",
            "2026-10-26",
            "2026-10-27",
            "2026-10-27",
            "2026-10-27",
            "2026-10-31",
            "2026-11-02",
            "2026-11-03",
            "2026-11-03",
            "2026-11-06",
            "2026-11-06",
            "2026-11-06",
            "2026-11-09",
            "2026-11-09",
            "2026-11-09",
            "2026-11-09",
            "2026-11-13",
            "2026-11-13",
            "2026-11-16",
            "2026-11-20",
            "2026-11-20",
            "2026-11-23",
            "2026-11-27"
        ],
        eventTitles: [
            "Meeting 1",
            "Other 1",
            "Lesson 1",
            "Meeting 2",
            "Online 1",
            "Lesson 1",
            "Lesson 1",
            "Meeting 2",
            "Online 3",
            "Deadline 4",
            "Meeting 1",
            "Online 2",
            "Social 1",
            "Lesson 1",
            "Meeting 2",
            "Daily team sync",
            "Lesson 1",
            "Meeting 2",
            "Online 3",
            "Deadline 4",
            "Social 5",
            "Lesson 1",
            "Lesson 1",
            "Social 2",
            "Other 3",
            "Social 1",
            "Meeting 1",
            "Lesson 1",
            "Meeting 2",
            "Lesson 1",
            "Meeting 2",
            "Online 3",
            "Lesson 1",
            "Meeting 2",
            "Online 3",
            "Deadline 4",
            "Meeting 1",
            "Online 2",
            "Lesson 1",
            "Meeting 1",
            "Online 2",
            "Lesson 1",
            "Social 1"
        ],
        eventTypes: [
            "meeting",
            "other",
            "lesson",
            "meeting",
            "online",
            "lesson",
            "lesson",
            "meeting",
            "online",
            "deadline",
            "meeting",
            "online",
            "social",
            "lesson",
            "meeting",
            "meeting",
            "lesson",
            "meeting",
            "online",
            "deadline",
            "social",
            "lesson",
            "lesson",
            "social",
            "other",
            "social",
            "meeting",
            "lesson",
            "meeting",
            "lesson",
            "meeting",
            "online",
            "lesson",
            "meeting",
            "online",
            "deadline",
            "meeting",
            "online",
            "lesson",
            "meeting",
            "online",
            "lesson",
            "social"
        ],
        eventStarts: [
            "09:00",
            "09:00",
            "09:00",
            "10:00",
            "09:00",
            "09:00",
            "09:00",
            "10:00",
            "11:00",
            "12:00",
            "09:00",
            "10:00",
            "09:00",
            "09:00",
            "10:00",
            "09:47",
            "09:00",
            "10:00",
            "11:00",
            "12:00",
            "13:00",
            "09:00",
            "09:00",
            "10:00",
            "11:00",
            "09:00",
            "09:00",
            "09:00",
            "10:00",
            "09:00",
            "10:00",
            "11:00",
            "09:00",
            "10:00",
            "11:00",
            "12:00",
            "09:00",
            "10:00",
            "09:00",
            "09:00",
            "10:00",
            "09:00",
            "09:00"
        ],
        eventEnds: [
            "10:00",
            "10:00",
            "10:00",
            "11:00",
            "10:00",
            "10:00",
            "10:00",
            "11:00",
            "12:00",
            "13:00",
            "10:00",
            "11:00",
            "10:00",
            "10:00",
            "11:00",
            "10:13",
            "10:00",
            "11:00",
            "12:00",
            "13:00",
            "14:00",
            "10:00",
            "10:00",
            "11:00",
            "12:00",
            "10:00",
            "10:00",
            "10:00",
            "11:00",
            "10:00",
            "11:00",
            "12:00",
            "10:00",
            "11:00",
            "12:00",
            "13:00",
            "10:00",
            "11:00",
            "10:00",
            "10:00",
            "11:00",
            "10:00",
            "10:00"
        ],
        eventLocations: [
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            ""
        ],
        eventURLs: [
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            ""
        ],
        eventGroups: [
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Leadership Team",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults"
        ],
        eventRecurring: [
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            true,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false
        ]
    )

    /// §3 state "search-no-results".
    static let searchNoResults = Self(
        mode: "search", origin: "month", now: "2026-10-20T22:42", topMonth: "2026-10",
        selectedDate: "2026-10-20", query: "birthfay", focused: true,
        loading: false, searchFetching: false, searchFailed: false,
        eventDates: [],
        eventTitles: [],
        eventTypes: [],
        eventStarts: [],
        eventEnds: [],
        eventLocations: [],
        eventURLs: [],
        eventGroups: [],
        eventRecurring: []
    )

    /// §3 state "search-results".
    static let searchResults = Self(
        mode: "search", origin: "month", now: "2026-10-20T22:42", topMonth: "2026-10",
        selectedDate: "2026-10-20", query: "lidon", focused: false,
        loading: false, searchFetching: false, searchFailed: false,
        eventDates: [
            "2020-01-13",
            "2021-08-28",
            "2021-10-21",
            "2024-08-28",
            "2025-08-28",
            "2026-08-28",
            "2026-10-22",
            "2026-11-01",
            "2027-08-28"
        ],
        eventTitles: [
            "Manners Class pick up // Lidon + Zura",
            "Lidon lunch",
            "Parent Teacher Conference- Lidon",
            "Lidon birthday",
            "Lidon birthday",
            "Lidon birthday",
            "Lidon soccer practice",
            "Lidon recital",
            "Lidon birthday"
        ],
        eventTypes: [
            "lesson",
            "social",
            "online",
            "other",
            "other",
            "other",
            "social",
            "lesson",
            "other"
        ],
        eventStarts: [
            "15:50",
            "23:00",
            "10:15",
            "",
            "",
            "",
            "17:30",
            "14:00",
            ""
        ],
        eventEnds: [
            "16:20",
            "00:30",
            "10:30",
            "",
            "",
            "",
            "18:30",
            "15:00",
            ""
        ],
        eventLocations: [
            "Joe V. Hart Elementary School, 450 Country Club Dr",
            "",
            "",
            "",
            "",
            "",
            "Hart Park",
            "",
            ""
        ],
        eventURLs: [
            "",
            "",
            "https://meet.google.com/abc-defg-hij",
            "",
            "",
            "",
            "",
            "",
            ""
        ],
        eventGroups: [
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults",
            "Young Adults"
        ],
        eventRecurring: [
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            false
        ]
    )
}

#Preview("month-current") {
    CalendarHomeScreen(state: .monthCurrent)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("month-next-year") {
    CalendarHomeScreen(state: .monthNextYear)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("month-dense") {
    CalendarHomeScreen(state: .monthDense)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("day-past") {
    CalendarHomeScreen(state: .dayPast)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("day-today") {
    CalendarHomeScreen(state: .dayToday)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("day-overlap") {
    CalendarHomeScreen(state: .dayOverlap)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("day-allday") {
    CalendarHomeScreen(state: .dayAllday)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("day-lesson-one") {
    CalendarHomeScreen(state: .dayLessonOne)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("day-lessons-collapsed") {
    CalendarHomeScreen(state: .dayLessonsCollapsed)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("day-lessons-expanded") {
    CalendarHomeScreen(state: .dayLessonsExpanded)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("day-lessons-twelve-expanded") {
    CalendarHomeScreen(state: .dayLessonsTwelveExpanded)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("day-lesson-no-cover") {
    CalendarHomeScreen(state: .dayLessonNoCover)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("search-focused-empty") {
    CalendarHomeScreen(state: .searchFocusedEmpty)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("search-no-results") {
    CalendarHomeScreen(state: .searchNoResults)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("search-results") {
    CalendarHomeScreen(state: .searchResults)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}
