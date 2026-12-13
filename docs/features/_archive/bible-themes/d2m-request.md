# bible-themes — d2m request

Branch `builder/bible-themes` (cover-designs and text-themes are merged into it — `ThemeSheet` (C-174), `TextTheme` (C-175),
`TextThemeDecorations` (C-176), `ActivityCanvas.textTheme`, `ActivitiesEditorScreen.Tool.theme` / `State.showsThemeTool` / `onTheme`
are on the branch; judge consumers from the branch, not main).
Spec: `docs/features/bible-themes/SPEC.md` (§Decisions bind). **Design values:** `docs/features/lesson-themes/design-proof.html` —
theme-page CSS :343-362, `blankBible` :940, `bibleThemes` :976-1007, `versesHTML` :1018, `background()` :1028, `decorations()` :1039,
`zoneStyle()` :1055, `citeHTML()` :1065, `themePhone()` (band citation, panel, scroll zone) :1069-1085. The proof draws on a 393 × 852
phone; the page lays out in 440 × 956 units, so every proof value is × `k = 440/393`.

Under the builder agent walk, the agent walk stands in for the owner's screen approval; please still capture every new and changed state.

A Bible page is a **flow** document (blocks: scripture blocks drawn by C-092 `CanvasTextObject` with `listStyle == .bibleVerse`, citation
text blocks, spacers). This request teaches the flow renderer to draw a Bible theme. The app resolves the theme into stored block styles
(font, weight, size, colour, alignment, `padding`, `verticalAlignment`, block order) itself — **the renderer only draws what storage cannot
hold**, from one render-only value, `FlowThemeStyle`.

Subjects: **C-092 `CanvasTextObject`** (verse styles, italic, quotes, drop cap), **activities-editor** (themed flow page, Bible bar's
Theme button + narrowed tools, `flowTheme`), **activities-player** (`flowTheme` per page), **C-174 `ThemeSheet`** — only if a Bible card
needs anything from it; the sheet itself is unchanged, the app supplies `FlowThemeCard`.

Out of scope for d2m (the app builds these in containers): the Bible catalogue (25 recipes), verse counting and tiers, applying a theme
to a document, Blank slate, citation re-ordering in `blocks[]`, the `verseNumbers` mapping (D6), save write-through.

## What to build

### Interfaces (asked of d2m; the app's later tasks adjust only to the names that land — please say if one changes)

