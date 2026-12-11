# Lesson cover — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** A leader switches on a themed cover sheet for a lesson on Edit lesson; it is always the lesson's first page, edited in place without drag, and members see it first.

**Architecture:** The server adds a `cover` activity kind with its zod schema, keeps at most one per lesson version at position 0 on create and reorder, owns its `fallback`, and keeps it out of templates, import and export; search reads its texts. The contract freezes there. The iPhone then gets three d2m-built views (Edit lesson, CoverThemePicker, CoverPage with its editor tool strip), decodes the kind, wires Edit lesson's toggle and theme with one ordered save, keeps every reorder cover-first, and draws the cover in the player, rail, sort cards and editor.

**Tech Stack:** server — Express + zod + Prisma, Vitest + supertest, an Atlas hand migration; iphone — Swift 5 / SwiftUI (iOS 17), `@Observable` + Actions, XCTest in MakeReadyCaptureTests, d2m (handover lane).

**Spec:** `docs/features/lesson-cover/SPEC.md`

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(lesson-cover): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–4 | A lesson version can hold one `cover`, always first; templates, import and export keep covers out; search reads them. The contract freezes |
| 2 | iphone | 5–6 | d2m has built Edit lesson with the Cover sheet toggle and theme picker, and the CoverPage with its editor tool strip |
| 3 | iphone | 7–9 | The app decodes covers, saves the toggle and theme from Edit lesson, and every reorder keeps the cover first |
| 4 | iphone | 10–11 | The cover is drawn in the player, rail and sort cards, and edited in the editor's cover mode |

---

### Task 1: the `cover` kind and what reads it
App: server
Phase: 1
Recipe: test-driven-development · tiny
Decisions: D2, D5, D6, D7, D15

**Files:**
- Modify: `server/src/services/activity-document.ts:13` — `cover` joins `ACTIVITY_KINDS`; `:257` `CONTENT_BY_KIND.cover`; `:436` `documentText`; `:476` `estimateDocumentSeconds`
- Test: `server/src/services/__tests__/activity-document.test.ts` — the cases below

**Interfaces:**
- Produces: `ACTIVITY_KINDS` includes `'cover'`; `parseActivityDocument(input, 'cover')` validates the §Contract content; `documentText` and `estimateDocumentSeconds` read it

The frozen content shape (SPEC §Contract, verbatim):

```ts
content: {
  type: "cover",
  theme: "middle" | "top" | "center" | "bottom",
  eyebrow:  { text: string | null, font?: FontKey, color?: Hex },  // null = automatic "DAY n" (D7); ≤ 60 chars
  title:    { font?: FontKey, color?: Hex },                      // no text: it is the lesson title (D8)
  subtitle: { text: string, font?: FontKey, color?: Hex },        // "" allowed; ≤ 160 chars
}
```

**Behaviour:**
- every object is `.passthrough()`; `font` uses the existing `fontKey`, `color` the existing `hex` (SC1)
- `eyebrow.text` is null or 1–60 characters; `subtitle.text` is 0–160 characters (D7, §Contract)
- a `cover` document whose `actions` is non-empty is refused 400 VALIDATION with `actions: a cover has no actions` (§Contract)
- `documentText` of a cover is the typed eyebrow (when not null) then the subtitle, newline-joined, empty strings dropped (D15)
- `estimateDocumentSeconds` of a cover is 3 (D15)

**Tests:**
- `a cover validates for each theme and with a null or typed eyebrow` (D5, D7)

```ts
const cover = (content: Record<string, unknown> = {}, extra: Record<string, unknown> = {}) => ({
  schemaVersion: 1, kind: 'cover', background: { color: '#1C1C1E' }, actions: [], chrome: { topAction: 'none' },
  fallback: { title: 'Day 1', body: 'Update the app to see this.' },
  content: { type: 'cover', theme: 'middle', eyebrow: { text: null }, title: {}, subtitle: { text: '' }, ...content },
  ...extra,
})
it('a cover validates for each theme and with a null or typed eyebrow', () => {
  for (const theme of ['middle', 'top', 'center', 'bottom']) expect(parseActivityDocument(cover({ theme }), 'cover').ok).toBe(true)
  expect(parseActivityDocument(cover({ eyebrow: { text: 'WEEK ONE', font: 'serif', color: '#FFFFFF' } }), 'cover').ok).toBe(true)
  expect(parseActivityDocument(cover({ theme: 'left' }), 'cover').ok).toBe(false)
})
```

- `cover limits and actions are refused` — 61-char eyebrow, 161-char subtitle, an empty-string eyebrow, a bad font and a non-empty actions list all fail (D7, §Contract)

```ts
it('cover limits and actions are refused', () => {
  expect(parseActivityDocument(cover({ eyebrow: { text: 'x'.repeat(61) } }), 'cover').ok).toBe(false)
  expect(parseActivityDocument(cover({ eyebrow: { text: '' } }), 'cover').ok).toBe(false)
  expect(parseActivityDocument(cover({ subtitle: { text: 'x'.repeat(161) } }), 'cover').ok).toBe(false)
  expect(parseActivityDocument(cover({ subtitle: { text: 'x'.repeat(160) } }), 'cover').ok).toBe(true)
  expect(parseActivityDocument(cover({ title: { font: 'comic' } }), 'cover').ok).toBe(false)
  const withAction = cover({}, { actions: [{ id: 'a', kind: 'openUrl', label: 'Go', placement: 'inline', payload: {} }] })
  expect(parseActivityDocument(withAction, 'cover')).toMatchObject({ ok: false, code: 'VALIDATION', error: 'actions: a cover has no actions' })
})
```

- `a cover keeps unknown keys` (§Contract)

```ts
it('a cover keeps unknown keys', () => {
  const r = parseActivityDocument(cover({ extra: 1, subtitle: { text: 'S', glow: true } }), 'cover')
  expect(r.ok && r.document.content.extra).toBe(1)
  expect(r.ok && r.document.content.subtitle.glow).toBe(true)
})
```

- `documentText and the estimate read a cover` (D15)

```ts
it('documentText and the estimate read a cover', () => {
  expect(documentText(cover({ eyebrow: { text: 'WEEK ONE' }, subtitle: { text: 'Grace' } }))).toBe('WEEK ONE\nGrace')
  expect(documentText(cover({ subtitle: { text: 'Grace' } }))).toBe('Grace')
  expect(documentText(cover())).toBe('')
  expect(estimateDocumentSeconds(cover())).toBe(3)
})
```

