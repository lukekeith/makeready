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
| server | ✅ | cover schema (18 design ids, Elements switches, date format, wider title size), old ids normalised on write, a one-time migration, the stock-photo set and its copy-on-use endpoint | §server |
| client | ⬜ | the web editors don't edit lesson covers this way and render no cover designs; the member viewer is a separate program (member-experience) that codes against §Contract | — |
| iphone | ✅ | 18 designs in CoverPage, the theme sheet (new), Elements pop-up, tool bar, apply/reset, date resolution | §iphone |

**Sequencing:** server phase (schema + endpoint; contract FREEZES) → iphone phases (d2m handover
requests first: CoverPage designs, ThemeSheet, Elements pop-up, tool bar; then container wiring) →
the walk → **after the iPhone release ships**, the migration run (D9) — its script lands in the
server phase but is run by the owner.

**Backward compatibility:** a released iPhone build decodes only middle/top/center/bottom: a cover
saved with a new id shows the fallback page there until the leader updates (accepted, PROGRAM P7).
Old builds still send `eyebrow.text` and top/bottom: the server accepts and normalises them (D10), so
an old build cannot write an id the new build can't read. New fields are additive.

**Blast radius:** `documentMediaRefs` (media usage) reads `background.image.mediaId` — unchanged.
Lesson copy/sync copies documents whole — unchanged. The member viewer (not built) reads §Contract.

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
| D1 | The designs | Exactly 18, ids and every value (fonts, weights, sizes in design units on a 393-wide page, colours, shapes, positions, wash, starter background) as drawn in `docs/features/lesson-themes/design-proof.html` §Covers: full photo — `middle`, `center`, `poster`, `viewfinder`, `whisper`; photo with a shape — `band`, `split`, `arch`, `polaroid`, `porthole`; colourised — `tint`, `horizon`, `halo`, `evergreen`; solid — `frame`, `numeral`, `stack`, `notebook`. `middle` and `center` keep today's layout. Rejected: fewer designs (owner asked for a dozen, then more) | Luke 2026-12-12 |
| D2 | Design id on the wire | `content.theme` carries the design id (key unchanged for compatibility). Rejected: a new `design` key — two keys meaning one thing | (assumed at spec) 2026-12-12 |
| D3 | The picker | A new d2m **ThemeSheet** component: a tall sheet (from ~70pt below the top, rounded top corners, grab bar), header "Designs" with Done, a 3-column grid of live previews (each a scaled CoverPage of this lesson with its title, subtitle, date line and the current background — a photo design shows the cover's own image, or the design's starter when the cover has none), scrolling vertically; tapping a card applies it at once and marks it selected; Done closes. Replaces C-172 CoverThemePicker, which is removed. Opened by the bar's **Design** tool (renamed from Theme). Reusable by text-themes/bible-themes with other cards. Rejected: the 95pt strip — too small to judge a design | Luke 2026-12-12 |
| D4 | Applying a design | Sets `theme`; clears every title/subtitle/eyebrow font, colour and size override; sets `eyebrow.visible` and `subtitle.visible` true; keeps the eyebrow format. Background: a **photo** design keeps the cover's `background.image` if one is set, else sets the design's starter photo (D11); in both cases sets `background.wash` to the design's wash. A **solid** design clears `background.image` and `gradient` and sets `background.color` to the design's colour. Rejected: keeping the leader's overrides — the cover would stop matching its preview | Luke 2026-12-12 |
| D5 | Colourised designs | A photo with `background.wash` = the design's colour at its opacity (tint .80, horizon .80, halo .82, evergreen .80). No new background field. Rejected: a new duotone field — the wash already draws it | (assumed at spec) 2026-12-12 |
| D6 | What a leader may change | Title and subtitle: font family (the 5 keys), size, colour, starting on the design's. Background tool unchanged (gradient, colour, image + wash). Nothing else: no moving, no shape colours, no day-line style. **Reset** restores the design's fonts, sizes, colours and both switches (keeps background and format). Bar order: Design · Background · Font · Colour · Elements · Reset. Rejected: removing Reset (owner kept it) | Luke 2026-12-12 |
| D7 | Elements pop-up | Tapping **Elements** opens a pop-up above the bar with two switch rows: **Date line** and **Subtitle**. Off hides that text on the cover (and in previews); its stored text is kept. The day line is never typed: `eyebrow.text` is no longer edited or shown | Luke 2026-12-12 |
| D8 | Date line format | Under the Date line switch, a single-choice list of five rows, each showing its live value: `day` "Day 3" · `monthDay` "Jun 5" · `weekday` "Sunday" · `year` "2026" · `monthYear` "Mar 2026" (US English, `Locale(en_US)`). The date is the lesson's scheduled date where the rendering surface has one (an enrolled group's scheduled lesson), else today. `day` is the lesson's 1-based position, as today. The text then takes the design's case (caps where the design sets caps). Default for new and migrated covers: `day` | Luke 2026-12-12 (default assumed at brainstorm) |
| D9 | Migration | A one-time server script, run by the owner **after** the iPhone release is live: `top`→`numeral`, `bottom`→`band`; every cover's `eyebrow.text` removed; `eyebrow.visible`, `subtitle.visible` = true where absent; `eyebrow.format` = `day` where absent. Idempotent; prints counts; `--dry-run` first. Rejected: migrating at deploy — released builds would show fallbacks before an update exists | Luke 2026-12-12 |
| D10 | Old writers | The server accepts `top`/`bottom` on save and stores `numeral`/`band`; accepts `eyebrow.text` and drops it. Rejected: rejecting old writes — an old build would fail to save covers | (assumed at spec) 2026-12-12 |
| D11 | Starter photos | Five licensed photos (mountain ridge, alpine river, night lake ×2, milky way — Unsplash or Pexels licence, picked to match the owner's references) stored once in R2 under `stock/`. A design names its starter by stock id. Applying a design that needs a starter calls `POST /api/media/stock/:stockId/use`, which returns the org's Media row for that stock photo, creating it once per org (pointing at the shared R2 object, tagged `stock`); the cover stores that `mediaId`. Rejected: a new `background.image.stockId` — every consumer would need a second image path; seeding every org's library up front — clutters libraries and misses new orgs | Luke 2026-12-12 (mechanism assumed at spec) |
| D12 | Title size bound | `title.size` widens to 20–72 (stack draws 64); subtitle stays 12–28 | (assumed at spec) 2026-12-12 |
| D13 | Font keys only | Designs use only the five existing font keys (display Poppins, sans Inter, serif Source Serif 4, mono Courier Prime, classic Playfair Display), with weights and italics the design fixes | (assumed at spec) 2026-12-12 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| Cover content `document.content` (kind `cover`) | server | iphone, member viewer (member-experience) | leader save via existing activity endpoints | `{type:'cover', theme: <18 ids>, eyebrow:{visible?:bool=true, format?:'day'\|'monthDay'\|'weekday'\|'year'\|'monthYear'='day', font?, color?}, title:{font?, color?, size?:20–72}, subtitle:{text≤160, visible?:bool=true, font?, color?, size?:12–28}}`; `top`/`bottom` and `eyebrow.text` accepted and normalised (D10) | stored as normalised | 400 `content.theme` unknown id |
| `POST /api/media/stock/:stockId/use` | server | iphone | leader of the org (existing media permission) | path `stockId` ∈ the stock list | `{success, media: Media}` — the org's Media row (created once) | 404 unknown stockId · 403 no media permission |
| `GET /api/media/stock` | server | iphone | signed in | — | `{success, stock: [{id, url, thumbnailUrl, width, height}]}` | — |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | EDIT | activity document cover `content.theme` | enum → 18 design ids (+ top/bottom accepted, normalised) | D1, D2, D10 | ⬜ |
| SC2 | ADD | cover `content.eyebrow.visible`, `.format` | additive, defaults true/`day` | D7, D8 | ⬜ |
| SC3 | ADD | cover `content.subtitle.visible` | additive, default true | D7 | ⬜ |
| SC4 | EDIT | cover `content.title.size` | 24–56 → 20–72 | D12 | ⬜ |
| SC5 | REMOVE | cover `content.eyebrow.text` (written) | accepted and dropped on save | D7, D10 | ⬜ |
| SC6 | ADD | `Media.stockId` (nullable string, unique per org) | not on the wire | D11: find the org's copy | ⬜ |
| SC7 | ADD | `POST /api/media/stock/:stockId/use`, `GET /api/media/stock` | new endpoints | D11 | ⬜ |

**Data plan:** SC6 is a nullable column (Prisma migration, no backfill). SC1/SC2/SC3/SC5 change
JSON in `content_activities.document` (and lesson-template documents) only through the D9 script,
run by the owner after the iPhone release; until then readers apply defaults (visible = true, format
= `day`). `activity_document_backups` are left as written; a restored backup passes through
`normaliseCover()` on its next save.

## server

- `activity-document.ts` cover schema per §Contract; a `normaliseCover()` applied on parse for save
  (top→numeral, bottom→band, drop `eyebrow.text`, fill defaults).
- Stock: a `stock-photos.ts` list `{id, r2Key, width, height}` for the five photos; the two endpoints
  in the media routes; `use` creates `Media{organizationId, stockId, url → shared R2 object, tags:
  ['stock'], title}` once per org (unique `(organizationId, stockId)`), returns it.
- `scripts/migrate-cover-designs.ts` per D9 (`--dry-run`), run against an environment by the owner.
- Uploading the five licensed photos to R2 (staging, production) is an owner step named in the walk.

## iphone

- **CoverTheme** (MakeReadyUI) grows to the 18 ids; `CoverContent` decodes the new fields with
  defaults, and treats `top`/`bottom` as `numeral`/`band`.
- **d2m handover requests** (never edited in place; references: the committed design proof):
  1. `CoverPage` — draws each of the 18 designs (layout, shapes, default styles) from the id; hides
     the date line / subtitle when off; takes a resolved date-line string.
  2. **ThemeSheet** (new component) — D3; generic over its cards so text/Bible themes reuse it.
  3. `CoverEditorScreen` — bar per D6 (Theme → Design, + Elements), the Elements pop-up per D7–D8.
  4. Remove C-172 `CoverThemePicker`.
- **Container** (`ActivitiesEditorContainer`): apply (D4) including the stock `use` call (via a new
  `MediaActions.useStockPhoto(id:)`), Reset, switches, format, date resolution (today; a scheduled
  lesson's date where the hosting view knows it); errors through `recordError` (surface on apply
  failure with Retry).

## Testing

**server (vitest):** schema accepts the 18 ids and rejects others; top/bottom normalised;
`eyebrow.text` dropped; size bounds; stock `use` creates once per org and returns the same row
twice; 404/403; migration script dry-run counts and idempotence on a fixture set.

**iphone (XCTest):** CoverContent decodes new fields and defaults, top/bottom → numeral/band; apply
(D4) for a photo design with and without an image, and a solid design; Reset; switches; date-line
formatting for each format with a fixed date and `en_US`; scheduled date beats today.

**The cross-app E2E walk** — iPhone Debug on Local, Fixtures, the "Cover Samples" lesson:
1. Cover → Design → the sheet shows 18 live previews with the lesson's title; scrolls vertically.
2. Tap Band on a cover with no image → navy band, starter alpine photo set; tap Frame → pine solid, no photo.
3. Pick an image in Background on Middle → Design → Tint → same image, violet wash.
4. Font/Colour change the title; Reset restores the design's.
5. Elements → Date line off/on; choose Jun 5 / Sunday / 2026 / Mar 2026 → today's date in the design's case; Subtitle off hides it.
6. A cover saved as `top` on the server opens as Numeral.

**Human verification:** the owner walks 1–6 on their phone and compares each design with the proof.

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
| F3 | The five licensed photos must be chosen and uploaded per environment | owner step before the walk on Local/staging; the walk names it |
