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
store only a background colour; no ink, accent or font exists anywhere[^5]. The catalogue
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

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | `Lesson.theme`; Add lesson takes a theme and builds the themed cover; lesson payload returns it; catalogue gains 100 lesson themes, 200 lesson-only text/Bible entries and 10 line-art covers (generated); page format gains the poll/write `style` and the `lessonTheme` marker; 4 more starter photos; export/import carry the theme | §server |
| iphone | ✅ | Lesson theme sheet (new d2m screen) from **+**; new pages themed at creation; page Theme sheets open on the lesson's look; poll/write pages drawn and saved with their style; theme label on the lesson card; the new covers' drawings bundled | §iphone |
| web | ✅ | Text/Bible lookups also search the lesson-only entries; poll and write pages drawn with `style`; the 10 line-art covers draw through the existing lineArt family | §web |

**Sequencing:** contract settled → server (schema, endpoint, page format, generated catalogue, stock
photos) implements and verifies — the contract FREEZES → iphone and web build against it in parallel
(they share no code) → d2m builds/captures its views → the cross-app walk.

**Backward compatibility:** every change is additive. A released iPhone build: Add lesson sends no
theme, so it creates today's lesson; it ignores `Lesson.theme`, `lessonThemes`, `lessonTextThemes`
and `lessonBibleThemes` (Codable drops unknown keys), so its Theme sheets don't list the lesson-only
entries; it hides the 10 new line-art covers (not drawable without their bundled drawings, D11 of
member-preview) and draws a page in one as the fallback, as lesson-themes P7 already accepts; it
draws a themed text/Bible page from the styles stored in the document (lesson-themes P5); it draws a
poll or write page as today — its stored background with white text — and saving it from the old
build drops `style` (F1). The server keeps accepting documents without `style` or `lessonTheme`.

