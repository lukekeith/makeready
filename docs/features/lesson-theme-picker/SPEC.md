# lesson-theme-picker — spec
> lg · no ticket · server+iphone+web · design: Figma `nVva9a2WvYmcWQo6zlHupO` section `4953:14129` "Lesson theme picker" (approved 2026-12-17), flow `4940:12313` · themes: `lesson-themes-proof.html` (artifact 61w3ohzsLNhmu8aqMo5iHm, committed here)

## Idea

**Why.** Leaders style a lesson one page at a time, and the pages of one lesson rarely look like they
belong together. The lesson-themes program gave covers, text and Bible pages ready-made designs, but
each page is still chosen on its own, and poll and write pages can only take a background colour with
white text. A **lesson theme** sets the look of a whole lesson in one choice, made when the lesson is
created: every page added to it starts in that theme's look, each kind of page on its own shade of
one palette.

**What success looks like.** A leader taps **+** under a program's Lessons, scrolls or searches the
100 lesson themes (each row showing its cover, a text page, a Bible page, a poll and a write page),
picks one and taps **Select**. The new lesson's cover is already in the theme; every text, Bible,
poll, write and YouTube page they add arrives styled, with nothing to set. One page can still be
given another look with its Theme button, and the lesson's own look is always the first card there.
Members see the same pages in the web viewer.

**In your words.**
- "every activity will automatically receive the theme from the theme when created" → D6
- "THe user can manually change them using the current method today by tapping the theme icon to choose a new theme, but this way we will ensure all the content looks good." → D7
- "I definitely want it to be a vertically scrolling list of themes with one example of each activity type (cover, text, bible, poll, write) in a row that can be swiped left and right to view." → D2
- "THe search and filters should look exactly like the search and filters we use on all the other pages." → D2, D25
- "this feels approrpriate" (on Figma section 4953:14129) → D2, D5

**The concept.**

```mermaid
flowchart LR
  H[Program home +] --> S[Lesson theme sheet]
  S -- Select --> C[POST /programs/:id/lessons {theme}]
  C --> L[(Lesson.theme)]
  C --> CV[themed cover, built by the server]
  L --> E[Lesson editor: add a page]
  E --> A[phone applies the theme's piece for that kind]
  A --> P[POST activity, as today]
  K[(design catalogue: lessonThemes + entries)] --> S
  K --> A
  K --> W[web viewer draws the pages]
```

**How it fits today.** A lesson row holds only its program, position and dates[^1]. Creating one
inserts a cover on the *Middle* design over `#1C1C1E`[^2]; the phone builds every other page itself
(text: a random gradient; poll and write: a flat colour from one; YouTube: black; Bible: the default
colour) and posts it whole; the server only validates[^3]. Cover, text and Bible pages store a design
id (`content.theme`, envelope `theme.id`) and the editor's Theme button applies one through
`CoverEditModel.applyDesign`, `TextThemeDocument.apply` and `BibleTheming.apply`[^4]. Poll and write
store only a background colour; no ink, accent or font exists anywhere[^5] — and the phone does not
draw even that colour: its poll, write and YouTube screens paint `Token.backgroundAlt` whatever the
document says (the web viewer does draw it)[^8]. The catalogue
(`data/design-catalogue.json`, 24 covers · 24 text · 24 Bible) is served at `GET /api/design-catalogue`
and read by the phone (`DesignCatalogue`) and the web viewer (`render/catalogue.ts`)[^6]. The app's
search and filters are `SearchFilterHeader` (C-131) with `FilterChip` (C-035) chips opening
`FilterMenuOverlay` (C-036), as on Invites[^7].

**Approaches considered.** *Chosen:* every lesson theme is materialised as ready-made catalogue
entries — its cover variant, its own text theme and Bible theme, its poll/write style and YouTube
ground, every shade already computed — generated once by a committed script from the committed proof;
the apps only look ids up. *Rejected:* the apps computing shades and recolouring library themes as
they draw — three copies of the proof's colour maths (phone, web, server) that would have to agree to
the pixel. *Rejected (Q1):* poll and write later — the picker would promise a look new pages don't
get; the first 25 themes now — the picker would open on a quarter of the approved set. *Rejected
(split):* two specs — same mismatch until the second lands.

[^1]: `packages/server/schema/schema.yaml:2419`; iPhone `Lesson` `MakeReady/State/Models/StudyModels.swift:290`.
[^2]: `program-lessons.service.ts:288`, `lesson-cover-document.ts:46`; the app reloads program home, `StudyProgramHomeContainer.swift:390`.
[^3]: `ActivityNewContainer.swift:112–385`; `lesson-version.service.ts:290`.
[^4]: `packages/document/src/schema.ts:365,426,461`; `ActivitiesEditorContainer.swift:3092–3229`.
[^5]: `packages/document/src/schema.ts:339–360`; `ActivityDocument.swift:498–523`; `WriteEditorContainer.swift:135`.
[^6]: `design-catalogue.service.ts`; `MakeReadyUI/DesignCatalogue.swift`; `packages/web/src/render/catalogue.ts`.
[^7]: `InvitesHomeScreen.swift:173`, `EnrollmentsHomeContainer.swift:50`.
[^8]: `MakeReadyUI/Screens/Activities/WriteActivityScreen.swift:61`, `YoutubeActivityScreen.swift:67`; `packages/web/src/render/PollPage.tsx:28`.

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | `Lesson.theme`; Add lesson takes a theme and builds the themed cover; lesson payload and the lesson-version read return it; catalogue gains 100 lesson themes, 200 lesson-only text/Bible entries and 10 line-art covers (generated), cover designs gain `block` and `lineArtMore`; page format gains the poll/write `style` and the `lessonTheme` marker; 4 more starter photos; export/import carry the theme; fixtures | §server |
| iphone | ✅ | Lesson theme sheet (new d2m screen) from **+**; new pages themed at creation; page Theme sheets open on the lesson's look; poll, write and YouTube pages drawn on their stored ground (poll/write with their style) and saved with it; theme label on the lesson card; the new covers' drawings and layouts | §iphone |
| web | ✅ | Text/Bible lookups also search the lesson-only entries; poll and write pages drawn with `style`; the 10 line-art covers placed by the catalogue's `block` and drawing `lineArtMore`; YouTube title text toned from its ground | §web |

