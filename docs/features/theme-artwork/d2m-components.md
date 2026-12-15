# theme-artwork — d2m request reference: the glyph, the shared drawings and the eleven defaults

Reference for the d2m handover of the **glyph library**, **C-173 CoverPage**, **C-175 TextTheme**, **C-176 TextThemeDecorations** and **C-177 FlowThemeStyle** (its `FlowThemeLayers` view). Full spec: `docs/features/theme-artwork/SPEC.md` (same branch). The server contract is frozen (2026-12-14); the five drawings below are in `server/data/line-art.json` as written here.

The idea in one line: the ring, cross, quote mark, Horizon's circle-and-line and Halo's double ring stop being painted by the design or theme and are drawn as line art instead — each design or theme **names a default drawing**, exactly as the six line-art cover designs do today.

## What is asked

### Glyph library
- Add **`blend`** — lucide's `blend` (two overlapping circles) — so `Glyph.blend` exists. The Line art tool draws it (the screens' request wires it). **`pencil` stays**: `VideoEditorLayerToolbar` uses it (D1).

### `LineArtLibrary` (new file in `MakeReadyUI`) — the bundled drawings, shared
- Move the private `CoverLineArtLibrary` out of `CoverPage.swift` into its own file as **`LineArtLibrary`**, readable from the app target, and add the five new drawings. It then holds eleven keys: `mountain`, `waves`, `trail`, `doorway`, `vine`, `star`, `ring`, `rings`, `horizon`, `quote`, `plaincross`.
- `LineArtLibrary.drawings` — key → drawing (`name`, `w`, `h`, `strokes: [LineArtLayer.Stroke]`). **Every path is the library file's, verbatim** (the five new entries are at the end of this document); stroke `opacity` and `fill` as the file has them.
- `LineArtLibrary.item(key:centre:width:color:strokeOpacity:)` → `LineArtLayer.Item?` — the bundled drawing `key` as an item with `id` = the key, `rotation` 0, its box centred at `centre` and `width` wide (both wu), in `color` (`#RRGGBB`). When `strokeOpacity` is non-nil it is set on **every** stroke of the copy (this is how a theme's ring is 0.6 and its quote mark 0.22 while the library's are 1). Nil for an unknown key.
- `LineArtLibrary.quoteBox(textTop:)` → `(centre: CGPoint, width: CGFloat)` in wu — the box that lays the `quote` drawing exactly over the ink of U+201C set in the classic face at Bold, size `wu(200)`, when that text's top-left corner is at (`wu(18)`, `textTop`). Derive it from the same font metrics today's painters use (`CanvasTextObject.Font.classic.uiFont(weight: .bold, size:)` and the glyph's ink bounds): the `quote` drawing **is** that glyph's outline, normalised so its longer side is 200 units inside a 6-unit margin, so the ink's longer side maps to 200 library units and the box's origin is the ink's origin less 6 units.

### C-173 CoverPage
- **`horizon`, `halo` and `evergreen` stop painting their shape** (the "Sun", "Rings" and cross decorations in `horizonLayout`, `haloLayout`, `evergreenLayout`). Their text layouts are unchanged.
- `CoverDesign.lineArt` and `lineColor` become non-nil for these three as well, by the same `art(key, …)` pattern the six line-art designs use. The page draws the default only when the caller passes it as `State.lineArt`, as today (D5).

### C-175 TextTheme
- `TextTheme` gains **`lineArt`** — an optional `(artKey: String, item: LineArtLayer.Item)`, non-nil for `coral`, `deepteal`, `forest`, `blush`, `wine`; nil for the other nineteen and for Blank slate. The item is built with `LineArtLibrary.item(...)` in the theme's **accent** colour.
- **Nothing else about a theme changes.** Each theme keeps `ring`, `cross` or `quote` in its `decorations` list, and the zone derivation is not touched: that list sets where the text sits (a `cross` starts the zone at 160), so Forest's text must not move (D5, F8).
- Keep each theme's `TextTheme("<id>"` literal form in `TextTheme.swift`: `server/fixtures/__tests__/themes.test.ts` reads the file as text for the ids.

### C-176 TextThemeDecorations
- The view **no longer draws** the "Ring", "Cross" and "Quote mark" elements. Every other decoration is unchanged.
- Add a pure entry point **`TextThemeDecorations.paints(_ decoration: TextTheme.Decoration) -> Bool`** — false for `ring`, `cross`, `quote`; true for every other case — and have the view's own switch use it, so a test can pin what is painted.

### C-177 FlowThemeStyle / `FlowThemeLayers`
- `FlowThemeLayers` **no longer draws** the `"ring"`, `"cross"` and `"quote"` decorations. The strings stay in a style's `decorations`; every other decoration, the split, the band and the panel are unchanged.
- Add **`FlowThemeLayers.paints(_ decoration: String) -> Bool`** — false for those three, true otherwise — used by the view's own switch.
- The Bible themes' defaults are app code (`BibleThemeCatalog`), built with `LineArtLibrary.item(...)`; nothing else is asked of this file.

## The defaults (D4, D7) — wu on the 440-wide page

Each box puts the drawing's line where the shape's line is painted today.

| Design or theme | Key | Centre x, y | Width | Colour | Stroke opacity |
|---|---|---|---|---|---|
| cover `horizon` | `horizon` | 220.00, 397.47 | 413.00 | `#FFCF8B` | as the library |
| cover `halo` | `rings` | 389.62, 285.50 | 391.63 | `#D9B26F` | as the library |
| cover `evergreen` | `plaincross` | 220.00, 291.09 | 68.83 | `#E8D9A8` | as the library |
| text `coral`, `deepteal` | `ring` | 428.80, 235.11 | 353.66 | the theme's accent | 0.6 |
| text `forest` | `plaincross` | 220.00, 139.95 | 47.47 | the theme's accent | as the library |
| text `blush`, `wine` | `quote` | `LineArtLibrary.quoteBox(textTop: wu(70) + lineBoxInset)` — `lineBoxInset` as `TextThemeDecorations.quote` computes it today | from `quoteBox` | the theme's accent | 0.22 |

How the numbers were derived, so they can be checked against the painters being removed (proof units on the 393-wide page; a library drawing's path spans 200 units on its longer side inside a 6-unit margin):
- **ring** — today `Circle().strokeBorder(2)` in a ⌀300 frame at left 233, top 60: the line's centre is a ⌀298 circle centred (383, 210). Box width 298 × 212 / 200 = 315.88 proof; centre (383, 210) proof.
- **plaincross on a text theme** — today a 28 × 42 box centred on x, top 104, 2-unit bars, the crossbar's top edge at 30 %. The drawing's vertical is 200 units = 40 proof (the bar less its round ends), so 1 unit = 0.2 proof; its box is square, 212 units = 42.4 proof; centre (196.5, 125.0) proof. The crossbar is at unit 69, the centre of today's bar.
- **plaincross on `evergreen`** — today bars 2 × 60 and 40 × 2, top padding 230: the vertical is 58 proof = 200 units; box 61.48 proof; centre (196.5, 260.0) proof. The crossbar lands about 1 unit higher than today's (today's top edge is at 32 %) — an accepted difference (D7).
- **horizon** — today `Circle().stroke(2)` ⌀230 centred on the page, top padding 240, and a 350 × 2 bar with its top edge at 62 % of 230: the path spans x 22.5…370.5 (the bar less its round ends), y 240…470; 200 units = 348 proof; box width 368.88 proof and height 144.2 × 1.74 = 250.91 proof, its top at 240 − 6 × 1.74 = 229.56; centre (196.5, 355.01) proof.
- **rings on `halo`** — today a ⌀330 frame at x = 440 + u(120) − u(330), y = u(90): the outer line's centre is that ⌀330 circle; box width 330 × 212 / 200 proof-scaled = 391.63 wu; centre (389.62, 285.50) wu. The inner ring is the library's (⌀282, opacity 0.5) and draws at the 2-unit weight (1 today) — accepted (D7).

Accepted differences from today (D7): every line is the layer's 2-proof-unit stroke with round ends; Halo's inner ring at 2 instead of 1; Evergreen's crossbar about 1 unit higher; the quote mark is a drawing of the glyph, not live type. A text theme's ring and Halo's rings run off the page's right edge and are clipped by the page, as today.

## Renders asked for (one per state)
- **C-173**: `horizon`, `halo`, `evergreen` — each with its default drawing passed as `lineArt`, and each with `lineArt` empty (the shape gone, the texts where they were).
- **C-176**: `coral`, `deepteal`, `forest`, `blush`, `wine` — the decoration layer alone (no ring, cross or quote any more) and each theme's page with its default drawing drawn by C-179 LineArtLayer between the decorations and the texts; one theme that keeps a painted decoration (`paper`'s rule) unchanged.
- **C-177 / FlowThemeLayers**: `tintteal`, `tintforest`, `lamp` — the layers alone, and with the default drawing over them (ring at centre 428.80, 235.11 width 353.66 at 0.6; cross at 220.00, 139.95 width 47.47; quote at `quoteBox(textTop: wu(70))` at 0.22, each in the theme's accent).
- **Glyph**: `blend` at the tool-bar size, on a light and a dark ground.

## Known stops this request must work through (F17)
- **C-173 CoverPage**: build step blocked — 3 references changed after the contract; stale against C-179 LineArtLayer.
- **C-176 TextThemeDecorations**: build step blocked — 2 references changed; an open build stop (the build failed 2026-12-13); an open change card (`cmxmx5npu00alv08lo1wiv0gt`: frame, corners, side bar, ruled lines and dots span the page height) waiting on the owner. That change must not be lost: it stays as the code has it.
- **C-175 TextTheme**: 2 references changed after its contract.
- **C-177 FlowThemeStyle**: a registry row with no spec; its code (`FlowThemeStyle.swift`) landed through fast-lane changes on the activities-editor and activities-player screens.
- None of these has a Figma snapshot: they are reference- and spec-built.

A handback is worked through d2m. The owner approves each held render before any wiring.

## The findings that bind this request (SPEC §Findings & risks, verbatim rows)

| # | Finding | Resolution |
|---|---|---|
| F8 | Taking `cross` out of a theme's decoration list moves the text: the list also sets the text zone (`TextTheme.swift:179-180`, `BibleTier.swift:100`; `BibleThemeTests.swift:114` pins 160). | fixed in place — D5 keeps the list and stops only the painting; §Testing checks the painting and the zone |
| F13 | D7 described one drawing at one box; today's shapes differ per place: text and Bible quote marks at different heights, rings stroked inside or on the circle, square ends, Evergreen's crossbar at 32 %, colours hard-coded in the cover layouts, ring opacity only on themes. | fixed in place — D6, D7. build-time risk — a text page's quote box depends on the typeface's metrics; settled by the task that writes the default tables, which takes it from a render |
| F17 | d2m has open stops on views this feature changes: C-173 (build blocked, references changed), C-176 (build blocked, a failed build, and an open change card waiting on the owner), C-174 (build stop), the activities-editor screen (spec stop, two open change cards), the activities-player screen (one open change card). C-177 FlowThemeStyle is a registry row with no spec, though its code exists. | build-time risk — settled by the d2m handover tasks, which name these in their requests; a handback is worked through d2m |
| F22 | The text and Bible cross is 28 × 42 proof units — 31.8 wu wide as a tight box, under the 40-wu minimum the server and the app enforce on a drawing (line-art-editing D28), so its default could not be saved. | fixed at plan 2026-12-14 — `plaincross` is drawn on a square box (D6), so its default is 47.5 wu wide on a text or Bible page and 68.8 on Evergreen |

## The decisions that bind this request (SPEC §Decisions, verbatim rows)

| # | Decision | Ruling | Who / date |
|---|---|---|---|
| D1 | The Line art tool's icon | The Line art tool on the cover bar, the text page bar and the Bible page bar (D8) draws a two-overlapping-circles glyph — lucide `blend`, added to the glyph set as `blend`. The pencil is no longer used for it; the `pencil` glyph itself stays in the set (the video editor's layer bar uses it). Rejected: the pencil — it reads as "edit". | Luke 2026-12-14 (glyph name assumed at spec) |
| D4 | Which built-in shapes become artwork | A closed list of eleven, by id. Covers: `horizon` (the circle with its horizon line), `halo` (the double ring), `evergreen` (the cross). Text themes: the `ring` decoration (`coral`, `deepteal`), `cross` (`forest`), `quote` (`blush`, `wine`). Bible themes: `ring` (`tintteal`), `cross` (`tintforest`), `quote` (`lamp`). Everything else a design or theme paints stays fixed and untappable — the test is "not in this list". That covers frames, corner marks, rules, side bars, tabs, panels, splits, bands, dots, ruled lines, pills, numerals and photo windows (Window's arch, Arch, Porthole with its ring, Polaroid), and on covers also Whisper's thread, Split's seal disc, Viewfinder's brackets and record dot, Stack's dot, Numeral's bar, Poster's hairline and every fade and wash. Rejected: dots and numerals too — a numeral is text; every ornament — a dragged frame no longer wraps the text. | Luke 2026-12-14; ids and the remaining cover shapes named at audit 2026-12-14 |
| D5 | How a built-in shape is drawn and stored | Each design or theme in D4 names a default drawing: a bundled copy of a library drawing (D6), its box (centre, width, rotation 0) and its colour, chosen so the page looks as it does today (D7). While the page's `content.lineArt` is absent the default is drawn as artwork; the design or theme no longer paints the shape. Only the painting stops: a theme keeps `ring`, `cross` or `quote` in its decoration list, because that list also sets where the text sits (a `cross` starts the text zone at 160 on Forest and Forest tint) — no text moves. The first edit of that drawing — move, resize, rotate, recolour, swap, delete — or the first drawing placed beside it writes `content.lineArt`; `[]` means none. One resolver answers "what line art does this page draw" for all three kinds and every host. This extends line-art-editing D13 and D14 from six cover designs to D4's list, and supersedes D14's last sentence: on a text or Bible page whose theme has a default drawing, absent means that default. Rejected: a separate "selectable decoration" kind — two mechanisms for one behaviour; taking the decoration out of the theme's list — every Forest page's text would move up. | recon 2026-12-14 (assumed at brainstorm); the decoration list kept at audit 2026-12-14 |
| D6 | The five library drawings | `server/data/line-art.json` gains five `object` drawings, appended after the existing 141, in the file's format and stroke rule, every stroke at opacity 1 unless said: `ring` "Ring" (one circle); `rings` "Rings" (two concentric circles, diameters 330 : 282, the inner at opacity 0.5); `horizon` "Horizon" (a circle and a straight line across it at 62 % of the circle's height, centred on it, the line 350 : 230 as wide as the circle); `quote` "Quote mark" (one opening double quotation mark, as filled shapes); `plaincross` "Plain cross" (a vertical and a crossbar at 30 % of the height, width : height 28 : 42 — the cross's own proportions; its box is square, F22). A key is one lowercase word, as every key in the file is. Tags are added so each is found by search. The existing `cross` (it has a ground line) is left as it is. Rejected: bundling the shapes in the app only — after "Change artwork" a leader could never pick the ring again; the key `plain-cross` — no key in the file has a hyphen. | (assumed at spec) 2026-12-14; key, names and ratios corrected at audit 2026-12-14 |
| D7 | What "looks as it does today" means | For each D4 shape the default's box and colour put the drawing where the shape is painted today, at the same size and colour: `#FFCF8B` on Horizon, `#D9B26F` on Halo, `#E8D9A8` on Evergreen (each becomes that design's line colour); on a text or Bible theme, the theme's accent colour. Boxes are per design or theme and per page kind, taken from today's drawing code: a text page's quote mark and a Bible page's sit at different heights today and keep them, and a ring's box is sized so its line lies where today's does (text and Bible rings are stroked inside their circle, Horizon's and Halo's on it). The bundled copy of a text or Bible theme's ring carries stroke opacity 0.6 and of its quote mark 0.22; the library's `ring` and `quote` are 1, so "Change artwork" back to the library's ring gives a solid one. Accepted differences from today: every line is the library's 2-proof-unit stroke with round ends, so Halo's inner ring (1 unit today) draws at 2, and a cross's arms and Horizon's line end round instead of square (their ends inset so the lengths match); Evergreen's crossbar sits at 30 % of the cross's height instead of 32 % (about 1.3 units higher); the quote mark is the library drawing, not the typeface's glyph. A text theme's ring and Halo's rings keep running off the page's right edge, clipped by the page; selected, their right-hand handles are off the page, and the other handles and a pinch resize them. | (assumed at spec) 2026-12-14; colours, per-kind boxes, round ends and Evergreen's crossbar added at audit 2026-12-14 |
| D19 | d2m renders under the fleet | As line-art-editing D31: when agents build this unattended, the building agent approves the d2m handover's held renders so wiring can go on, and the owner sees every changed view at the walk. | (assumed at spec) 2026-12-14 |