**Blast radius:** `LessonPayload` feeds every program read (iPhone program home, lesson editor,
calendar); the design catalogue feeds the phone's three Theme sheets and the web viewer's
cover/text/Bible pages; the document schema validates every activity write from the phone. The frozen
legacy member site reads the same API (F2).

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
| D17 | Where themes are defined | `data/design-catalogue.json` gains `lessonThemes` (100), `lessonTextThemes` (100, ids `lt-<theme>`), `lessonBibleThemes` (100, ids `lt-<theme>`) and 10 `coverDesigns`, all written by `packages/server/scripts/lesson-themes/generate.mjs` from `docs/features/lesson-theme-picker/lesson-themes-proof.html` and `lesson-theme-tags.json` — never by hand; a test regenerates and diffs. Lesson-only entries live under their own keys so released builds never list them. Why: one source for phone, web and server. Rejected: entries baked into the app (the web couldn't draw them); lesson-only entries mixed into `textThemes` (released builds would list 100 more themes). | (assumed at spec) 2026-12-17 |
| D18 | Drawing code | Generated text/Bible entries use only decorations and verse styles the catalogue already has (`rule side frame quote ring dots ruled corners cross tab arch panel split`; `lines margin superscript pill none`); the generator fails on anything else. Why: no new drawing code. Rejected: new layouts — drawing code on phone and web that released builds can't run. | (assumed at brainstorm) 2026-12-17 |
| D19 | Page marker | Every page created in a themed lesson stores `lessonTheme: <id>` in its document envelope (any kind). Why: a later "change theme" can find untouched pages. Rejected: no marker — a follow-on would have to guess. | (assumed at brainstorm) 2026-12-17 |
| D20 | Poll and write controls | Poll and write pages get no Theme button; their style comes only from the lesson theme. Their editors keep `style` and `lessonTheme` through every save. Why: lesson-themes left poll/write theming out. Rejected: a poll/write Theme sheet (not designed). | (assumed at brainstorm) 2026-12-17 |
| D21 | New covers in the cover sheet | The 10 line-art covers (cup, harvest, livingwater, lighthouse, shepherd, anchor, lamp, cairn, dove, covenant) are ordinary `coverDesigns` (family `lineArt`), listed in every cover Theme sheet after today's 24. Drawings, from the proof's own cover → art map (`lesson-themes-proof.html:928`): cup → chalice, harvest → wheat, livingwater → spring, lighthouse, shepherd → crook, anchor, lamp → oillamp, cairn, dove, covenant → rainbow — every one already in `data/line-art.json` (F3). Why: they are designs like *Vine*. Rejected: lesson-only covers — a leader couldn't pick them for one page, unlike every other cover. | (assumed at brainstorm) 2026-12-17 |
| D22 | Template pages | Pages copied from a program template into a new lesson keep their own look; only the cover is themed. Why: the server copies them verbatim and has no apply code. Rejected: theming them server-side — it would need a server copy of the phone's apply code. | (assumed at brainstorm) 2026-12-17 |
| D23 | Released builds | As §Apps · Backward compatibility; themed text/Bible pages also store their resolved styles, as lesson-themes P5. Why: an iPhone build can't be hot-fixed. Rejected: forcing an update — no minimum-version gate exists, and it would block leaders mid-week. | (assumed at brainstorm) 2026-12-17 |
| D24 | Poll/write style storage | Envelope key `style: { ink: hex, accent: hex, font: serif|classic|display|mono|sans }`, accepted on `poll` and `write` only (400 VALIDATION elsewhere); `background.color` carries the shade. Ink colours the prompt, description, options and field text; accent colours the selected option ring and the field caret; font sets the prompt, options and field text. Why: resolved values draw without a catalogue lookup. Rejected: a style id looked up in the catalogue. | (assumed at spec) 2026-12-17 |
| D25 | Search and filters | Search matches name, group, the "for" line, tags and the tag file's synonyms, case- and accent-insensitive, as the leader types. Group: single-select of Church year · Topics · Scripture · People · Moods & places; Look: single-select of Light · Dark · Photo · Bright; Tags: D12. Chips follow C-035 (resting label = the dimension name, active = the selection; Tags active reads "<first tag> +<n−1>", as Media home's multi-select chip does, `MediaHomeContainer.swift:349`). *None* is always shown. No match → "No themes match. Try another look or group, or clear the search." | (assumed at spec) 2026-12-17 |
| D26 | Order | Rows in the proof's order. | (assumed at spec) 2026-12-17 |
| D27 | Example pages | Each row's five examples are drawn live, small, by the same views that draw the pages, from the theme's catalogue entries with the proof's sample words; rows are built lazily as they scroll in. Why: one renderer, always in step. Rejected: shipping 500 images (stale on any catalogue change). | (assumed at spec) 2026-12-17 |
| D28 | Permissions and errors | Who may pick a theme = who may add a lesson (`resolveProgramAccess` → `canManageOrgContent`). An unknown `theme` → 400 VALIDATION "Unknown lesson theme"; failures surface through the existing Add lesson error path. | (assumed at spec) 2026-12-17 |
| D29 | d2m | Requested from d2m, never edited by hand: the new screen `new:lesson-theme-sheet` (frames 4953:13415, 4953:13634; flow 4940:12313); the lesson card's theme label; `PollActivityView` and `WriteActivityView` drawing `style`; `LineArtLibrary` gaining the drawings it lacks. Specs go as committed references. | (assumed at spec) 2026-12-17 |
| D30 | Fixtures | `fixtures/screens/lesson-theme-sheet.ts` (a program whose last lesson is in Evergreen); `study-program-home.ts` gains themed lessons so the label shows; `poll-activity.ts` and `write-activity.ts` gain a styled page. | (assumed at spec) 2026-12-17 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `POST /api/programs/:id/lessons` | server | iphone | session; `canManageOrgContent` | `{ title?: string\|null, theme?: string\|null }` — `theme` a `lessonThemes` id | the lesson payload (below), its cover built from the theme | 400 VALIDATION (unknown theme); 404 as today |
| Lesson payload (every program and lesson read) | server | iphone | as today | — | adds `theme: string \| null` | — |
| `GET /api/design-catalogue` | server | iphone, web | as today | — | adds `lessonThemes[]` — `{ id, name, group, look, for, tags{topic,season,use}, palette{base,ink,accent,font}, cover{design, stockId\|null, tone\|null}, text, bible, poll{ground}, write{ground}, youtube{ground} }`, `lessonTextThemes[]` and `lessonBibleThemes[]` (the existing text/Bible entry shapes), 10 more `coverDesigns` (family `lineArt`); new etag | 503 as today |
| Activity document (`packages/document`), on create and save | server | iphone, web | as today | envelope may carry `lessonTheme` (design id, any kind); `poll`/`write` may carry `style{ink, accent, font}` | stored and returned unchanged | 400 VALIDATION (`style` on another kind, bad hex or font) |
| `GET /api/media/stock` | server | iphone | as today | — | 9 stock ids (adds the 4 of D11) | — |

