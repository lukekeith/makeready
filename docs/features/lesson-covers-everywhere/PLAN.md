# lesson-covers-everywhere — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every lesson the server creates starts with a cover, and a one-time boot job gives every existing lesson version a fitting cover (and every "Day N" lesson a real title) with a full undo; apps stop counting a cover as lesson content.

**Architecture:** A server module builds cover documents (new, or in any of the 24 iPhone designs); lesson creation inserts one at position 0. A backfill service asks Claude once per program, writes covers and titles in one locked transaction per program with a change log, and runs once per environment on boot (marker + advisory lock) or from a CLI. Both consumer apps stop counting `cover` as content.

**Tech Stack:** server — Express, Prisma, PostgreSQL, Atlas migrations from `server/schema/schema.yaml`, `@anthropic-ai/sdk`, zod, vitest · client — Vue 3 + Pinia, vitest · iphone — Swift/SwiftUI, XCTest (`MakeReadyCaptureTests`).

**Spec:** `docs/features/lesson-covers-everywhere/SPEC.md`

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(lesson-covers-everywhere): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–4 | the cover document module and design catalogue exist; every newly created lesson starts with a cover; `activityCount` skips covers; `data_jobs` and `lesson_cover_backfill_changes` exist |
| 2 | server | 5–8 | the backfill plans programs with Claude, applies covers and titles under locks with a change log, restores, runs once on production/staging boot and from `npm run data:lesson-covers`; the contract freezes |
| 3 | iphone | 9 | the publish guard, the planning lesson card and the lesson sort button count no cover |
| 4 | client | 10 | the web publish guard and the edit-activity lesson count count no cover |

---

### Task 1: Cover document module and the design catalogue
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D1, D6, D12

> build-time risk (F12): the cover document shape and the 24 designs' solid colours and washes live only in Swift (`iphone/MakeReady/State/Models/ActivityDocument.swift:546-567`, `iphone/MakeReadyUI/CoverPage.swift` `CoverDesign.of`). Copy them as literals; the tests below pin them.

**Files:**
- Create: `server/src/services/lesson-cover-document.ts` — the new-cover document, the design catalogue, and a cover in a given design
- Test: `server/test/lesson-cover-document.test.ts` — the document shape, the 24 ids in order with their recipe, the design recipe applied

**Interfaces:**
- Consumes: `coverFallback` — `server/src/services/lesson-version.service.ts:219`, takes a title (string, null or undefined), returns `{ title, body }`.
- Produces: `COVER_ACTIVITY_TITLE` — the string `Cover sheet`.
- Produces: `COVER_DESIGNS` — readonly array of 24 `{ id: string; family: 'fullPhoto' | 'photoShape' | 'colourised' | 'solid' | 'lineArt'; solidColor: string | null; wash: { color: string; opacity: number } | null }`, in catalogue order.
- Produces: `coverDesign` — takes a design id, returns its `COVER_DESIGNS` entry or `undefined`.
- Produces: `designNeedsPhoto` — takes a design id, returns true when the design has no `solidColor` (false for an unknown id).
- Produces: `newCoverDocument` — takes the version title (string or null), returns the D1 document (a plain object).
- Produces: `coverDocumentForDesign` — takes `{ designId, mediaId, title }` (mediaId string or null, title string or null), returns `newCoverDocument(title)` with the design applied; throws `Error('unknown cover design <id>')` for an id outside the catalogue.

**Behaviour:**
- `newCoverDocument(title)` is exactly, key for key (D1):

```json
{
  "schemaVersion": 1, "kind": "cover",
  "background": { "color": "#1C1C1E" },
  "actions": [], "chrome": { "topAction": "none" },
  "fallback": "<coverFallback(title)>",
  "content": {
    "type": "cover", "theme": "middle",
    "eyebrow": { "visible": true, "format": "day" },
    "title": {},
    "subtitle": { "text": "", "visible": true }
  }
}
```

- `COVER_DESIGNS` holds exactly the 24 ids of `CoverTheme.catalogue`, in its order, each with `CoverDesign.of`'s family, `solidColor` and `wash` (D12) — the literal table is in the test below.
- `coverDocumentForDesign` applies `CoverEditModel.applyDesign` (`CoverEditModel.swift:76`) to the new cover (D6): `content.theme` = the id; a design with a `solidColor` sets `background` to `{ color: solidColor }` only (no `image`, `gradient` or `wash`); any other design keeps `background.color` `#1C1C1E`, sets `background.image = { mediaId, focal: { x: 0.5, y: 0.5 } }` when `mediaId` is given (no `image` key when null), and sets `background.wash = { color, opacity }` when the design has a wash, no `wash` key otherwise (D6).
- Every returned document passes `parseActivityDocument(doc, 'cover')` (D12).

**Tests:**
- `the new cover is the iPhone's new cover with a server fallback` — key-for-key equality (D1)

```ts
it("the new cover is the iPhone's new cover with a server fallback", () => {
  expect(newCoverDocument('Walking in Light')).toEqual({
    schemaVersion: 1, kind: 'cover', background: { color: '#1C1C1E' }, actions: [], chrome: { topAction: 'none' },
    fallback: { title: 'Walking in Light', body: 'Update the app to see this.' },
    content: { type: 'cover', theme: 'middle', eyebrow: { visible: true, format: 'day' }, title: {}, subtitle: { text: '', visible: true } },
  })
  expect(newCoverDocument(null).fallback).toEqual({ title: 'Cover', body: 'Update the app to see this.' })
  expect(COVER_ACTIVITY_TITLE).toBe('Cover sheet')
})
```

- `the catalogue is the 24 iPhone designs in order with their recipes` — literals copied from `CoverPage.swift` (D12)

```ts
it('the catalogue is the 24 iPhone designs in order with their recipes', () => {
  const w = (color: string, opacity: number) => ({ color, opacity })
  expect(COVER_DESIGNS.map((d) => [d.id, d.family, d.solidColor, d.wash])).toEqual([
    ['middle', 'fullPhoto', null, null], ['center', 'fullPhoto', null, null], ['poster', 'fullPhoto', null, null],
    ['viewfinder', 'fullPhoto', null, null], ['whisper', 'fullPhoto', null, null],
    ['band', 'photoShape', null, null], ['split', 'photoShape', null, null], ['arch', 'photoShape', null, null],
    ['polaroid', 'photoShape', null, null], ['porthole', 'photoShape', null, null],
    ['tint', 'colourised', null, w('#34228C', 0.8)], ['horizon', 'colourised', null, w('#0A4654', 0.8)],
    ['halo', 'colourised', null, w('#5C162C', 0.82)], ['evergreen', 'colourised', null, w('#16402C', 0.8)],
    ['frame', 'solid', '#1F3B2F', null], ['numeral', 'solid', '#221D4F', null],
    ['stack', 'solid', '#E9B949', null], ['notebook', 'solid', '#F4EFE3', null],
    ['summit', 'lineArt', null, w('#1C2A4A', 0.82)], ['stillwaters', 'lineArt', null, w('#0C424A', 0.82)],
    ['pathway', 'lineArt', '#EFE4D0', null], ['doorway', 'lineArt', null, w('#3A163E', 0.84)],
    ['vine', 'lineArt', '#16302A', null], ['northstar', 'lineArt', null, w('#0E122C', 0.86)],
  ])
})
```

