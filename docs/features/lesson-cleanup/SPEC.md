# lesson-cleanup — spec
> lg · no ticket

## Idea

**Why.** None of the 68 production lessons has a lesson theme. Lesson themes only arrive through
**+ Add lesson** (lesson-theme-picker D9), and most pages were imported from 1.0 on plain white. The
owner opened the new desktop preview links and saw lessons that don't look designed. Ten pages are
truly empty: 1.0 placeholders titled "VIDEO" and "Read". The blank write pages were a rendering bug,
already fixed separately (web `d2558b61`, phone `56877b59`).

**What success looks like.**
- A leader opens any lesson's menu on the program home and taps **Lesson theme**. The same theme sheet
  opens, marked on the lesson's theme. They pick one and tap **Select**, then choose **Restyle this
  lesson** or **Restyle all N lessons in <Program>**.
- Every cover, text, Bible, poll, write and YouTube page of those lessons takes the theme's look, as if
  it had been added to a themed lesson. Video pages stay as they are.
- The owner runs it on the five real programs (Daily Inspiration, Foundations, John 1:1-18, Struggle
  Well, Who is God?), deletes the ten empty pages, and publishes when happy. Every preview link then
  shows themed lessons with no blank page.

**In your words.**
- "clean up all these lessons so all lessons have a theme and there are no empty activities" → D1, D2, D7, D9
- "I see a lot of blank white pages in the links you shared." → D3, D10

**The concept.** The phone does the restyling, because only the phone has the text and Bible theme
engines (lesson-theme-picker D16, D22). For each lesson it:
1. opens the lesson's draft (as the editor does);
2. runs every page except the cover and video through the same `LessonThemeCreation.themed` that styles
   a new page;
3. sends the lesson's theme and all the restyled documents to one new endpoint.

The endpoint, in one transaction on the draft:
- sets `Lesson.theme`;
- rebuilds the cover in the theme, keeping its words;
- replaces each page's document;
- keeps a backup of every document it replaced.

```mermaid
flowchart LR
  M[Lesson menu · Lesson theme] --> S[Lesson theme sheet] --> C{Restyle this lesson / all N}
  C --> D[GET draft per lesson]
  D --> T[LessonThemeCreation.themed per page]
  T --> P[POST /api/lessons/:id/theme]
  P --> X[(Lesson.theme · cover rebuilt · documents replaced · backups kept)]
```

**How it fits today.**
- **Where `Lesson.theme` is written.** Only Add lesson and program import write it[^1]. The server
  builds the themed cover with `coverDocumentForLessonTheme`[^1].
- **How a new page gets its look.** The phone applies the theme's piece for its kind[^2]:
  - text through `TextThemeDocument.apply`, which rewrites every object's font, size, colour,
    alignment and position;
  - Bible through `BibleTheming.apply`;
  - poll and write through a ground and a `style`;
  - YouTube through a ground.
- **How edits work.** Edits go to the lesson's DRAFT, created from the latest published version
  (`getOrCreateDraft`). Publishing is the owner's action, and it sends sync pushes to group leaders[^3].
- **The answered-page lock.** `replaceActivity` refuses a poll or write page members have answered,
  even for a style-only change[^3].
- **The lesson menu.** It is the container's `ActionMenuOverlay`: Preview lesson · Copy desktop link
  · Add activity · Edit lesson · Delete lesson[^4].
- **The empty pages.** The 10 empty pages came from the 1.0 importer, from a VIDEO with no library
  video or a READ with no content[^5].
- **Before-images.** `ActivityDocumentBackup` holds before-images keyed by
  `(sourceTable, sourceId, reason)`[^3].

**Approaches considered.**
- **Chosen: the phone restyles with its own engines, and one server endpoint applies the result
  atomically** (D4). Text and Bible pages take the theme with no third copy of the theme maths.
- Rejected: a server script, partial. Text and Bible pages would keep their look, leaving lessons
  half-themed.
- Rejected: porting the engines to the server. The picker's D16 and D22 rejected a third copy.
- Rejected: per-page `PUT` calls. They aren't atomic, and they trip the answered-page lock.