- `FlowThemeStyle` (MakeReadyUI, `Equatable`, `Sendable`):
  - `verseStyle: VerseStyle` — `.superscript` · `.lines` · `.margin` · `.pill` · `.none` · `.plain` (D2; `.plain` = today's inline drawing, Blank slate)
  - `citePlacement: CitePlacement` — `.top` · `.bottom` · `.badge` · `.band` (D4)
  - hex `ink`, `accent`, `badgeInk` (String, `#RRGGBB`)
  - `citeFont: String` (the app's font family token: `sans` · `serif` · `classic` · `mono` · `display`)
  - Bools `citeSmallCaps`, `italic`, `quoteMarks`, `dropCap`, `panelTop`, `scrolls`
  - `decorations: [String]` — the proof's keys: `rule` `side` `frame` `quote` `ring` `dots` `ruled` `corners` `cross` `numeral` `tab`
  - optional hex `panel` (may carry alpha, e.g. Hillside `rgba(255,255,255,.9)` → `#FFFFFFE6`), `split`, `band`
- `ActivitiesEditorScreen.State.flowTheme: FlowThemeStyle?` (and its neighbour pages, for Preview swipe) and
  `ActivitiesPlayerScreen.State` per page `flowTheme: FlowThemeStyle?` — **nil draws today's page exactly**
- `ActivitiesEditorScreen.State.bibleThemed: Bool` — hides the Bible bar's verse-numbers, line-height, padding and vertical-alignment
  tools (D10); `Tool.theme` first in a Bible page's bottom-left bar whenever `showsThemeTool` is on (themed or not); tapping it fires the
  existing `onTheme()`. A computed `State.bibleTools: [Tool]` listing the Bible bar's tools in order, so the app can test it
- `FlowThemeCard` — a scaled live Bible page view (the page's flow blocks + `FlowThemeStyle` + background) used as a ThemeSheet card,
  as text-themes' `TextThemeCard` is for text pages

### Behaviour

- **Verse styles** exactly as the proof CSS (:356-361) and `versesHTML`: `superscript` raised small number run-in (0.6 em, `super`);
  `lines` one verse per line, gap 0.45 em, number 0.78 em in `accent`; `margin` numbers hanging in a 1.6 em left margin at 0.62 em,
  gap 0.4 em; `pill` number 0.6 em in an `accent`-filled capsule with `ink` text, padding 0 / 0.45 em; `none` no numbers;
  `plain` = today's `.inline` drawing. Numbers weight 700 (D2)
- **Reference placement** (`citeHTML`, :352-354): the citation block draws 13 × k, 700, letter-spacing 0.14 em, uppercase when
  `citeSmallCaps`, in `accent`, in `citeFont`; `badge` = an `accent` capsule (padding 5/12 × k, letter-spacing 0.08 em) with
  `badgeInk` text, left-aligned unless the page is centred; `band` = a 190 × k band in `band` colour across the top (`.d-band`) with the
  first citation drawn centred inside it at top 110 × k (`#F4EFE3`, 700, 14 × k, letter-spacing 0.3 em, uppercase) — **only the first
  citation/scripture pair**; later pairs draw as `top` (D4, D9). Which side the citation sits on is the stored `blocks[]` order — the
  renderer draws blocks in order and never moves them
- **Short tier** (the app sets `quoteMarks` and stores `verseNumbers: hidden`): curly quotes “ ” drawn around the scripture text, never
  stored (D11). `dropCap` (Editorial): first letter 3.2 em, line-height 0.85, 700 (D1). `italic` draws the scripture and body text
  italic from the style, never stored marks (D12)
- **Decorations, panel, split, band** from the proof's `decorations()` / `background()` / `themePhone()` and the decoration CSS
  (:363-385), × k, in the first 956-unit band, under the blocks; `panel` wraps the content in a 22 × k padded, 14 × k rounded panel
  (with a 6 × k `accent` top border when `panelTop`); `split` fills from 42% down. None of this when `flowTheme` is nil (D5, D7)
- **Scrolling**: `scrolls` (the passage tier, 9+ verses) → the page scrolls only when the content overflows, with the proof's 92% fade
  mask; otherwise a themed page never scrolls (D3, house rule: every activity behaves the same outside Edit)
- Background image / colour / wash keep coming from the document's stored `background` (the app writes it, as text-themes does)

### Tests the app will add against what lands (`iphone/MakeReadyCaptureTests`)

```swift
func testBibleBarNarrowsWhenThemed() {
    var state = ActivitiesEditorScreen.State.biblePageFixture()
    XCTAssertEqual(state.bibleTools.first, .theme)
    XCTAssertTrue(state.bibleTools.contains(.verseNumbers))
    state.bibleThemed = true
    for hidden in [ActivitiesEditorScreen.Tool.verseNumbers, .lineHeight, .padding, .verticalAlignment] {
        XCTAssertFalse(state.bibleTools.contains(hidden))
    }
    XCTAssertTrue(state.bibleTools.contains(.theme))
}
```

`State.biblePageFixture()` (or the name that lands) is a Bible flow page with `showsThemeTool = true`. Please keep these names and
spellings — the app's containers are coded against them. If a name has to change, say which.

## Decisions that bind (SPEC §Decisions, as written 2026-12-12)

| # | Decision | Ruling |
|---|---|---|
| D1 | The themes | Exactly the 25 in the proof's `bibleThemes`, every value as drawn — `blank`, `parchment`, `psalter`, `redletter`, `chapel`, `lamp`, `stone`, `indigo`, `monostudy`, `highlighter`, `blueprint`, `editorial`, `ember`, `sky`, `scroll`, `nightpsalm`, `stillwaters`, `hillside`, `summitpanel`, `tintviolet`, `tintteal`, `tintwine`, `tintforest`, `morning`, `minimal` |
| D2 | Verse-number styles | `super` · `lines` · `margin` · `pill` · `none`; Blank slate keeps today's `inline` |
| D3 | Tiers | 1 verse → short (no numbers, quotation marks, display size, centred) · 2–5 medium · 6–8 long (reading size, top-anchored) · 9+ passage (long − 1, min 14, top-anchored, scrolls on overflow) |
| D4 | Reference placement | `top` (above, small caps, accent) · `bottom` (below) · `badge` (accent pill above) · `band` (inside a coloured band across the top) |
| D5 | Applying | as text-themes D5–D9 on flow blocks; decorations drawn by the renderer |
| D7 | Open catalogue | an unknown id draws the saved styles with no decorations — the app passes `flowTheme: nil` |
| D9 | Reference in storage | citation order in `blocks[]` is the placement; `band` draws only for the first pair, later pairs as `top` |
| D10 | Edit tools on a themed Bible page | kept: font, size, colour, alignment, highlight, add passage; hidden while themed: verse numbers, line height, padding, vertical alignment |
| D11 | Short-tier quotes | drawn by the renderer, never stored |
| D12 | Italic themes | drawn by the renderer from the theme, never stored |