- `a solid design takes its colour and no picture; a washed photo design takes the picture and its wash` — the applyDesign recipe (D6)

```ts
it('a solid design takes its colour and no picture; a washed photo design takes the picture and its wash', () => {
  const solid = coverDocumentForDesign({ designId: 'vine', mediaId: 'm1', title: 'Rooted' })
  expect(solid.content.theme).toBe('vine')
  expect(solid.background).toEqual({ color: '#16302A' })
  const washed = coverDocumentForDesign({ designId: 'halo', mediaId: 'm1', title: 'Rooted' })
  expect(washed.background).toEqual({ color: '#1C1C1E', image: { mediaId: 'm1', focal: { x: 0.5, y: 0.5 } }, wash: { color: '#5C162C', opacity: 0.82 } })
  const plain = coverDocumentForDesign({ designId: 'band', mediaId: 'm2', title: 'Rooted' })
  expect(plain.background).toEqual({ color: '#1C1C1E', image: { mediaId: 'm2', focal: { x: 0.5, y: 0.5 } } })
  expect(designNeedsPhoto('band')).toBe(true)
  expect(designNeedsPhoto('notebook')).toBe(false)
  expect(() => coverDocumentForDesign({ designId: 'top', mediaId: null, title: null })).toThrow('unknown cover design top')
})
```

- `every design's document passes the cover schema` — D12

```ts
it("every design's document passes the cover schema", () => {
  for (const d of COVER_DESIGNS) {
    const doc = coverDocumentForDesign({ designId: d.id, mediaId: d.solidColor ? null : '00000000-0000-4000-8000-000000000001', title: 'T' })
    expect(parseActivityDocument(doc, 'cover').ok).toBe(true)
  }
})
```

- [ ] **Step 1: Write the listed tests** — in `server/test/lesson-cover-document.test.ts`
- [ ] **Step 2: Run `cd server && npx vitest run test/lesson-cover-document.test.ts`, watch them fail** — FAIL, module not found
- [ ] **Step 3: Implement `server/src/services/lesson-cover-document.ts` to the Behaviour** — return fresh objects on every call (callers mutate nothing, but never share nested objects between documents)
- [ ] **Step 4: Run the same command, watch them pass** — PASS
- [ ] **Step 5: Commit** — `feat(lesson-covers-everywhere): cover document module and design catalogue`

### Task 2: Every new lesson starts with a cover
App: server
Phase: 1
Recipe: /api
Decisions: D1, D3

**Files:**
- Modify: `server/src/services/program-lessons.service.ts:202-230` — `createLessonsFromTemplate` inserts the cover at position 0, starters from 1
- Modify: `server/src/services/program-lessons.service.ts:272-286` — `createLesson` rewrites the cover's `fallback` after applying `body.title`
- Modify: `server/test/programs-add-lesson.request.test.ts` — a blank program's new lesson now holds exactly the cover
- Modify: `server/test/program-lessons.test.ts:207-243` — template-created lessons hold the cover then the starter
- Test: `server/test/lesson-cover-on-create.test.ts` — all three create paths

**Interfaces:**
- Consumes: `newCoverDocument`, `COVER_ACTIVITY_TITLE` — Task 1.
- Produces: no new names; `POST /api/programs/:id/lessons`, `POST /api/programs` (from a template) and `PATCH /api/programs/:id` raising `days` keep their shapes (SPEC §Contract rows 1 and 3); the created draft's `activities[0]` is the cover.

**Behaviour:**
- every lesson `createLessonsFromTemplate` creates gets one activity at position 0: kind `cover`, title `Cover sheet`, a new `activityKey`, `document` = `newCoverDocument(<the version's title: template name or null>)`, `estimatedSeconds` 3; the starters follow at positions 1..n (D1)
- the version's `estimatedSeconds` includes the cover's 3 seconds (D1)
- `createLesson` with a `title` rewrites that lesson's draft cover `fallback` to `coverFallback(body.title)` in the same transaction, after the title update (D1)
- program import (`program-export.ts:287`) is not touched (D1)
- existing tests asserting the old activity list are updated, not deleted; any other suite failing because a created lesson now has a cover (e.g. a second cover → 409 `COVER_EXISTS`) gets its setup fixed and is listed in the report (D1)

**Tests:**
- `POST lessons gives the new draft a cover first with the title as fallback` — D1

```ts
it('POST lessons gives the new draft a cover first with the title as fallback', async () => {
  const res = await request(app).post(`/api/programs/${w.programId}/lessons`).set('Authorization', bearer(w.leader.token)).send({ title: 'Morning Light' })
  expect(res.status).toBe(200)
  const draft = await prisma.lessonVersion.findFirstOrThrow({ where: { lessonId: res.body.lesson.id, status: 'DRAFT' }, include: { activities: { orderBy: { position: 'asc' } } } })
  expect(draft.activities.map((a) => [a.position, a.kind, a.title, a.estimatedSeconds])).toEqual([[0, 'cover', 'Cover sheet', 3]])
  expect(draft.activities[0].document).toEqual(newCoverDocument('Morning Light'))
  expect(draft.estimatedSeconds).toBe(3)
  expect(res.body.lesson.activities[0].document.kind).toBe('cover')
})
```

- `a program from a template and raised days give each lesson a cover then the starters` — D1

```ts
it('a program from a template and raised days give each lesson a cover then the starters', async () => {
  const r = await request(app).post('/api/programs').set('Authorization', bearer(w.leader.token)).send({ name: 'T', templateId: template.id, days: 2 })
  const grown = await request(app).patch(`/api/programs/${r.body.program.id}`).set('Authorization', bearer(w.leader.token)).send({ days: 3 })
  expect(grown.status).toBe(200)
  const versions = await prisma.lessonVersion.findMany({ where: { lesson: { programId: r.body.program.id } }, include: { activities: { orderBy: { position: 'asc' } } } })
  expect(versions).toHaveLength(3)
  for (const v of versions) {
    expect(v.activities.map((a) => [a.position, a.kind])).toEqual([[0, 'cover'], [1, 'text']])
    expect((v.activities[0].document as any).fallback.title).toBe('Starter')
  }
  expect(new Set(versions.flatMap((v) => v.activities.map((a) => a.activityKey))).size).toBe(6)
})
```

(`template` is a lesson template named `Starter` with one `text` starter activity, built in `beforeAll` as `program-lessons.test.ts:208-224` does.)

- [ ] **Step 1: Write the listed tests and update the two existing tests' expectations**
- [ ] **Step 2: Run `cd server && npx vitest run test/lesson-cover-on-create.test.ts test/programs-add-lesson.request.test.ts test/program-lessons.test.ts`, watch them fail** — FAIL, no cover activity
- [ ] **Step 3: Implement the Behaviour in `program-lessons.service.ts`**
- [ ] **Step 4: Run the same command, then the whole suite `cd server && npx vitest run --exclude test/integration/production.test.ts`, watch them pass** — PASS
- [ ] **Step 5: Commit** — `feat(lesson-covers-everywhere): new lessons start with a cover`

### Task 3: Member studies `activityCount` skips the cover
App: server
Phase: 1
Recipe: /api · tiny
Decisions: D15