[^1]: packages/server/src/services/program-lessons.service.ts:225,297-316 · lesson-cover-document.ts:87-101 · program-export.ts:297
[^2]: packages/iphone/MakeReady/UI2/Containers/Programs/LessonThemeCreation.swift:38-123 · TextThemeDocument.swift:13 · BibleTheming.swift:21
[^3]: packages/server/src/services/lesson-version.service.ts:74-86,135-201,345-382 · program-publish.service.ts:125-262 · prisma/schema.prisma:1155-1166
[^4]: packages/iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeContainer.swift:618-630
[^5]: packages/server/scripts/content-convert.ts:430-441,468-476 · production read 2026-12-18

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | `POST /api/lessons/:lessonId/theme`: it sets the theme, rebuilds the cover, replaces the restyled documents on the draft in one transaction, and backs them up. Answered poll and write pages accept style-only changes there | §server |
| iphone | ✅ | A **Lesson theme** row in the lesson menu; the theme sheet opened to restyle; the confirm menu; `ProgramActions.applyLessonTheme` (one lesson, or every lesson of the program in order) | §iphone |
| web | ⬜ | No change. The viewer already draws themed pages (lesson-theme-picker), and the unthemed-ink fix shipped separately (`d2558b61`) | — |

**Sequencing:**
1. The contract is settled.
2. server phase: the endpoint. The contract freezes here.
3. iphone phase.
4. The E2E walk.
5. The owner's production run (D9), from a phone build pointed at Production.

**Backward compatibility:**
- Released phones never call the new endpoint.
- Restyled pages are the same documents a themed new page carries.
  - 2.4.1 draws them as it draws pages in a lesson created with a theme.
  - 2.4.0 draws text and Bible pages from the resolved values stored in each object, and poll and
    write pages on its dark ground, as the picker's F1 states.
- Nothing reaches groups until the owner publishes.

