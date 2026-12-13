# cover-designs — d2m request

Branch `builder/cover-designs`. Spec: `docs/features/cover-designs/SPEC.md` (§Decisions D1–D20 bind).
**Design values:** `docs/features/lesson-themes/design-proof.html` §Covers — the 18 designs are drawn by
the page's script (the `designs` data and the per-design render functions); read every value there.
Five changes, in this order. Each names its decisions, operationalized.

Under the builder agent walk, the agent walk stands in for the owner's screen approval; please still
capture every new and changed state.

## 1. C-173 `CoverPage` — 18 designs from public recipes

- **`CoverTheme`** moves from `CoverThemePicker.swift` into `CoverPage.swift` (D17): `public enum CoverTheme:
  String, CaseIterable` with exactly 18 cases, raw values = the ids: `middle`, `center`, `poster`,
  `viewfinder`, `whisper`, `band`, `split`, `arch`, `polaroid`, `porthole`, `tint`, `horizon`, `halo`,
  `evergreen`, `frame`, `numeral`, `stack`, `notebook` (D1). `top`/`bottom` are no longer cases (the app
  maps them to `numeral`/`band` when decoding).
- **`CoverDesign`** — public, one per theme (D17):
  - `static func of(_ theme: CoverTheme) -> CoverDesign`
  - `family: Family` — `.fullPhoto` (middle, center, poster, viewfinder, whisper), `.photoShape` (band,
    split, arch, polaroid, porthole), `.colourised` (tint, horizon, halo, evergreen), `.solid` (frame,
    numeral, stack, notebook)
  - `slot(_ slot: CoverPage.Slot) -> SlotStyle` — `font: String` (one of the five keys only: display
    Poppins, sans Inter, serif Source Serif 4, mono Courier Prime, classic Playfair Display — with the
    weight/italic the design fixes, D13), `size: CGFloat` (wu), `color: String` (hex), `uppercase: Bool`,
    `anchor: Anchor` (`.top`, `.centre`, `.bottom`)
  - `wash: (color: String, opacity: Double)?` — tint .80, horizon .80, halo .82, evergreen .80 (D5);
    nil where the design has none
  - `starterStockId: String?` — one of `ridge` · `river` · `lake` · `lake-wide` · `milkyway`, from the
    proof's photo slots m1–m5; nil for solid designs
  - `solidColor: String?` (solid designs), `baseColor: String?` (shaped designs: the colour under the
    image window, D20a)
- **Units (D14):** the proof draws on a 393-unit-wide page; CoverPage lays out in 440 wu. Every value of
  the 16 new designs = proof value × 440/393. `middle` and `center` keep today's wu values unchanged.
- **`CoverPage.State`** gains `eyebrowVisible: Bool`, `subtitleVisible: Bool`, `day: Int?`; `eyebrow` is
  the already-resolved date-line string (the app resolves it). The eyebrow is **never a tap target** in
  any mode (D7, D20c). Overrides in `titleStyle`/`subtitleStyle` win over the recipe; absent → recipe.
- **Off = gone (D7):** date line or subtitle off → hidden everywhere (player, editor, thumbnail), no
  placeholder, no tap target.
- **Shaped designs (D20a):** `split`, `arch`, `polaroid`, `porthole` clip the image to the design's window
  on the design's base colour.
- **Image on a solid design (D20b):** draws full-bleed behind the design's shapes with the cover's wash.
- **Numeral / split (D20c):** `numeral`'s giant number and `split`'s seal ARE the date line. With
  `day != nil` and the eyebrow being the day format → numeral shows the day zero-padded to two digits;
  the seal shows "DAY" over the number. Any other format → that text in the same element, fitted to its
  width on at most two lines. Date line off, or no day and no text → the element is hidden. (Expose an
  input telling the view whether the eyebrow is the `day` format, e.g. `eyebrowIsDay: Bool`, or derive it
  from `day` + eyebrow; record which.)
- Fixtures: one state per design (18) plus date-line-off, subtitle-off, numeral with a non-day format.

## 2. `new:theme-sheet` — ThemeSheet (new component)

- `ThemeSheet<Card: View>` (D3, D19): `State(selectedId: String?)`; `items: [Item]` (`id: String`,
  `title: String`); `card: (Item) -> Card`; `onSelect(String)`; `onDone()`.
- A tall sheet starting ~70pt below the top, rounded top corners, grab bar; header "Designs" with a Done
  button; a 3-column grid of cards scrolling vertically; the selected card is outlined; each card shows its
  title under it. Tapping a card calls `onSelect` (the app applies at once); Done calls `onDone`.
- Presented by the app through the UI 2.0 `hostedOverlay` / `.ui2OverlayHost()`
  (`MakeReadyUI/FilterMenuOverlay.swift:584-628`); chrome modelled on `VideoRecorderPanelSheet`. Never
  `.sheet`/`.fullScreenCover`.
- Generic over its card view so text/Bible themes reuse it, and so the app can pass pre-rendered images
  instead of 18 live canvases (risk F11: 18 live CoverPage canvases may stutter).
- Fixture: 18 cards using scaled CoverPage previews, one selected.