**Sequencing:** contract settled → server (schema, endpoint, page format, generated catalogue, stock
photos) implements and verifies — the contract FREEZES → iphone and web build against it in parallel
(they share no code) → d2m builds/captures its views → the cross-app walk.

**Backward compatibility:** every change is additive. A released iPhone build: Add lesson sends no
theme, so it creates today's lesson; it ignores `Lesson.theme`, `lessonThemes`, `lessonTextThemes`
and `lessonBibleThemes` (Codable drops unknown keys), so its Theme sheets don't list the lesson-only
entries; it hides the 10 new line-art covers (not drawable without their bundled drawings, D11 of
member-preview) and draws a page in one as the fallback, as lesson-themes P7 already accepts; it
draws a themed text/Bible page from the styles stored in the document (lesson-themes P5); it draws a
poll, write or YouTube page as today — on its own dark ground with light text, whatever the document
stores, so it stays readable but not in the theme — and saving a poll or write page from the old
build drops `style` and `lessonTheme` (F1). It ignores `block` and `lineArtMore` on cover designs and
`lessonTheme` on the version read. The server keeps accepting documents without `style` or
`lessonTheme`. No field a released build reads is renamed, removed, retyped or narrowed.

**Blast radius:** `LessonPayload` feeds every program read (iPhone program home, lesson editor,
calendar); the design catalogue feeds the phone's three Theme sheets and the web viewer's
cover/text/Bible pages; the document schema validates every activity write from the phone. The frozen
legacy member site renders no lesson (F2).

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
| D1 | Entry point | **+** in the Lessons section of the study program home opens the Lesson theme sheet; the lesson is created only by its **Select**. Why: the theme is chosen before any page exists. Rejected: creating the lesson first and asking after — a lesson with an unthemed cover would already exist. | Luke 2026-12-17 |
| D2 | The sheet | Figma 4953:13415 / 4953:13634: header **Cancel · Lesson theme · Select** (C-174's header and mark-then-Select); below it `SearchFilterHeader` (C-131) — `SearchField` "Search" and chips **Group · Look · Tags**; then a vertical list: a *None* row, then one row per lesson theme — name (title), "<group> · <what it's for>" (subtitle), a check when marked, and a horizontal, swipeable row of five example pages labelled Cover · Text · Bible · Poll · Write. Why: the owner's layout. Rejected: a 3-column grid of covers (owner rejected 2026-12-17). | Luke 2026-12-17 |
| D3 | No theme | *None* is the first row ("Every page starts with today's defaults"); Select on it creates the lesson with `theme: null` and today's behaviour everywhere. Why: a leader can opt out. Rejected: no opt-out — forces a look on every lesson. | Luke 2026-12-17 |
| D4 | Choosing | A tap on a row marks it (and unmarks the previous); **Select** creates the lesson in the marked theme and closes the sheet; **Cancel** closes it and creates nothing. Select is always enabled (a row is always marked, D5). Why: C-174's pattern. Rejected: tap-to-create — no chance to swipe a row's pages first. | Luke 2026-12-17 |
| D5 | What the sheet opens on | The sheet opens with the theme of the program's last live lesson (highest `position`) marked and scrolled into view; *None* when that lesson has no theme or the program has no lessons. Why: a program's lessons usually share a look. Rejected: always opening on *None* — the common case costs a search every time. | Luke 2026-12-17 (Figma frame name) |
| D6 | Pages added to a themed lesson | Each new page takes the lesson theme's piece for its kind, on creation, on the phone: **cover** — built by the server (D15); **text** — the theme's `lessonTextThemes` entry via `TextThemeDocument.apply`; **Bible** — its `lessonBibleThemes` entry via `BibleTheming.apply`, on every Bible creation path (`BibleSave`); **poll, write** — `background.color` = the kind's shade, `style` = the theme's ink, accent, font (D24); **YouTube** — `background.color` = the theme's base colour; **video** — unchanged. Every themed page carries `lessonTheme` (D19). A lesson with `theme: null` creates pages exactly as today. Why: the owner's rule. Rejected: theming on the server — it never builds those documents. | Luke 2026-12-17 |
| D7 | One page differs | The page's existing Theme button still applies any design to that page alone; in a lesson with a theme, the cover, text and Bible Theme sheets open with **one extra first card — the lesson's own design for that page** (named after the lesson theme), checked while the page still has it, followed by today's entries. Picking the first card re-applies the lesson's piece. Why: one page can differ, and a leader can always come back. Rejected: only through the lesson theme (a one-way door on every page); every generated entry in every sheet (~124 cards, no search). | Luke 2026-12-17 |
| D8 | What ships | All 100 lesson themes of the proof, unchanged, across cover, text, Bible, poll, write and YouTube pages; the proof's colour, shade and layout values are normative. Why: the approved set. Rejected: poll/write later; the first 25 now (see §Idea). | Luke 2026-12-17 |
| D9 | Changing a lesson's theme | Not in this version: `Lesson.theme` is written only by Add lesson; no endpoint or screen changes it, and existing lessons keep `null`. Why: the first version is what was asked; the rule for hand-styled pages needs its own design. Rejected: change with hand-styled pages kept; change with every page following (wipes hand changes). | Luke 2026-12-17 |
| D10 | Members | The web viewer draws poll and write pages with their `style` and looks lesson-only text/Bible ids up. Why: part of "as drawn". Rejected: phone only — members would see pages the leader never designed. | Luke 2026-12-17 |
| D11 | Starter photos | The stock set grows from 5 to 9 so every proof photo (m1–m9) has a stock id; each new id maps to an existing Backgrounds `collectionKey` (F4). Why: the themes share their photo across cover and one page. Rejected: re-mapping the four onto existing photos — changes the approved looks. | Luke 2026-12-17 |
| D12 | Tags | Each lesson theme carries the Topic · Season · Use tags in `lesson-theme-tags.json` (100 themes, all 79 tags used), reviewed by the owner at this spec. The Tags chip opens a multi-select `FilterMenuOverlay` of those 79 tags (Topic, then Season, then Use, each A–Z); a theme shows when it has any picked tag. Why: the groups a leader thinks in. Rejected: every tag group (156, long, repeats Look); search-only tags (drops the approved chip). | Luke 2026-12-17 |
| D13 | Theme on program home | A lesson with a theme shows a read-only label under its title on the study program home: a dot in the theme's base colour and the theme's name (Figma 4946:12772); none for `theme: null`. Why: the theme can't change, so the leader can see it. Rejected: not shown — invisible until a page is opened. | Luke 2026-12-17 |
| D14 | Where the choice lives | `Lesson.theme` (nullable string, a `lessonThemes` id) on the server, returned on every lesson payload, carried by program export/import. Why: every device and leader sees it. Rejected: phone-only storage — lost on reinstall and invisible to other leaders and the web. | (assumed at brainstorm) 2026-12-17 |
| D15 | The cover | `createLesson` builds the cover from the theme: its cover design id, its starter photo (stock id → media) with its tint as the wash, or its solid colour, plus `lessonTheme`; then applies the title as today. Why: the server already builds that cover. Rejected: the phone restyling it afterwards — a second write. | (assumed at brainstorm) 2026-12-17 |
| D16 | Other pages | Themed on the phone through the existing apply functions at the one create seam (`ActivityActions.create` callers in `ActivityNewContainer`, `BibleSave`). Why: the phone already builds these documents. Rejected: server-side theming — the server never builds these documents and has no apply code. | (assumed at brainstorm) 2026-12-17 |
| D17 | Where themes are defined | `data/design-catalogue.json` gains `lessonThemes` (100), `lessonTextThemes` (100, ids `lt-<theme>`), `lessonBibleThemes` (100, ids `lt-<theme>`) and 10 `coverDesigns`, all written by `packages/server/scripts/lesson-themes/generate.mjs` from its own committed inputs `packages/server/scripts/lesson-themes/lesson-themes-proof.html` and `lesson-theme-tags.json` (copied from this folder by the generator task, byte-identical; this folder moves at ship and CI's path filters skip `docs/**`) — never by hand; a test regenerates and diffs. Lesson-only entries live under their own keys so released builds never list them. Why: one source for phone, web and server. Rejected: entries baked into the app (the web couldn't draw them); lesson-only entries mixed into `textThemes` (released builds would list 100 more themes). | (assumed at spec) 2026-12-17 |
| D18 | Drawing code | Generated entries use only decorations and verse styles the catalogue and both renderers already have, checked per kind: **text** decorations `rule side frame quote ring dots ruled corners cross tab arch panel split`; **Bible** decorations `cross dots frame numeral quote ring rule ruled side`; verse styles `lines margin superscript pill plain none`; the generator fails on anything else. Why: no new drawing code. Rejected: new layouts — drawing code on phone and web that released builds can't run. | (assumed at brainstorm) 2026-12-17 |
| D19 | Page marker | Every page created in a themed lesson stores `lessonTheme: <id>` in its document envelope (any kind). Why: a later "change theme" can find untouched pages. Rejected: no marker — a follow-on would have to guess. | (assumed at brainstorm) 2026-12-17 |
| D20 | Poll and write controls | Poll and write pages get no Theme button; their style comes only from the lesson theme. Their editors keep `style` and `lessonTheme` through every save. Why: lesson-themes left poll/write theming out. Rejected: a poll/write Theme sheet (not designed). | (assumed at brainstorm) 2026-12-17 |
| D21 | New covers in the cover sheet | The 10 line-art covers (cup, harvest, livingwater, lighthouse, shepherd, anchor, lamp, cairn, dove, covenant) are ordinary `coverDesigns` (family `lineArt`), listed in every cover Theme sheet after today's 24. Drawings, from the proof's own cover → art map (`lesson-themes-proof.html:928`): cup → chalice, harvest → wheat, livingwater → spring, lighthouse, shepherd → crook (plus hills, D33), anchor, lamp → oillamp, cairn, dove, covenant → rainbow — every one already in `data/line-art.json` (F3). Why: they are designs like *Vine*. Rejected: lesson-only covers — a leader couldn't pick them for one page, unlike every other cover. | (assumed at brainstorm) 2026-12-17 |
| D22 | Template pages | Pages copied from a program template into a new lesson keep their own look; only the cover is themed. Why: the server copies them verbatim and has no apply code. Rejected: theming them server-side — it would need a server copy of the phone's apply code. | (assumed at brainstorm) 2026-12-17 |
| D23 | Released builds | As §Apps · Backward compatibility; themed text/Bible pages also store their resolved styles, as lesson-themes P5. Why: an iPhone build can't be hot-fixed. Rejected: forcing an update — no minimum-version gate exists, and it would block leaders mid-week. | (assumed at brainstorm) 2026-12-17 |
| D24 | Poll/write style storage | Envelope key `style: { ink: hex, accent: hex, font: serif|classic|display|mono|sans }`, accepted on `poll` and `write` only (400 VALIDATION elsewhere); `background.color` carries the shade. Ink colours the prompt, description, options and field text; accent colours the selected option ring and the field caret; font sets the prompt, options and field text. Why: resolved values draw without a catalogue lookup. Rejected: a style id looked up in the catalogue. | (assumed at spec) 2026-12-17 |
| D25 | Search and filters | Search matches name, group, the "for" line, tags and the tag file's synonyms, case- and accent-insensitive, as the leader types. Group: single-select of Church year · Topics · Scripture · People · Moods & places; Look: single-select of Light · Dark · Photo · Bright; Tags: D12. Chips follow C-035 (resting label = the dimension name, active = the selection; Tags active reads "<first tag> +<n−1>", as Media home's `sourceLabel` does, `MediaHomeContainer.swift:349`). *None* is always shown. No match → "No themes match. Try another look or group, or clear the search." | (assumed at spec) 2026-12-17 |
| D26 | Order | Rows in the proof's order. | (assumed at spec) 2026-12-17 |
| D27 | Example pages | Each row's five examples are drawn live, small, by the same views that draw the pages, from the theme's catalogue entries with the proof's sample words; rows are built lazily as they scroll in. Why: one renderer, always in step. Rejected: shipping 500 images (stale on any catalogue change). | (assumed at spec) 2026-12-17 |
| D28 | Permissions and errors | Who may pick a theme = who may add a lesson (`resolveProgramAccess` → `canManageOrgContent`). An unknown `theme` → 400 VALIDATION "Unknown lesson theme"; failures surface through the existing Add lesson error path. | (assumed at spec) 2026-12-17 |
| D29 | d2m | Every file under `packages/iphone/MakeReadyUI/` is changed through d2m (`check_project_change` first: lane `fast` → edit only the files it lists and `report_project_change`; lane `handover` → `request_project_change` with the spec as a committed reference), never edited freely. The closed list: the new screen `new:lesson-theme-sheet` (frames 4953:13415, 4953:13634; flow 4940:12313) with accessibility identifiers `lesson-theme-<id>`, `lesson-theme-none`, `lesson-theme-select`, `lesson-theme-cancel` and one per chip; `LessonCard` (C-063) and `StudyProgramHomeScreen.State` gaining the theme label; `PollActivityView`, `WriteActivityView`, `PollZeroState` (C-162), `PollActivityScreen`, `WriteActivityScreen`, `YoutubeActivityScreen` and the `ActivitiesPlayerScreen` poll/write/YouTube slots drawing the stored ground and `style` (D43, D44); `DesignCatalogue.swift`, `TextTheme.named`, `BibleTheme.named` (`FlowThemeStyle.swift`) decoding and searching the lesson lists; `CoverPage.swift` reading `block` and `lineArtMore`; `LineArtLibrary` gaining the eleven drawings it lacks (D21 + hills). | (assumed at spec) 2026-12-17 · list closed by audit |
| D30 | Fixtures | `fixtures/screens/lesson-theme-sheet.ts` (a program whose last lesson is in Evergreen); `study-program-home.ts` gains themed lessons so the label shows; `poll-activity.ts` and `write-activity.ts` gain a styled page. | (assumed at spec) 2026-12-17 |
| D31 | The themed cover, exactly (refines D15) | `createLesson` and the phone's own cover create (D38) build the cover by the proof's rules (`lesson-themes-proof.html:1436–1446`): (a) design = the theme's `cover.design`; (b) a **solid** design: `background.color` = `cover.tone ?? palette.base`, never the design's own `solidColor`; (c) a **photo** design: the image is the media `cover.stockId` resolves to (always set for a photo design), with wash `{ color: cover.tone, opacity: 0.78 }` when `tone` is set and the design's own wash otherwise; (d) title colours and fonts stay the design's — the palette ink is not applied to a cover; (e) `lessonTheme` = the theme id. Why: the approved covers. Rejected: `coverDocumentForDesign` unchanged — it uses the design's solid colour and wash, which is not the proof. | auto (recommended) 2026-12-17 |
| D32 | Where a new cover's title sits | `coverDesigns[]` entries may carry `block: { top: number, align: "left"\|"center", right?: number }` in the proof's cover units; the generator emits it for the 10 new covers from `lesson-themes-proof.html:1035–1073`; web `CoverPage.tsx` and iPhone `CoverPage.swift` place the title block from `block` when present and from their per-id table otherwise (the 24 existing designs carry none). Why: position lives in code per id today, so a new id would fall to the *Middle* layout. Rejected: 10 more hard-coded rows in each renderer — two copies of proof numbers that must agree. | auto (recommended) 2026-12-17 |
| D33 | Shepherd's second drawing | `coverDesigns[]` entries may carry `lineArtMore: drawing[]`, drawn after `lineArt` in order; *shepherd* carries hills there. Both renderers draw it; the phone bundles `hills` too. Why: D8 — the approved cover has both. Rejected: dropping the hills (changes an approved look); making `lineArt` an array (a type change a released build would fail to decode). | auto (recommended) 2026-12-17 |
| D34 | How the generator reads the proof (refines D17) | (a) `recolour` and `withPhoto` start from the **committed catalogue entry** of that id and change only what the proof's function changes; (b) the proof's 11 generated text styles and 5 generated Bible styles map to catalogue entries through one committed table in the generator (zone, panelInset, lineHeight, textCase, padding, decorations), with weights 600 and 800 → 700 and verse `super` → `superscript`; (c) a generated `quote`, `ring` or `cross` entry embeds its `lineArt` drawing (`quote`, `ring`, `plaincross`), placed as the library themes *blush*, *coral*, *forest* place theirs and coloured with the theme's accent; (d) the proof's `resolve`/`usesPhoto` rule is ported: when text and Bible would both use the photo, Bible becomes the generated `superscript` style; (e) tag-file keys `lesson/<id>` are read as `<id>`; (f) a test asserts (b)–(d) and D18 per kind. Why: the proof's theme objects are not the catalogue's shape, and web draws quote/ring/cross only from an embedded drawing. Rejected: porting the proof's objects verbatim — the catalogue schema would refuse them. | auto (recommended) 2026-12-17 |
| D35 | Stock ids for the proof's photos (refines D11) | m1 = `ridge`, m2 = `river`, m3 = `lake`, m4 = `lake-wide`, m5 = `milkyway` (today's five, by the proof's cover defaults against the catalogue's `starterStockId`); m6–m9 are the four new ids, each matched to a Backgrounds `collectionKey` by its image (F4). | auto (recommended) 2026-12-17 |
| D36 | A starter photo that can't be found | Server: the stock media is resolved **before** the transaction; when it resolves to nothing the lesson is still created, its cover without an image on `background.color` = `cover.tone ?? palette.base`. Phone: the themed-creation helper loads `AppState.stockPhotos` (`MediaActions().loadStockPhotos()`) when empty; if that fails or the id is missing, the page is created without its photo on the theme's shade for its kind, logged console-only. Why: a missing photo must not block a lesson or a page. Rejected: failing the create — a seed gap would stop leaders. | auto (recommended) 2026-12-17 |
| D37 | Import and export | Export writes each lesson's `theme`. Import stores a `theme` that is a `lessonThemes` id; any other value is stored as `null` and named in the import's `warnings`; import builds no cover, as today. Why: an export may come from a newer server. Rejected: 400 on an unknown id — one retired theme would refuse a whole program. | auto (recommended) 2026-12-17 |
| D38 | Other ways a lesson or a cover is made | Lessons made by `POST /programs` with `days` and `PATCH /programs/:id` with `days` keep `theme: null` and today's cover (D9); the theme and cover builder are passed into `createLessonsFromTemplate`, never patched on afterwards. The phone's own cover create (the cover toggle on Edit lesson, `LessonTitleEditContainer`) builds the D31 cover when the lesson has a theme. Why: the first has no picker; the second would otherwise put an unthemed cover back on a themed lesson. Rejected: a server endpoint to rebuild the cover — a second contract for one toggle. | auto (recommended) 2026-12-17 |
| D39 | A theme id nobody knows | `lessonThemes` ids, `lt-` ids and the 10 cover ids are append-only (a generator test fails when a committed id disappears). A client holding a `Lesson.theme` its catalogue lacks treats the lesson as unthemed: no label (D13), sheet opens on *None* (D5), no first card (D7), pages created as today (D6). `lessonTheme` on a document is validated by form only (`DESIGN_ID`), never against the catalogue. | auto (recommended) 2026-12-17 |
| D40 | The editor always knows the lesson's theme | The lesson-version read (`LessonVersionPayload`: get-or-create draft and every version read that returns it) gains top-level `lessonTheme: string \| null` — the owning lesson's `theme`. The phone's themed-creation helper reads the theme from the loaded version payload first and `AppState.lessons` second. Why: the calendar opens the editor on a pinned version without the lesson in `AppState.lessons`, which would read as unthemed. Rejected: loading the whole program before every page create. | auto (recommended) 2026-12-17 |
| D41 | D5, computed | The phone computes the opening mark from `AppState.lessonsFor(programId:)` — the lesson with the highest `position` (program home has paged in every lesson, `ProgramActions.loadProgram`); "live" means present in that list. No server field. | auto (recommended) 2026-12-17 |
| D42 | The lesson's card in a page's Theme sheet (refines D7) | The first card has its own synthetic id (`lesson-theme`, as `blankSlateID` does), never the underlying design's id. It is checked when: **text/Bible** — the page's stored theme id is `lt-<lesson theme>`; **cover** — the page's `lessonTheme` equals the lesson's theme and its design id is the theme's `cover.design`. Picking it re-applies the lesson's piece (cover: D31 in full — design, photo, tone, marker); picking any other card clears `lessonTheme` on a cover and leaves it on text/Bible pages. | auto (recommended) 2026-12-17 |
| D43 | What `style` colours (refines D24) | Drawn only when `style` is present, on web and phone alike, from the proof (`lesson-themes-proof.html:551–561,1578–1587`). **Poll:** question — ink, theme font; description — ink 80%, theme font; hint — ink 55%, UI font; option title — ink, theme font; unselected ring — ink 55%; selected — ring ink, dot accent 12 px; a 1 px divider, ink 14%, under each option. **Write:** title — ink, theme font; description — ink 80%; caret (drawn and native) — accent; typed text — ink, theme font; placeholder — ink 50%. Placement, sizes not listed, swipe and chrome are unchanged; a page without `style` draws exactly as today. This supersedes D24's "accent colours the selected option ring". Why: D8 makes the proof normative. Rejected: colours only without the dividers and dot — the walk compares against the proof renders. | auto (recommended) 2026-12-17 |
| D44 | Grounds the phone ignores today, and what sits on them | On the phone, poll, write and YouTube pages draw their document's `background.color` in the editor, Preview, the player and thumbnails (`Token.backgroundAlt` when the document has none). Text with no `style` over a ground — the YouTube title and channel (web and phone), the editor header and chips rail for poll/write/YouTube (`ActivitiesEditorMapper.toolbarTone`) — takes a light or dark tone by contrast with that ground (web: `markTone`), as the rail already does. `style` stays poll/write only. Why: half the themes' base colours give under 3:1 against fixed white. Rejected: `style` on YouTube — a wider contract for one line of text. | auto (recommended) 2026-12-17 |
| D45 | Markers through saves, video, duplicate | `PollEditorContainer`, `WriteEditorContainer` and `YoutubeEditorContainer` carry every envelope key they don't edit (`style`, `lessonTheme`) from the previous document into the saved one. Video pages carry no `lessonTheme` (D6: unchanged; made by the upload queue). A duplicated page keeps its source's look and marker. A released build's save drops both keys, so `lessonTheme` is a hint for a later feature, not a guarantee. | auto (recommended) 2026-12-17 |
| D46 | The phone's cached catalogue | `DesignCatalogue` decodes `lessonThemes`, `lessonTextThemes` and `lessonBibleThemes` as **required**; a cache written by an older build (same etag, no lists) fails to decode, is deleted and refetched. An XCTest covers "cache in the old shape". Why: optional lists plus a 304 would leave the sheet empty for good. Rejected: renaming the cache file — leaves the old file on disk. | auto (recommended) 2026-12-17 |
| D47 | Sheet states and a failed Select | No lesson themes in the catalogue (still loading, or the load failed): the sheet shows *None* and one row "Themes couldn't load" with **Retry** (`DesignCatalogueActions().load()`); Select on *None* works. **Select** closes the sheet at once, then creates (under the existing `addingLesson` guard, so a double tap creates one lesson); on failure the existing error banner shows and its Retry re-posts with the same theme without reopening the sheet. Afterwards program home reloads as today (no navigation). | auto (recommended) 2026-12-17 |
| D48 | Presenting the sheet and its menus | The sheet is presented as the editor's Theme sheet is: `.hostedOverlay` → `.ui2OverlayHost()` (`ActivitiesEditorContainer.swift:4231`) — not `OverlayManager`, never `.sheet`/`.fullScreenCover`. Its three filter menus attach inside the sheet's own layer (the host shows one overlay, first wins). The screen's lazy row stack is added to `lazy_container_in_overlay_content`'s excluded list in `.swiftlint.yml` as a recorded exception (D27 needs lazy rows). | auto (recommended) 2026-12-17 |
| D49 | Where the label shows | Only on the study program home's lesson cards; `LessonCard`'s other users (enrollment home, group detail, `DayTimeline`) pass none. | auto (recommended) 2026-12-17 |
| D50 | Fixtures (refines D30) | All fixture work is server-phase (`packages/server/fixtures/`). `dressing.ts` picks fixture covers from the 24 original design ids by an explicit list, so no fixture cover changes. The fixtures make the nine stock ids resolve on a fixtures database (F12); the D30 themed lessons' covers are written per D31. | auto (recommended) 2026-12-17 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `POST /api/programs/:id/lessons` | server | iphone | session; `canManageOrgContent` | `{ title?: string\|null, theme?: string\|null }` — `theme` a `lessonThemes` id | the lesson payload (below), its cover built from the theme | 400 VALIDATION "Unknown lesson theme" (checked in `createLesson`, only for a non-null theme); 404 as today |
| Lesson payload (`LessonPayload`: every program read and the Add lesson response; not the scheduled-lesson shape, which is unchanged) | server | iphone | as today | — | adds `theme: string \| null` | — |
| Lesson-version read (`LessonVersionPayload`) | server | iphone | as today | — | adds top-level `lessonTheme: string \| null` (D40) | — |
| `GET /api/design-catalogue` | server | iphone, web | as today | — | adds `lessonThemes[]` — `{ id, name, group, look, for, tags{topic,season,use}, palette{base,ink,accent,font}, cover{design, stockId\|null, tone\|null}, text, bible, poll{ground}, write{ground}, youtube{ground} }`, `lessonTextThemes[]` and `lessonBibleThemes[]` (the existing text/Bible entry shapes), 10 more `coverDesigns` (family `lineArt`); any `coverDesigns` entry may carry `block{top, align, right?}` (D32) and `lineArtMore[]` (D33); new etag | 503 as today |
| Activity document (`packages/document`), on create and save | server | iphone, web | as today | envelope may carry `lessonTheme` (`DESIGN_ID` form, any kind, not checked against the catalogue); `poll`/`write` may carry `style{ink, accent, font}` | stored and returned unchanged | 400 VALIDATION (`style` on another kind, bad hex or font) |
| `GET /api/media/stock` | server | iphone | as today | — | 9 stock ids (adds the 4 of D11/D35) | — |

