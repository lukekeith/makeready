# line-art-editing — spec
> lg · no ticket

## Idea

**Why.** Line art today is a fixed picture baked into six cover designs (Summit, Still waters, Pathway, Doorway, Vine, North star): one drawing, one spot, one colour, untappable. The owner has since drawn a 41-drawing line-art library (`line-art.json`, design proof v10) meant to go "on any design". Leaders editing a lesson want to place line art where it suits their title, at a size and colour that fit, swap the drawing for one that matches the lesson, and add line art to text pages too.

**What success looks like.** In Edit lesson on the iPhone, a leader taps a drawing on a cover or a text page and it selects with a box and handles; they move, pinch, rotate and resize it with the same snapping text has; they recolour it from a swatch page that starts with colours that suit the design; they tap Artwork and swap it for any drawing in the library, found by search or tag. A Line art tool adds a drawing to a page that has none. The player and thumbnails draw it exactly as placed. The owner updates the library by editing one file; pages that already use a drawing never change when the library does.

**In your words.** "tap to place it into edit mode, which would put a box around it with corner handles allowing the user to pinch & zoom to resize it, drag from handles, or drag from the side" → D5, D6 · "once in edit mode, I should also be able to drag it around the screen to reposition it" → D5 · "a color picker setting so I can select a base color for the line art, just like we do for text, but the default colors and perhaps some presets that look good with each theme are available on the first page of color swatches, after that it moves to the default colors" → D9, D10 · "when dragging line art, it would be nice to have snapping to key positions and alignment with other objects" → D8 · "once the line art is in edit mode, it would have two controls. 1. Color 2. Artwork (tapping would open up an experience similar to theme picker, but with search and filters for line art)" → D4, D11 · "Covers and text pages, and any of the line art you designed on artifact Pn9zCtQCsdGdRdBqUN3dsE should be available" → D1, D15 · "I also need an easy way to update the line art library... but in such a way that if line art has been used, then I delete or change it, any uses of the deleted or changed line art is not affected in any way" → D3, D16, D17 · "the modal for the theme picker needs to have a pageHeader like thing at the top, so: cancel Cover themes Select … cancel Text activity themes Select" → D21.

**The concept.** Line art becomes a page object. Each placed drawing is stored in the page's own document as a full copy of the drawing (its paths, size and tones) plus where it sits and its base colour — so the page never depends on the library again. The library lives on the server, synced from one JSON file the owner edits; the iPhone reads it for the Artwork picker. The editor's existing selection, gestures, snapping and colour palette extend to the new object; d2m builds the new states and the picker.

```mermaid
flowchart LR
  file[server/data/line-art.json] -->|npm run data:line-art · every boot| table[(line_art)]
  table -->|GET /api/line-art| picker[iPhone Artwork picker]
  picker -->|copy of the drawing| doc[page document content.lineArt]
  doc --> editor[Edit: select · move · resize · rotate · Color · Artwork]
  doc --> player[player · thumbnails]
```

**How it fits today.** The six line-art covers draw from `LineArt.of(theme)` in CoverPage¹, under the texts, marked decorative. Text pages are canvases of text objects with transforms (`x, y, width, scale, rotation`), selected and manipulated by the editor's canvas recognisers with §18 snapping and drawn guides, recoloured with C-094 TextColorPalette's swatch pages². Covers are edited in CoverEditorScreen's tool bar³. C-174 ThemeSheet is the theme picker⁴; its header is a title and Done, and a tap on a card applies it at once; the Backgrounds picker already has search and a Tags filter. The server keeps unknown document fields (`.passthrough()`) but validates `content.objects` as text objects only⁵; the iPhone keeps the raw document, unknown fields included⁶. Bible pages are flow pages (a column of blocks), not canvases. Only the iPhone draws covers and canvas pages.

**Approaches considered.** *Chosen:* a server library synced from a file, copied into each page on placement. *Rejected:* drawings bundled in the app — every new drawing needs an app release; pages referencing the library by id — a library edit or delete would change or break pages (D3); in-app library management — the owner chose the file + sync (D16); line art inside `content.objects` — the server requires text fields on every object there, and released builds would choke on it.