## 3. `cover-editor` — the two bars (D6a)

- `CoverEditorScreen.Tool`: `.theme` renamed `.design` (label "Design", icon unchanged), new `.elements`
  (label "Elements", a toggle/sliders-style icon from the existing icon set).
- Idle bar (no text being edited): **design · background · elements · reset**; editing bar (title or
  subtitle being typed): **font · colour** (as today). Callbacks: `onDesign` (renamed from `onTheme`),
  new `onElements`.
- `CoverToolStripFixture.toolIds(editing:)` (or the existing tool-id helper) returns
  `["design","background","elements","reset"]` idle and `["font","colour"]` editing (without the ✓ "done"
  id — or document if "done" stays in the list).
- The Elements panel itself is the app's (a container `CoverToolPanel` case, D7); the screen only adds the
  tool. The eyebrow is not a tap target (D7).
- `CoverEditorScreen.State.theme` follows the new 18-case `CoverTheme`; fixtures move off `.top`/`.bottom`.

## 4. `edit-lesson` — drop the theme picker (D16)

- `EditLessonScreen.State` loses `coverTheme` and `onCoverTheme`, and the C-172 picker row; it keeps the
  Cover sheet on/off toggle (C-164). The design is chosen in the cover editor.

## 5. Remove C-172 `CoverThemePicker`

- Delete `iphone/MakeReadyUI/CoverThemePicker.swift`, its pbxproj entries, its `ViewRegistry` case and list
  entry, after (1) has moved `CoverTheme` and (4) has removed its last consumer. Strike the registry row
  (no consumers remain).

## 6. C-173 `CoverPage` — an open `CoverTheme` and six line-art designs (revise 2026-12-12)

Decisions D1, D14, D21, D22 bind (SPEC §Decisions). Design values: `docs/features/lesson-themes/design-proof.html`
**v7**, the *Line art* family (the `designs` entries `summit` … `northstar` and the `SVG`/line-art render
functions) — read every value there.

- **`CoverTheme` becomes an open value (D21, D22)** — no longer a closed enum:
  `public struct CoverTheme: RawRepresentable, Hashable { public let rawValue: String }`, with
  `public init(rawValue: String)` that **never fails** (non-optional), a `public static let` per catalogue design
  (`.middle` … `.notebook` as today, then `.summit`, `.stillwaters`, `.pathway`, `.doorway`, `.vine`, `.northstar`),
  and `public static let catalogue: [CoverTheme]` — **the 24, in the proof's family order**: full photo
  (middle, center, poster, viewfinder, whisper), photo with a shape (band, split, arch, polaroid, porthole),
  colourised (tint, horizon, halo, evergreen), solid (frame, numeral, stack, notebook), line art (summit,
  stillwaters, pathway, doorway, vine, northstar). `allCases` goes away; every list of designs (the ThemeSheet's
  cards, ViewRegistry, fixtures) reads `CoverTheme.catalogue`.
- **An unknown id (D22):** `CoverTheme(rawValue: "lighthouse")` keeps `rawValue == "lighthouse"`;
  `CoverDesign.of(_:)` returns the **`middle` recipe** for any id not in the catalogue, so it draws exactly as
  Middle. The ThemeSheet marks no card selected for an id outside the catalogue. Stored `top`/`bottom` still
  draw as `numeral`/`band` (the app maps them when decoding; keep any mapping d2m's own fixtures use).
- **`CoverDesign.Family` gains `.lineArt`**; the ThemeSheet groups it last, titled "Line art".
- **The six line-art designs (D1), values × 440/393 (D14):** one or two strokes of 2 wu × 440/393, round caps
  and joins, in the design's line colour, drawn **under** the texts, positioned as the proof's SVG
  (`viewBox 0 0 393 852`) places them:
  - `summit` — photo, slate wash `.82`, starter `river`, cream mountain ridge + snow line
  - `stillwaters` — photo, teal wash `.82`, starter `lake`, three calm wave lines low on the page
  - `pathway` — **solid** sand `#EFE4D0`, rust dashed path winding up to a small circle; `starterStockId` nil
  - `doorway` — photo, plum wash `.84`, starter `milkyway`, tall arched doorway in one gold line on a step
  - `vine` — **solid** forest `#16302A`, sage climbing vine with leaves on the left edge, text set right;
    `starterStockId` nil
  - `northstar` — photo, midnight wash `.86`, starter `milkyway`, four-point star in thin gold lines + small dots
  Fonts, sizes, colours and anchors per the proof's `sets` line for each (five font keys only, D13).
- **Keep the whole iPhone project compiling** in d2m's files: `CoverPage.swift`, `ThemeSheet`,
  `CoverThemePicker.swift` (C-172, still present until the app's Task 10 swaps it out — give its switches a
  default), `ViewRegistry.swift` and `CaptureFixture.swift` (a `guard let … CoverTheme(rawValue:)` no longer
  binds an optional). Capture the six new designs and an unknown-id cover (drawn as Middle).
- Not d2m's: the app's `MakeReady/` decoding and the XCTest contract tests — the app side updates those.
