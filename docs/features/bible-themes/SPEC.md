# bible-themes — spec
> md · no ticket · child 3 of `lesson-themes` (docs/features/lesson-themes/PROGRAM.md) · after `text-themes`

## Idea

**Why.** A Bible page today is the passage in an 18pt serif with its reference underneath, on white.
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

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | `theme.id` accepts the Bible list on kind `bible`; scripture `verseNumbers` gains `lines` and `pill` | §server |
| client | ⬜ | no web Bible editor themes; the member viewer reads §Contract | — |
| iphone | ✅ | 25 Bible themes, verse-number styles, reference placements, verse tiers incl. the scrolling passage tier | §iphone |

**Sequencing:** server (contract FREEZES) → iphone (d2m: flow renderer themes; container) → walk.

**Backward compatibility:** the wire's `verseNumbers` enum does not grow (D6), so a released build
always reads a mode it knows; `theme` is additive and passes through.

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

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| Activity document envelope `theme` (kind `bible`) | server | iphone, member viewer (member-experience) | existing activity save | `theme?: {id}`, `id` well-formed (text-themes D10) — the app owns the catalogue | stored as sent | 400 malformed id |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | — | none of its own: text-themes SC1 accepts any well-formed `theme.id` on `bible` | — | D7 | ⬜ |

**Data plan:** additive; existing Bible pages stay unthemed.

## server

- No server change: text-themes' open `theme` (any well-formed id) already covers `bible` (D7).

## iphone

- **d2m handover:** the flow renderer draws Bible themes (verse styles D2, reference placements D4,
  decorations, zone, tiers D3); the Bible edit bar gets the Theme button; ThemeSheet Bible cards.
- **Container:** verse-count tiers on text-themes' engine; apply / Blank slate / write-through.

## Testing

**server (vitest):** none new — text-themes covers `bible` `theme` validation.

**iphone (XCTest):** tier boundaries at 1/2, 5/6, 8/9 verses; passage tier size = long − 1, min 14;
each verse style's resolved output; reference placement; D6 mapping.

**The cross-app E2E walk** — iPhone on Local, Fixtures:
1. A Bible page with Psalm 23:1 → Theme → Psalter: a large quotation, no number.
2. Change the passage to Psalm 23:1–3 → mid size, numbers in the margin.
3. Change to Matthew 5:3–16 (14 verses) → reading size, top-anchored, the page scrolls.
4. Highlighter → numbers in yellow pills, reference badge; Blank slate restores today's look.
5. Preview swipe in/out draws the themed neighbour.

**Human verification:** the owner walks 1–5 against the proof's 1 / 3 / 8 / 14-verse samples.

## Out of scope

- Text pages and covers (children 2, 1).
- Splitting a long passage across several pages.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | 40-verse passages at reading size make a long scroll | accepted: scroll is allowed when content overflows (house rule 4) |