- [ ] **Step 1: Write the listed tests** in `activity-document.test.ts`
- [ ] **Step 2: Run `cd server && npx vitest run src/services/__tests__/activity-document.test.ts`, watch them fail**
- [ ] **Step 3: Implement the Behaviour in `activity-document.ts`** — the actions rule belongs where `kind` is known (after the envelope parses), with the exact message above
- [ ] **Step 4: Run the same command, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-cover): the cover activity kind`

### Task 2: a cover is unique, first and owns its fallback
App: server
Phase: 1
Recipe: api
Decisions: D3, D8, D12, D14, D18, D19

**Files:**
- Modify: `server/src/services/lesson-version.service.ts:283-310` `createActivity`, `:322` `replaceActivity`, `:362` `reorderActivities`
- Test: `server/test/lesson-cover.test.ts` — new; request tests over `createContentWorld` (pattern `server/test/content-activities-write.test.ts:1-55`)

**Interfaces:**
- Consumes: `ACTIVITY_KINDS` with `'cover'` (Task 1); `withDraftLock`, `assignPositions`, `ContentError`
- Produces: `coverFallback(title)` — exported from `lesson-version.service.ts`; takes the version title (string or null), returns `{ title, body }` per D12 — Task 3 calls it on rename
- Produces: the §Contract rows for create, replace, reorder and delete:

| Contract | Response | Errors |
|---|---|---|
| `POST /api/lesson-versions/:id/activities` (kind `cover`) | 201 `{activity, media}` — the cover at position 0, the rest shifted up | 400 VALIDATION · 409 COVER_EXISTS · 409 NOT_DRAFT / LOCKED · 404 |
| `POST …/activities` (any other kind) | unchanged — appended last | 409 COVER_EXISTS for a second `cover` |
| `PUT /api/content-activities/:id` (cover) | 200 `{activity, media}` | 400 VALIDATION · 409 NOT_DRAFT / LOCKED / CONFLICT · 404 |
| `PATCH /api/lesson-versions/:id/activities/order` | 200 `{activities}` | 400 COVER_NOT_FIRST · existing errors |
| `DELETE /api/content-activities/:id` (cover) | unchanged (positions close up) | unchanged |

**Behaviour:**
- inside `withDraftLock`: a create of kind `cover` on a version that already has one → 409 `COVER_EXISTS` "This lesson already has a cover sheet" (D3)
- a cover is created at position 0 by `assignPositions` with it first and the rest in their order; other kinds append as today (D3)
- create and replace of a cover overwrite `document.fallback` with `coverFallback(version.title)`: title = the version title, or "Cover" when it is null or blank; body = "Update the app to see this." (D12)
- a reorder whose first id is not the version's cover → 400 `COVER_NOT_FIRST` "The cover sheet must stay first"; a version without a cover reorders as today (D3, D19)
- the stored cover title is whatever the client sends; the iPhone sends "Cover sheet" (D18) — no server rule
- a cover publishes and copies like any activity and counts in `contentHash` (D14) — covered by a test, no new code

**Tests:** in `server/test/lesson-cover.test.ts`, with `post`/`put`/`del`/`order`/`rows` helpers as in `content-activities-write.test.ts:37-51` and the `cover()` document from Task 1 (copy it into the file).

```ts
it('a cover is created at position 0 and the rest shift up; a second is 409', async () => {
  const t = (await post(w, v, { kind: 'text', title: 'Text', document: EXAMPLE_TEXT })).body.activity
  const c = await post(w, v, { kind: 'cover', title: 'Cover sheet', document: cover() })
  expect(c.status).toBe(201)
  expect(c.body.activity.position).toBe(0)
  expect((await rows(v)).map(r => [r.id, r.position])).toEqual([[c.body.activity.id, 0], [t.id, 1]])
  const again = await post(w, v, { kind: 'cover', title: 'Cover sheet', document: cover() })
  expect(again.status).toBe(409); expect(again.body.code).toBe('COVER_EXISTS')
})
it('another kind is appended after the cover', async () => {
  const n = (await post(w, v, { kind: 'text', title: 'Later', document: EXAMPLE_TEXT })).body.activity
  expect(n.position).toBe((await rows(v)).length - 1)
  expect((await rows(v))[0].kind).toBe('cover')
})
it('the server writes the cover fallback from the lesson title', async () => {
  await prisma.lessonVersion.update({ where: { id: v }, data: { title: 'Grace' } })
  const id = (await rows(v))[0].id
  const p = await put(w, id, { document: cover({}, { fallback: { title: 'spoof', body: 'spoof' } }) })
  expect(p.status).toBe(200)
  expect(p.body.activity.document.fallback).toEqual({ title: 'Grace', body: 'Update the app to see this.' })
  await prisma.lessonVersion.update({ where: { id: v }, data: { title: null } })
  expect((await put(w, id, { document: cover() })).body.activity.document.fallback.title).toBe('Cover')
})
it('a reorder that does not start with the cover is 400 COVER_NOT_FIRST', async () => {
  const ids = (await rows(v)).map(r => r.id)
  const bad = await order(w, v, [...ids.slice(1), ids[0]])
  expect(bad.status).toBe(400); expect(bad.body.code).toBe('COVER_NOT_FIRST')
  expect((await order(w, v, [ids[0], ...ids.slice(1).reverse()])).status).toBe(200)
})
it('changing a cover\'s kind on replace is 400', async () => {
  const id = (await rows(v))[0].id
  expect((await put(w, id, { document: { ...EXAMPLE_TEXT } })).status).toBe(400)
})
it('deleting the cover closes the positions up', async () => {
  const id = (await rows(v))[0].id
  expect((await del(w, id)).status).toBe(200)
  expect((await rows(v)).map(r => r.position)).toEqual([...Array((await rows(v)).length).keys()])
  expect((await rows(v)).some(r => r.kind === 'cover')).toBe(false)
})
it('two concurrent cover creates make one cover', async () => {
  const [a, b] = await Promise.all([1, 2].map(() => post(w, v2, { kind: 'cover', title: 'Cover sheet', document: cover() })))
  expect([a.status, b.status].sort()).toEqual([201, 409])
})
it('publish carries the cover and the content hash changes with it', async () => {
  // a seeded published lesson (seedPublishedLesson); add a cover to its new draft, publish, and compare hashes
  const before = await publishedHash(w.lessonId)
  await post(w, await draftOf(w.lessonId), { kind: 'cover', title: 'Cover sheet', document: cover() })
  await publish(w)
  const after = await latestPublished(w.lessonId)
  expect(after.contentHash).not.toBe(before)
  expect(after.activities[0].kind).toBe('cover')
})
```

`v` is a fresh draft version per describe block; `v2` a second empty draft; `publishedHash`, `draftOf`, `publish` and `latestPublished` are small helpers over `prisma` and `POST /api/programs/:id/publish` as `server/test/program-publish.test.ts:55-63` does it.

- [ ] **Step 1: Write the listed tests** in the new file
- [ ] **Step 2: Run `cd server && npx vitest run test/lesson-cover.test.ts`, watch them fail**
- [ ] **Step 3: Implement the Behaviour in `lesson-version.service.ts`**, then `docker restart makeready-server`
- [ ] **Step 4: Run the same command, then `npx vitest run test/content-activities-write.test.ts`, watch both pass**
- [ ] **Step 5: Commit** — `feat(lesson-cover): one cover per lesson, always first`

### Task 3: rename follows the cover; templates, import and export keep covers out
App: server
Phase: 1
Recipe: api
Decisions: D12, D17

**Files:**
- Modify: `server/src/services/program-lessons.service.ts:289` `updateLesson` — refresh the draft cover's fallback title in the same `withDraftLock`
- Modify: `server/src/routes/templates.ts:127` — `activityKind` refuses `cover`
- Modify: `server/src/services/program-export.ts:50` import refuses `cover`; `:111` export and `:140-180` preview skip it
- Modify: `server/src/services/lesson-copy.ts:18` — `copyLessonActivities` skips covers
- Test: `server/test/lesson-cover.test.ts` — a second `describe`; `server/test/templates-kind.test.ts`; `server/test/program-export-v2.test.ts`

**Interfaces:**
- Consumes: `coverFallback(title)` (Task 2)

**Behaviour:**
- `updateLesson` writes the draft cover's `document.fallback.title` = `coverFallback(body.title).title` inside the lock that writes the title (SC4, D12)
- template activity create and update with kind `cover` → 400 VALIDATION (D17)
- import of a manifest whose activity has kind `cover` → 400 VALIDATION, error `lessons[position <p>].activities[<i>]: kind "cover" can't be imported` and nothing created (D17)
- export and its preview skip `cover` activities: not in the file, not in `counts.activities` or any other count (D17, D15)
- `copyLessonActivities` copies every activity but a cover, positions still contiguous after the target's last (D17)