**Files:**
- Modify: `server/src/services/study-enrollment-view.ts:131` — count only non-`cover` activities
- Test: `server/test/study-enrollment-view.test.ts` — the count on a covered lesson

**Interfaces:**
- Consumes: `listStudyEnrollments` — groupId and memberId, returns the group's study enrollments with `lessons[].activityCount`.
- Produces: `lessons[].activityCount` — number, covers excluded (SPEC §Contract row 4).

**Behaviour:**
- `activityCount` counts the current version's activities whose `kind` is not `cover` (D15)

**Tests:**
- `activityCount leaves the cover out` — D15

```ts
it('activityCount leaves the cover out', async () => {
  const s = await seedEnrolledProgram(w, { lessons: 1 })
  const before = await prisma.contentActivity.count({ where: { lessonVersionId: s.versionIds[0] } })
  await prisma.contentActivity.create({ data: { lessonVersionId: s.versionIds[0], activityKey: `cover-${s.versionIds[0]}`, position: 50, kind: 'cover', title: 'Cover sheet', document: newCoverDocument(null) as any } })
  const [study] = await listStudyEnrollments(s.groupId, s.memberId)
  expect(study.lessons[0].activityCount).toBe(before)
})
```

- [ ] **Step 1: Write the test** (world from `createContentWorld`, swept by `destroyContentWorld`)
- [ ] **Step 2: Run `cd server && npx vitest run test/study-enrollment-view.test.ts`, watch it fail** — count is one too many
- [ ] **Step 3: Filter covers out of the count**
- [ ] **Step 4: Run it, watch it pass**
- [ ] **Step 5: Commit** — `fix(lesson-covers-everywhere): activityCount leaves the cover out`

### Task 4: `data_jobs` and `lesson_cover_backfill_changes` tables
App: server
Phase: 1
Recipe: /api
Decisions: D14

**Files:**
- Modify: `server/schema/schema.yaml` — two models after `ActivityDocumentBackup` (`:2776`)
- Create: the migration `npm run schema:diff` generates under `server/atlas/migrations/`, plus `atlas.sum` and the regenerated `prisma/schema.prisma`
- Test: `server/test/lesson-cover-backfill-schema.test.ts` — both tables accept and return rows

**Interfaces:**
- Produces: Prisma model `DataJob` (`prisma.dataJob`) — `name` string primary key, `startedAt` datetime default now, `finishedAt` datetime nullable, `summary` json nullable.
- Produces: Prisma model `LessonCoverBackfillChange` (`prisma.lessonCoverBackfillChange`) — `id` uuid default, `lessonVersionId` string (indexed, no foreign key: the log outlives a deleted version), `kind` string (`cover` or `title`), `activityId` string nullable, `previousTitle` string nullable, `newTitle` string nullable, `createdAt` datetime default now.

**Behaviour:**
- both tables are new and empty; no existing row changes (SC1, SC2, D14)
- YAML in the `ActivityDocumentBackup` entry's style (`nullable: true`, a `description:` per model) (SC1, SC2)

**Tests:**
- `the backfill tables store a job marker and a change row` — SC1, SC2

```ts
it('the backfill tables store a job marker and a change row', async () => {
  const name = `test-job-${randomUUID()}`
  const job = await prisma.dataJob.create({ data: { name } })
  expect(job.finishedAt).toBeNull()
  await prisma.dataJob.update({ where: { name }, data: { finishedAt: new Date(), summary: { programs: 0 } } })
  const change = await prisma.lessonCoverBackfillChange.create({ data: { lessonVersionId: randomUUID(), kind: 'title', previousTitle: 'Day 1', newTitle: 'Light' } })
  expect(change).toMatchObject({ activityId: null, previousTitle: 'Day 1', newTitle: 'Light' })
  await prisma.lessonCoverBackfillChange.delete({ where: { id: change.id } })
  await prisma.dataJob.delete({ where: { name } })
})
```

- [ ] **Step 1: Write the test**
- [ ] **Step 2: Run `cd server && npx vitest run test/lesson-cover-backfill-schema.test.ts`, watch it fail** — `prisma.dataJob` undefined
- [ ] **Step 3: Add the two YAML models, run `cd server && npm run schema:validate && npm run schema:diff`, apply the migration to the test database the suite uses, `npx prisma generate`**
- [ ] **Step 4: Run the test, watch it pass**
- [ ] **Step 5: Commit** — `feat(lesson-covers-everywhere): data_jobs and lesson_cover_backfill_changes tables`

### Task 5: Plan a program and ask Claude for titles and covers
App: server
Phase: 2
Recipe: test-driven-development
Decisions: D4, D5, D6, D10, D16

> build-time risk (F2): Claude cost and time scale with programs. Use one call per program; Task 8 logs each program's duration.

**Files:**
- Create: `server/src/services/lesson-covers-backfill.ts` — this task adds `planProgram`, `askClaude`, `needsTitle`
- Test: `server/test/lesson-covers-backfill-plan.test.ts` — planning against the test DB; Claude stubbed

**Interfaces:**
- Consumes: `COVER_DESIGNS`, `designNeedsPhoto`, `coverDesign` — Task 1; `documentText` — `activity-document.ts:471`; `claudeClient`, `CLAUDE_MODELS` — `claude.ts`; `MAKEREADY_ORG_ID` — `makeready-library.ts:9`.
- Produces: `needsTitle` — takes a title (string or null), returns boolean.
- Produces: `ProgramPlan` — `{ programId; lessons: LessonPlan[]; pictures: { mediaId; key; title; tags: string[] }[] }`; `LessonPlan` — `{ lessonId; position; currentTitle: string | null; text: string; videoTitles: string[]; versionIdsNeedingCover: string[]; versionIdsNeedingTitle: string[] }`.
- Produces: `planProgram` — takes a Prisma client or transaction and a programId, returns `ProgramPlan`.
- Produces: `LessonChoice` — `{ lessonId; title: string | null; designId: string | null; mediaId: string | null }`.
- Produces: `askClaude` — takes a `ProgramPlan` and optional deps `{ send?: (prompt: string) => Promise<string> }`, returns `{ degraded: false; choices: LessonChoice[] } | { degraded: true; choices: LessonChoice[] }`.

**Behaviour:**
- `needsTitle(t)` is true when `t` is null, or trimmed is empty, or trimmed matches `/^Day \d+$/i` (D4)
- `planProgram` reads every lesson of the program (soft-deleted ones too: groups may still run them) and every version of each (draft, published, enrollment-owned), ordered by lesson position (D2)
- a lesson's source version is its program draft, else its newest published version, else any version; `text` is the `documentText` of its non-cover activities joined by newlines, cut to the first 800 characters; `videoTitles` are the titles of its `video` and `youtube` activities (D5)
- `versionIdsNeedingCover` lists versions with no `cover` activity; `versionIdsNeedingTitle` lists versions where `needsTitle(title)` (D2, D4)
- `pictures` are MakeReady-org Backgrounds: media with `organizationId = MAKEREADY_ORG_ID`, `collection = 'BACKGROUNDS'`, a non-null `collectionKey`, not deleted, with title and tags as `media-library.ts:622` reads them (D6)
- `askClaude` sends ONE message per program with model `CLAUDE_MODELS.sonnet`, `max_tokens` 16384; the prompt lists per lesson its id, position, current title, `text`, `videoTitles`, whether it needs a title and whether it needs a cover; the design catalogue (id + family + whether it needs a photo); the pictures (key, title, tags); and the rules: a title of 2–6 words, at most 60 characters, no quotes, no "Day", no numbering, distinct within the program; a lesson with no text and no video titles gets `title: null`; per lesson needing a cover one design id from the list and, for a design that needs a photo, one picture key; no two adjacent lessons share a design; no picture repeats in the program; when the pictures list is empty only designs that need no photo are offered (D5, D6, D16)
- the reply must be ONE JSON object of this shape, parsed with zod after taking the first `{…}` block:

```json
{ "lessons": [ { "lessonId": "<id>", "title": "<string or null>", "design": "<design id or null>", "picture": "<collectionKey or null>" } ] }
```

- the reply is INVALID — retried once, then degraded — when: it is not that shape; a lesson needing a cover has a design outside `COVER_DESIGNS`, or a photo design with a picture key not in the list, or a solid design with a picture; two adjacent lessons needing covers share a design; a picture repeats (D6, D10)
- a title breaking a title rule (word count, length, quotes, `/\bday\b/i`, a leading number, a duplicate within the program) is dropped to `null` for that lesson only — the lesson keeps its old title and still gets its cover (D5)
- a title is `null` for every lesson whose `versionIdsNeedingTitle` is empty, and for every lesson with empty `text` and no `videoTitles`, whatever Claude returned (D4, D16)
- degraded (`send` threw twice, invalid twice, or `ANTHROPIC_API_KEY` unset — then `send` is never called): every lesson needing a cover gets `designId: 'middle'`, `mediaId: null`; every title `null` (D10)
- `askClaude` maps picture keys to `mediaId`s and never writes or opens a transaction (D11)

**Tests:**
- `needsTitle matches blank and Day N only` — D4

```ts
it('needsTitle matches blank and Day N only', () => {
  for (const t of [null, '', '  ', 'Day 3', 'day 12', ' DAY 7 ']) expect(needsTitle(t)).toBe(true)
  for (const t of ['Day 3 — Grace', 'Grace', 'Day']) expect(needsTitle(t)).toBe(false)
})
```

- `planProgram lists the versions needing a cover and a title across draft, published and group copies` — D2, D4

```ts
it('planProgram lists the versions needing a cover and a title across draft, published and group copies', async () => {
  const plan = await planProgram(prisma, s.programId)
  const l = plan.lessons[0]
  expect(new Set(l.versionIdsNeedingCover)).toEqual(new Set([s.versionIds[0], draftId, groupVersionId]))
  expect(l.versionIdsNeedingTitle).toContain(draftId) // draft titled 'Day 1'
  expect(l.text.length).toBeLessThanOrEqual(800)
})
```

(Seed as `migrate-cover-designs.test.ts:41-52`: `s` with `text: 'Grace upon grace'`, `draftId` a `Day 1` draft, `groupVersionId` from `customizeForEnrollment`.)

- `askClaude returns valid choices with picture keys mapped to media ids` — D5, D6

```ts
it('askClaude returns valid choices with picture keys mapped to media ids', async () => {
  const send = vi.fn().mockResolvedValue(JSON.stringify({ lessons: [
    { lessonId: 'L1', title: 'Grace Upon Grace', design: 'halo', picture: 'ridge' },
    { lessonId: 'L2', title: 'Light in Darkness', design: 'vine', picture: null },
  ] }))
  const r = await askClaude(plan2, { send })
  expect(send).toHaveBeenCalledTimes(1)
  expect(r).toEqual({ degraded: false, choices: [
    { lessonId: 'L1', title: 'Grace Upon Grace', designId: 'halo', mediaId: 'media-ridge' },
    { lessonId: 'L2', title: 'Light in Darkness', designId: 'vine', mediaId: null },
  ] })
})
```

(`plan2`: a hand-built `ProgramPlan`, lessons `L1`, `L2` titled `Day n` with text, each needing a cover and a title; one picture `{ mediaId: 'media-ridge', key: 'ridge', title: 'Ridge', tags: ['mountain'] }`.)

- `invalid output is retried once, then the program is degraded to middle with no titles` — D10

```ts
it('invalid output is retried once, then the program is degraded to middle with no titles', async () => {
  const send = vi.fn().mockResolvedValue('not json')
  const r = await askClaude(plan2, { send })
  expect(send).toHaveBeenCalledTimes(2)
  expect(r).toEqual({ degraded: true, choices: [
    { lessonId: 'L1', title: null, designId: 'middle', mediaId: null },
    { lessonId: 'L2', title: null, designId: 'middle', mediaId: null },
  ] })
})
```

- `adjacent designs or a repeated picture make the reply invalid` — D6, D10

```ts
it('adjacent designs or a repeated picture make the reply invalid', async () => {
  const same = JSON.stringify({ lessons: [
    { lessonId: 'L1', title: 'Grace Upon Grace', design: 'vine', picture: null },
    { lessonId: 'L2', title: 'Light in Darkness', design: 'vine', picture: null },
  ] })
  const send = vi.fn().mockResolvedValue(same)
  expect((await askClaude(plan2, { send })).degraded).toBe(true)
  expect(send).toHaveBeenCalledTimes(2)
})
```

- `a title breaking a rule is dropped for that lesson only; a lesson with no content gets no title` — D5, D16

```ts
it('a title breaking a rule is dropped for that lesson only; a lesson with no content gets no title', async () => {
  const empty = { ...plan2, lessons: [plan2.lessons[0], { ...plan2.lessons[1], text: '', videoTitles: [] }] }
  const send = vi.fn().mockResolvedValue(JSON.stringify({ lessons: [
    { lessonId: 'L1', title: 'Day of Grace', design: 'halo', picture: 'ridge' },
    { lessonId: 'L2', title: 'Something Invented', design: 'vine', picture: null },
  ] }))
  const r = await askClaude(empty, { send })
  expect(r.degraded).toBe(false)
  expect(r.choices.map((c) => [c.title, c.designId])).toEqual([[null, 'halo'], [null, 'vine']])
})
```

- `no API key degrades without calling Claude` — D10