## Schema & API changes

| # | Change | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | `Lesson.theme` (String, nullable) | `theme` | D14 | landed · migration 20261217120000_lesson_theme |
| SC2 | EDIT | `POST /programs/:id/lessons` body | `theme` | D1, D15 | landed |
| SC3 | EDIT | `LessonPayload` | `theme` | D13, D5 | landed |
| SC4 | EDIT | `data/design-catalogue.json` + its service schema | `lessonThemes`, `lessonTextThemes`, `lessonBibleThemes`, `coverDesigns` | D17, D21 | landed |
| SC5 | EDIT | document envelope (`packages/document`) | `lessonTheme`, `style` | D19, D24 | landed |
| SC6 | EDIT | `stock-photos.ts` stock ids | 4 ids | D11 | landed |
| SC7 | EDIT | program export/import | lesson `theme` | D14, D37 | landed |
| SC8 | EDIT | `LessonVersionPayload` | `lessonTheme` | D40 | landed |
| SC9 | EDIT | catalogue `coverDesigns[]` entry | `block`, `lineArtMore` | D32, D33 | landed |

**Data plan:** one additive, nullable column; existing lessons stay `null` (no backfill — D9).
Migration generated by `npm run schema:diff`; undone by dropping the column. No existing document is
rewritten; `style` and `lessonTheme` appear only on pages created after this ships. One migration,
independent of everything else; the phone's cached `Lesson` rows decode without `theme` (`decodeIfPresent`).