**Tests:**

```ts
it('a lesson rename refreshes the draft cover fallback title', async () => {
  await request(app).patch(lessonUrl(w.lessonId)).set('Authorization', bearer(w.leader.token)).send({ title: 'Renamed' })
  expect((await coverRow(w.lessonId)).document.fallback.title).toBe('Renamed')
  await request(app).patch(lessonUrl(w.lessonId)).set('Authorization', bearer(w.leader.token)).send({ title: null })
  expect((await coverRow(w.lessonId)).document.fallback.title).toBe('Cover')
})
```

```ts
it('a template activity of kind cover is 400', async () => {
  const r = await createTemplateActivity(w, { kind: 'cover', title: 'Cover sheet', document: cover() })
  expect(r.status).toBe(400)
})
```

```ts
it('import refuses a cover activity and creates nothing', async () => {
  const before = await prisma.studyProgram.count()
  const res = await importManifest(w, manifestWith([{ kind: 'cover', title: 'Cover sheet', document: cover() }]))
  expect(res.status).toBe(400)
  expect(res.body.error).toBe('lessons[position 1].activities[0]: kind "cover" can\'t be imported')
  expect(await prisma.studyProgram.count()).toBe(before)
})
it('export and its preview skip covers', async () => {
  // the program's draft holds a cover and one text page
  const file = await exportManifest(w, programId)
  expect(file.lessons[0].activities.map((a: { kind: string }) => a.kind)).toEqual(['text'])
  const preview = await previewExport(w, programId)
  expect(preview.counts.activities).toBe(1)
})
```

```ts
it('copyLessonActivities skips a cover', async () => {
  const n = await prisma.$transaction(tx => copyLessonActivities(tx, sourceLessonWithCover, targetVersionId))
  expect(n).toBe(1)
  expect((await rows(targetVersionId)).map(r => r.kind)).not.toContain('cover')
})
```

`coverRow`, `importManifest`, `manifestWith`, `exportManifest` and `previewExport` follow `server/test/program-export-v2.test.ts:14-60`.