**Blast radius:**
- Every page document in the restyled lessons' drafts, and those lessons' covers and `Lesson.theme`.
- After publish: what scheduled groups read, and the leaders' sync push.
- Member answers are untouched: only `content`-identical changes pass on answered pages (D5).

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
| D1 | Every lesson gets a theme | Every lesson of the five real programs is restyled with a lesson theme by the owner's run (D9). The two test programs are excluded (D8). Rejected: leaving existing lessons unthemed (picker D9, now reversed) | brief pasted 2026-12-18 |
| D2 | No empty pages | The 10 empty text pages, listed in D9 step 1, are deleted from their lessons' drafts. Rejected: keeping them as placeholders (they render blank) | brief pasted 2026-12-18 |
| D3 | The blank write pages | Fixed in code, outside this spec: an unthemed poll or write page picks dark or light text from its ground (web `d2558b61`; phone `56877b59` for write pages; phone poll rows not covered, since the only white-ground poll is in a test program). Rejected: relying on this restyle to fix them (blank until it runs, and it recurs) | Luke 2026-12-18 |
| D4 | How existing lessons get themed | The phone restyles each page with `LessonThemeCreation.themed(document, kind:, theme:, stock:, in:)`, exactly as for a new page, and sends the lesson's documents to `POST /api/lessons/:lessonId/theme` (C1). The server rebuilds the cover. This reverses lesson-theme-picker D9 ("no endpoint or screen changes a lesson's theme"). Rejected: a partial server script (text and Bible pages unthemed); porting the engines to the server (a third copy, D16/D22) | Luke 2026-12-18 |
| D5 | Answered poll and write pages | Inside C1 only, a poll or write page members have answered may be replaced when its new `content` is deep-equal to its current `content`; only `background`, `style` and `lessonTheme` may differ. Any other difference refuses the whole request with today's 409 `POLL_LOCKED` / `WRITE_LOCKED`, and nothing is written. `replaceActivity` is unchanged. Rejected: lifting the lock everywhere (members' answers could be orphaned by a content edit) | Luke 2026-12-18 (L8) · rule assumed at spec |
| D6 | Pages styled by hand | Applying a theme restyles every page of the lesson except the cover (rebuilt by the server) and video pages (untouched, as picker D39). Hand-chosen looks are replaced; any page can be restyled alone afterwards with its Theme button. Rejected: skipping hand-styled pages (lessons would look mixed) | Luke 2026-12-18 |
| D7 | The empty pages | Deleted with the existing Delete in the editor during the owner's run (D9 step 1). No new code deletes pages. Rejected: recovering the 1.0 videos first (the importer already found no library video) | Luke 2026-12-18 |
| D8 | The test programs | "Luke test" and "test program" are left as they are. Rejected: cleaning them (test content, nobody previews it); deleting them (deleting production data is its own decision) | Luke 2026-12-18 |
| D9 | The production run | The owner, from a phone build pointed at Production: (1) deletes these empty pages: "VIDEO" in Foundations days 1, 3, 4, 5, 6 and 8, Daily Inspiration day 7 and Struggle Well day 4; "Read" in Foundations day 7 and Daily Inspiration day 13; (2) for each of Daily Inspiration, Foundations, John 1:1-18, Struggle Well and Who is God?, opens any lesson's menu → Lesson theme → picks a theme → Select → Restyle all N lessons; (3) checks the desktop links; (4) publishes each program when happy. Rejected: an agent running it with the API key (production content changes are the owner's) | (assumed at brainstorm) 2026-12-18 |
| D10 | Drafts and publishing | Every change lands in the lesson's draft (`getOrCreateDraft`). Previews read the draft first, so links show the result at once; groups see it when the owner publishes, which sends the usual sync push. Rejected: rewriting published versions in place (bypasses the draft model and its hashes) | (assumed at brainstorm) 2026-12-18 |
| D11 | Choosing this lesson or every lesson | The lesson menu gains **Lesson theme** (glyph `palette`, in Glyphs.xcassets), between Copy desktop link and Add activity, on every lesson that has a draft or published version. It opens the existing Lesson theme sheet marked on the lesson's theme (None when unthemed). After **Select**, an `ActionMenuOverlay` titled "Restyle with <Theme>?" offers **Restyle this lesson** · **Restyle all N lessons in <Program>** · Cancel. Selecting None titles it "Remove the lesson theme?" and offers **From this lesson** · **From all N lessons** · Cancel. Removing a theme sets `Lesson.theme` null and leaves every page as it is. Rejected: a program-level Theme every lesson row (needs a d2m screen change) | Luke 2026-12-18 |
| D12 | Applying to many lessons | Restyle all runs one lesson at a time, in position order. A C-141 SavedToast reads "Restyling 3 of 8…" while it runs, then "Restyled 8 lessons". On the first failure it stops, and the error banner names the lesson with Retry, which continues from that lesson. Lessons already done stay done. The program home scrolls to nothing new and keeps its place. Rejected: one server batch call for the program (a 26-lesson program in one transaction; no per-lesson progress) | (assumed at spec) 2026-12-18 |
| D13 | The endpoint | `POST /api/lessons/:lessonId/theme` with `{ theme: string \| null, activities: [{ activityKey, document }] }`. Org-scoped `canManageOrgContent` on the lesson's program. Under the draft lock of `getOrCreateDraft`'s version, in one transaction: (1) validate `theme` against the catalogue (400 `UNKNOWN_THEME`, as Add lesson); (2) set `Lesson.theme`; (3) when `theme` is set, rebuild the cover activity with `coverDocumentForLessonTheme` and the theme's stock photo, keeping the cover's `content.title`, `content.subtitle` and `content.eyebrow` as they are; (4) replace each listed activity's document, found by `activityKey` in the draft, with the same validation as `replaceActivity` (kind kept, `checkedDocument`), and recompute `estimatedSeconds`; (5) answer 200 with the draft version payload the draft GET returns. `theme: null` takes no activities (400 otherwise) and touches no document. An `activityKey` not in the draft, or a cover or video key, is 400 `BAD_ACTIVITY`. Rejected: per-page `PUT`s (not atomic; trip the lock) | (assumed at spec) 2026-12-18 |
| D14 | Backups | Before replacing a document (the cover included), C1 writes its current document to `ActivityDocumentBackup` with reason `lesson-theme-original`, keyed `(content_activities, <activity id>, lesson-theme-original)`, and never overwrites an existing backup. So the first, pre-theme look is kept however often a lesson is restyled. There is no restore screen (Out of scope). Rejected: no backup (lessons with no published version have no other copy of their hand-made look) | (assumed at spec) 2026-12-18 |
| D15 | Who can use it | The same leaders who can edit the lesson: the row shows where Edit lesson shows, and the server checks `canManageOrgContent`. Rejected: owner-only (editing rights already govern restyling one page) | (assumed at spec) 2026-12-18 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| C1 `POST /api/lessons/:lessonId/theme` | server | iphone | session; `canManageOrgContent` on the lesson's program | `{ theme: string \| null, activities: { activityKey: string, document: object }[] }` | 200, the lesson's draft version payload (the same shape `GET /api/lessons/:id/draft` returns), with `lesson.theme` set | 400 `UNKNOWN_THEME` · 400 `BAD_ACTIVITY` · 400 invalid document (as `replaceActivity`) · 403 · 404 `NOT_FOUND` · 409 `POLL_LOCKED` / `WRITE_LOCKED` (D5) |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | — (no model) | `POST /api/lessons/:lessonId/theme` (C1) | change an existing lesson's theme and restyle it atomically (D4, D13) | planned |
| SC2 | EDIT | `Lesson.theme` | — | now also written by C1 (it was written only by Add lesson and import) | planned |