## server

- **Schema** — `Lesson.theme` in `schema/schema.yaml`; migration by `schema:diff`.
- **Add lesson** — `routes/programs.ts:1272` zod gains `theme: z.string().min(1).nullable().optional()`;
  `createLesson` checks a non-null theme against `lessonThemes` (so an invalid catalogue can't block an
  unthemed lesson), stores it and builds the cover per D31 through a themed builder beside
  `coverDocumentForDesign`, passed into `createLessonsFromTemplate` (D38); the starter photo resolves
  through `stock-photos.ts` before the transaction (D36). Template starters unchanged (D22).
- **Version read** — `LessonVersionPayload.lessonTheme` (D40).
- **Payload** — `LessonPayload.theme`; `lessonPayloads` reads it from the row.
- **Catalogue** — `scripts/lesson-themes/generate.mjs` ports the proof's `grounds`, `shade`, `recolour`,
  `generated`, `withPhoto`, `resolve` and cover rules as D34 pins them, reads the ROWS and the tags
  file, and writes the four lists (and the new covers' `block`/`lineArtMore`) into
  `data/design-catalogue.json`. The service schema gains the three lists, `block` and `lineArtMore`
  (it strips unknown keys today). `design-catalogue.service.ts` validates them; a test
  checks every reference resolves (cover ids, `lt-` ids, stock ids, art keys) and that regenerating
  gives the committed file.
- **Page format** — `packages/document/src/schema.ts`: `lessonTheme` on the envelope; `style` on poll
  and write only (D24).
- **Stock photos** — 4 ids added to `STOCK_BACKGROUND_KEYS` (F4).
- **Export/import** — `program-export.ts` writes and reads `theme` (D37).
- **Fixtures** — D30, D50.

## iphone

- **Model** — `Lesson.theme: String?` (`StudyModels.swift:290`, `==` included); `DesignCatalogue`
  decodes the three new lists and looks a text/Bible id up in both its list and the lesson list.
- **Add lesson** — `ProgramActions.addLesson(programId:theme:)` posts `{theme}`; the sheet is presented
  from `StudyProgramHomeContainer.addLesson` as a hosted overlay (D48); states and failure per D47.
- **Lesson theme sheet** — the d2m screen (D29): a header like C-174's (that one is private to
  `ThemeSheet`, so the screen has its own), `SearchFilterHeader` (C-131) and `FilterMenuOverlay`
  (C-036, sectioned multi-select as Media home's Tags); the container owns search, filters, the mark
  and D5/D41.
- **Themed creation** — one helper resolves the lesson's theme (the version payload's `lessonTheme`,
  then `AppState.lessons` — D40) and the catalogue entry, loads stock photos when needed (D36), and
  builds each kind's document per D6 before `ActivityActions.create` — including the cover the Edit
  lesson toggle creates (D38).
