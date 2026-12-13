# cover-designs — spec
> lg · no ticket · child 1 of `lesson-themes` (docs/features/lesson-themes/PROGRAM.md)

## Idea

**Why.** A leader making a lesson cover today picks one of four text arrangements (C-172's grey bar
sketches), then styles the small line, title and subtitle one at a time. It is slow, and the covers
look homemade. Leaders editing lessons on iPhone want to pick a finished cover, swap the photo, and
be done.

**What success looks like.** On a cover, the leader taps **Design** and a tall sheet opens with all
18 covers drawn live with this lesson's title and the current background. They tap one and the cover
becomes it: its fonts, sizes, colours, shapes and starter photo or colour. **Elements** turns the
date line and the subtitle on or off and picks what the date line says. Font and Colour still adjust
the title and subtitle, starting from the design's own. Existing covers keep working, moved to the
closest new design.

**In your words.**
- "I like the first layout and the third layout where the title and subtitle are in the middle of the screen, I do not like the other two" → D1, D9
- "generate a real screenshot of a cover sheet … include some preset colors, font sizes … The goal is they can pick a cover and change it's background image and that's enough" → D1, D3, D4
- "some built for solid colors some built for photos, somewhere the photo comes all the way through, and some where the photo is 20% opacity with a color background" → D1, D5
- "the only controls the user should have are the changing the font size, font color, and font family (but definitely default to the ones you have in these designs)" → D6
- "The 'Day N' text is calculated, so the only thing the user can do on that is turn it on or off … an elements control at the bottom … Tapping control will just pop up the two toggles" → D7
- "if I turn on the 'Day N', I want the ability to select what I want there … when enrolled and scheduled it would show the day it's scheduled on" → D8
- "make the theme selector a larger modal … a grid that can be vertically scrolled" → D3

**The concept.** The cover's `theme` becomes a **design id** naming one of 18 designs. A design is a
fixed recipe the renderer owns: layout, shapes and shape colours, default font/size/colour per text,
its background (solid colour, or a starter photo with a wash — ~80% for colourised designs), and how
the date line is styled. The document stores only the id, the leader's text-style overrides, the two
Elements switches and the date format; the renderer resolves everything else.

```mermaid
flowchart LR
  B[Cover tool bar] -->|Design| S[Theme sheet: 18 live previews]
  S -->|tap| A[apply: theme=id, styles reset, switches on, background = design's]
  B -->|Elements| E[pop-up: Date line on/off + format · Subtitle on/off]
  B -->|Font / Colour| F[title & subtitle overrides]
  A & E & F --> D[(cover document)]
  D --> R[CoverPage renders design id + overrides + date resolved from today or the scheduled date]
```

**How it fits today.** The cover content is `{theme: middle|top|center|bottom, eyebrow{text,font,color},
title{font,color,size}, subtitle{text,font,color,size}}`[^1]; iPhone decodes it in `CoverContent`
(an unknown theme throws → fallback page)[^2]. d2m's `CoverPage` lays out the four themes[^3] and
`CoverThemePicker` (C-172) draws the four sketches[^4]; `CoverEditorScreen`'s bar is Font · Colour ·
Background · Theme · Reset[^5]. The day line is the typed text, else "DAY n"[^2]. Backgrounds are
`background{color, image{mediaId, focal}, wash{color, opacity}, gradient}`[^6]; `Media` rows belong to
one organisation[^7].

**Approaches considered.** Chosen: design id + renderer-owned recipes, overrides stored as today —
every existing override field keeps its meaning, and a future member viewer renders from the same
id. Rejected: storing every resolved property (positions, shapes) in the document — huge documents,
and a design fix would never reach existing covers. Rejected: rendered screenshots as the picker —
live previews show the lesson's own title and background (the owner's "real screenshot" intent) for
free.