## The five library drawings (`server/data/line-art.json`, verbatim)

```json
{"id":"ring","name":"Ring","kind":"object","w":212.0,"h":212.0,"tags":["circle","eternity","wholeness","unity","covenant","simple"],"strokes":[{"d":"M206,106 A100,100 0 1 0 6,106 A100,100 0 1 0 206,106 Z"}]}
{"id":"rings","name":"Rings","kind":"object","w":212.0,"h":212.0,"tags":["circle","halo","holiness","glory","covenant","simple"],"strokes":[{"d":"M206,106 A100,100 0 1 0 6,106 A100,100 0 1 0 206,106 Z"},{"d":"M191.5,106 A85.5,85.5 0 1 0 20.5,106 A85.5,85.5 0 1 0 191.5,106 Z","opacity":0.5}]}
{"id":"horizon","name":"Horizon","kind":"object","w":212.0,"h":144.2,"tags":["sunrise","hope","new beginnings","light","morning","simple"],"strokes":[{"d":"M172.1,72.1 A66.1,66.1 0 1 0 39.9,72.1 A66.1,66.1 0 1 0 172.1,72.1 Z"},{"d":"M6,88.5 L206,88.5"}]}
{"id":"quote","name":"Quote mark","kind":"object","w":212.0,"h":158.5,"tags":["quote","scripture","word","testimony","verse","simple"],"strokes":[{"d":"M54.8,152.5 Q42.2,152.5 32.8,147.5 Q23.3,142.5 17.5,134.1 Q12.3,125.7 9.1,114.1 Q6,102.6 6,90 Q6,64.3 19.4,41.7 Q32.8,19.1 61.1,6 L65.8,15.4 Q51.1,22.3 39.9,35.1 Q28.6,48 26.5,62.2 Q23.3,73.2 25.9,83.7 Q37.5,71.1 56.9,71.1 Q74.8,71.1 86.3,81.9 Q97.9,92.6 97.9,111.5 Q97.9,129.9 85.8,141.2 Q73.7,152.5 54.8,152.5 Z","fill":true},{"d":"M163,152.5 Q150.4,152.5 140.9,147.5 Q131.5,142.5 125.7,134.1 Q120.4,125.7 117.3,114.1 Q114.1,102.6 114.1,90 Q114.1,64.3 127.5,41.7 Q140.9,19.1 169.3,6 L174,15.4 Q159.3,22.3 148,35.1 Q136.7,48 134.6,62.2 Q131.5,73.2 134.1,83.7 Q145.6,71.1 165.1,71.1 Q182.9,71.1 194.5,81.9 Q206,92.6 206,111.5 Q206,129.9 193.9,141.2 Q181.9,152.5 163,152.5 Z","fill":true}]}
{"id":"plaincross","name":"Plain cross","kind":"object","w":212.0,"h":212.0,"tags":["the cross","salvation","grace","easter","faith","simple"],"strokes":[{"d":"M106,6 L106,206"},{"d":"M41,69 L171,69"}]}
```