- **Theme sheets** — `coverDesignSheetItems`, `textThemeSheetItems`, `bibleThemeSheetItems`
  (`ActivitiesEditorContainer.swift:358–374`) prepend the lesson's card (D7, D42); `CoverEditModel`
  gains an apply that sets the theme's photo and tone.
- **Poll/write/YouTube** — `ActivityDocument` poll/write carry `style` and `lessonTheme`; the poll,
  write and YouTube editors keep unknown envelope keys on save (D45); the views draw the stored ground
  and `style` (d2m, D43, D44) in the editor, Preview, the player and thumbnails alike (house rule:
  every activity kind behaves the same outside Edit — placement, swipe, scroll, chips rail, Done and
  tap-to-edit are untouched; only colours, fonts and the D43 dividers change); `toolbarTone` covers
  the three kinds (D44).
- **Catalogue** — required lesson lists and the stale-cache test (D46); unknown ids per D39.
- **Program home** — the lesson card's theme label (D13, d2m).
- **Covers** — `LineArtLibrary` (which bundles none of them today) gains chalice, wheat, spring,
  lighthouse, crook, hills, anchor, oillamp, cairn, dove, rainbow; `CoverPage` reads `block` and
  `lineArtMore` (d2m, D32, D33).

## web

- `render/catalogue.ts` `lookupTheme` searches `lessonTextThemes` / `lessonBibleThemes` (kind-separate:
  text and Bible share `lt-` ids) after the kind's own list; `PreviewStore`'s local catalogue type
  gains the lists as optional, read with `?? []`.