[^1]: server/src/services/activity-document.ts:309
[^2]: iphone/MakeReady/State/Models/CoverContent.swift:45-63
[^3]: iphone/MakeReadyUI/CoverPage.swift:173
[^4]: iphone/MakeReadyUI/CoverThemePicker.swift:14
[^5]: iphone/MakeReadyUI/Screens/Activities/CoverEditorScreen.swift:29
[^6]: server/src/services/activity-document.ts:339
[^7]: server/prisma/schema.prisma:507

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | cover schema (18 design ids + the old four accepted, Elements switches, date format, title size 20–72, `eyebrow.text` optional), the five stock photos in the MakeReady library + `GET /api/media/stock`, a one-time migration script (D9), fixtures | §server |
| client | ⬜ | nothing in `client/` reads, writes, validates or types cover content: the web add-activity menu offers no cover (`client/resources/js/islands/leader-app/components/add-activity-menu.vue:59-65`) and the member lesson player has no cover step (audit 2026-12-12). The member viewer is a separate program (member-experience) that codes against §Contract | — |
| iphone | ✅ | 18 designs in CoverPage with a public recipe per design, the ThemeSheet (new), the Elements panel, the cover tool bars, apply/reset, the date-line resolver, Edit lesson's cover toggle, thumbnails | §iphone |

**Sequencing:** server phase (schema + stock endpoint + script + fixtures; contract FREEZES) → iphone
phases (d2m handover requests first: CoverPage designs + recipes, ThemeSheet, CoverEditorScreen bars,
EditLessonScreen, remove C-172; then container wiring) → the walk → **after the iPhone release
ships**, the migration run (D9) — its script lands in the server phase but is run by the owner.

**Backward compatibility:** (revised 2026-12-12, D21–D22) design ids are an open catalogue; builds from this one on draw an unknown id as Middle and keep it.  a released iPhone build decodes only middle/top/center/bottom: a cover
saved with a new id shows the fallback page there until the leader updates (accepted, PROGRAM P7).
Until D9 runs, the server stores `top`/`bottom` and `eyebrow.text` exactly as sent (D10), so an old
build keeps reading what it wrote; the new build reads `top`/`bottom` as `numeral`/`band` and ignores
`eyebrow.text`. iPhone documents are edited as raw JSON patched by path
(`iphone/MakeReady/State/Models/ActivityDocument.swift:437-471`), so an old build re-saving a new
cover keeps `eyebrow.visible`, `eyebrow.format` and `subtitle.visible` (audit 2026-12-12). New fields
are additive.

