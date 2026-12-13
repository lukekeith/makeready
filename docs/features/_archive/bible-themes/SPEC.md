# bible-themes — spec
> ✅ SHIPPED 2026-12-13 — merged into main · no ticket · 🤖 agent signed off (walk round 2), not human-tested · quick-checked
> md · no ticket · child 3 of `lesson-themes` (docs/features/lesson-themes/PROGRAM.md) · after `text-themes`

## Idea

**Why.** A Bible page today is its reference over the passage in the classic face, black on white, sized by
how many verses were picked (26/22/18pt)[^2].
The owner wants Bible pages themed like covers and text pages, with themes that understand verses.

**What success looks like.** On a Bible page in Edit, the leader taps **Theme** and picks Blank slate
or one of 24 Bible themes from the same sheet, each drawn live with this page's passage. The passage
and its reference restyle: verse numbers in the theme's style, the reference where the theme puts
it, and a size chosen for how many verses there are. A single verse becomes a large quotation. A
long passage drops to reading size from the top, and past what fits, the page scrolls.

**In your words.**
- "add themes to the … bible verse activity … the user may have already added … verses before they apply the theme … themes … that account for the amount of text and verses" → D1, D3
- "We should also include one that has 8+ verses for Bible just in case a larger passage is selected" (2026-12-12) → D3

**The concept.** The same envelope `theme {id}` text-themes adds, with Bible theme ids. A Bible
theme adds two things to a text theme's recipe: how verse numbers draw, and where the reference sits.
The tier comes from the verse count.

**How it fits today.** A Bible page is a `flow` document: `blocks[]` (scripture blocks carrying a
reference, start number and `verseNumbers: gutter|hidden|inline`, body and citation text blocks,
spacers), `passages[]`, `padding`, `verticalAlignment`[^1]. Production (read 2026-12-12): 227 Bible
pages, median 3 verses / 353 characters, 90% ≤10 verses, max 40.

**Approaches considered.** Chosen: reuse text-themes' engine with verse-count tiers and two Bible
fields. Rejected: a separate Bible engine — two engines for one idea.

[^1]: server/src/services/activity-document.ts:200-225
[^2]: iphone/MakeReady/UI2/Containers/Bible/BibleScripture.swift:22-28, 77-111 (bible-activity-defaults D13)

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ⬜ | no change: text-themes SC1 validates `theme` on `bible` by form only (D7), and D6 keeps `verseNumbers`' enum as it is | — |
| client | ⬜ | no web Bible editor themes; the member viewer reads §Contract | — |
| iphone | ✅ | 25 Bible themes, verse-number styles, reference placements, verse tiers incl. the scrolling passage tier | §iphone |