- [ ] **Step 1: Write the listed tests** in the three files
- [ ] **Step 2: Run `cd server && npx vitest run test/lesson-cover.test.ts test/templates-kind.test.ts test/program-export-v2.test.ts`, watch the new ones fail**
- [ ] **Step 3: Implement the Behaviour in the four files**, then `docker restart makeready-server`
- [ ] **Step 4: Run the same command, plus `test/program-lessons.test.ts`, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-cover): rename follows the cover; templates, import and export keep covers out`

### Task 4: search reads a cover, and the contract freezes
App: server
Phase: 1
Recipe: REFERENCE §Contract and the contract freeze
Decisions: D15

**Files:**
- Create: `server/atlas/migrations/20261211120000_lesson_cover_search_index.sql` — the hand migration below; `server/atlas/migrations/atlas.sum` rehashed (`cd server/atlas && ../scripts/atlas.sh migrate hash`)
- Modify: `server/src/services/master-search-text.ts:16` — `LESSON_SEARCH_TEXT_SQL`
- Modify: `server/test/master-search-indexes.test.ts:36`, `server/test/master-search-lessons.test.ts:25` — read `_lesson_cover_search_index.sql` for the activity expression
- Modify: `docs/features/lesson-cover/MANIFEST.md` — `contract: frozen <date>` (the last step)
- Test: `server/test/master-search-lessons.test.ts` — the cover case

**Interfaces:**
- Produces: `LESSON_SEARCH_TEXT_SQL` — exactly the index expression below

The migration (SC6; the 20261209210000 pattern — that file is never edited):

```sql
-- lesson-cover SC6: the lesson text index also reads a cover's subtitle and small line. Hand-managed (atlas.hcl skips drop_index).
-- The expression equals LESSON_SEARCH_TEXT_SQL in server/src/services/master-search-text.ts.
DROP INDEX IF EXISTS "content_activities_search_idx";
CREATE INDEX IF NOT EXISTS "content_activities_search_idx" ON "content_activities" USING gin (to_tsvector('english', jsonb_path_query_array("document", '$.content.objects[*].text') || jsonb_path_query_array("document", '$.content.blocks[*].text') || jsonb_path_query_array("document", '$.content.prompt.text') || jsonb_path_query_array("document", '$.content.subtitle.text') || jsonb_path_query_array("document", '$.content.eyebrow.text')));
```

**Behaviour:**
- lesson search finds a lesson by its cover's subtitle and typed small line (D15)
- the query expression and the newest index expression stay character-for-character equal (SC6)

**Tests:**

```ts
it('the index expression matches the query expression', () => {
  expect(findMigration('lesson_cover_search_index')).toContain(normalizeSql(LESSON_SEARCH_TEXT_SQL))
  expect(findMigration('text_activity_search')).toContain(normalizeSql(SEARCH_TEXT.lesson))
})
it('search finds a lesson by its cover subtitle and small line', async () => {
  await post(w, w.draftVersionId, { kind: 'cover', title: 'Cover sheet',
    document: cover({ eyebrow: { text: 'Quillfeather' }, subtitle: { text: 'Marrowlight' } }) })
  expect(await foundIds('marrowlight')).toEqual([w.lessonId])
  expect(await foundIds('quillfeather')).toEqual([w.lessonId])
})
```

- [ ] **Step 1: Write the listed tests** and point `master-search-indexes.test.ts` at the new migration for `activity`
- [ ] **Step 2: Run `cd server && npx vitest run test/master-search-lessons.test.ts test/master-search-indexes.test.ts`, watch them fail**
- [ ] **Step 3: Write the migration, rehash `atlas.sum`, update `LESSON_SEARCH_TEXT_SQL`**, apply it to the local DB, `docker restart makeready-server`
- [ ] **Step 4: Run the same command, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-cover): search reads a cover's texts`
- [ ] **Step 6: Record the freeze** — once phase 1 verifies: `node <builder>/scripts/advance.mjs docs/features/lesson-cover --set "contract=frozen <YYYY-MM-DD>" --commit "chore(lesson-cover): contract frozen"`; no iphone task starts before it

### Task 5: d2m builds Edit lesson with the Cover sheet toggle and the theme picker
App: iphone
Phase: 2
Recipe: REFERENCE §The project's own rules — the d2m-built views rule in the root CLAUDE.md (check, request, wait)
Decisions: D1, D5, D9, D10, D13