**Blast radius:** `documentMediaRefs` (media usage) reads `background.image.mediaId` — unchanged; a
starter photo is a MakeReady-library Media id, which `assertDocumentMediaAllowed` always allows
(`server/src/services/content-media.service.ts:29-37`). Lesson copy/sync copies documents whole —
unchanged. Search and OG text read `eyebrow.text` (`master-search-text.ts:17`, `og-meta.ts:135`): after
D9 the small line drops out of search, which is harmless. iPhone thumbnails are cached by a key that
must now include the date line (D20). The member viewer (not built) reads §Contract.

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
| D1 | The designs | *Superseded 2026-12-12 (owner, revise):* ~~Exactly 18, ids and every value (fonts, weights, sizes, colours, shapes, positions, wash, starter background) as drawn in `docs/features/lesson-themes/design-proof.html` §Covers: full photo — `middle`, `center`, `poster`, `viewfinder`, `whisper`; photo with a shape — `band`, `split`, `arch`, `polaroid`, `porthole`; colourised — `tint`, `horizon`, `halo`, `evergreen`; solid — `frame`, `numeral`, `stack`, `notebook`. `middle` and `center` keep today's layout. Units per D14. Rejected: fewer designs (owner asked for a dozen, then more)~~ **Now:** the 18 above plus six **line art** designs from proof v7's *Line art* family — `summit`, `stillwaters`, `pathway`, `doorway`, `vine`, `northstar` (thin-stroke shapes: ridge, three waves, dotted path + circle, double arch on a step, climbing vine with leaves, four-point star with dots; values and strokes as drawn, ×440/393 per D14) — 24 in the first catalogue. The catalogue is open (D21): more designs are added in the app alone | Luke 2026-12-12 |
| D2 | Design id on the wire | `content.theme` carries the design id (key unchanged for compatibility). Rejected: a new `design` key — two keys meaning one thing | (assumed at spec) 2026-12-12 |
| D3 | The picker | A new d2m **ThemeSheet** component: a tall sheet (from ~70pt below the top, rounded top corners, grab bar), header "Designs" with Done, a 3-column grid of live previews (each a scaled CoverPage of this lesson with its title, subtitle, date line and the current background — a photo design shows the cover's own image, or the design's starter when the cover has none), scrolling vertically; tapping a card applies it at once and marks it selected; Done closes. Replaces C-172 CoverThemePicker, which is removed (D16). Opened by the bar's **Design** tool (renamed from Theme). Reusable by text-themes/bible-themes with other cards. Presentation per D19. Rejected: the 95pt strip — too small to judge a design | Luke 2026-12-12 |
| D4 | Applying a design | Sets `theme`; clears every title/subtitle/eyebrow font, colour and size override; sets `eyebrow.visible` and `subtitle.visible` true; keeps the eyebrow format. Background: a **photo** design (full photo, photo with a shape, colourised) keeps the cover's `background.image` if one is set, else sets `background.image.mediaId` to the design's starter (D11); in both cases sets `background.wash` to the design's wash (none for designs without one). A **solid** design clears `background.image`, `gradient` and `wash` and sets `background.color` to the design's colour. The theme, styles and wash apply at once; the starter image follows as soon as the stock list (D11) is loaded — a failed load surfaces through `recordError(surface: true)` with Retry and leaves the design applied without a photo. Rejected: keeping the leader's overrides — the cover would stop matching its preview | Luke 2026-12-12 (wash-clear and failure handling: auto (recommended) 2026-12-12) |
| D5 | Colourised designs | A photo with `background.wash` = the design's colour at its opacity (tint .80, horizon .80, halo .82, evergreen .80). No new background field. Rejected: a new duotone field — the wash already draws it | (assumed at spec) 2026-12-12 |
| D6 | What a leader may change | Title and subtitle: font family (the 5 keys), size, colour, starting on the design's. Background tool unchanged (gradient, colour, image + wash). Nothing else: no moving, no shape colours, no day-line style. **Reset** restores the design's fonts, sizes, colours and both switches (keeps background and format). The bar keeps today's two states (superseded 2026-12-12, below). Rejected: removing Reset (owner kept it) | Luke 2026-12-12 |
| D6a | The two cover bars (supersedes D6's single bar order, 2026-12-12) | With no text being edited the bar is **Design · Background · Elements · Reset**; while the title or subtitle is being typed it is **Font · Colour** (as today), targeting that text (`CoverEditorScreen.swift:190-205`). Rejected: one flat bar of six — Font and Colour would have no target text | auto (recommended) 2026-12-12 |
| D7 | Elements panel | Tapping **Elements** opens a panel above the bar with two switch rows (C-164 `ToggleField`): **Date line** and **Subtitle**. It is a new `CoverToolPanel` case in the container, like every other cover tool panel (`CoverEditorScreen.swift:65-70`: the app presents every panel); the d2m screen only adds the Elements tool. Off hides that text on the cover, in previews and thumbnails, and in editor mode removes its placeholder and tap target; its stored text is kept. The day line is never typed: the eyebrow is not a tap target in any mode, and `setEyebrow`, `eyebrowLimit` and `finishCoverText`'s "DAY n" branch are removed | Luke 2026-12-12 (panel host and eyebrow removal list: auto (recommended) 2026-12-12) |
| D8 | Date line format | Under the Date line switch, a single-choice list of five rows, each showing its live value: `day` "Day 3" · `monthDay` "Jun 5" · `weekday` "Sunday" · `year` "2026" · `monthYear` "Mar 2026" (US English, `Locale(en_US)`). The date is the lesson's scheduled date where the rendering surface has one (D18), else today. `day` is the lesson's 1-based position, as today. The text then takes the design's case (caps where the design sets caps). Default for new and migrated covers: `day` | Luke 2026-12-12 (default assumed at brainstorm) |
| D9 | Migration | A one-time server script `server/src/scripts/migrate-cover-designs.ts`, run by the owner **after** the iPhone release is live, over `content_activities` of kind `cover` (draft, published and group-owned versions — covers exist nowhere else): `top`→`numeral`, `bottom`→`band`; `eyebrow.text` removed; `eyebrow.visible`, `subtitle.visible` = true where absent; `eyebrow.format` = `day` where absent. Modelled on `src/scripts/convert-bible-flow.ts`: dry run by default with counts, `--apply` to write, one transaction per program under the publish lock, raw-SQL update leaving `updatedAt` untouched, each changed document backed up to `activity_document_backups` with reason `cover-designs`, `contentHash` recomputed on every changed version, `--restore`; idempotent. npm script `migrate:cover-designs` (`tsx`), `node dist/scripts/migrate-cover-designs.js` on staging/prod. Rejected: migrating at deploy — released builds would show fallbacks before an update exists | Luke 2026-12-12 (mechanics: auto (recommended) 2026-12-12) |
| D10 | Old writers (superseded 2026-12-12) | ~~The server accepts `top`/`bottom` on save and stores `numeral`/`band`; drops `eyebrow.text`.~~ Superseded: normalising on save would make an old build's own `top`/`bottom` save show the fallback page at once — the deploy-time breakage D9 rejects. **Now:** the save schema accepts all 18 ids plus `top`/`bottom`, and an optional `eyebrow.text` (≤60, nullable), and stores the document **exactly as sent**; only D9 rewrites them. The new iPhone build never writes `top`, `bottom` or `eyebrow.text`. A bad `eyebrow.text` (61+ chars) still returns 400. Rejected: rejecting old writes — an old build would fail to save covers | auto (recommended) 2026-12-12, superseding (assumed at spec) |
| D11 | Starter photos (mechanism superseded 2026-12-12) | Five licensed photos (mountain ridge, alpine river, night lake ×2, milky way — Unsplash licence, picked to match the owner's references) are rows in the **MakeReady media library** (`MAKEREADY_ORG_ID`, uploader `MAKEREADY_SYSTEM_USER_ID`, tag `stock`, `exifData.stockId` = the stock id, looked up like `findBySlug`). Any leader may place them: `assertDocumentMediaAllowed` always allows the MakeReady org. A design names its starter by stock id; `GET /api/media/stock` returns each stock id with its `mediaId` and URLs, and applying a design stores that `mediaId` directly — no per-org copy, no `use` endpoint, no schema change. The originals are committed under `server/fixtures/images/stock/` with a manifest recording each photo's source URL and licence; a fixtures reset imports them, and an idempotent `npm run media:stock:import` imports them on staging/production (owner step). Rejected: a per-org copy via `POST /api/media/stock/:stockId/use` + `Media.stockId` (spec's first mechanism) — an org-less path, a 403 for group leaders with no role in the program's org (`lesson-version.service.ts:224-242`), a race and a new column, all for what the MakeReady library already does; a new `background.image.stockId` — every consumer would need a second image path | Luke 2026-12-12 (photos); mechanism auto (recommended) 2026-12-12 |
| D12 | Title size bound | `title.size` widens to 20–72 (in CoverPage wu, D14; stack draws 64 proof units ≈ 72 wu); subtitle stays 12–28. The iPhone `CoverEditModel.sizeRange(.title)` widens to match | (assumed at spec) 2026-12-12 |
| D13 | Font keys only | Designs use only the five existing font keys (display Poppins, sans Inter, serif Source Serif 4, mono Courier Prime, classic Playfair Display), with weights and italics the design fixes | (assumed at spec) 2026-12-12 |
| D14 | Units | The proof draws on a 393-unit-wide page; `CoverPage` lays out in a 440-wu reference width (`MakeReadyUI/ActivityCanvas.swift:14-15`). Every value for the 16 new designs is the proof value × 440/393; `middle` and `center` keep their current wu values unchanged. Stored `title.size`/`subtitle.size` are wu. Rejected: copying proof numbers unscaled — new designs would draw ~11% small next to the proof | auto (recommended) 2026-12-12 |
| D15 | A new cover's design | Creating a cover (Edit lesson's cover toggle, `ActivityDocument.cover(theme:)`) writes `theme: middle`, background `#1C1C1E`, no wash, no image, `eyebrow: {visible: true, format: 'day'}`, `subtitle.visible: true` — no stock lookup, no `eyebrow.text`. `StoredCover.isDefault` compares against this shape without `eyebrowText`. Rejected: a photo design by default — creating a cover would need the stock list and a network round trip | auto (recommended) 2026-12-12 |
| D16 | Edit lesson's theme picker | The Edit lesson screen keeps its cover on/off toggle and **loses** the C-172 theme picker; turning the cover on creates a D15 cover, and the design is chosen in the cover editor. `LessonTitleEditModel`'s theme-change write is removed. A d2m handover request covers `EditLessonScreen` (C-172's `edit-lesson` consumer) before C-172 is deleted. Rejected: opening the ThemeSheet from Edit lesson — a second entry point with no live cover to preview | auto (recommended) 2026-12-12 |
| D17 | Design recipes are public | `MakeReadyUI` exposes `CoverDesign` (one per id): family (fullPhoto · photoShape · colourised · solid), per-slot default font/size/colour/case, wash colour + opacity, starter stock id, solid colour, base colour for shaped designs, and each slot's anchor (top · centre · bottom). `CoverPage` draws from it; the container reads it for apply (D4), Reset (D6), the tool panels' starting values, the toolbar tone and the keyboard lift (`coverPageLift`). `CoverTheme` (18 cases) moves out of `CoverThemePicker.swift` into `CoverPage.swift` before C-172 is deleted. Rejected: recipes private to the renderer — the container would duplicate 18 recipes | auto (recommended) 2026-12-12 |
| D18 | Where the scheduled date comes from | Only the calendar knows a scheduled date (`CalendarLessonMenu.swift:112-123`, `CalendarEvent.localDate`). Its Preview and Edit actions pass `scheduledDate: Date?` through the `.activityViewer` and `.activitiesEditor` routes (optional, nil elsewhere); every other surface uses today. One resolver, in `ActivityViewerMapper.coverState`, computes the date line for the editor, Preview, neighbours, the viewer and thumbnails. Rejected: looking the schedule up per render — no surface but the calendar holds enrolments | auto (recommended) 2026-12-12 |
| D19 | ThemeSheet presentation | Presented through the UI 2.0 shell's `hostedOverlay` / `.ui2OverlayHost()` (`MakeReadyUI/FilterMenuOverlay.swift:584-628`), chrome modelled on `VideoRecorderPanelSheet`; its open state is held in the container's model and it opens only in Edit mode. Never `.sheet`/`.fullScreenCover` and never the legacy `Route` system (the editor is UI 2.0). Previews read images from `Ui2ImageCache`; the cover image and the five starters are seeded before the sheet draws. Rejected: legacy `Route` — the UI 2.0 editor does not present through it | auto (recommended) 2026-12-12 |
| D20 | Shaped and numbered designs | (a) `split`, `arch`, `polaroid`, `porthole` clip the image to the design's window on the design's base colour; the toolbar tone comes from the base colour when the design has one, else `background.color`. (b) An image added via Background on a **solid** design draws full-bleed behind the design's shapes with the cover's wash. (c) `numeral`'s giant number and `split`'s seal ARE the date line: with format `day` they show the day zero-padded to two digits (numeral) / "DAY" over the number (seal); with any other format they show that format's text in the same element, fitted to its width on at most two lines; Date line off hides the element; no day known → the element is hidden. (d) The thumbnail cache key includes the resolved date line and `ActivityThumbnail.renderVersion` goes to 9 | auto (recommended) 2026-12-12 |
| D21 | An open design catalogue | The server validates `content.theme` by **form only**: a string matching `^[a-z][a-z0-9-]{1,39}$` (so `top`, `bottom` and every current id pass); there is no list on the server. The iPhone app's `CoverDesign` catalogue is the list: the ThemeSheet shows every design the build knows, in catalogue order. Adding a design is app-only work — one recipe plus its shapes — with no server or migration change. Rejected: a server enum — every new design would need a server deploy and a contract re-open | Luke 2026-12-12 |
| D22 | A design this build doesn't know | `CoverTheme` is an open, string-backed value (not a closed enum): decoding never fails on an unknown id; the cover is **drawn as `middle`** and the unknown id is **kept** and written back unchanged on save unless the leader picks a design. The ThemeSheet marks no card selected for an unknown id. Today's released builds still show the fallback page for an id they don't know (PROGRAM P7); every build from this one on draws Middle instead | Luke 2026-12-12 (fallback assumed at revise) |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| Cover content `document.content` (kind `cover`) | server | iphone, member viewer (member-experience) | leader save via existing activity endpoints (`checkedDocument`) | `{type:'cover', theme: string matching ^[a-z][a-z0-9-]{1,39}$ (D21; the app's catalogue — 24 ids today — plus legacy 'top' \| 'bottom'), eyebrow:{text?: string≤60\|null (legacy, D10), visible?: bool=true, format?: 'day'\|'monthDay'\|'weekday'\|'year'\|'monthYear'='day', font?, color?}, title:{font?, color?, size?: 20–72}, subtitle:{text≤160, visible?: bool=true, font?, color?, size?: 12–28}}`; readers treat `top`/`bottom` as `numeral`/`band` and absent fields as their defaults | stored exactly as sent (D10) | 400 `content.theme` malformed id (D21) · 400 bad `visible`/`format`/size |
| `GET /api/media/stock` | server | iphone | signed in | — | `{success, stock: [{id, mediaId, url, thumbnailUrl, width, height}]}` — the five MakeReady-library stock rows; a stock id whose row is missing is omitted | 401 |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | EDIT | activity document cover `content.theme` | enum → 18 design ids + `top`/`bottom` still accepted and stored as sent | D1, D2, D10 | ✅ 4ddba13 (zod schema, no migration) |
| SC8 | EDIT | activity document cover `content.theme` | 18-id enum → any id matching `^[a-z][a-z0-9-]{1,39}$` (widening; nothing stored changes) | D21 | ✅ 061bd59 (zod schema, no migration) |
| SC2 | ADD | cover `content.eyebrow.visible`, `.format` | additive, defaults true/`day` | D7, D8 | ✅ 4ddba13 (zod schema, no migration) |
| SC3 | ADD | cover `content.subtitle.visible` | additive, default true | D7 | ✅ 4ddba13 (zod schema, no migration) |
| SC4 | EDIT | cover `content.title.size` | 24–56 → 20–72 | D12 | ✅ 4ddba13 (zod schema, no migration) |
| SC5 | EDIT | cover `content.eyebrow.text` | required → optional; still stored when sent; removed only by D9 | D7, D10 | ✅ 4ddba13 (zod schema, no migration) |
| SC6 | ~~ADD `Media.stockId`~~ | — | dropped 2026-12-12: stock rows live in the MakeReady library keyed by `exifData.stockId` (D11) | D11 | — |
| SC7 | ADD | `GET /api/media/stock` | new endpoint (the `use` endpoint is dropped, D11) | D11 | ✅ 55edd6d |

No Prisma/Atlas schema change (established 2026-12-12): every change is JSON inside
`content_activities.document` or rows in the existing `Media`/`MediaTag` tables.

**Data plan:** SC1/SC2/SC3/SC5 change stored JSON in `content_activities.document` (kind `cover`, all
versions) only through the D9 script, run by the owner after the iPhone release; until then readers
apply defaults (visible = true, format = `day`, `top`/`bottom` read as `numeral`/`band`). D9 backs
every changed document up to `activity_document_backups` (reason `cover-designs`), recomputes
`contentHash`, and has `--restore`. The five stock Media rows are created by an idempotent import
(fixtures reset locally; `npm run media:stock:import` on staging/production, before the walk there).

## server

- `activity-document.ts` cover schema per §Contract (`activity-document.ts:309-322`): theme enum of
  the 18 ids + `top`/`bottom`; `eyebrow.text` optional; `visible` booleans and the five-value `format`
  validated explicitly; title size 20–72. No normalising on save (D10).
- Stock: `server/src/services/stock-photos.ts` — the list `{id, title, file, width, height}` for the
  five photos and `listStock()` reading the MakeReady-library rows by `exifData.stockId`;
  `GET /api/media/stock` registered beside `/media/browse` (before `/media/:mediaId`,
  `routes/media.ts:489`). The import (`createMakeReadyMedia` / `importFromCatalog` pattern in
  `makeready-media.ts`) is shared by the fixtures reset and `scripts/media-stock-import.ts`
  (`npm run media:stock:import`). Originals + source/licence manifest under
  `server/fixtures/images/stock/`.
- `src/scripts/migrate-cover-designs.ts` per D9.
- Fixtures (`fixtures/screens/activities-editor.ts`): the Cover Samples lesson gains a cover with no
  image and a cover stored with `theme: 'top'` (written raw), so the walk's steps 2 and 6 have data.

## iphone

- **CoverTheme** grows to the 18 ids and moves into `CoverPage.swift` (D17); `CoverContent` decodes
  the new fields with defaults, treats `top`/`bottom` as `numeral`/`band`, and replaces
  `eyebrowLine(day:)` with the D8/D18 date-line resolver.
- **d2m handover requests** (never edited in place; references: the committed design proof), in order:
  1. `CoverPage` — the 18 designs from public `CoverDesign` recipes (D17, D14 units, D20); hides the
     date line / subtitle when off, with no placeholder or tap target (D7); takes a resolved
     date-line string and `day: Int?`; the eyebrow is never a tap target.
  2. **ThemeSheet** (new component) — D3, D19; generic over its cards so text/Bible themes reuse it.
  3. `CoverEditorScreen` — the two bars of D6a (Theme → Design, + Elements in the idle bar).
  4. `EditLessonScreen` — drop the theme picker (D16).
  5. Remove C-172 `CoverThemePicker` (file, pbxproj entries, ViewRegistry case and list entry).
- **Container** (`ActivitiesEditorContainer`): the ThemeSheet open state; apply (D4) through
  `CoverEditModel`; Reset (D6) and the size range (D12) from the recipe; the Elements panel as a
  `CoverToolPanel` case (D7); `coverPageLift` from recipe anchors; toolbar tone (D20a); errors
  through `recordError`. Stock: `MediaActions.loadStockPhotos()` writes `AppState.stockPhotos`
  (cleared in `clearInMemory()`) and merges each into `mediaMap`; new code logs via `Log.media`, date
  formatters are `static`.
- **Edit lesson** (`LessonTitleEditModel`/`Container`): D15 new cover, D16 no theme change.
- **Date** (D18): calendar Preview/Edit pass `scheduledDate` through the two routes; the resolver lives
  in `ActivityViewerMapper.coverState`. **Thumbnails** (D20d).

## Testing

**server (vitest):** schema accepts the 18 ids and `top`/`bottom`, rejects others; a save with
`top` and `eyebrow.text` is stored unchanged; `visible`/`format` validated; size bounds 20–72 / 12–28;
`GET /api/media/stock` returns the five rows with media ids; a leader of another org can save a cover
whose image is a stock media id; the stock import is idempotent; migration script: dry-run counts,
`--apply` rewrites, backups written, `contentHash` recomputed, second run changes nothing, `--restore`.

**iphone (XCTest, `MakeReadyCaptureTests`):** CoverContent decodes new fields and defaults,
top/bottom → numeral/band; apply (D4) for a photo design with and without an image, a colourised
design (wash), and a solid design (image/gradient/wash cleared); Reset; switches; date-line
formatting for each format with a fixed date and `en_US`; scheduled date beats today; D15 new cover
shape; thumbnail key includes the date line; `EditLessonContractTests` updated to the 18 ids.

**The cross-app E2E walk** — iPhone Debug on Local, Fixtures, the "Cover Samples" lesson:
1. Cover → Design → the sheet shows 18 live previews with the lesson's title; scrolls vertically.
2. On the image-less cover, tap Band → navy band, starter alpine photo set; tap Frame → pine solid, no photo.
3. Pick an image in Background on Middle → Design → Tint → same image, violet wash.
4. Tap the title: the bar shows Font · Colour; change both; Reset restores the design's.
5. Elements → Date line off/on; choose Jun 5 / Sunday / 2026 / Mar 2026 → today's date in the design's case; Subtitle off hides it.
6. The cover stored as `top` opens as Numeral.
7. Edit lesson shows the cover toggle with no theme picker.

**Human verification:** the owner walks 1–7 on their phone and compares each design with the proof.

## Out of scope

- Text and Bible themes (children 2–3).
- The member viewer's rendering (member-experience codes against §Contract).
- Leader-made designs; editing shape colours; moving texts.
- The web client.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | 18 hand-drawn designs in SwiftUI is the bulk of the work and the easiest place to drift from the proof | d2m gets the proof as the reference; the walk compares each design side by side |
| F2 | Released builds show the fallback page for new ids until updated | accepted (PROGRAM P7); migration after release (D9) |
| F3 | The five licensed photos must be chosen, committed and imported per environment | D11: committed under `server/fixtures/images/stock/`; `npm run media:stock:import` is the owner's step on staging/production |
| F4 | contract: D10 as written normalised `top`/`bottom` on save, which would break a released build's own saves the day the server deploys | resolved — D10 superseded: stored as sent, D9 rewrites after the release |
| F5 | contract: the per-org stock copy (`use` endpoint, `Media.stockId`) had no org in its path, 403'd group leaders with no role in the program's org, raced, and duplicated the MakeReady library (`content-media.service.ts:29-37`, `makeready-library.ts:9-25`) | resolved — D11 mechanism superseded; SC6 dropped, SC7 is `GET /api/media/stock` only |
| F6 | data-integrity: D9 must recompute `contentHash` and back up documents (`program-publish.service.ts:178-181`, precedent `convert-bible-flow.ts:84-94`); scripts under `server/scripts/` are not compiled | resolved in D9 (path `server/src/scripts/`, mechanics listed) |
| F7 | `CoverTheme` is declared inside `CoverThemePicker.swift` (`:11-19`), and C-172 has a second consumer, Edit lesson (`EditLessonScreen.swift:42-43,164-169`) | resolved — D16, D17; d2m request 4 precedes the deletion |
| F8 | Unspecified: a new cover's design (D15), the two-state bar (D6a), the Elements panel's host (D7), units (D14), numeral/seal under other formats (D20c), shaped-design tone (D20a), scheduled-date sources (D18), sheet presentation (D19), thumbnail cache key (D20d) | resolved by the rulings named |
| F9 | build-time risk: the five Unsplash photos must be downloaded and committed by the server stock task; if the agent cannot fetch them, the task commits placeholders of the right size and names the swap as an owner step | settled by the server phase's stock task |
| F10 | build-time risk: the agent walk env's fixtures reset may skip images when no `R2_*` variable reaches it (`server/fixtures/images.ts:1-22`), leaving no starter photos on the walk | settled by the server fixtures task: confirm the stock import runs in the walk env (it carries `R2_ENDPOINT` etc. in `agent_walk.env`); if it does not, the import reads the env explicitly |
| F11 | build-time risk: 18 live CoverPage canvases in the sheet may stutter while scrolling (`ActivityCanvas.swift:468` redraws the full image) | settled by the ThemeSheet wiring task: if scrolling stutters, render cards once with `ImageRenderer` as `ActivityThumbnail.renderCover` does (`:216-230`) |
| F12 | The client ⬜ claim was re-derived and holds: no cover read/write in `client/` | none needed |

## Plan

The plan, task by task: `docs/features/cover-designs/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · Cover schema — 18 designs, switches, date format, stored as sent
- Phase 1 · Task 2 · Stock photos in the MakeReady library + `GET /api/media/stock`
- Phase 1 · Task 3 · One-time migration script `migrate:cover-designs`
- Phase 1 · Task 4 · Fixtures — stock import on reset, the walk's covers; freeze the contract
- Phase 2 · Task 5 · d2m handover — CoverPage designs, ThemeSheet, cover bars, Edit lesson, C-172 removed
- Phase 3 · Task 12 · Cover schema — an open design id
- Phase 4 · Task 13 · d2m handover — an open CoverTheme, unknown ids as Middle, six line-art designs
- Phase 5 · Task 6 · CoverContent reads the new fields; the date-line resolver; a D15 new cover
- Phase 5 · Task 7 · CoverEditModel — apply a design, Reset to it, Elements, size range
- Phase 5 · Task 8 · Stock photos in AppState — `MediaActions.loadStockPhotos()`
- Phase 6 · Task 9 · The scheduled date reaches every cover; one date-line resolver; thumbnail key
- Phase 6 · Task 10 · Editor wiring — ThemeSheet, apply, Elements panel, Reset, tone and lift
- Phase 6 · Task 11 · Edit lesson — a D15 cover, no theme change

## Fixes

- [x] iphone: picking Band (or any design with a starter photo) on a cover with no image — expected Band saves with the navy band over the starter photo, saw "Couldn't save activity" and Band never stored; the server rejects it with `background.image.focal: Required` because `CoverEditModel.applyDesign` / `setStarterImage` (iphone/MakeReady/UI2/Containers/Programs/CoverEditModel.swift:85-99) write the starter photo's mediaId without a focal (agent walk round 1)