No database schema change (established 2026-12-18): `Lesson.theme` and `ActivityDocumentBackup` exist.

**Data plan:** no migration. Data changes only through the owner's run (D9), in drafts. D14's backups
keep every replaced document's first look. Publishing is the owner's call.

## server

- **Route:** `src/routes/lessons.ts` gains `POST /lessons/:lessonId/theme`. It is thin, with a zod body
  that strips nothing the phone sends.
- **Service:** `src/services/lesson-theme-apply.service.ts`, `applyLessonTheme(userId, lessonId, input)`,
  does D13's steps.
  - It reuses `getOrCreateDraft`, the draft lock, `checkedDocument`, `coverDocumentForLessonTheme`,
    `findStockBackground` and `getLessonTheme`.
  - `isStyleOnlyChange(current, next)` (D5) is an exported pure function.
- **Tests:**
  - unit tests for `isStyleOnlyChange`;
  - request tests: a restyle with a cover, text, poll and write page; an answered poll restyled
    (passes) and edited (409, nothing written); an unknown theme; a bad activity key; `theme: null`;
    a non-manager (403); backups written once and not overwritten on a second apply.

## iphone

- **`StudyProgramHomeContainer`:**
  - `lessonMenuRows` adds `Lesson theme` (D11), and `LessonMenuChoice.lessonTheme` opens the existing
    Lesson theme sheet route, marked on the lesson's theme.
  - Its `onSelect` presents the D11 confirm `ActionMenuOverlay`. The choice calls `applyLessonTheme`.
  - Progress and errors follow D12: C-141 SavedToast; `recordError(..., surface: true, retry:)`.
- **`ProgramActions+Lessons`:**
  - `applyLessonTheme(lessonId:theme:)` loads the draft (the existing draft action), maps each
    activity except `cover` and `video` through `LessonThemeCreation.themed`, posts C1, and writes the
    returned draft into `AppState`, so thumbnails and the editor refresh.
  - `applyLessonTheme(programId:theme:onProgress:)` runs it over the program's lessons in position
    order.
- **The Lesson theme sheet:** no d2m change. It already takes its marked row, and only the container
  wiring changes.
- **Tests:**
  - `lessonMenuRows` order with and without a version;
  - the confirm menu's rows for a theme and for None;
  - the restyle mapping on fixture documents: an imported white write page gets the theme's ground
    and `style`, video and cover are left out, and a text page takes the `lt-` theme;
  - `applyLessonTheme(programId:)` stops at a failure and resumes from it.

## Testing

- **server:** the request and unit tests above.
- **iphone:** the unit tests above, in `MakeReadyCaptureTests`.
- **The cross-app E2E walk** (fixtures, Local):
  1. `[risk]` open a lesson's menu → Lesson theme → pick a theme → Select → Restyle this lesson. Every
     page except video takes the theme, and the cover is in the theme with its words kept.
  2. `[risk]` Restyle all N lessons in a program. The toast counts up, and every lesson is themed.
  3. `[risk]` restyle a lesson whose poll has a member's answer. It succeeds, and the answer still
     shows in the poll's results.
  4. Select None → From this lesson. The lesson's card loses its theme label, and the pages are
     unchanged.
  5. Preview a restyled lesson. Every page draws in the theme, with no blank page.
- **Human verification script:** D9's run on Production, then a desktop link per program checked for
  themed pages and no blank page.

## Out of scope

- A screen to restore the pre-theme look (D14 keeps the data; restoring is a script if ever needed).
- Restyling on the web, or by an agent.
- Recovering the 1.0 videos.
- The test programs.
- Publishing (the owner's action, unchanged).
- Phone poll rows on a pale unthemed ground (see D3).

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | `TextThemeDocument.apply` rewrites every object's size and position, so a long imported text page can grow taller than the screen | Accepted: a tall page scrolls in the viewer and the editor, as any long themed page does (picker); the owner's run checks the desktop links (D9 step 3) |
| F2 | Lessons with no published version (39 in production) have only their draft. Restyling overwrites the only copy of their look | D14's backups keep it |
| F3 | Restyle all on a 26-lesson program is 26 draft reads and 26 posts from the phone | D12 runs them in order with progress and resume; a build-time check that each post finishes under 2 s on a 17-page lesson |