## Schema & API changes

| # | Change | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | `Lesson.theme` (String, nullable) | `theme` | D14 | planned |
| SC2 | EDIT | `POST /programs/:id/lessons` body | `theme` | D1, D15 | planned |
| SC3 | EDIT | `LessonPayload` | `theme` | D13, D5 | planned |
| SC4 | EDIT | `data/design-catalogue.json` + its service schema | `lessonThemes`, `lessonTextThemes`, `lessonBibleThemes`, `coverDesigns` | D17, D21 | planned |
| SC5 | EDIT | document envelope (`packages/document`) | `lessonTheme`, `style` | D19, D24 | planned |
| SC6 | EDIT | `stock-photos.ts` stock ids | 4 ids | D11 | planned |
| SC7 | EDIT | program export/import | lesson `theme` | D14 | planned |

**Data plan:** one additive, nullable column; existing lessons stay `null` (no backfill — D9).
Migration generated by `npm run schema:diff`; undone by dropping the column. No existing document is
rewritten; `style` and `lessonTheme` appear only on pages created after this ships.

## server

- **Schema** — `Lesson.theme` in `schema/schema.yaml`; migration by `schema:diff`.
- **Add lesson** — `routes/programs.ts:1272` zod gains `theme` (nullable, optional; a string must be a
  `lessonThemes` id). `createLesson` stores it and builds the cover through `newCoverDocument` with the
  theme (D15); the starter photo resolves through `stock-photos.ts`. Template starters unchanged (D22).
- **Payload** — `LessonPayload.theme`; `lessonPayloads` reads it from the row.
- **Catalogue** — `scripts/lesson-themes/generate.mjs` ports the proof's `grounds`, `shade`, `recolour`,
  `generated`, `withPhoto` and cover rules verbatim, reads the ROWS and the tags file, and writes the
  four lists into `data/design-catalogue.json`. `design-catalogue.service.ts` validates them; a test
  checks every reference resolves (cover ids, `lt-` ids, stock ids, art keys) and that regenerating
  gives the committed file.
- **Page format** — `packages/document/src/schema.ts`: `lessonTheme` on the envelope; `style` on poll
  and write only (D24).
- **Stock photos** — 4 ids added to `STOCK_BACKGROUND_KEYS` (F4).
- **Export/import** — `program-export.ts` writes and reads `theme`.

## iphone

- **Model** — `Lesson.theme: String?` (`StudyModels.swift:290`, `==` included); `DesignCatalogue`
  decodes the three new lists and looks a text/Bible id up in both its list and the lesson list.
- **Add lesson** — `ProgramActions.addLesson(programId:theme:)` posts `{theme}`; the sheet is presented
  from `StudyProgramHomeContainer.addLesson` through the overlay system (`/present-overlay`; the
  editor's Theme sheet uses the shell's hosted overlay) — never `.sheet`/`.fullScreenCover`.
- **Lesson theme sheet** — the d2m screen (D29) composed of C-174's header, `SearchFilterHeader`
  (C-131) and `FilterMenuOverlay` (C-036); the container owns search, filters, the mark and D5.
- **Themed creation** — one helper resolves the lesson's theme (`AppState.lessons`) and the
  catalogue entry, and builds each kind's document per D6 before `ActivityActions.create`.
- **Theme sheets** — `coverDesignSheetItems`, `textThemeSheetItems`, `bibleThemeSheetItems`
  (`ActivitiesEditorContainer.swift:358–374`) prepend the lesson's card (D7).