```ts
it('no API key degrades without calling Claude', async () => {
  vi.stubEnv('ANTHROPIC_API_KEY', '')
  const send = vi.fn()
  expect((await askClaude(plan2, { send })).degraded).toBe(true)
  expect(send).not.toHaveBeenCalled()
  vi.unstubAllEnvs()
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd server && npx vitest run test/lesson-covers-backfill-plan.test.ts`, watch them fail**
- [ ] **Step 3: Implement `needsTitle`, `planProgram`, `askClaude` in `lesson-covers-backfill.ts`** — the default `send` calls `claudeClient.messages.create` and returns the first text block
- [ ] **Step 4: Run it, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-covers-everywhere): plan a program and ask Claude for titles and covers`

### Task 6: Apply a program's covers and titles under locks
App: server
Phase: 2
Recipe: test-driven-development
Decisions: D2, D3, D4, D6, D9, D11, D13, D14

**Files:**
- Modify: `server/src/services/lesson-covers-backfill.ts` — adds `applyProgram`
- Test: `server/test/lesson-covers-backfill-apply.test.ts` — against the test DB

**Interfaces:**
- Consumes: `planProgram`, `needsTitle`, `LessonChoice` — Task 5; `coverDocumentForDesign`, `COVER_ACTIVITY_TITLE` — Task 1; `coverFallback` — `lesson-version.service.ts:219`; `hashLessonContent` — `activity-document.ts:502`; `sumEstimatedSeconds` — `lesson-estimate.service.ts:15`; `syncActivityMediaUsage` — `content-media.service.ts:88`; `prisma.lessonCoverBackfillChange` — Task 4.
- Produces: `applyProgram` — takes a programId and the `LessonChoice[]`, returns `{ covers: number; titles: number; skipped: number }` (covers inserted, versions retitled, versions skipped because they changed since planning).

**Behaviour:**
- one `prisma.$transaction` per program (`timeout` 60 000, `maxWait` 30 000): first `SELECT id FROM study_programs WHERE id::text = $1 FOR UPDATE`, then `FOR UPDATE OF v` on every `lesson_versions` row of the program's lessons ordered by id — the two queries of `migrate-cover-designs.ts:134-135`; then the versions and their activities are re-read under the locks (D11)
- under the lock each version is re-checked: one that now has a `cover` gets no cover; a title for which `needsTitle` is now false is not changed; each is counted in `skipped` (D11)
- the lesson's final title: the choice's `title` for versions where `needsTitle`, the version's own title otherwise (D4, D5)
- a version getting a cover: first a `lesson_cover_backfill_changes` row `{ lessonVersionId, kind: 'cover', activityId: <the new id> }`, then its activities move to positions 1..n (offset first, as `assignPositions` does, `lesson-version.service.ts:281`, since `(lessonVersionId, position)` is unique), then the cover is inserted with raw SQL at position 0: the pre-generated id, the lesson's ONE `activityKey` (generated once per lesson, shared by all its versions), kind `cover`, title `Cover sheet`, `estimatedSeconds` 3, `document` = `coverDocumentForDesign({ designId, mediaId, title: <this version's final title> })`, and `createdAt` = `updatedAt` = one timestamp (Task 7 reads `updatedAt = createdAt` as "untouched") (D2, D3, D6, D9)
- a version being retitled: first a change row `{ kind: 'title', previousTitle, newTitle }`, then `UPDATE lesson_versions SET title` by raw SQL; when that version already had a cover, its `document.fallback` becomes `coverFallback(newTitle)` by raw SQL and nothing else in it changes (D4, D9, D13)
- every written version gets `contentHash` = `hashLessonContent({ title, activities })` and `estimatedSeconds` = `sumEstimatedSeconds(activities)` over its activities after the writes, by raw SQL; raw SQL updates never set `updatedAt` (D3)
- after a lesson's covers that name a picture are inserted, `syncActivityMediaUsage(tx, key)` runs once for its key (D3)
- a version that already had a cover keeps its design, picture and texts (D13); a version with no other activity still gets a cover (D16)

**Tests:**
- `apply covers draft, published and group versions with one key, one design and the new title` — D2, D3, D4, D6

```ts
it('apply covers draft, published and group versions with one key, one design and the new title', async () => {
  const r = await applyProgram(s.programId, [{ lessonId: s.lessonIds[0], title: 'Grace Upon Grace', designId: 'halo', mediaId }])
  expect(r.covers).toBe(3)
  const covers = await prisma.contentActivity.findMany({ where: { kind: 'cover', lessonVersion: { lessonId: s.lessonIds[0] } } })
  expect(covers).toHaveLength(3)
  expect(new Set(covers.map((c) => c.activityKey)).size).toBe(1)
  expect(covers.every((c) => c.position === 0 && (c.document as any).content.theme === 'halo')).toBe(true)
  const draft = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: draftId } })
  expect(draft.title).toBe('Grace Upon Grace')
  expect((covers.find((c) => c.lessonVersionId === draftId)!.document as any).fallback.title).toBe('Grace Upon Grace')
  expect(await prisma.mediaUsage.count({ where: { activityKey: covers[0].activityKey } })).toBeGreaterThan(0)
})
```

- `an untouched draft still hashes equal to its published version and keeps its updatedAt` — D3

```ts
it('an untouched draft still hashes equal to its published version and keeps its updatedAt', async () => {
  const before = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: copyDraftId } })
  await applyProgram(s.programId, [{ lessonId: s.lessonIds[0], title: null, designId: 'vine', mediaId: null }])
  const [draft, published] = await Promise.all([copyDraftId, s.versionIds[0]].map((id) => prisma.lessonVersion.findUniqueOrThrow({ where: { id }, include: { activities: true } })))
  expect(draft.contentHash).toBe(published.contentHash)
  expect(draft.contentHash).toBe(hashLessonContent({ title: draft.title ?? '', activities: draft.activities }))
  expect(draft.estimatedSeconds).toBe((before.estimatedSeconds ?? 0) + 3)
  expect(draft.updatedAt).toEqual(before.updatedAt)
})
```

(`copyDraftId`: a draft seeded as an exact copy of the published version, hash included.)

- `a covered version keeps its cover and only its fallback follows a new title; a real title is never changed` — D4, D13

```ts
it('a covered version keeps its cover and only its fallback follows a new title; a real title is never changed', async () => {
  await applyProgram(s.programId, [{ lessonId: s.lessonIds[0], title: 'Grace Upon Grace', designId: 'halo', mediaId }])
  const kept = await prisma.contentActivity.findUniqueOrThrow({ where: { id: existingCoverId } })
  expect(kept.document).toEqual({ ...(existingCoverDocument as any), fallback: { title: 'Grace Upon Grace', body: 'Update the app to see this.' } })
  expect((await prisma.lessonVersion.findUniqueOrThrow({ where: { id: s.versionIds[0] } })).title).toBe('Named By Leader')
})
```

(`existingCoverId`: a `cover` with theme `numeral` seeded on the `Day 1` draft; the published version is titled `Named By Leader`.)

- `every change is logged before it is made` — D9, D14

```ts
it('every change is logged before it is made', async () => {
  await applyProgram(s.programId, [{ lessonId: s.lessonIds[0], title: 'Grace Upon Grace', designId: 'vine', mediaId: null }])
  const log = await prisma.lessonCoverBackfillChange.findMany({ where: { lessonVersionId: draftId } })
  const cover = await prisma.contentActivity.findFirstOrThrow({ where: { lessonVersionId: draftId, kind: 'cover' } })
  expect(log.map((c) => [c.kind, c.activityId, c.previousTitle, c.newTitle]).sort()).toEqual([
    ['cover', cover.id, null, null], ['title', null, 'Day 1', 'Grace Upon Grace'],
  ])
})
```

- `a version that gained a cover or a real title since planning is skipped` — D11

```ts
it('a version that gained a cover or a real title since planning is skipped', async () => {
  const choices = [{ lessonId: s.lessonIds[0], title: 'Grace Upon Grace', designId: 'vine', mediaId: null }]
  await prisma.lessonVersion.update({ where: { id: draftId }, data: { title: 'Leader Wrote This' } })
  const r = await applyProgram(s.programId, choices)
  expect((await prisma.lessonVersion.findUniqueOrThrow({ where: { id: draftId } })).title).toBe('Leader Wrote This')
  expect(r.skipped).toBeGreaterThan(0)
  const again = await applyProgram(s.programId, choices)
  expect(again.covers).toBe(0)
})
```

- [ ] **Step 1: Write the listed tests** (seed as `migrate-cover-designs.test.ts:41-60`; one MakeReady-org Backgrounds media row for `mediaId`)
- [ ] **Step 2: Run `cd server && npx vitest run test/lesson-covers-backfill-apply.test.ts`, watch them fail**
- [ ] **Step 3: Implement `applyProgram` to the Behaviour**
- [ ] **Step 4: Run it, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-covers-everywhere): apply covers and titles per program under locks`

### Task 7: Restore what the backfill wrote
App: server
Phase: 2
Recipe: test-driven-development
Decisions: D3, D9, D11, D13

**Files:**
- Modify: `server/src/services/lesson-covers-backfill.ts` — adds `restoreBackfill`
- Test: `server/test/lesson-covers-backfill-restore.test.ts`

**Interfaces:**
- Consumes: `applyProgram` — Task 6 (to set up); `prisma.lessonCoverBackfillChange` — Task 4; `coverFallback`, `hashLessonContent`, `sumEstimatedSeconds`, `syncActivityMediaUsage`.
- Produces: `restoreBackfill` — takes `{ programId?: string; lessonId?: string }`, returns `{ restored: { covers: number; titles: number }; left: { lessonVersionId: string; kind: 'cover' | 'title'; reason: string }[] }`.

**Behaviour:**
- restore reads the change rows of the scope (all, a program's lessons' versions, or one lesson's versions) and runs one transaction per program with the same two locks as `applyProgram` (D9, D11)
- a `cover` row: when the activity still exists and its `updatedAt` equals its `createdAt`, the activity is deleted, the version's remaining activities close up to 0..n-1 (offset first), and `syncActivityMediaUsage` runs for its key; otherwise it is left and reported with reason `changed since` (or `gone` when the activity no longer exists) (D9)
- a `title` row: when the version's title still equals `newTitle`, it is set back to `previousTitle` by raw SQL and the version's remaining cover (if any) gets `fallback` = `coverFallback(previousTitle)`; otherwise left and reported `changed since` (D9, D13)
- a restored change row is deleted; a left one stays (D9)
- every version restore touched gets `contentHash` and `estimatedSeconds` recomputed by raw SQL; `updatedAt` is not set (D3)

**Tests:**
- `restore removes untouched covers and puts titles back, hashes as before` — D9, D3

```ts
it('restore removes untouched covers and puts titles back, hashes as before', async () => {
  const order = { orderBy: { position: 'asc' as const } }
  const before = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: draftId }, include: { activities: order } })
  await applyProgram(s.programId, [{ lessonId: s.lessonIds[0], title: 'Grace Upon Grace', designId: 'vine', mediaId: null }])
  const r = await restoreBackfill({ programId: s.programId })
  expect(r.left).toEqual([])
  const after = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: draftId }, include: { activities: order } })
  expect(after.title).toBe('Day 1')
  expect(after.activities.map((a) => [a.id, a.position])).toEqual(before.activities.map((a) => [a.id, a.position]))
  expect(after.contentHash).toBe(hashLessonContent({ title: 'Day 1', activities: before.activities }))
  expect(await prisma.lessonCoverBackfillChange.count({ where: { lessonVersionId: draftId } })).toBe(0)
})
```

- `restore leaves a cover or title a leader changed since, and reports it` — D9

```ts
it('restore leaves a cover or title a leader changed since, and reports it', async () => {
  await applyProgram(s.programId, [{ lessonId: s.lessonIds[0], title: 'Grace Upon Grace', designId: 'vine', mediaId: null }])
  const cover = await prisma.contentActivity.findFirstOrThrow({ where: { lessonVersionId: draftId, kind: 'cover' } })
  await prisma.contentActivity.update({ where: { id: cover.id }, data: { title: 'Cover sheet' } }) // bumps updatedAt
  await prisma.lessonVersion.update({ where: { id: draftId }, data: { title: 'Leader Renamed' } })
  const r = await restoreBackfill({ lessonId: s.lessonIds[0] })
  expect(r.left).toEqual(expect.arrayContaining([
    { lessonVersionId: draftId, kind: 'cover', reason: 'changed since' },
    { lessonVersionId: draftId, kind: 'title', reason: 'changed since' },
  ]))
  expect(await prisma.contentActivity.findUnique({ where: { id: cover.id } })).not.toBeNull()
  expect((await prisma.lessonVersion.findUniqueOrThrow({ where: { id: draftId } })).title).toBe('Leader Renamed')
})
```

- [ ] **Step 1: Write the listed tests** (same seed as Task 6's test)
- [ ] **Step 2: Run `cd server && npx vitest run test/lesson-covers-backfill-restore.test.ts`, watch them fail**
- [ ] **Step 3: Implement `restoreBackfill` to the Behaviour**
- [ ] **Step 4: Run it, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-covers-everywhere): restore what the lesson covers backfill wrote`