**Files:**
- Create: `docs/features/lesson-cover/d2m-edit-lesson.md` — the Interfaces and Behaviour below, D-rows quoted as rulings
- Create (by d2m): `iphone/MakeReadyUI/CoverThemePicker.swift` — new C-### component
- Create or modify (by d2m): the Edit lesson screen — `new:edit-lesson`, or a variant of `iphone/MakeReadyUI/Screens/Fields/EditTextSingleFieldScreen.swift` (d2m's call)
- Modify (by d2m): `iphone/MakeReadyCaptureTests/{ViewRegistry,CaptureFixture}.swift` — capture cases
- Test: `iphone/MakeReadyCaptureTests/EditLessonContractTests.swift` — new; the surface below

**Interfaces:**
- Produces: `CoverTheme` — a String-raw enum in MakeReadyUI, cases `middle`, `top`, `center`, `bottom` in that order (the wire values, D5)
- Produces: `CoverThemePicker` — takes `selected` (a `CoverTheme`), `enabled` (flag, default true) and `onSelect` (callback taking a `CoverTheme`)
- Produces: the Edit lesson screen's `State` gains `coverOn` (flag), `coverTheme` (`CoverTheme`), `coverToggleEnabled` (flag); callbacks `onCoverToggle` (takes a flag) and `onCoverTheme` (takes a `CoverTheme`). Title field, Save, Back and the inline error stay as `EditTextSingleFieldScreen` draws them
- Produces: the D10 confirm is a typed `Route` overlay the container presents — the screen exposes no confirm of its own
- Produces: `EditLessonFixture.state()` — d2m's capture fixture for the screen's default state, returning its `State`

**Behaviour:**
- under the title field: C-164 ToggleField, title "Cover sheet", helper "Adds a cover sheet at the start of this lesson. It always comes first." (D1)
- while `coverOn`, the four 60×95 thumbnails from Figma 4938:45185 sit beneath it, left to right `middle`, `top`, `center`, `bottom`, the selected one outlined white; off, they are not drawn (D1, D5)
- the picker shows `middle` selected for a new cover (D13)

**Tests:**

```swift
func testCoverThemesAreTheFourWireValuesInOrder() {
    XCTAssertEqual(CoverTheme.allCases.map(\.rawValue), ["middle", "top", "center", "bottom"])
}
func testTheEditLessonStateDefaultsToNoCoverAndMiddle() {
    let s = EditLessonFixture.state()   // d2m's fixture for the screen's default state
    XCTAssertFalse(s.coverOn)
    XCTAssertEqual(s.coverTheme, .middle)
}
```

- the toggle copy, the picker's look and its hidden state: d2m's captures and the agent walk (D1, D5)

- [ ] **Step 1: Check that you have the `d2m-channel` MCP tools** — if not, report BLOCKED at once so the build dispatches a general-purpose agent; never hand-edit a handover change instead
- [ ] **Step 2: Write `d2m-edit-lesson.md` and commit it on this branch** — d2m reads it from the branch; this commit and d2m's own are the exception to one commit per task
- [ ] **Step 3: `check_project_change`** for the picker (`new:` component) then the Edit lesson screen; edit a `fast` lane by its rules, send a `handover` lane through `request_project_change` on branch `builder/lesson-cover` with the request doc and `docs/features/lesson-cover/SPEC.md` as references and Figma 4938:45185 for the thumbnails, the picker before the screen
- [ ] **Step 4: `wait_project_change` on each until done, again on `timedOut`** — settle handbacks from SPEC §Decisions, listing each answer in the report
- [ ] **Step 5: Confirm the edits are in this worktree, check each capture against the Behaviour** and send back what differs (F12)
- [ ] **Step 6: Write the contract tests, register the file in the Xcode project, have commit verification pass them and the existing ones** — a failure goes back to d2m
- [ ] **Step 7: Commit what d2m left uncommitted, with the tests** — `feat(lesson-cover): d2m Edit lesson cover toggle and theme picker`; `report_project_change` for a `fast` lane

### Task 6: d2m builds the CoverPage and its editor tool strip
App: iphone
Phase: 2
Recipe: REFERENCE §The project's own rules — the d2m-built views rule in the root CLAUDE.md (check, request, wait)
Decisions: D4, D5, D6, D7, D8, D9

**Files:**
- Create: `docs/features/lesson-cover/d2m-cover-page.md` — the Interfaces and Behaviour below, D-rows quoted as rulings
- Create (by d2m): `iphone/MakeReadyUI/CoverPage.swift` — new C-### component
- Modify (by d2m): the editor's tool strip for a cover (where d2m places it) and `iphone/MakeReadyCaptureTests/{ViewRegistry,CaptureFixture}.swift`
- Test: `iphone/MakeReadyCaptureTests/CoverPageContractTests.swift` — new

**Interfaces:**
- Consumes: `CoverTheme` (Task 5); `ActivityCanvas`'s `Background` (`iphone/MakeReadyUI/ActivityCanvas.swift:31-95`) for the ground
- Produces: `CoverPage` — takes `State`: `theme` (`CoverTheme`), `eyebrow`, `title`, `subtitle` (strings, already resolved), `eyebrowStyle`, `titleStyle`, `subtitleStyle` (each a `CoverPage.TextStyle`: `font`, a font-key string or nil, and `color`, a hex string or nil), `background` (`ActivityCanvas.Background`), `mode` (`CoverPage.Mode`: `player`, `editor`, `thumbnail`); callback `onTapText` (takes a `CoverPage.Slot`: `eyebrow`, `title`, `subtitle`), default no-op
- Produces: `CoverPage.titlePlaceholder` = "Title", `CoverPage.subtitlePlaceholder` = "Subtitle"
- Produces: the cover tool strip — tools `text`, `font`, `colour`, `background`, `theme`, each a callback; no drag, resize, rotate, size, weight, effect, animation or add-object tool (D6)
- Produces: `CoverToolStripFixture.toolIds()` — d2m's capture fixture; returns the strip's tool ids in order

**Behaviour:**
- the theme alone sets each text's position, alignment, size and weight, per Figma 4938:45185: `middle` left-aligned, vertically centred, eyebrow above title · `top` title and subtitle top-left, eyebrow bottom-left · `center` title and subtitle centred, eyebrow bottom-centre · `bottom` eyebrow top-left, title and subtitle bottom-left (D5)
- an empty `title` shows "Title" in `editor` and `thumbnail` and no title line in `player`; an empty `subtitle` shows "Subtitle" in `editor` and nothing in `player` and `thumbnail` (D8)
- nothing on a cover can be dragged in any mode (D6)
- unset font and colour draw the default face in `#FFFFFF` (D13)

**Tests:**

```swift
func testPlaceholdersAreTheSpecsWords() {
    XCTAssertEqual(CoverPage.titlePlaceholder, "Title")
    XCTAssertEqual(CoverPage.subtitlePlaceholder, "Subtitle")
}
func testTheToolStripOffersOnlyTheFiveCoverTools() {
    XCTAssertEqual(CoverToolStripFixture.toolIds(), ["text", "font", "colour", "background", "theme"])
}
```

- each theme's layout and each placeholder state per mode: d2m's captures (all four themes × three modes), then the agent walk (F12)

- [ ] **Step 1: Check that you have the `d2m-channel` MCP tools** — if not, report BLOCKED at once
- [ ] **Step 2: Write `d2m-cover-page.md` and commit it on this branch** — with d2m's own, the exception to one commit per task
- [ ] **Step 3: `check_project_change`** for the `new:` CoverPage and the editor tool strip; send a `handover` through `request_project_change` on `builder/lesson-cover`, references: the request doc and the SPEC; Figma 4938:45185
- [ ] **Step 4: `wait_project_change` until done, again on `timedOut`** — settle handbacks from SPEC §Decisions
- [ ] **Step 5: Confirm the edits are in this worktree; check the twelve captures against the Behaviour** and send back what differs (F12)
- [ ] **Step 6: Write the contract tests, register the file, have commit verification pass them** — a failure goes back to d2m
- [ ] **Step 7: Commit what d2m left uncommitted, with the tests** — `feat(lesson-cover): d2m CoverPage and cover tools`; `report_project_change` for a `fast` lane

### Task 7: the app decodes a cover, and its thumbnail key follows title and day
App: iphone
Phase: 3
Recipe: test-driven-development
Decisions: D2, D7, D8, D12, D18, D20

**Files:**
- Create: `iphone/MakeReady/State/Models/CoverContent.swift` — the decoded content and the day line
- Modify: `iphone/MakeReady/State/Models/ActivityDocument.swift:420` `Renderable` gains `.cover(CoverContent)`; the `renderable(from:)` switch decodes kind `cover`; a static `cover(theme:)` builds a new cover's document per D13
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityEntry.swift:18` — `isOpenable` includes `cover`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityThumbnail.swift:32-80` — `renderVersion` 8, `Kind.cover`, the key adds `t` (lesson title) and `d` (day) for a cover
- Test: `iphone/MakeReadyCaptureTests/ActivityDocumentTests.swift`, `ActivityThumbnailTests.swift`

**Interfaces:**
- Consumes: `CoverTheme` (Task 5)
- Produces: `CoverContent` — a struct; `theme` (`CoverTheme`), `eyebrowText` (optional string, `var`), `subtitleText` (string), `eyebrowStyle`, `titleStyle`, `subtitleStyle` (each a `CoverContent.Style`: `font` and `color`, both optional strings, defaulting to nil); a memberwise `init(theme:eyebrowText:subtitleText:)` with the styles defaulted
- Produces: `CoverContent.eyebrowLine(day:)` — takes the 1-based lesson position (optional int), returns the typed text, else "DAY n", else ""
- Produces: `CoverContent.showsTitle(_:)` — takes the lesson title (optional), false for nil, blank or `Day n` (lesson-polish D9)
- Produces: `ActivityDocument.cover(theme:)` — returns the D13 document; `ActivityDocument.coverTitle` = "Cover sheet"
- Produces: `ActivityThumbnail.key(for:width:lessonTitle:day:)` — the two new parameters default to nil, so every caller of today compiles

**Behaviour:**
- a `cover` document decodes to `.cover`; a malformed one falls back as any kind does (D2)
- `cover(theme:)`: background `#1C1C1E`, no image, eyebrow `{text: null}`, title `{}`, subtitle `{text: ""}`, `actions: []`, `chrome.topAction` "none", `fallback` {"Cover", "Update the app to see this."} (the server overwrites it, D12) (D13)
- clearing a typed eyebrow stores null (D7)
- the cover key changes with the lesson title and the day; other kinds' keys are unchanged apart from `r=8` (D20)

**Tests:**

```swift
func testACoverDecodesWithItsThemeAndTexts() throws {
    let doc = try decode(#"{"schemaVersion":1,"kind":"cover","background":{"color":"#1C1C1E"},"actions":[],"chrome":{"topAction":"none"},"fallback":{"title":"x","body":"y"},"content":{"type":"cover","theme":"bottom","eyebrow":{"text":null},"title":{"font":"serif"},"subtitle":{"text":"Grace","color":"#FF0000"}}}"#)
    guard case .cover(let c) = doc.renderable else { return XCTFail("not a cover") }
    XCTAssertEqual(c.theme, .bottom); XCTAssertNil(c.eyebrowText); XCTAssertEqual(c.subtitleText, "Grace")
    XCTAssertEqual(c.titleStyle.font, "serif"); XCTAssertEqual(c.subtitleStyle.color, "#FF0000")
}
func testTheDayLineIsAutomaticUnlessTyped() {
    var c = CoverContent(theme: .middle, eyebrowText: nil, subtitleText: "")
    XCTAssertEqual(c.eyebrowLine(day: 3), "DAY 3")
    XCTAssertEqual(c.eyebrowLine(day: nil), "")
    c.eyebrowText = "WEEK ONE"
    XCTAssertEqual(c.eyebrowLine(day: 3), "WEEK ONE")
}
func testATitleOfDayNIsNotShown() {
    XCTAssertFalse(CoverContent.showsTitle(nil)); XCTAssertFalse(CoverContent.showsTitle("  "))
    XCTAssertFalse(CoverContent.showsTitle("Day 4")); XCTAssertTrue(CoverContent.showsTitle("Grace"))
}
func testANewCoverHasTheSpecDefaults() {
    let raw = ActivityDocument.cover(theme: .top).raw
    XCTAssertEqual(raw[path: ["kind"]], .string("cover"))
    XCTAssertEqual(raw[path: ["content", "theme"]], .string("top"))
    XCTAssertEqual(raw[path: ["background", "color"]], .string("#1C1C1E"))
    XCTAssertEqual(raw[path: ["content", "eyebrow", "text"]], .null)
    XCTAssertEqual(raw[path: ["content", "subtitle", "text"]], .string(""))
    XCTAssertEqual(ActivityDocument.coverTitle, "Cover sheet")
    XCTAssertTrue(ActivityEntry.isOpenable("cover"))
}
```

```swift
func testTheCoverKeyChangesWithTitleAndDay() {
    let s = summary(kind: "cover", document: .cover(theme: .middle))
    XCTAssertEqual(ActivityThumbnail.kind(for: s), .cover)
    let k = ActivityThumbnail.key(for: s, lessonTitle: "Grace", day: 2)
    XCTAssertNotEqual(k, ActivityThumbnail.key(for: s, lessonTitle: "Mercy", day: 2))
    XCTAssertNotEqual(k, ActivityThumbnail.key(for: s, lessonTitle: "Grace", day: 3))
    XCTAssertTrue(k.contains("r=8"))
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Have commit verification run them, watch them fail** — or run `xcodebuild test` with `-only-testing:MakeReadyCaptureTests/ActivityDocumentTests -only-testing:MakeReadyCaptureTests/ActivityThumbnailTests` on your own simulator
- [ ] **Step 3: Implement the Behaviour**; register `CoverContent.swift` in `project.pbxproj` beside `ActivityDocument.swift`
- [ ] **Step 4: Run them, watch them pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(lesson-cover): the app reads a cover`

### Task 8: Edit lesson saves the title, the toggle and the theme together
App: iphone
Phase: 3
Recipe: ios-error-surface
Decisions: D1, D9, D10, D11, D13, D18

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/LessonTitleEditModel.swift` — cover draft state, the confirm rule, the ordered save
- Modify: `iphone/MakeReady/UI2/Containers/Programs/LessonTitleEditContainer.swift` — feeds the d2m screen's cover fields, presents the D10 confirm through `/present-overlay`
- Test: `iphone/MakeReadyCaptureTests/LessonTitleEditModelTests.swift`

**Interfaces:**
- Consumes: the Edit lesson screen's `coverOn`, `coverTheme`, `onCoverToggle`, `onCoverTheme` (Task 5); `ActivityDocument.cover(theme:)`, `ActivityDocument.coverTitle` (Task 7); `ActivityActions` create / update / delete
- Produces: `LessonTitleEditModel.init(stored:rename:cover:coverOps:)` — `cover` is the stored cover (`StoredCover?`: activity id, theme, `isDefault` flag), default nil; `coverOps` a `CoverOps` seam (`create(theme)`, `setTheme(activityId, theme)`, `delete(activityId)`, each async throwing), default `CoverOps.noop` — existing tests compile; `StoredCover.init(activityId:theme:isDefault:)`
- Produces: `coverOn`, `coverTheme`, `setCover(_:)` (takes a flag, returns `needsConfirm` true when turning off a non-default cover), `setTheme(_:)`, `canSave(_:)`, `save(_:)` returning the existing `Outcome`
- Produces: `LessonTitleEditModel.removeCoverTitle` = "Remove the cover sheet?", `removeCoverBody` = "Its subtitle and background will be lost.", buttons "Remove" / "Keep"

**Behaviour:**
- Save is on when the title, the toggle or the theme differs from stored and the title is valid by lesson-polish D8 rules (D11)
- turning the toggle on preselects `middle` (D13); a fresh cover on → off → on is created fresh (D10)
- turning off a cover whose `isDefault` is false asks the confirm; Keep leaves it on (D10)
- save order: title PATCH if changed → cover create (`coverTitle`, `cover(theme:)`) / theme update / delete if changed; a failure stops there, shows "Couldn't save the lesson" in the inline error, and the next Save re-sends only what still differs (D11)
- Back discards all three (D11)

**Tests:**

```swift
func testSaveIsOnWhenOnlyTheToggleChanges() {
    let m = LessonTitleEditModel(stored: "Grace", rename: { _ in }, cover: nil, coverOps: .noop)
    XCTAssertFalse(m.canSave("Grace"))
    _ = m.setCover(true)
    XCTAssertTrue(m.canSave("Grace")); XCTAssertEqual(m.coverTheme, .middle)
}
func testTurningOffAnEditedCoverAsksFirst() {
    let edited = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: .init(activityId: "c", theme: .top, isDefault: false), coverOps: .noop)
    XCTAssertTrue(edited.setCover(false))
    let fresh = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: .init(activityId: "c", theme: .top, isDefault: true), coverOps: .noop)
    XCTAssertFalse(fresh.setCover(false))
    XCTAssertEqual(LessonTitleEditModel.removeCoverTitle, "Remove the cover sheet?")
}
func testSaveRunsTitleThenCoverAndRetriesOnlyWhatFailed() async {
    var calls: [String] = []
    var failCreate = true
    let ops = LessonTitleEditModel.CoverOps(
        create: { theme in calls.append("create \(theme.rawValue)"); if failCreate { throw URLError(.timedOut) } },
        setTheme: { _, _ in calls.append("theme") }, delete: { _ in calls.append("delete") })
    let m = LessonTitleEditModel(stored: "Old", rename: { calls.append("rename \($0)") }, cover: nil, coverOps: ops)
    _ = m.setCover(true); m.setTheme(.bottom)
    XCTAssertEqual(await m.save("New"), .failed)
    XCTAssertEqual(calls, ["rename New", "create bottom"])
    failCreate = false
    XCTAssertEqual(await m.save("New"), .saved)
    XCTAssertEqual(calls, ["rename New", "create bottom", "create bottom"])
}
func testATurnedOffCoverIsDeletedAndAThemeChangeIsUpdated() async {
    var calls: [String] = []
    let ops = LessonTitleEditModel.CoverOps(create: { _ in calls.append("create") },
        setTheme: { id, t in calls.append("theme \(id) \(t.rawValue)") }, delete: { calls.append("delete \($0)") })
    let a = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: .init(activityId: "c", theme: .top, isDefault: true), coverOps: ops)
    a.setTheme(.center); _ = await a.save("G")
    let b = LessonTitleEditModel(stored: "G", rename: { _ in }, cover: .init(activityId: "c", theme: .top, isDefault: true), coverOps: ops)
    _ = b.setCover(false); _ = await b.save("G")
    XCTAssertEqual(calls, ["theme c center", "delete c"])
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Have commit verification run them, watch them fail**
- [ ] **Step 3: Implement the model, then the container** — `CoverOps.live` goes through `ActivityActions` on the lesson's draft (loaded first, as `ActivityNewContainer.Actions.live` does at `ActivityNewContainer.swift:163-185`); the confirm is a typed `Route` overlay per `/present-overlay`; a caught error per `/ios-error-surface`
- [ ] **Step 4: Run them, watch them pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(lesson-cover): Edit lesson saves the cover sheet`

### Task 9: Sort, insert and duplicate keep the cover first
App: iphone
Phase: 3
Recipe: test-driven-development
Decisions: D3, D19

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitySortModel.swift:89-125` — rows leave the cover out; save sends it first
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitySlideMenu.swift:81-95` — `order(_:placing:after:)` never places before the cover; the menu offers no Duplicate on a cover
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:2031-2045` — `placeAfterInsertPoint` keeps the cover first
- Test: `iphone/MakeReadyCaptureTests/ActivitySortModelTests.swift`, `ActivitySlideMenuTests.swift`