- `render/PollPage.tsx` and `render/WritePage.tsx` draw `style` per D43 (CSS variables the
  `viewer.css` rules read; fonts through `text-metrics.ts` `FAMILY`); without it, as today.
- `render/CoverPage.tsx` places the title from the design's `block` when present and draws
  `lineArtMore` after `lineArt` (D32, D33).
- `render/YouTubePage.tsx` / `viewer.css`: title and channel toned by `markTone(ground)` (D44).
- `e2e/fixtures/design-catalogue.json` is re-copied from the server file, and a vitest fails when the
  two differ.

## Testing

**server** — `createLesson` with a theme stores it and builds the cover (design, photo, wash, marker);
with `null`/absent creates today's lesson; an unknown theme → 400; the payload carries `theme`;
export/import round-trips it; `parseActivityDocument` accepts `style` on poll/write and refuses it on
other kinds and on bad values, and accepts `lessonTheme` on any kind; the stock list returns the 9 ids, each resolving to a Background; the catalogue validates, every
reference resolves, and the generator reproduces the committed file and holds D34 (b)–(d), D18 per kind and D39's append-only ids; the D31 cover rules (solid, toned photo, untoned photo, unresolvable photo); the version read carries `lessonTheme`; import of an unknown theme warns and stores `null`; program create/resize with `days` stay `null`; `schema:validate`. Tests that pin today's counts (24 covers, five stock ids, the cover-design list, fixtures' 24/24) are updated with the change that moves them.

**iphone** — XCTest: `Lesson` decodes `theme` and older payloads without it; the catalogue decodes the
new lists and finds an `lt-` id; the themed-creation helper builds each kind's document per D6 (and
today's for `null`); the sheet items put the lesson's card first and check it only while the page has
it (D42, no duplicate card id); poll, write and YouTube documents keep `style` and `lessonTheme` through the editors' save; the sheet's filter
and search logic (D25), D5/D41's opening mark and D47's states; the stale catalogue cache (D46); the themed cover from the Edit lesson toggle (D38); the helper reading `lessonTheme` from a version payload when the lesson isn't in `AppState` (D40).

**web** — vitest: `lookupTheme` finds `lt-` ids per kind; PollPage/WritePage draw `style` (each D43 element) and fall back without it; a cover with `block` and `lineArtMore`; the YouTube tone on a pale and a dark ground; the fixture catalogue equals the server's.

**The cross-app walk** (one, after the build; reference images from `render-proof.cjs` into
`.builder/lesson-theme-picker/renders`):
1. Program home → **+**: the sheet opens with the last lesson's theme checked (*None* on an empty program); **Cancel** creates nothing.
2. Search "easter" and Group = Church year → *Easter Morning* and *Empty Tomb* (with *None*); Tags = easter + communion widens/narrows as D12; clear restores all 100.
3. Swipe a row: cover, text, Bible, poll, write, matching that theme's five proof renders.
4. Mark *Evergreen*, **Select**: lesson created; its card shows the Evergreen label; its cover is the Evergreen design.
5. Add text, Bible (from search and from the reader), poll, write, YouTube and video pages: each in Evergreen's look per D6, compared with the proof renders; video unchanged.
6. Text page → Theme: first card *Evergreen*, checked; pick *Paper*; reopen → *Evergreen* first, unchecked; pick it → restored.
7. Edit the poll's options and the write prompt, save, reopen: style kept.
8. Open the lesson in the web viewer (`/preview/lessons/:lessonId`): the same pages, poll/write in style, the YouTube title readable on its ground.
9. A *None* lesson: today's cover and pages, no label.
10. A theme with a line-art cover (*Lighthouse*) and one with a photo (*Still Waters*): cover and photo page as the proof.

**Human verification** — the owner walks 1–10 on the phone (the d2m sheet's feel, the swipe, the
filters), and spot-checks ten themes across all five groups and four looks against the proof.

## Out of scope

- Changing a lesson's theme, or giving an existing lesson one (D9).
- A default lesson theme for a program.
- Swapping the lesson's photo on every page in one step.
- Leader-made or saved lesson themes.
- A Theme sheet for poll, write, YouTube or video pages (D20).
- Theming pages copied from a program template (D22).
- Editors in the web app (it has none yet).

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | Released iPhone builds paint poll, write and YouTube pages on their own dark ground with light text whatever the document stores, so a themed page there is readable but not in its theme; saving a poll or write page from one drops `style` and `lessonTheme`. | Accepted for released builds (leaders update). The audit found no field a released build reads that changes type, name or nullability. |
| F2 | The frozen legacy member site (`app.makeready.org`). | Not affected: it has no document renderer and the routes its lesson pages called were removed 2026-11-07 (`test/old-activity-routes-removed.test.ts`); its program reads ignore extra keys. |
| F3 | Six of the new covers use a drawing under another name (cup → chalice, harvest → wheat, livingwater → spring, shepherd → crook, lamp → oillamp, covenant → rainbow); the generator must read the proof's map, not the cover id. | Generator test: every cover's art key exists in `data/line-art.json`. |
| F4 | The proof's photos m6–m9 are embedded images with no stock id yet (m1–m5 are settled, D35); each must be matched to one of the owner's Backgrounds `collectionKey`s. | build-time risk — the server stock-photos task matches each by its image (read-only against the Backgrounds collection) and records the mapping in `stock-photos.ts`. |
| F5 | 100 rows × 5 live pages in one sheet. | D27 lazy rows; d2m capture plus the owner's walk on the phone. |
| F6 | ~310 generated entries need a visual check. | Walk step 3 and 5 against the 500 proof renders; owner's spot-check of ten. |
| F7 | contract: the unit of `block.top`/`right` — the proof's cover coordinates against web `lineArtBlock`'s and `CoverPage.swift`'s tables. | build-time risk — the server catalogue task fixes the unit (one existing design's table row must reproduce from the proof's number) and writes it in the catalogue service's schema comment before the contract freezes. |
| F8 | The generated-style mapping table (D34 b) is specified by rule, not row by row. | build-time risk — the server generator task writes and tests the table; walk steps 3 and 5 compare the result with the proof renders. |
| F9 | Which d2m lane each `MakeReadyUI` change takes (fast or handover) is d2m's answer, not the spec's. | build-time risk — every iPhone task touching a D29 file opens with `check_project_change`. |
| F10 | A filter menu must appear over the sheet although the overlay host shows one overlay. | build-time risk — the lesson-theme-sheet screen task proves it with a d2m capture of an open menu (D48). |
| F11 | Committed copies and counts that move with the catalogue: `packages/web/e2e/fixtures/design-catalogue.json`, `test/design-catalogue.test.ts:16`, `test/lesson-cover-document.test.ts:19`, `test/media-stock.test.ts:19`, `fixtures/__tests__/themes.test.ts:99`. | Plan tasks carry each with the change that moves it. |
| F12 | The stock Backgrounds exist only in production and a synced Local; a fixtures database (the agent walk's) has none, so themed photo covers would resolve to no image. | build-time risk — the server fixtures task makes the nine stock ids resolve to fixture backgrounds (D50); if the walk env cannot draw their images, the photo half of walk step 10 is owed to the owner's walk. |

## Plan

The plan, task by task: `docs/features/lesson-theme-picker/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · The page format takes `style` and `lessonTheme`
- Phase 1 · Task 2 · Four more starter photos
- Phase 1 · Task 3 · The catalogue schema takes lesson themes, `block` and `lineArtMore`
- Phase 1 · Task 4 · The generator and the ten line-art covers
- Phase 1 · Task 5 · The hundred lesson themes and their text and Bible entries
- Phase 2 · Task 6 · `Lesson.theme` — the column, the payloads, export and import
- Phase 2 · Task 7 · Add lesson takes a theme and builds the themed cover
- Phase 2 · Task 8 · Fixtures for the themed screens — and the contract freezes
- Phase 3 · Task 9 · d2m — the catalogue's lesson lists, the new covers and their drawings
- Phase 3 · Task 10 · d2m — poll, write and YouTube pages draw their ground and style
- Phase 3 · Task 11 · d2m — the Lesson theme sheet screen and the lesson card's label
- Phase 4 · Task 12 · The lesson's theme in state — the model, the version read, Add lesson, the stale cache
- Phase 4 · Task 13 · Poll, write and YouTube pages keep their style and draw their ground
- Phase 4 · Task 14 · New pages take the lesson's theme
- Phase 4 · Task 15 · A page's Theme sheet opens on the lesson's own card
- Phase 5 · Task 16 · The Lesson theme sheet's logic — the opening mark, search and filters
- Phase 5 · Task 17 · **+** opens the sheet, Select creates the lesson, the card shows its theme
- Phase 6 · Task 18 · The web viewer draws a poll's and a write page's style
- Phase 6 · Task 19 · The web viewer finds lesson-only themes, places the new covers and tones the YouTube title

## Fixes

- [x] iphone: E2 the Lesson theme sheet's Group / Look / Tags menus — expected each menu to open over the dimmed, blurred backdrop every other filter menu has, saw the menu drawn straight over the theme rows with no backdrop, its options unreadable against the row titles (`LessonThemeSheetContainer.menuLayer` shows `FilterMenuOverlay` without `.filterMenuPresentation`; the filter results themselves are right) (agent walk round 1)
- [x] iphone: E3 a photo theme's example pages in the sheet — expected Still Waters' and Easter Morning's cover and text examples to show the theme's stock photo, saw a solid-colour cover and a black text page until that photo had been loaded somewhere else in the app (the sheet reads photos from `AppState.mediaMap` only; Evergreen's works because fixture lessons already use `river`) (agent walk round 1)
- [x] web: E8 the write page's description in the member viewer — expected it in the theme's font (Evergreen: the serif), as the proof and the phone draw it, saw it in the sans UI font (agent walk round 1)
- [x] iphone: the MakeReadyCapture target (d2m's record lane and the agent walk's UI-test host) — expected it to compile, saw `MakeReadyCaptureTests/ViewRegistry.swift:5221: cannot find 'CaptureDevice' in scope` in the lesson-theme-sheet case added by 7cb9245e; use `FixtureDeviceMetrics` there (.claude/builder.md §Standing traps, calendar-home); a d2m-built file, so through `check_project_change` (agent walk round 1)
- [x] iphone: D29 the sheet's three filter chips — expected accessibility identifiers `lesson-theme-chip-group`, `-look`, `-tags`, saw none: each chip reports `Chevron-Label` (the identifier on `FilterChip`, `LessonThemeSheetScreen.swift:338`, is overridden by the chip's inner element); a d2m-built view (agent walk round 1)
- [x] server: E5 a Bible page in a themed lesson (from search and from the reader) — expected it walkable in Evergreen's look, saw UNVERIFIABLE: the walk env has no `API_BIBLE_KEY` and empty `verses` / `bible_content_cache`, so no Bible page can be created; seed one cached passage (Psalm 23:1–3) in the fixtures so the walk can add it — never a config change from this branch (agent walk round 1)
- [x] server: E5/E8 the YouTube page's title on its ground, phone and web — expected a themed YouTube page with a title to judge, saw UNVERIFIABLE: the walk env has no `YOUTUBE_API_KEY`, so the link check fails and no titled page exists; seed one titled YouTube page in a themed fixture lesson (Lesson Theme Samples) so the walk reads its tone. The "video page unchanged" half needs a camera or an upload: owed to a real iPhone, the owner's walk (agent walk round 1)
- [x] iphone: the MakeReadyCapture target (d2m's record lane and the agent walk's UI-test host) — expected the committed project to build it and `ruby packages/iphone/scripts/capture-targets.rb --check` to pass, saw `MakeReadyUI/LessonCard.swift:236: cannot find 'ActivityPageStyle' in scope` and `--check` reporting `ActivityPageStyle.swift` and `Screens/Programs/LessonThemeSheetScreen.swift` missing from the target (main's project has no such gap); run `ruby packages/iphone/scripts/capture-targets.rb` and commit `MakeReady.xcodeproj/project.pbxproj` (agent walk round 2)
- [x] cross-app: E5 a video page in a themed lesson staying unchanged — UNVERIFIABLE on the walk simulator (no camera, no video in its photo library), not a code fix. Ruling: owed to a real iPhone, the owner's walk; the walk script now says so and the agent walk no longer counts it (auto (recommended) 2026-12-18; agent walk round 2)