**Sequencing:** cover-designs and text-themes land on this branch first (ThemeSheet, the tier engine, the
server's `theme` validation — F2) → iphone (d2m: flow renderer themes; container) → walk.

**Backward compatibility:** the wire's `verseNumbers` enum does not grow (D6), so a released build
always reads a mode it knows; `theme` is additive and passes through — a released build keeps the raw
document, so re-saving a themed page keeps `theme` (ActivityDocument.swift:437-440). It draws the saved
styles and block order (D9) without decorations, italics (D12), quotation marks or pills.

**Blast radius:** rail thumbnails of Bible pages (renderVersion bump); Bible flow conversion script
untouched.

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
| D1 | The themes | Exactly the 25 in `docs/features/lesson-themes/design-proof.html` §Bible themes (`bibleThemes`), every value as drawn — ids `blank`, `parchment`, `psalter`, `redletter`, `chapel`, `lamp`, `stone`, `indigo`, `monostudy`, `highlighter`, `blueprint`, `editorial`, `ember`, `sky`, `scroll`, `nightpsalm`, `stillwaters`, `hillside`, `summitpanel`, `tintviolet`, `tintteal`, `tintwine`, `tintforest`, `morning`, `minimal`. Rejected: reusing text themes — they don't style verses or references | Luke 2026-12-12 |
| D2 | Verse-number styles | Per theme, one of: `super` (raised small number inline, run-in paragraph) · `lines` (one verse per line, number in the accent colour) · `margin` (numbers hanging in the left margin) · `pill` (number in an accent-filled pill) · `none` (no numbers). Blank slate keeps today's `inline` | Luke 2026-12-12 |
| D3 | Tiers | From the passage's verse count: 1 → **short** (numbers dropped, quotation marks added, display size, centred) · 2–5 → **medium** · 6–8 → **long** (reading size, top-anchored) · 9 and more → **passage**: the long tier one point smaller (minimum 14), top-anchored, and the page scrolls when it overflows (house rule 4). Production max is 40 verses | Luke 2026-12-12 (passage tier: owner 2026-12-12) |
| D4 | Reference placement | Per theme: `top` (above, small caps, accent) · `bottom` (below) · `badge` (an accent pill above) · `band` (inside a coloured band across the top). The reference text is the citation block's | Luke 2026-12-12 |
| D5 | Applying, Blank slate, controls, decorations, saved styles | As text-themes D5–D9, applied to flow blocks: block font/weight/size/colour/alignment reset to the theme's; `padding` and `verticalAlignment` from the theme and tier; spacers kept; Blank slate restores serif 18 `#111111`, citation sans 14 bold, white, padding 32, top | Luke 2026-12-12 (P2–P5) |
| D6 | Old builds and new verse styles | The scripture block stores the theme's style in `verseNumbers` only when it is an old mode (`super`→`inline`, `margin`→`gutter`, `none`→`hidden`); `lines` and `pill` store `inline` there and the theme supplies the real style. So the wire enum does not grow | (assumed at spec) 2026-12-12 |
| D7 | An open theme catalogue | As text-themes D10: no server list; the app's Bible catalogue is the list; adding a theme is app-only; a build that doesn't know an id draws the page from its saved styles without decorations, keeps the id, and selects no card | Luke 2026-12-12 |
| D8 | Counting verses on a page with several passages | The tier's verse count is the sum, over every scripture block, of its paired passage's `verseEnd − verseStart + 1` (a block with no paired passage counts 1). Re-counted whenever a passage is added, changed or removed. Rejected: counting only the first passage — a page of two 4-verse passages would sit at medium size and overflow | auto (recommended) 2026-12-12 |
| D9 | Where the reference goes, in the stored document | A reference is a `role: citation` text block paired with the scripture block directly after it (or before it, once moved). Applying a theme writes its placement into `blocks[]` order: `bottom` moves each citation to directly after its scripture block; `top`, `badge` and `band` move it directly before; Blank slate (cite `bottom` in the proof) moves it after. `band` draws only for the first pair — later pairs draw as `top`. A page with no citation block draws no reference and none is added. Rejected: renderer-only placement — a released build would show the reference on the wrong side | auto (recommended) 2026-12-12 |
| D10 | Edit tools on a themed Bible page | Kept: font family, size and colour (P2, stored as block overrides; a size override stops the tier resizing that block), alignment, highlight, adding a passage. Hidden while a theme is set: verse numbers, line height, padding, vertical alignment (the theme and tier own them). Blank slate brings every tool back. Rejected: keeping the verse-number tool — it would fight the theme's style D2 | auto (recommended) 2026-12-12 |
| D11 | The short tier's quotation and numbers | The quotation marks are drawn by the renderer around the scripture text and never written into the stored text; the short tier stores `verseNumbers: hidden`. Rejected: writing the marks into `text` — they would survive a theme change and duplicate on re-apply | auto (recommended) 2026-12-12 |
| D12 | Italic themes (the proof's `italic: true`, e.g. Chapel) | Drawn italic by the renderer from the theme id; not written as `italic` marks into the stored blocks, so a released build shows the text upright. Rejected: whole-range italic marks — they would stay behind when the theme changes and mix with the leader's own marks | auto (recommended) 2026-12-12 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| Activity document envelope `theme` (kind `bible`) | server (built by text-themes SC1) | iphone, member viewer (member-experience) | existing activity save | `theme?: {id}`, `id` matches `^[a-z][a-z0-9-]{1,39}$` (text-themes D10) — the app owns the catalogue | stored as sent | 400 `theme.id` malformed |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | — | none of its own: text-themes SC1 accepts any well-formed `theme.id` on `bible` | — | D7 | ⬜ |

**Data plan:** additive; existing Bible pages stay unthemed. No migration (established 2026-12-12).

## iphone

- **d2m handover:** the flow renderer draws Bible themes (verse styles D2, reference placements D4,
  decorations, zone, tiers D3); the Bible edit bar gets the Theme button; ThemeSheet Bible cards.
- **Container:** verse-count tiers on text-themes' engine (D8); apply / Blank slate / write-through,
  including the citation order (D9) and the D6 `verseNumbers` mapping; the edit bar's tools per D10;
  rail thumbnail renderVersion bump (ActivityThumbnail).
- **Outside Edit** (house rule: every activity behaves the same): a theme changes only styling — Preview
  swipe draws themed neighbours (walk 5), the page fills the screen, a 1–8-verse page never scrolls, and
  only the passage tier scrolls, and only when it overflows.

## Testing

**server:** ⬜ — text-themes' tests cover `theme` on `bible`.

**iphone (XCTest):** tier boundaries at 1/2, 5/6, 8/9 verses; passage tier size = long − 1, min 14;
each verse style's resolved output; reference placement and the stored citation order (D9); D6 mapping;
verse count across two passages (D8); short-tier text stored without quotation marks (D11).

**The cross-app E2E walk** — iPhone on Local, Fixtures:
1. A Bible page with Psalm 23:1 → Theme → Psalter: a large quotation, no number.
2. Change the passage to Psalm 23:1–3 → mid size, numbers in the margin.
3. Change to Matthew 5:3–16 (14 verses) → reading size, top-anchored, the page scrolls.
4. Highlighter → numbers in yellow pills, reference badge; Blank slate → serif 18 `#111111` on white, the
   reference below (D5 — the proof's Blank slate, not today's new-page look, F5).
5. Preview swipe in/out draws the themed neighbour.

**Human verification:** the owner walks 1–5 against the proof's 1 / 3 / 8 / 14-verse samples.

## Out of scope

- Text pages and covers (children 2, 1).
- Splitting a long passage across several pages.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | 40-verse passages at reading size make a long scroll | accepted: scroll is allowed when content overflows (house rule 4) |
| F2 | build-time risk: this feature builds on code no branch has merged yet — cover-designs' ThemeSheet and starter photos, text-themes' tier engine, renderer theme hooks and server `theme` validation (text-themes D10 is on `builder/text-themes` 5fa29732; `main` still has the closed-list version). The fleet orders them (group `g-cover-designs`) | Phase 1 Task 1 first confirms ThemeSheet and the text-themes engine exist on this branch; missing → the build waits for them, never re-implements them |
| F3 | contract: the server side is text-themes SC1. The envelope is `.passthrough()` (activity-document.ts:336-379), so `theme` on a `bible` document is already kept today, and nothing in bible-themes needs a server change — §Apps server corrected ✅ → ⬜ | resolved in §Apps; `contract: none` here (no producer change) |
| F4 | client ⬜ re-derived: nothing under `client/` reads flow Bible pages (`verseNumbers` has no client hit); the member viewer (member-experience) codes against §Contract | holds |
| F5 | Blank slate (D5, the proof's `blankBible`: serif 18 `#111111`, citation sans 14 bold below) differs from today's new-page look (classic, `#000000`, 26/22/18 by verse count, reference above — bible-activity-defaults D13). The §Idea and walk step 4 said "today's look"; corrected to D5's values, which the owner ruled from the proof (P1) | stale wording fixed; D5 stands |
| F6 | build-time risk: theme `pad` values must fall in the document's `padding` bound 16–64 (activity-document.ts:217) — the proof's are in range (e.g. 44) | the recipe task clamps to 16–64 and tests it |
| F7 | build-time risk: rail thumbnails draw Bible pages from saved styles; decorations need the theme id | the container task bumps ActivityThumbnail's renderVersion |
| L1 | lesson for §Standing traps: a style value the iPhone writes into an activity document must pass the server's validator (`server/src/services/activity-document.ts` — e.g. text `weight` is 400/500/700 only, a `background.image` needs `focal`); snap or fill it before saving, as `TextThemeEngine.snapWeight` does, or the save fails with "Couldn't save activity" | proposed |

## Fixes

- [x] iphone: applying Violet (or Indigo) to a Bible page — expected the theme saves and is still there on reopen, saw "Couldn't save activity" (`content.blocks.1.weight: Invalid input`); BibleThemeCatalog sets weight 600 and BibleTheming.swift:83 passes it through, but the server accepts only 400/500/700 (server/src/services/activity-document.ts:36) — round it to an allowed weight as TextThemeDocument.swift:99 does (agent walk round 1) — fixed: BibleTheming snaps the scripture weight with TextThemeEngine.snapWeight (600→700); test testEveryThemeStoresAWeightTheServerAccepts