- **Poll/write** — `ActivityDocument` poll/write carry `style` and `lessonTheme`; `PollEditorContainer`
  and `WriteEditorContainer` keep both on save; the views draw `style` (d2m) in the editor, Preview and
  the player alike (house rule: every activity kind behaves the same outside Edit — this changes only
  colours and fonts, not placement, swipe or chrome).
- **Program home** — the lesson card's theme label (D13, d2m).
- **Line art** — `LineArtLibrary` (which bundles none of them today) gains chalice, wheat, spring, lighthouse, crook, anchor, oillamp,
  cairn, dove, rainbow (d2m).
- **Fixtures** — D30.

## web

- `render/catalogue.ts` `lookupTheme` searches `lessonTextThemes` / `lessonBibleThemes` after the
  kind's own list; `PreviewStore`'s catalogue type gains the lists.
- `render/PollPage.tsx` and `render/WritePage.tsx` draw `style` (D24); without it, as today.
- Covers in the 10 new designs draw through the existing `lineArt` family.

## Testing

**server** — `createLesson` with a theme stores it and builds the cover (design, photo, wash, marker);
with `null`/absent creates today's lesson; an unknown theme → 400; the payload carries `theme`;
export/import round-trips it; `parseActivityDocument` accepts `style` on poll/write and refuses it on
other kinds and on bad values, and accepts `lessonTheme` on any kind; the stock list returns the 9 ids, each resolving to a Background; the catalogue validates, every
reference resolves, and the generator reproduces the committed file; `schema:validate`.

**iphone** — XCTest: `Lesson` decodes `theme` and older payloads without it; the catalogue decodes the
new lists and finds an `lt-` id; the themed-creation helper builds each kind's document per D6 (and
today's for `null`); the sheet items put the lesson's card first and check it only while the page has
it; poll/write documents keep `style` and `lessonTheme` through the editors' save; the sheet's filter
and search logic (D25) and D5's opening mark.

**web** — vitest: `lookupTheme` finds `lt-` ids; PollPage/WritePage draw `style` and fall back without it.

**The cross-app walk** (one, after the build; reference images from `render-proof.cjs` into
`.builder/lesson-theme-picker/renders`):
1. Program home → **+**: the sheet opens with the last lesson's theme checked (*None* on an empty program); **Cancel** creates nothing.
2. Search "easter" and Group = Church year → *Easter Morning* and *Empty Tomb* (with *None*); Tags = easter + communion widens/narrows as D12; clear restores all 100.
3. Swipe a row: cover, text, Bible, poll, write, matching that theme's five proof renders.
4. Mark *Evergreen*, **Select**: lesson created; its card shows the Evergreen label; its cover is the Evergreen design.
5. Add text, Bible (from search and from the reader), poll, write, YouTube and video pages: each in Evergreen's look per D6, compared with the proof renders; video unchanged.
6. Text page → Theme: first card *Evergreen*, checked; pick *Paper*; reopen → *Evergreen* first, unchecked; pick it → restored.
7. Edit the poll's options and the write prompt, save, reopen: style kept.
8. Open the lesson in the web viewer: the same pages, poll/write in style.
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
| F1 | Released iPhone builds draw poll/write pages as their stored background with white text, unreadable on a light theme's pale shade, and saving one there drops `style`. | Accepted for released builds (leaders update); the audit confirms nothing else is affected. |
| F2 | The frozen legacy member site (`app.makeready.org`) reads the same API; if it still shows lessons it draws poll/write as above. | The audit checks what it renders; any fix lands only in what this spec owns. |
| F3 | Six of the new covers use a drawing under another name (cup → chalice, harvest → wheat, livingwater → spring, shepherd → crook, lamp → oillamp, covenant → rainbow); the generator must read the proof's map, not the cover id. | Generator test: every cover's art key exists in `data/line-art.json`. |
| F4 | The proof's photos m1–m9 are embedded images; the 4 new stock ids must be matched to the owner's Backgrounds. | build-time risk — the server catalogue task matches each by its image and records the mapping. |
| F5 | 100 rows × 5 live pages in one sheet. | D27 lazy rows; d2m capture plus the owner's walk on the phone. |
| F6 | ~310 generated entries need a visual check. | Walk step 3 and 5 against the 500 proof renders; owner's spot-check of ten. |