**Interfaces:**
- Produces: `ActivitySlideMenu.rows(for:)` — takes an `ActivitySummary`, returns the rows; a cover gets "Edit activity" and "Delete activity" only
- Produces: `ActivityOrder.coverFirst(_:coverId:)` — new, in `ActivitySlideMenu.swift`; takes ids and the cover's id (optional), returns the ids with the cover moved to the front

**Behaviour:**
- Sort activities lists only non-cover activities; Save sends `[cover] + rows` (D3)
- every client reorder (slide-menu duplicate, the editor's insert, Sort) passes through `coverFirst` (D3, D19)

**Tests:**

```swift
func testSortHidesTheCoverAndSendsItFirst() async {
    let draft = [cover("c", position: 0), activity("a", key: "ka", position: 1), activity("b", key: "kb", position: 2)]
    var sent: [String]?
    let m = makeModel(draft: draft, reorder: { _, ids in sent = ids })
    _ = await m.load()
    XCTAssertEqual(m.rows.map(\.id), ["a", "b"])
    _ = m.move(from: 1, to: 0)
    _ = await m.save()
    XCTAssertEqual(sent, ["c", "b", "a"])
}
func testCoverFirstMovesTheCoverToTheFront() {
    XCTAssertEqual(ActivityOrder.coverFirst(["a", "c", "b"], coverId: "c"), ["c", "a", "b"])
    XCTAssertEqual(ActivityOrder.coverFirst(["a", "b"], coverId: nil), ["a", "b"])
}
func testACoverOffersNoDuplicate() {
    XCTAssertEqual(ActivitySlideMenu.rows(for: coverSummary()).map(\.label), ["Edit activity", "Delete activity"])
}
```

`makeModel(draft:reorder:)` is the file's existing factory (`ActivitySortModelTests.swift:17`); `cover(_:position:)` and `coverSummary()` build a `ContentActivity` / `ActivitySummary` of kind `cover` with `ActivityDocument.cover(theme: .middle)`.

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Have commit verification run them, watch them fail**
- [ ] **Step 3: Implement the Behaviour in the three files**
- [ ] **Step 4: Run them plus `ActivityNewContainerTests` and `ActivitySortContainerTests`, watch them pass**; `swiftlint`
- [ ] **Step 5: Commit** — `feat(lesson-cover): the cover stays first`

### Task 10: the cover in the player, rail and sort cards
App: iphone
Phase: 4
Recipe: test-driven-development
Decisions: D7, D8, D20

**Files:**
- Modify: `iphone/MakeReady/UI2/Viewer/ActivityViewerMapper.swift:45-66,339` — a `.cover` page with its `CoverPage.State` in `player` mode
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityThumbnail.swift:88-220` — `seed` and `render` draw a cover in `thumbnail` mode; callers pass `lessonTitle` and `day`
- Modify: the rail and sort card callers of `ActivityThumbnail.key` (LessonCard / Sort lessons seeding)
- Test: `iphone/MakeReadyCaptureTests/ActivityViewerMapperTests.swift`, `ActivityThumbnailTests.swift`

**Interfaces:**
- Consumes: `CoverPage`, `CoverPage.State`, `CoverPage.Mode` (Task 6); `CoverContent`, `eyebrowLine(day:)`, `showsTitle(_:)`, `ActivityThumbnail.key(for:width:lessonTitle:day:)` (Task 7)
- Produces: `ActivityViewerMapper.coverState(_:lessonTitle:day:mode:)` — takes a `CoverContent`, the lesson title, the day and the mode, returns `CoverPage.State`

**Behaviour:**
- the day is the lesson's 1-based `Lesson.position` from `AppState` (D20). F11 build-time risk: on a member (enrollment) read, find whether the payload's lesson is in `AppState`; when it is not, stop and report it for `/builder:revise` — never invent the day
- player: title hidden when `showsTitle` is false; empty subtitle hidden (D8)
- the cover is page 1 because it is position 0 — the mapper adds no ordering (D3)

**Tests:**

```swift
func testTheCoverStateResolvesDayAndTitle() {
    let c = CoverContent(theme: .center, eyebrowText: nil, subtitleText: "")
    let s = ActivityViewerMapper.coverState(c, lessonTitle: "Day 2", day: 2, mode: .player)
    XCTAssertEqual(s.eyebrow, "DAY 2"); XCTAssertEqual(s.title, ""); XCTAssertEqual(s.theme, .center)
    XCTAssertEqual(ActivityViewerMapper.coverState(c, lessonTitle: "Grace", day: 2, mode: .player).title, "Grace")
}
func testACoverIsTheFirstPage() {
    let payload = Self.fixture(kinds: ["cover", "text"])
    guard case .cover = ActivityViewerMapper.pages(payload).first?.document.renderable else { return XCTFail("cover not first") }
}
```

- the drawn cover in each surface: the agent walk, every theme (F12)

- [ ] **Step 1: Write the listed tests** — extend `fixture(kinds:)` to build a cover document for kind `cover`
- [ ] **Step 2: Have commit verification run them, watch them fail**
- [ ] **Step 3: Implement the mapper, the thumbnail render and the callers' title and day**
- [ ] **Step 4: Run them, watch them pass**; `swiftlint`
- [ ] **Step 5: Commit** — `feat(lesson-cover): the cover is drawn first everywhere`

### Task 11: the editor's cover mode
App: iphone
Phase: 4
Recipe: present-overlay
Decisions: D6, D7, D8, D9, D10

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Programs/CoverEditModel.swift` — the cover's working copy and what each tool writes
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift` — opens a cover in `CoverPage` `editor` mode with the cover tool strip; the page menu's delete asks the D10 confirm
- Test: `iphone/MakeReadyCaptureTests/CoverEditModelTests.swift` — new

**Interfaces:**
- Consumes: `CoverPage` and the cover tool strip (Task 6); `CoverContent`, `ActivityDocument` (Task 7); `ProgramActions.updateLessonTitle(programId:lessonId:title:)`; the removal copy `LessonTitleEditModel.removeCoverTitle` / `removeCoverBody` (Task 8)
- Produces: `CoverEditModel` — main-actor `@Observable`; `init(document:lessonTitle:)`; `setEyebrow(_:)`, `setSubtitle(_:)`, `setTitle(_:)`, `setFont(_:slot:)`, `setColor(_:slot:)`, `setTheme(_:)`; `document` (the edited `ActivityDocument`), `titleChange` (optional string — the new lesson title to PATCH)

**Behaviour:**
- `setEyebrow("")` stores null; trimmed text otherwise (D7)
- `setTitle` never writes the document; it sets `titleChange`, which the container saves through `updateLessonTitle` (D8)
- `setTheme` changes only `content.theme`; texts, fonts, colours and background are kept (D9)
- the editor offers only the five cover tools and no drag (D6)
- deleting a cover from the page menu asks "Remove the cover sheet?" and deletes at once on Remove (D10)

**Tests:**

```swift
func testThemeSwitchKeepsEverythingElse() {
    let m = CoverEditModel(document: .cover(theme: .middle), lessonTitle: "G")
    m.setSubtitle("Grace"); m.setColor("#FF0000", slot: .subtitle); m.setTheme(.bottom)
    XCTAssertEqual(m.document.raw[path: ["content", "theme"]], .string("bottom"))
    XCTAssertEqual(m.document.raw[path: ["content", "subtitle", "text"]], .string("Grace"))
    XCTAssertEqual(m.document.raw[path: ["content", "subtitle", "color"]], .string("#FF0000"))
}
func testClearingTheEyebrowMakesItAutomaticAgain() {
    let m = CoverEditModel(document: .cover(theme: .middle), lessonTitle: "G")
    m.setEyebrow("WEEK ONE"); XCTAssertEqual(m.document.raw[path: ["content", "eyebrow", "text"]], .string("WEEK ONE"))
    m.setEyebrow("  "); XCTAssertEqual(m.document.raw[path: ["content", "eyebrow", "text"]], .null)
}
func testTheTitleIsALessonRenameNotADocumentEdit() {
    let m = CoverEditModel(document: .cover(theme: .middle), lessonTitle: "Old")
    let before = m.document
    m.setTitle("New")
    XCTAssertEqual(m.titleChange, "New"); XCTAssertEqual(m.document, before)
}
```

- the strip, the inert drag and the delete confirm: the agent walk (D6, D10)

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Have commit verification run them, watch them fail**
- [ ] **Step 3: Implement `CoverEditModel`, then wire the editor** — save the document like any editor change, then the `titleChange`; the confirm is a typed `Route` overlay per `/present-overlay`; a caught error per `/ios-error-surface`; run `/transition-review` on the diff if it touches transitions
- [ ] **Step 4: Run them plus the editor's existing tests, watch them pass**; `swiftlint`
- [ ] **Step 5: Commit** — `feat(lesson-cover): edit a cover in the editor`