¹ `iphone/MakeReadyUI/CoverPage.swift:868,1203` · ² `iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift:678,1902,3270,4564` · ³ `iphone/MakeReadyUI/Screens/Activities/CoverEditorScreen.swift` · ⁴ `iphone/MakeReadyUI/ThemeSheet.swift` · ⁵ `server/src/services/activity-document.ts:53-96` · ⁶ `iphone/MakeReady/State/Models/ActivityDocument.swift:448`

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | `line_art` table; `server/data/line-art.json` as the library source; `npm run data:line-art` + a sync on every boot; `GET /api/line-art`; the activity document validates `content.lineArt` on text and cover documents. | §server |
| client | ⬜ | Nothing in `client/` draws covers or canvas activity documents (cover-designs, text-themes §Apps); its member player uses the old step model. | — |
| iphone | ✅ | Line-art object drawn on covers and text pages (editor, player, thumbnails); Line art tool; select, move, resize, rotate, snap, delete; Color with design presets; Artwork picker; cover line-art designs place a library drawing. | §iphone |

**Sequencing:** contract settled → server phase (table, sync, endpoint, validation) verifies and the contract freezes → iphone phase builds against it → the walk on the phone.

**Backward compatibility:** `content.lineArt` is a new sibling field. Released builds (2.3.1 and older) ignore it: a line-art cover draws its design's default drawing as today (D14 keeps that the meaning of an absent field), and a text page shows no line art. They keep the field when they save, because the iPhone document keeps its raw JSON (audit confirms, F2). `GET /api/line-art` is new; nothing released calls it.

**Blast radius:** activity documents of kind `text` and `cover` (validation, `contentHash`, document size); the player, rails and program-home thumbnails (they draw covers and canvases); the lesson-covers backfill (it picks line-art designs and writes no `lineArt` — D14 makes that the default drawing).

## Decisions

<!-- The one place rulings live. Record the DECISION — and, in one line, why, and why the rejected option lost. A stated preference
     is the INPUT to a row, not the row. Write each Ruling as something later code can be checked
     against without re-interpretation:
       · positive and specific — "store the full number, mask at render", not "don't truncate"
       · scope named — which apps, screens or endpoints it binds
       · "etc." / "and so on" expanded into the list, or the test for membership stated
       · the rejected alternative named, with the reason it lost (check-obligations warns on a bare one)
       · the enforcement hook, where one exists (lint rule, script, test)
     🔴 NEVER quote the user's prompt as the ruling. Operationalize it: a closed list, a measured
     value, an enumerated set of deviations. A ruling a stranger could implement two ways is not
     written yet.
     Who/date carries the provenance, so the Ruling itself needs no quote marks.
     The owner's own words go in §Idea "In your words", linked to this row — never in the Ruling.
     OPEN rows block the build go-ahead. Never delete a ruling; supersede it in place with a date. -->