### Task 8: Run once on boot, the CLI, and the contract freeze
App: server
Phase: 2
Recipe: /api
Decisions: D7, D8, D9, D10

> build-time risk (F2): measure the run on local data — the summary carries `durationMs` and each program line its duration; note the local totals in the report.

**Files:**
- Modify: `server/src/services/lesson-covers-backfill.ts` — adds `runBackfill`
- Create: `server/src/jobs/lesson-covers-backfill.ts` — `runLessonCoversBackfillOnce`, `startLessonCoversBackfillJob`
- Modify: `server/src/index.ts:628-650` — start the job in the `listen` callback when `NODE_ENV === 'production'`
- Create: `server/src/scripts/lesson-covers-backfill.ts` — the CLI and `parseBackfillArgs`
- Modify: `server/package.json` — script `"data:lesson-covers": "tsx src/scripts/lesson-covers-backfill.ts"`
- Test: `server/test/lesson-covers-backfill-run.test.ts`

**Interfaces:**
- Consumes: `planProgram`, `askClaude` — Task 5; `applyProgram` — Task 6; `restoreBackfill` — Task 7; `prisma.dataJob` — Task 4.
- Produces: `runBackfill` — takes `{ mode: 'dry-run' | 'apply'; programIds?: string[]; send?: (prompt: string) => Promise<string>; log?: (line: string) => void }`, returns `{ programs: { programId: string; covers: number; titles: number; degraded: boolean; failed: boolean; durationMs: number; choices: LessonChoice[] }[]; durationMs: number }`.
- Produces: `LESSON_COVERS_JOB` — the string `lesson-covers-backfill`; `LESSON_COVERS_LOCK_KEY` — the number `1281574466`.
- Produces: `runLessonCoversBackfillOnce` — takes optional deps `{ run?: typeof runBackfill }`, returns `'done' | 'already-done' | 'lock-held'`; never throws.
- Produces: `startLessonCoversBackfillJob` — no arguments, starts `runLessonCoversBackfillOnce` without awaiting it.
- Produces: `parseBackfillArgs` — takes argv strings, returns `{ mode: 'dry-run' | 'apply' | 'restore'; programId?: string; lessonId?: string }`.