| # | Decision | Ruling | Who / date |
|---|---|---|---|
| D1 | Where line art lives | Activity kinds `cover` and `text` (canvas) carry line art. Bible pages (flow) do not; their themes keep their decorations unchanged. Rejected: Bible pages pinned to the page or as a column block — the art would drift from its verses or lose free placement. | Luke 2026-12-14 |
| D2 | The library | A server table `line_art` (SC1) holds the library; the iPhone reads it through `GET /api/line-art`. Rejected: drawings bundled in the app — every new drawing needs an app release. | Luke 2026-12-14 |
| D3 | A page keeps its own copy | Placing or swapping a drawing copies its `name`, `kind`, `w`, `h`, `strokes` and tone colours into the page's `content.lineArt[]` entry; `artKey` records the library key for reference only and is never used to draw. Changing, re-tagging or deleting a library drawing changes no stored page. Rejected: pages referencing the library by key — a library edit would change or break every page using it. | Luke 2026-12-14 |
| D4 | Edit mode's controls | A selected drawing shows exactly two tools on the editor's bar: Color and Artwork. No Reset. Rejected: a third Reset tool — the owner asked for two; undo or re-picking the design covers it. | Luke 2026-12-14 |
| D5 | Select and move | In Edit, a tap on a drawing's box selects it (box + 4 corner + 4 side handles, the text object's handle look); a one-finger drag moves it; a tap off it deselects. A tap on text over a drawing selects the text (text is above, D7). Rejected: long-press to select — slower than text's tap. | Luke 2026-12-14 |
| D6 | Resize and rotate | Pinch, a corner handle or a side handle scales the drawing uniformly (proportions kept); two fingers rotate it with text's rotation snapping (0°, 90°, 180°, 270°). Width is clamped 40–880 wu. The stroke stays 2 proof units (2 × 440/393 wu) at every size (`line-art.json` `stroke.width`). Rejected: side handles stretching one axis — objects distort; no rotation — inconsistent with text. | Luke 2026-12-14 |
| D7 | Layer and count | Line art always draws under every text and above the background and theme decorations; entries draw in array order (later on top). Up to 12 drawings per page. Delete is text's drag-to-delete target. No layer controls. Rejected: free layering with text — needs layer controls and can cover words. | Luke 2026-12-14 |
| D8 | Snapping | Moving a drawing snaps with the editor's §18 snap engine (same thresholds and hysteresis) to: the page's vertical and horizontal centre lines; the page margins; the edges and centres of every text object's box (covers: the title block's, subtitle's and date line's frames); and the edges and centres of every other drawing's box — drawing the guide while engaged. Rejected: snapping to the page only — the owner asked for alignment with other objects. | Luke 2026-12-14 |
| D9 | Color | Color opens C-094 TextColorPalette; a swatch or the well sets the drawing's `color` (tone 1). Tones 2 and 3 (only Rainbow has them) keep their copied colours. Rejected: one colour for every tone — Rainbow would lose its bands. | (assumed at brainstorm) 2026-12-14 |
| D10 | The first swatch page | The first page is the design's own colours: on a cover, its line colour (line-art designs), title, subtitle and date-line colours, its solid/base colour and wash colour; on a text page, the theme's text colours, decoration colours and background colours — de-duplicated, in that order, up to 9, then padded with `#FFFFFF` and `#000000` if under 9. An unthemed text page has no such page. The editor's existing default pages (`palettePages`) follow. Rejected: hand-picked presets per design — 40+ designs to curate by hand. | (assumed at spec) 2026-12-14 |
| D11 | The Artwork picker | Add (D12) and Artwork open one sheet built like C-174 ThemeSheet: a search field and a row of tag chips at the top, then a 3-column grid of every library drawing drawn in the page's line colour on the page's ground, under D21's header. Search matches name and tags (case-insensitive substring); a tag chip filters to drawings carrying it; both combine. Picking from Artwork swaps the drawing in place, keeping centre, width and rotation (height follows the new drawing's ratio) and colour; picking from Add places a new one (D12). Rejected: reusing the Backgrounds photo grid — photos and line drawings read differently. | Luke 2026-12-14 |
| D12 | Adding line art | The text page control bar and the cover editor bar gain a Line art tool that opens the picker; the chosen drawing is placed centred on the visible page, selected — an `object` drawing 200 wu wide, an `edge` drawing 440 wu wide — in the first swatch page's first colour (D10), else `#FFFFFF`. Rejected: line art only through themes — pages without art could never add any. | Luke 2026-12-14 |
| D13 | Line-art cover designs | Each of the six line-art designs names a library drawing and its default box (centre, width, rotation 0, colour = the design's line colour) — the design proof v10 mapping: summit → `mountain`, stillwaters → `waves`, pathway → `trail`, doorway → `doorway`, vine → `vine`, northstar → `star`. `LineArt.of(theme)` is replaced by drawing that entry. | Luke 2026-12-14 |
| D14 | Absent vs empty | A cover whose design is a line-art design and whose `content.lineArt` is absent draws the design's default drawing (D13) from a copy bundled with the design — what released builds draw. The first edit of any kind to that drawing writes it into `content.lineArt`. `lineArt: []` means no line art (deleted). On a text page, absent and `[]` both mean none. | (assumed at spec) 2026-12-14 |
| D15 | Changing design or theme | Picking another cover design or text theme keeps every placed drawing exactly as it is (box, rotation, colour, drawing). Leaving a line-art design whose drawing is still implicit (D14) writes it into `content.lineArt` first, so it stays. A line-art design adds its own drawing only when the page has no line art. Rejected: the new design replacing the old design's drawing — the leader's edits would be lost. | Luke 2026-12-14 |
| D16 | Updating the library | The library's source is `server/data/line-art.json` (moved from `docs/features/lesson-themes/line-art.json`, same format, version 1). `npm run data:line-art` makes `line_art` match the file by `key`: inserts new, updates changed, deletes keys the file no longer has, and prints what changed. The server runs the same sync at every boot, so a `/release` updates production. No in-app management. Rejected: in-app upload — screens and SVG validation to build. | Luke 2026-12-14 |
| D17 | Library changes never reach pages | Follows from D3: the sync writes only `line_art`; it never reads or writes activity documents. | Luke 2026-12-14 |
| D18 | Who reads the library | `GET /api/line-art` requires a session (any signed-in user) and returns every drawing; search and tag filtering run on the phone (41 drawings, ~35 KB). The response carries an `ETag` (hash of the rows) and honours `If-None-Match` with 304. Rejected: server-side search — the whole library is small. | (assumed at spec) 2026-12-14 |
| D19 | Document limits | `content.lineArt` holds at most 12 entries; each `strokes` array at most 64 strokes, each `d` at most 8,000 characters; within the existing 256 KB document limit. | (assumed at spec) 2026-12-14 |
| D21 | Picker sheet header and selection | Every picker sheet built on C-174 ThemeSheet — the cover design sheet, the text theme sheet, the Bible theme sheet and the line-art picker (D11) — replaces its grabber-and-Done header with a page-header row: Cancel (leading) · title (centred) · Select (trailing). Titles: "Cover themes", "Text activity themes", "Bible activity themes", "Line art". Tapping a card only marks it (the selected ring); nothing on the page changes. Select applies the marked card and closes; Cancel, a drag down past the threshold and a tap on the dim close without changing anything. Select is disabled while nothing is marked (the line-art Add flow); in Artwork and the theme sheets the current one starts marked, so Select with it unchanged just closes. The text theme sheet's open-the-empty-box-for-typing (text-edit-in-place) happens after Select only. Rejected: tap previews live with Cancel reverting — the sheet covers most of the page, so the preview is hidden. | Luke 2026-12-14 |
| D20 | Activities consistent outside Edit | Line art is drawn identically in Preview, the player, the editor's neighbour pages and every thumbnail, from the same drawing code; outside Edit it never takes a tap. | (assumed at spec) 2026-12-14 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `GET /api/line-art` (D18) | server | iphone (Artwork picker) | session | `If-None-Match` optional | `{ success, art: [{ key, name, kind: "object"\|"edge", w, h, tags: string[], strokes: [{ d, tone?: 1\|2\|3, opacity?, dash?: number[], fill?: true }], tones: string[] }] }` ordered by the file's order; `ETag` header; 304 when unchanged | 401, 500 |
| `content.lineArt[]` on `text` and `cover` documents (D3, D14, D19) | server (validates, stores) | iphone (editor, player, thumbnails) | — | entry: `{ id, artKey, name, kind, w, h, strokes: [as above], color: #RRGGBB, tones?: [#RRGGBB, #RRGGBB], transform: { x, y, width, rotation } }` — `x, y` the box centre and `width` in wu (page 440 wide), height = `width × h / w`, `rotation` in degrees | stored exactly as sent | 400 VALIDATION (shape, D19 limits) |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | `LineArt` (`line_art`: id uuid, key string unique, name string, kind string `object`\|`edge`, w float, h float, tags string_array, strokes json, tones string_array, position int, contentHash string, createdAt, updatedAt) | `GET /api/line-art` | the library (D2, D16) | planned |
| SC2 | EDIT | activity document `content.lineArt` (text, cover) — validated array, optional | document | placed drawings (D3, D19) | planned |

**Data plan:** SC1 is a new table, filled by the sync from `server/data/line-art.json` (41 drawings) on the first boot and by `npm run data:line-art` locally. SC2 adds an optional field; no existing document changes.

## server

- `schema/schema.yaml`: `LineArt` (SC1) → `/schema` migration.
- `server/data/line-art.json`: moved from `docs/features/lesson-themes/line-art.json` (the docs path keeps a one-line README pointing at it).
- `services/line-art.ts` (new): `readLibraryFile()` (validates the file with zod), `syncLineArt()` (D16: upsert by key, delete missing, returns `{ added, updated, removed }`), `listLineArt()` + its ETag.
- `scripts/line-art-sync.ts` + `npm run data:line-art`; the boot hook calls `syncLineArt()` and logs the counts; a failure logs and never stops the boot.
- `routes/line-art.ts` (new): `GET /api/line-art` (D18), with OpenAPI docs.
- `services/activity-document.ts`: `lineArt` validation on `text` canvas content and `cover` content (D19).
- `fixtures:reset` runs the sync.

## iphone

d2m-built views change through `request_project_change` (handover), each render approved by the owner before wiring:
- **C-173 CoverPage / ActivityCanvas** — draw `lineArt` entries (D7 order) for cover and text pages from one shared line-art drawing view (new component), used by editor, player and thumbnails (D20).
- **activities-editor / cover-editor screens** — the line-art selected state (box, handles), the drag-to-delete target, guides (D5–D8); the bar's Line art tool (D12) and the selected drawing's Color and Artwork tools (D4).
- **C-174 ThemeSheet** — the Cancel · title · Select header and mark-then-Select selection (D21); the container's three theme sheets pass their titles and apply on Select only.
- **Line-art picker sheet (new, from C-174 ThemeSheet)** — D21's header, search field, tag chips, 3-column drawing grid (D11).
- **C-094 TextColorPalette** — a leading design page (D10), when given one.

App code (`iphone/MakeReady/`):
- `State/Models`: `LineArtDrawing` (library row), `LineArtPlacement` (document entry); `ActivityDocument` reads/writes `content.lineArt`.
- `State/Actions/LineArtActions` + `AppState.lineArt` (cleared in `clearInMemory()`), cache-first, ETag.
- `ActivitiesEditorContainer` / cover editor container: select, transform writes, add, swap, delete, colour; D14 materialisation; D15 on design/theme change; swatch page from the design/theme (D10); the theme sheets apply on Select, not on tap (D21).
- `CoverDesign`: line-art designs name a drawing + default box (D13); the six default drawings bundled for D14.

## Testing

- **server (vitest):** sync inserts, updates and deletes by key and reports counts; a second sync changes nothing; a bad file fails without touching the table; `GET /api/line-art` returns the file's order and shape, 401 without a session, 304 on a matching ETag; document validation accepts a valid `lineArt`, rejects 13 entries, 65 strokes, a bad colour, a missing transform; `lineArt` round-trips on text and cover documents and changes `contentHash`; the sync never writes `content_activities`.
- **iphone (XCTest):** placement copy on add and swap (strokes copied, `artKey` set, box/colour kept on swap); uniform resize + width clamp; rotation snap; D8 snap targets on a cover and a text page; D10 first-page colours for a line-art cover, a photo cover and a themed text page; D14 absent → default drawing, `[]` → none, first edit materialises; D15 design and theme change keep drawings; a library deletion leaves a page's drawing intact; D21 — a tap marks without changing the document, Select applies, Cancel / drag-down / dim leave it unchanged, Select disabled with nothing marked.
- **The walk (owner's phone, Local):** on a Summit cover, tap the mountain → box; drag (snaps to centre and to the title), pinch, rotate, Color → first page shows the design's colours, then defaults; Artwork → search "dove", pick → swaps in place; on a text page, Line art tool → filter a tag → place, move, delete via the target; switch the cover's design → art stays; Preview, player and the rail thumbnail match. Open each theme sheet: the header reads Cancel · its title · Select; tapping a card changes nothing until Select; Cancel leaves the page as it was. Edit `server/data/line-art.json` (rename a drawing, delete one used on the cover), run `npm run data:line-art`: the picker reflects it, the cover is unchanged.

## Out of scope

- Line art on Bible pages and other activity kinds (D1).
- In-app library management and AI-generated drawings (D16).
- Recolouring tones 2–3 (D9); layer controls (D7); a Reset tool (D4).
- The web client and the future member viewer (they code against §Contract when built).

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | The six line-art designs' current drawings (`LineArt.of`) and the library's v10 drawings may differ slightly; D13/D14 switch covers to the library's. | accepted — the owner's library is the newer design; the walk checks the six covers |
| F2 | Released builds must keep `content.lineArt` when they save a page they don't understand. | audit — confirm the save path writes from `raw`; if not, record it as a known limit for 2.3.1 |