**Behaviour:**
- `runBackfill` walks programs ordered by id (or `programIds`), for each: `planProgram`, skip when no lesson needs a cover or a title, `askClaude`, then in `apply` mode `applyProgram`; `dry-run` writes nothing and opens no locking transaction (D7, D9)
- a program whose `applyProgram` throws is logged, marked `failed`, and the run continues (D10)
- one log line per program, `[lesson-covers] <programId> covers <n> titles <n> <ms>ms` with ` degraded` or ` failed` appended when so; then a summary line `[lesson-covers] done: programs <n>, covers <n>, titles <n>, degraded <ids or none>, failed <ids or none>, <ms>ms` (D7, D10)
- `runLessonCoversBackfillOnce`: `already-done` when the `lesson-covers-backfill` row has `finishedAt`; else `pg_try_advisory_lock(1281574466)` on its own `pg` connection as `jobs/memo-maintenance.ts:93-125` does (`lock-held` if not acquired), re-check the marker, upsert `startedAt`, `runBackfill({ mode: 'apply' })`, write `finishedAt` and `summary` `{ programs, covers, titles, degraded: [ids], failed: [ids], durationMs }`, unlock in `finally`; an unexpected error logs `[lesson-covers] error: …`, leaves the row unfinished (next boot retries) and is never thrown (D7, D10)
- `index.ts`: in `app.listen`'s callback beside the other jobs, when `NODE_ENV === 'production'`, dynamic-import the job and call `startLessonCoversBackfillJob()` with its neighbours' `.catch` shape, never awaited; staging's image is production too, so it runs there first (D7, D8)
- CLI (errors as the test pins): dry run prints per lesson `position: <old title> → <new title or "(kept)">, <design> <picture key>`; `--apply` runs `runBackfill`; `--restore` runs `restoreBackfill` and prints restored counts and every left row; it never touches the `data_jobs` marker; its header comment documents usage locally and as `node dist/scripts/lesson-covers-backfill.js` on staging/production, as `migrate-cover-designs.ts:1-21` does (D7, D9)
- the last step records the contract freeze on the manifest (REFERENCE §Contract and the contract freeze)

**Tests:**
- `the boot run skips when the marker is finished` — D7

```ts
it('the boot run skips when the marker is finished', async () => {
  await prisma.dataJob.upsert({ where: { name: LESSON_COVERS_JOB }, create: { name: LESSON_COVERS_JOB, finishedAt: new Date() }, update: { finishedAt: new Date() } })
  const run = vi.fn()
  expect(await runLessonCoversBackfillOnce({ run })).toBe('already-done')
  expect(run).not.toHaveBeenCalled()
})
```

- `the boot run applies once and records its summary` — D7

```ts
it('the boot run applies once and records its summary', async () => {
  await prisma.dataJob.deleteMany({ where: { name: LESSON_COVERS_JOB } })
  const run = vi.fn().mockResolvedValue({ programs: [{ programId: 'p', covers: 2, titles: 1, degraded: true, failed: false, durationMs: 5, choices: [] }], durationMs: 7 })
  expect(await runLessonCoversBackfillOnce({ run })).toBe('done')
  expect(run).toHaveBeenCalledWith(expect.objectContaining({ mode: 'apply' }))
  const job = await prisma.dataJob.findUniqueOrThrow({ where: { name: LESSON_COVERS_JOB } })
  expect(job.finishedAt).not.toBeNull()
  expect(job.summary).toEqual({ programs: 1, covers: 2, titles: 1, degraded: ['p'], failed: [], durationMs: 7 })
})
```

- `a second instance skips while the lock is held` — D7

```ts
it('a second instance skips while the lock is held', async () => {
  await prisma.dataJob.deleteMany({ where: { name: LESSON_COVERS_JOB } })
  const held = new pg.Client({ connectionString: process.env.DIRECT_URL || process.env.DATABASE_URL })
  await held.connect()
  await held.query('SELECT pg_advisory_lock($1)', [LESSON_COVERS_LOCK_KEY])
  try {
    expect(await runLessonCoversBackfillOnce({ run: vi.fn() })).toBe('lock-held')
  } finally {
    await held.query('SELECT pg_advisory_unlock($1)', [LESSON_COVERS_LOCK_KEY])
    await held.end()
  }
})
```

- `dry run writes nothing; apply writes covers` — D7, D9

```ts
it('dry run writes nothing; apply writes covers', async () => {
  const send = vi.fn().mockResolvedValue('not json') // degraded: middle covers, no titles
  const dry = await runBackfill({ mode: 'dry-run', programIds: [s.programId], send })
  expect(dry.programs[0].degraded).toBe(true)
  expect(await prisma.contentActivity.count({ where: { kind: 'cover', lessonVersion: { lesson: { programId: s.programId } } } })).toBe(0)
  const applied = await runBackfill({ mode: 'apply', programIds: [s.programId], send })
  expect(applied.programs[0].covers).toBeGreaterThan(0)
})
```

- `parseBackfillArgs reads the modes and refuses bad combinations` — D9

```ts
it('parseBackfillArgs reads the modes and refuses bad combinations', () => {
  expect(parseBackfillArgs([])).toEqual({ mode: 'dry-run' })
  expect(parseBackfillArgs(['--apply', '--program', 'p1'])).toEqual({ mode: 'apply', programId: 'p1' })
  expect(parseBackfillArgs(['--restore', '--lesson', 'l1'])).toEqual({ mode: 'restore', lessonId: 'l1' })
  expect(() => parseBackfillArgs(['--apply', '--restore'])).toThrow('Pass --apply or --restore, not both')
  expect(() => parseBackfillArgs(['--apply', '--lesson', 'l1'])).toThrow('--lesson works with --restore only')
})
```

- [ ] **Step 1: Write the listed tests** (marker row cleaned in `afterEach`)
- [ ] **Step 2: Run `cd server && npx vitest run test/lesson-covers-backfill-run.test.ts`, watch them fail**
- [ ] **Step 3: Implement `runBackfill`, the job file, the `index.ts` start, the CLI and the npm script to the Behaviour**
- [ ] **Step 4: Run it, then `cd server && npx tsc --noEmit` and the whole suite, watch them pass**
- [ ] **Step 5: Dry-run `npm run data:lesson-covers` on a reachable local database, note durations (F2); never `--apply`**
- [ ] **Step 6: Commit** — `feat(lesson-covers-everywhere): run the lesson covers backfill once on boot, with a CLI`
- [ ] **Step 7: Freeze the contract** — `node "$BUILDER_DIR/scripts/advance.mjs" docs/features/lesson-covers-everywhere --set "contract=frozen <YYYY-MM-DD>" --commit "chore(lesson-covers-everywhere): contract frozen"`

### Task 9: iPhone counts no cover as lesson content
App: iphone
Phase: 3
Recipe: test-driven-development
Decisions: D15

**Files:**
- Modify: `iphone/MakeReady/State/Models/ContentActivityModels.swift` — `ActivitySummary.isCover` and `[ActivitySummary].withoutCover`
- Modify: `iphone/MakeReady/Pages/Manage/Program/ProgramHomePage.swift:83-85` — the publish guard reads a static `lessonsWithoutActivities(in:)`
- Modify: `iphone/MakeReady/Components/Card/CardData.swift:363` — `CardLessonData.contentActivities` and `isPlanningReady`
- Modify: `iphone/MakeReady/Components/Card/CardLesson.swift:59-80` — the planning state reads them
- Modify: `iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeMapper.swift:61` — `lessonSortEnabled`
- Test: `iphone/MakeReadyCaptureTests/ProgramActionsPublishTests.swift` — the guard and the card rule (existing file; no project change)
- Test: `iphone/MakeReadyCaptureTests/StudyProgramHomeMapperTests.swift` — the sort rule (existing file)

**Interfaces:**
- Consumes: the wire's `activities[].kind` — `"cover"` for a cover (SPEC §Contract row 5).
- Produces: `ActivitySummary.isCover` — Bool, `kind == "cover"`; `Array<ActivitySummary>.withoutCover` — the same array without covers.
- Produces: `ProgramHomePage.lessonsWithoutActivities(in:)` — static, takes `[Lesson]`, returns the lessons whose `activities.withoutCover` is empty.
- Produces: `CardLessonData.contentActivities` — `[LessonActivityData]` without those whose `type` is `cover` (case-insensitive); `CardLessonData.isPlanningReady` — Bool, `contentActivities` non-empty and every one `isConfigured`.

**Behaviour:**
- the publish guard and its message count lessons with no non-cover activity (D15)
- `CardLesson`'s planning state uses `contentActivities` for the ready colour (`isPlanningReady`), the "Select activities" check and the activity list it shows; lesson mode is unchanged (D15)
- each place that builds a planning-mode `CardLessonData` passes the activity's kind or raw type in `LessonActivityData.type`; where a builder maps through a legacy type enum with no cover case, it drops cover activities before mapping (D15)
- `lessonSortEnabled` is true for a lesson with two or more non-cover activities (D15)

**Tests:**
- `testPublishGuardCountsACoverOnlyLessonAsEmpty` — D15

```swift
func testPublishGuardCountsACoverOnlyLessonAsEmpty() {
    let coverOnly = lesson(id: "l1", kinds: ["cover"])
    let withText = lesson(id: "l2", kinds: ["cover", "text"])
    XCTAssertEqual(ProgramHomePage.lessonsWithoutActivities(in: [coverOnly, withText]).map(\.id), ["l1"])
}
```

- `testPlanningCardIsNotReadyWithOnlyACover` — D15

```swift
func testPlanningCardIsNotReadyWithOnlyACover() {
    let cover = LessonActivityData(icon: "photo", type: "cover", title: "Cover sheet")
    let read = LessonActivityData(icon: "book", type: "READ", title: "Romans 1")
    XCTAssertTrue(CardLessonData(id: "c", day: 1, activities: [cover]).contentActivities.isEmpty)
    XCTAssertFalse(CardLessonData(id: "c", day: 1, activities: [cover]).isPlanningReady)
    XCTAssertEqual(CardLessonData(id: "c", day: 1, activities: [cover, read]).contentActivities.map(\.title), ["Romans 1"])
}
```

- `testLessonSortNeedsTwoNonCoverActivities` — D15

```swift
func testLessonSortNeedsTwoNonCoverActivities() {
    let s = state(input(program(), lessons: [lesson(id: "a", kinds: ["cover", "text"]), lesson(id: "b", kinds: ["cover", "text", "poll"])]))
    XCTAssertEqual(s.lessonSortEnabled, [false, true])
}
```

(`lesson(id:kinds:)`: a test helper building a `Lesson` with `ActivitySummary`s of those kinds, as `StudyProgramHomeMapperTests.swift:60` does.)

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd iphone && xcodebuild test -project MakeReady.xcodeproj -scheme MakeReady -destination 'platform=iOS Simulator,name=<your builder-* simulator>' -only-testing:MakeReadyCaptureTests/ProgramActionsPublishTests -only-testing:MakeReadyCaptureTests/StudyProgramHomeMapperTests`, watch them fail** — missing members
- [ ] **Step 3: Implement the Behaviour in the five files**
- [ ] **Step 4: Run the same command, then `cd iphone && swiftlint`, watch them pass**
- [ ] **Step 5: Commit** — `fix(lesson-covers-everywhere): iPhone counts no cover as lesson content`

### Task 10: Web leader app counts no cover as lesson content
App: client
Phase: 4
Recipe: /store
Decisions: D15

**Files:**
- Create: `client/resources/js/islands/leader-app/stores/lesson-content.ts` — `isCoverActivity`, `contentActivityCount`
- Modify: `client/resources/js/islands/leader-app/stores/leader-program.store.ts:59-75,196-210,279` — `kind` on `ApiActivity` and `LeaderActivity`, carried by `mapActivity`
- Modify: `client/resources/js/islands/leader-app/stores/leader-enrollment-schedule.store.ts:20,119,136,631` — `kind` on the raw and mapped scheduled activity; `lessonActivityCount` uses `contentActivityCount`
- Modify: `client/resources/js/islands/leader-app/components/program-home-modal.vue:334-336` — `lessonsWithoutActivities` uses `contentActivityCount`
- Test: `client/resources/js/islands/leader-app/stores/lesson-content.test.ts`

**Interfaces:**
- Consumes: the wire's `activities[].kind` (SPEC §Contract row 5).
- Produces: `isCoverActivity` — takes `{ kind?: string | null }`, returns true when `kind === 'cover'`; `contentActivityCount` — takes a list of such, returns how many are not covers.
- Produces: `LeaderActivity.kind` and `ScheduledActivityRow.kind` — `string | null`, the wire's `kind` or null.

**Behaviour:**
- `mapActivity` and `mapScheduledActivity` copy the wire's `kind` (null when absent) (D15)
- the program home publish guard lists lessons whose `contentActivityCount(l.activities)` is 0; its copy is unchanged (D15)
- `lessonActivityCount` returns `contentActivityCount` of the schedule's activities (D15)

**Tests:**
- `a cover-only lesson has no content activities` — D15

```ts
it('a cover-only lesson has no content activities', () => {
  expect(contentActivityCount([{ kind: 'cover' }])).toBe(0)
  expect(contentActivityCount([{ kind: 'cover' }, { kind: 'text' }, { kind: null }])).toBe(2)
  expect(isCoverActivity({ kind: 'cover' })).toBe(true)
  expect(isCoverActivity({})).toBe(false)
})
```

- `mapActivity carries the wire kind` — D15

```ts
it('mapActivity carries the wire kind', () => {
  expect(mapActivity({ id: 'a1', kind: 'cover' } as ApiActivity).kind).toBe('cover')
  expect(mapActivity({ id: 'a2' } as ApiActivity).kind).toBeNull()
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd client && npx vitest run resources/js/islands/leader-app/stores/lesson-content.test.ts`, watch them fail**
- [ ] **Step 3: Implement the Behaviour in the four files**
- [ ] **Step 4: Run it, then `cd client && npm test && npm run guard`, watch them pass** — report the guard's delta
- [ ] **Step 5: Commit** — `fix(lesson-covers-everywhere): web leader app counts no cover as lesson content`
