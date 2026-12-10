# Activity preview and edit — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** Text and Bible pages open in a Preview that looks like the member player, switch to editing in place, and a Bible page becomes an ordered stack of passages, notes and spacers.

**Architecture:** The server adds a `flow` shape for `bible` documents beside `canvas`, one pure conversion, a write switch and an undoable script; its second phase freezes the contract. The iPhone then learns to read, lay out and draw flow, d2m builds the editor's Preview/Edit states, and the container is rewired to blocks with every canvas Bible document read as flow.

**Tech Stack:** server — Express, zod, Prisma, PostgreSQL, Atlas, Vitest + supertest, fixture layers. iphone — Swift 5 / SwiftUI, `@Observable` model + Actions, XCTest in MakeReadyCaptureTests, d2m (handover lane).

**Spec:** `docs/features/activity-preview-edit/SPEC.md`

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(activity-preview-edit): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–3 | flow Bible documents validate, convert from canvas and are read by share text, reading time, search and export |
| 2 | server | 4–6 | every write path stores the parsed document, the conversion script and fixtures exist, and the contract is frozen |
| 3 | iphone | 7–9 | flow documents decode, lay out, draw in the player and thumbnails, and have tested block commands |
| 4 | iphone | 10–11 | the editor view has Preview, Edit and the control bar, and text pages use them |
| 5 | iphone | 12–15 | Bible pages are edited as blocks everywhere, with passages, titles and no freeform leftovers |

---

### Task 1: the `flow` Bible content shape validates
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D4, D6, D7, D8, D9, D10, D17, D20, D35

**Files:**
- Modify: `server/src/services/activity-document.ts:33-167, 284-299` — `bibleFlowContent` and the dispatch on `content.type`
- Test: `server/src/services/__tests__/activity-document.test.ts`

**Interfaces:**
- Produces: `parseActivityDocument(input, kind)` — same signature and `ParseResult` — accepting this frozen shape for `bible`:

```
content: {
  type: "flow",
  verticalAlignment: "top" | "center" | "bottom",
  padding: number 16…64,
  blocks: Block[0…40],            // ids unique; at most 10 of kind "scripture"
  passages: BiblePassage[0…40]
}
TextBlock      { id, kind: "text", role?: "eyebrow"|"heading"|"body"|"citation"|"prayer",
                 text, font, weight, size, lineHeight?, tracking?, color, alignment, marks?, highlights? }
ScriptureBlock { id, kind: "scripture", text, font, weight, size, lineHeight? (1–2), color, alignment,
                 startNumber, reference, verseNumbers?: "gutter"|"hidden"|"inline", marks?, highlights? }
SpacerBlock    { id, kind: "spacer", height: number 8…240 }
```

**Behaviour:**
- `bible` picks its schema by `content.type`: `flow` → `bibleFlowContent`, anything else → today's `bibleContent`, so canvas error paths stay as they are; never `z.union` (D17, SC1)
- `blocks` is a discriminated union on `kind`; an unknown kind is refused; every object stays `.passthrough()` (SC1)
- `font`, `weight`, `size`, `color`, `alignment`, `marks`, `highlights` reuse the text object's own schemas, moved into one shared shape (SC1)
- `verticalAlignment`, `padding`, `blocks` and `passages` are all required (D7, D10)
- text `lineHeight` is unbounded, scripture 1–2; `highlights` is valid on both (D35)
- each scripture block, in order, claims the FIRST UNCLAIMED passage that `passageMatchesReference` accepts; none left → `no matching passage` at `blocks.<i>.reference`. The same passage twice needs two entries (D20)
- a claimed passage keeps today's rules: one chapter, `verseStart <= verseEnd`, offsets ordered, `startNumber` equals `verseStart`; unclaimed passages are kept (D20)
- 41 blocks, 11 scripture blocks, 41 passages and a repeated id are refused (D20)
- canvas documents parse exactly as today; `text` pages never accept `flow` (D4, D17)

**Tests:** in a `describe('bible flow')` with builders `textBlock(id, over)`, `scriptureBlock(id, over)` (John 3:16, its `reference` and `startNumber: 16`), `spacer(id, height)`, `passage316`, and `flow(blocks, passages, over)` returning a whole document
- `a flow page with every block kind, extra passages and no blocks at all validates` (D6, D20)

```ts
it('a flow page with every block kind, extra passages and no blocks at all validates', () => {
  const full = flow([textBlock('c', { role: 'citation' }), scriptureBlock('s'), spacer('g', 48)], [passage316, { ...passage316, verseStart: 1, verseEnd: 1 }])
  expect(parseActivityDocument(full, 'bible')).toEqual({ ok: true, document: full })
  expect(parseActivityDocument(flow([], []), 'bible').ok).toBe(true)
})
```

- `the same passage twice needs two passage entries` (D20)

```ts
it('the same passage twice needs two passage entries', () => {
  const two = [scriptureBlock('a'), scriptureBlock('b')]
  expect(parseActivityDocument(flow(two, [passage316, passage316]), 'bible').ok).toBe(true)
  expect(parseActivityDocument(flow(two, [passage316]), 'bible')).toEqual({
    ok: false, code: 'VALIDATION', error: 'content.blocks.1.reference: no matching passage' })
})
```

- `refuses what the limits forbid` — each row fails with its path (D7, D9, D10, D20)

```ts
it.each([
  ['41 blocks', flow(Array.from({ length: 41 }, (_, i) => spacer(`g${i}`, 48)), []), 'content.blocks'],
  ['11 scripture blocks', flow(Array.from({ length: 11 }, (_, i) => scriptureBlock(`s${i}`)), Array(11).fill(passage316)), 'content.blocks'],
  ['41 passages', flow([], Array(41).fill(passage316)), 'content.passages'],
  ['spacer 300', flow([spacer('g', 300)], []), 'content.blocks.0.height'],
  ['padding 8', flow([], [], { padding: 8 }), 'content.padding'],
  ['unknown kind', flow([{ id: 'x', kind: 'quote' }], []), 'content.blocks.0.kind'],
  ['duplicate ids', flow([spacer('g', 48), spacer('g', 48)], []), 'content.blocks.1.id'],
  ['scripture line height 2.5', flow([scriptureBlock('s', { lineHeight: 2.5 })], [passage316]), 'content.blocks.0.lineHeight'],
  ['unknown vertical alignment', flow([], [], { verticalAlignment: 'middle' }), 'content.verticalAlignment'],
  ['cross-chapter', flow([scriptureBlock('s', { reference: crossRef })], [crossPassage]), 'content.passages.0.chapterEnd'],
])('refuses %s', (_name, doc, path) => {
  const r = parseActivityDocument(doc, 'bible')
  expect(r).toMatchObject({ ok: false, code: 'VALIDATION' })
  expect((r as any).error.startsWith(`${path}:`)).toBe(true)
})
```

- `unknown fields and text highlights are kept, and a text page refuses flow` (D4, D35)

```ts
it('unknown fields and text highlights are kept, and a text page refuses flow', () => {
  const doc = flow([textBlock('t', { glow: 'soft', lineHeight: 3, highlights: [{ id: 'h', start: 0, end: 2, noteMarkdown: 'n' }] })], [])
  const r: any = parseActivityDocument(doc, 'bible')
  expect(r.document.content.blocks[0]).toMatchObject({ glow: 'soft', highlights: [{ id: 'h', noteMarkdown: 'n' }] })
  expect(parseActivityDocument({ ...doc, kind: 'text' }, 'text').ok).toBe(false)
})
```

- [ ] **Step 1: Write the listed tests** — in `activity-document.test.ts`; the existing canvas Bible tests stay untouched
- [ ] **Step 2: Run `cd server && npx vitest run src/services/__tests__/activity-document.test.ts`, watch them fail** — `content.type: Invalid literal value`
- [ ] **Step 3: Add `bibleFlowContent` and the dispatch to the Behaviour**
- [ ] **Step 4: Run it and `npx --no-install tsc --noEmit`, watch them pass**
- [ ] **Step 5: Commit** — `feat(activity-preview-edit): validate flow Bible documents`

### Task 2: one pure conversion from canvas to flow, behind the write switch
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D14, D17, D18, D35

**Files:**
- Create: `server/src/services/bible-flow.ts` — `canvasBibleToFlow` and nothing else
- Create: `server/test/fixtures/bible-flow-conversion-cases.json` — the shared cases; the iPhone's Task 7 reads this same file
- Modify: `server/src/services/activity-document.ts:284-299` — the switch in `parseActivityDocument`
- Test: `server/src/services/__tests__/bible-flow.test.ts`, `server/src/services/__tests__/activity-document.test.ts`

**Interfaces:**
- Consumes: `parseActivityDocument` and the flow schema (Task 1)
- Produces: `canvasBibleToFlow` — takes a document object, returns a new document object, never mutates its input
- Produces: the case file — an array of `{ name, input, expected }`, whole documents
- Produces: server env `BIBLE_FLOW_CONVERT_ON_WRITE`, on only when exactly `"true"`, read on each call (SC6)

**Behaviour:** the algorithm, in this order (D18)

```
if kind ≠ "bible" or content.type ≠ "canvas": return the input unchanged
objects   = content.objects where trim(text) ≠ ""
locked(o) = o.role == "scripture" and o.reference has the scriptureReference shape
key(o)    = locked(o) ? { top: 143, absent: 143, center: 507, bottom: 871 }[o.verticalAlignment] : o.transform.y
sort by key, then transform.x, then original index
padding, verticalAlignment = those of the first locked object in this order, else of the first role-"scripture" object,
                             else 32 and "top"; each falls back to 32 / "top" when its own key (inset / verticalAlignment) is absent
block(o)  = every key of o, unknown ones included, minus
            transform, animation, effect, label, listStyle, inset, verticalAlignment
  locked  → kind "scripture"; drop role
  other   → kind "text"; also drop reference, startNumber, verseNumbers; role "scripture" becomes "body";
            size = round(size × transform.scale × 100) / 100
ids       = walking the blocks in page order, an id already emitted gets the lowest suffix -2, -3… not yet emitted
content   = every content key except objects and verticalAnchor, plus type "flow", verticalAlignment, padding,
            blocks, passages (kept, else [])
envelope  = untouched
```

- scripture `size` is copied unscaled: the page ignores that object's transform (D18)
- switch on: a valid canvas `bible` input is converted, validated as flow and returned; over the limits → `VALIDATION`. Off: returned unchanged (D17)
- the canvas rules run first with today's error paths; a malformed canvas is VALIDATION, never a throw (D17)

**Tests:** the case file holds these cases, each a full input and expected document
- `owner example` — citation y 107, locked scripture y 900 (stale) aligned top, note y 500 → citation, scripture, note
- `stale y center` and `stale y bottom` — the scripture sorts at 507 and 871 whatever its y
- `ties` — equal y: lower x first; equal x: array order
- `scale` — size 20, scale 1.333 → 26.66
- `legacy` — scripture without `reference` becomes `text` role `body`; its inset 40 becomes the padding; passages kept
- `empty objects` — whitespace-only text dropped
- `duplicate ids` — `a, a, a-2` → `a, a-2, a-2-2`
- `fields` — highlights with a note, marks, tracking and an unknown `glow` kept; effect, animation, label, listStyle, rotation dropped
- `no objects` — `blocks: []`, padding 32, `top`, passages kept
- `already flow` and `text page` — returned unchanged

```ts
it.each(cases)('converts: $name', ({ input, expected }) => {
  const before = structuredClone(input)
  expect(canvasBibleToFlow(input)).toEqual(expected)
  expect(input).toEqual(before)
  expect(canvasBibleToFlow(canvasBibleToFlow(input))).toEqual(expected)
})
it('every converted Bible case is a valid flow document', () => {
  for (const c of cases.filter((c) => c.expected.kind === 'bible')) {
    expect(parseActivityDocument(c.expected, 'bible'), c.name).toMatchObject({ ok: true })
  }
})
```

- in `activity-document.test.ts`, with `vi.stubEnv` and `vi.unstubAllEnvs` in `afterEach` (D17)

```ts
it('a canvas Bible page is returned unchanged with the switch off and as flow with it on', () => {
  const canvas = cases.find((c) => c.name === 'owner example')!
  expect(parseActivityDocument(canvas.input, 'bible')).toEqual({ ok: true, document: canvas.input })
  vi.stubEnv('BIBLE_FLOW_CONVERT_ON_WRITE', 'true')
  expect(parseActivityDocument(canvas.input, 'bible')).toEqual({ ok: true, document: canvas.expected })
})
it('with the switch on, a malformed canvas and one over 40 objects are validation errors', () => {
  vi.stubEnv('BIBLE_FLOW_CONVERT_ON_WRITE', 'true')
  const { input } = cases.find((c) => c.name === 'owner example')!
  const bad = { ...input, content: { ...input.content, objects: [{ id: 'x' }] } }
  expect(parseActivityDocument(bad, 'bible')).toMatchObject({ ok: false, code: 'VALIDATION' })
  const note = input.content.objects.find((o: any) => o.id === 'note')
  const many = { ...input, content: { ...input.content, objects: Array.from({ length: 41 }, (_, i) => ({ ...note, id: `n${i}` })) } }
  expect(parseActivityDocument(many, 'bible')).toMatchObject({ ok: false, code: 'VALIDATION' })
})
```

- [ ] **Step 1: Write the case file and the listed tests**
- [ ] **Step 2: Run `cd server && npx vitest run src/services/__tests__/bible-flow.test.ts src/services/__tests__/activity-document.test.ts`, watch them fail** — module not found
- [ ] **Step 3: Implement `canvasBibleToFlow`, then the switch**
- [ ] **Step 4: Run the same command and `npx --no-install tsc --noEmit`, watch them pass**
- [ ] **Step 5: Commit** — `feat(activity-preview-edit): convert canvas Bible pages to flow`

### Task 3: share text, reading time, lesson search and export counts read blocks
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D5

**Files:**
- Modify: `server/src/services/activity-document.ts:310-368` — `documentText`, `estimateDocumentSeconds`
- Modify: `server/src/services/master-search-text.ts:13-17` — `LESSON_SEARCH_TEXT_SQL` and the comment naming its migration
- Modify: `server/src/services/lesson-search.ts:46` — `documentTexts`
- Modify: `server/src/services/program-export.ts:177` — `readBlocks`
- Create: `server/atlas/migrations/<timestamp>_bible_flow_search_index.sql` + `server/atlas/migrations/atlas.sum`
- Test: `server/src/services/__tests__/activity-document.test.ts`, `server/test/master-search-indexes.test.ts:30-40,95-115`, `server/test/master-search-lessons.test.ts:17-32`, `server/test/program-export-v2.test.ts:120`

**Interfaces:**
- Consumes: the flow shape (Task 1)
- Produces: `documentText`, `estimateDocumentSeconds`, `LESSON_SEARCH_TEXT_SQL` — unchanged names and types

**Behaviour:**
- `documentText` of a flow page is the `text` of its text and scripture blocks in block order, joined with newlines; spacers add nothing (SC4)
- `estimateDocumentSeconds` treats `flow` like `canvas` (SC4)
- `readBlocks` counts canvas objects plus flow blocks of kind `text` or `scripture` (SC4)
- `LESSON_SEARCH_TEXT_SQL` and `documentTexts` gain the blocks path between the objects and prompt paths, spelled exactly as the index spells it (SC5)
- the migration is hand-managed and new; `20261107221726_text_activity_search_indexes.sql` is never edited (SC5):

```sql
-- activity-preview-edit SC5: the lesson text index also reads flow Bible blocks. Hand-managed (atlas.hcl skips drop_index).
-- The expression equals LESSON_SEARCH_TEXT_SQL in server/src/services/master-search-text.ts.
DROP INDEX IF EXISTS "content_activities_search_idx";
CREATE INDEX IF NOT EXISTS "content_activities_search_idx" ON "content_activities" USING gin (to_tsvector('english', jsonb_path_query_array("document", '$.content.objects[*].text') || jsonb_path_query_array("document", '$.content.blocks[*].text') || jsonb_path_query_array("document", '$.content.prompt.text')));
```

**Tests:**
- `a flow page reads its blocks in order` (SC4) — `flow`, `textBlock`, `scriptureBlock` and `spacer` are Task 1's builders in this file

```ts
it('a flow page reads its blocks in order', () => {
  const doc = flow([textBlock('c', { text: 'John 3:16' }), spacer('g', 48), scriptureBlock('s', { text: 'For God so loved' })], [passage316])
  expect(documentText(doc)).toBe('John 3:16\nFor God so loved')
  expect(estimateDocumentSeconds(doc)).toBe(Math.ceil((6 / READING_WPM) * 60))
  expect(documentPassages(doc)).toEqual([passage316])
})
```

- `search finds text inside a flow Bible page` (SC5) — in `master-search-lessons.test.ts`: publish a lesson with `seedPublishedLesson`, overwrite its activity's `kind` and `document` with a flow page whose note says `marshmallowroot`

```ts
expect(await foundIds('marshmallowroot')).toEqual([pub.lessonId])
```

- the index tests: the `activity` expression is looked up in `_bible_flow_search_index.sql`, `lesson` stays in the old file, and both files run, old then new, wherever a test applies migrations (SC5)

```ts
expect(key === 'activity' ? flowSql : key === 'lesson' ? lessonSql : sql).toContain(`gin (${expr})`)
```

- `export-preview counts flow blocks` (SC4) — give `pv-bible` a flow `content` of text, scripture and spacer blocks beside its existing `passages`

```ts
expect(ok.body.preview.counts).toMatchObject({ scriptureReferences: 3, readBlocks: 4 })
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd server && npx vitest run src/services/__tests__/activity-document.test.ts test/master-search-indexes.test.ts`, watch the new cases fail**; request commit verification for the DB files, watch theirs fail
- [ ] **Step 3: Implement; create the migration, then `cd server/atlas && ../scripts/atlas.sh migrate hash --dir file://migrations`**
- [ ] **Step 4: Run the pure tests and `npx --no-install tsc --noEmit`, watch them pass; commit verification passes the DB files**
- [ ] **Step 5: Commit** — `feat(activity-preview-edit): flow pages are searchable, shared and counted`

### Task 4: template writes and the content import store the parsed document
App: server
Phase: 2
Recipe: test-driven-development
Decisions: D17

**Files:**
- Modify: `server/src/routes/templates.ts:125-134, 197-216, 498-515, 597-613` — store what the parser returned
- Modify: `server/scripts/content-import.ts:200-240` — bundle documents replaced by their parsed form
- Test: `server/test/templates-kind.test.ts`, `server/test/content-import.test.ts`, `server/test/content-activities-write.test.ts`

**Interfaces:**
- Consumes: `parseActivityDocument` with the switch, and the case file `server/test/fixtures/bible-flow-conversion-cases.json` (Task 2)
- Produces: `POST /api/templates`, `POST /api/templates/:id/activities`, `PATCH /api/templates/:id/activities/:activityId` — the stored `document` is the parser's; statuses and errors unchanged

**Behaviour:**
- `checkStarterDocument` still adds the zod issue; the handlers store the parsed document, never `a.document` / `data.document` (D17)
- the PATCH writes a document only when one was sent (D17)
- content-import replaces each lesson activity's document with the parsed one before it is hashed, so the ledger, the row and the hash agree (D17)
- a template activity in a bundle is parsed too; an invalid one is not stored and is reported in `skipped` as `template activity <id>: document does not validate` (D17)
- `lesson-version.service.ts` and `program-export.ts` already store the parsed document: no edit there (D17)

**Tests:** each file stubs `BIBLE_FLOW_CONVERT_ON_WRITE` and unstubs after; `CASE` is the `owner example` case
- `all three template writes store flow when the switch is on` (D17)

```ts
it('all three template writes store flow when the switch is on', async () => {
  vi.stubEnv('BIBLE_FLOW_CONVERT_ON_WRITE', 'true')
  const added = await createTemplateActivity(w, { kind: 'bible', title: 'B', document: CASE.input })
  expect(added.body.document).toEqual(CASE.expected)
  const made = await request(app).post('/api/templates').set('Authorization', bearer(w.leader.token))
    .send({ name: 'Flow', activities: [{ kind: 'bible', orderNumber: 1, title: 'B', document: CASE.input }] })
  expect(made.body.template.activities[0].document).toEqual(CASE.expected)
  const patched = await request(app).patch(`/api/templates/${templateId}/activities/${added.body.id}`)
    .set('Authorization', bearer(w.leader.token)).send({ document: CASE.input })
  expect(patched.status).toBe(200)
  const row = await prisma.lessonTemplateActivity.findUniqueOrThrow({ where: { id: added.body.id } })
  expect(row.document).toEqual(CASE.expected)
  await prisma.lessonTemplate.delete({ where: { id: made.body.template.id } })
})
```

- `a lesson activity create and replace follow the switch` (D17) — in `content-activities-write.test.ts`, with its own create and replace helpers

```ts
expect(createdOff.document).toEqual(CASE.input)
expect(createdOn.document).toEqual(CASE.expected)
expect(replacedOn.document).toEqual(CASE.expected)
```

- `the import stores and hashes the parsed document` (D17) — switch on, a bundle whose first activity is `CASE.input`

```ts
expect(row.document).toEqual(CASE.expected)
expect((await runImport(url, bundle, {})).conflicts).toEqual([])
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Commit verification on the three files, watch them fail** — stored document is the canvas input
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: `cd server && npx --no-install tsc --noEmit`, then commit verification, watch them pass**
- [ ] **Step 5: Commit** — `feat(activity-preview-edit): every write stores the parsed document`

### Task 5: the undoable conversion script and its backups
App: server
Phase: 2
Recipe: REFERENCE §Contract and the contract freeze
Decisions: D14, D16, D18, D19, D20

**Files:**
- Modify: `server/schema/schema.yaml:2716-2765` — model `ActivityDocumentBackup` after `ContentActivity`
- Modify (generated): `server/prisma/schema.prisma`, `server/atlas/.schema.hcl` where tracked
- Create (generated): `server/atlas/migrations/<timestamp>_activity_document_backups.sql` + `atlas.sum`
- Create: `server/src/scripts/convert-bible-flow.ts` — the exported function and a main guard
- Modify: `server/package.json:13` — `"convert:bible-flow": "tsx src/scripts/convert-bible-flow.ts"`, no `dotenv --` prefix
- Test: `server/test/convert-bible-flow.test.ts`

**Interfaces:**
- Consumes: `canvasBibleToFlow` (Task 2), `parseActivityDocument`, `hashLessonContent`
- Produces: `convertBibleFlow` — takes `{ mode: 'dry-run' | 'apply' | 'restore', programIds?, templateIds? }` (the id lists narrow the run, for tests; absent = everything), returns `{ converted, skipped, restored, left, failed, documents }`: four counts, the ids that can't convert, and one report per document with `id`, `table`, `kind`, `blocks`, `dropped` (names), `changedIds`, `removedEmpty` and `outcome`
- Produces: table `activity_document_backups` (SC2); the generated migration must equal this:

```sql
CREATE TABLE "activity_document_backups" ("id" uuid NOT NULL DEFAULT gen_random_uuid(), "sourceTable" character varying NOT NULL, "sourceId" character varying NOT NULL, "kind" character varying NOT NULL, "document" jsonb NOT NULL, "reason" character varying NOT NULL, "createdAt" timestamp NOT NULL DEFAULT now(), PRIMARY KEY ("id"), CONSTRAINT "activity_document_backups_sourceTable_sourceId_key" UNIQUE ("sourceTable", "sourceId"));
```

**Behaviour:**
- dry run by default, stated in the file header; `--apply` and `--restore` are the flags (D19)
- one transaction per program:

```
lock:    SELECT id FROM study_programs WHERE id::text = $1 FOR UPDATE        (publish's own lock)
         then its lesson_versions rows FOR UPDATE, ordered by id
rows:    every content_activities row of kind "bible" with content.type "canvas" in every version of every lesson of
         the program — drafts, published, enrollment-owned, soft-deleted lessons
each:    flow = canvasBibleToFlow(document); validate it as flow
         invalid → add to `failed`, leave the row as canvas, continue
         upsert the original into activity_document_backups (reason "bible-flow"), then write the flow document
after:   for each touched version that is PUBLISHED or has an enrollmentId, set contentHash = hashLessonContent(title ?? "", its rows)
         program drafts keep their stored contentHash
```

- templates: `lesson_template_activities` rows of kind `bible`, one transaction per template, no hash (D19)
- backups hold `sourceTable` `content_activities` or `lesson_template_activities`; rows are addressed by that pair, never by the backup's `id` (SC2)
- `--restore`, same locks: the original goes back only where the row deep-equals `canvasBibleToFlow(backup)`; otherwise `edited since, skipped`, or `gone` when the row is missing. A restored row loses its backup and hashes are recomputed (D19)
- over-limit documents print in their own list at the end and make the exit code 1. F7's build-time risk: whether a real page exceeds the limits is unknown until the owner reads the staging dry run (D16, D20)
- `left` counts canvas Bible rows still stored after the run; `skipped` counts flow Bible rows; other kinds are never read. In a dry run `converted` is what would be (D16)
- no other column is written (D18)

**Pattern:**
- `server/src/scripts/backfill-note-titles.ts:44-62` — exported function + main guard; deployed as `node dist/scripts/convert-bible-flow.js`
- `server/src/services/program-publish.service.ts:133` — the lock, `::text` because ids are uuid or text by database
- `server/test/helpers/content-world.ts` — `seedEnrolledProgram`, `customizeForEnrollment`

**Tests:** each run narrows to the test's own program and template. The world has a published version, a draft, a group-owned version, a soft-deleted lesson and a template, each holding `CASE.input` (the `legacy` case), plus one text page and one flow page; `documentsOf` reads the scope's Bible documents
- `a dry run writes nothing and reports what would be dropped` (D19)

```ts
const r = await convertBibleFlow({ mode: 'dry-run', ...scope })
expect(r).toMatchObject({ converted: 5, skipped: 1, left: 5, failed: [] })   // skipped = the flow page
expect(await documentsOf(scope)).toEqual(before)
expect(await prisma.activityDocumentBackup.count({ where: { sourceId: { in: ids } } })).toBe(0)
```

- `apply converts both tables, backs them up, and publish then sees no change` (D14, D19) — the draft holds the same content as the published version

```ts
const r = await convertBibleFlow({ mode: 'apply', ...scope })
expect(r).toMatchObject({ converted: 5, left: 0 })
expect(await prisma.activityDocumentBackup.count({ where: { sourceId: { in: ids } } })).toBe(5)
expect(await hashOf(publishedId)).toBe(await recomputed(publishedId))
expect(await hashOf(groupOwnedId)).toBe(await recomputed(groupOwnedId))
expect(await hashOf(draftId)).toBe('')
expect((await convertBibleFlow({ mode: 'apply', ...scope })).converted).toBe(0)
await expectPublishToReportNoChange()
```

- `restore returns originals and skips edited and deleted rows` (D19) — edit one converted row, delete another

```ts
const r = await convertBibleFlow({ mode: 'restore', ...scope })
expect(r.restored).toBe(3)
expect(outcomeOf(r, editedId)).toBe('edited since, skipped')
expect(outcomeOf(r, deletedId)).toBe('gone')
expect(await documentOf(publishedRowId)).toEqual(CASE.input)
expect(await hashOf(publishedId)).toBe(await recomputed(publishedId))
```

- `a page over the limits is left as canvas and fails the run` (D20) — 41 text objects

```ts
expect((await convertBibleFlow({ mode: 'apply', ...scope })).failed).toEqual([bigId])
expect((await documentOf(bigId)).content.type).toBe('canvas')
```

- [ ] **Step 1: Add the model; `npm run schema:validate && npm run schema:generate`; `cd atlas && ../scripts/atlas.sh migrate diff activity_document_backups --env local` with `DATABASE_URL` from the config's `agent_walk.env`; `npx prisma generate`** — the migration creates only this table
- [ ] **Step 2: Write the listed tests**
- [ ] **Step 3: Request commit verification, watch `convert-bible-flow.test.ts` fail** — module not found
- [ ] **Step 4: Implement `convertBibleFlow`, the CLI and the npm script**
- [ ] **Step 5: `npm run schema:validate`, `npx --no-install tsc --noEmit`, then commit verification, watch them pass**
- [ ] **Step 6: Commit** — `feat(activity-preview-edit): undoable Bible page conversion script`

### Task 6: fixtures write flow Bible pages; freeze the contract
App: server
Phase: 2
Recipe: test-driven-development
Decisions: D5, D6, D9, D14

**Files:**
- Modify: `server/fixtures/activity-documents.ts:73-88` — `bibleDocument` writes flow; block builders; `canvasBibleDocument` keeps the old shape
- Modify: `server/fixtures/activity-samples.ts:94-109` — the samples' Bible page
- Modify: `server/fixtures/screens/bible-reader.ts:31-60` — `d10Document` becomes flow; `legacyDocument` uses `canvasBibleDocument`
- Test: `server/fixtures/__tests__/bible-screens.db.test.ts`, `server/fixtures/__tests__/activities-screens.db.test.ts:26-36`

**Interfaces:**
- Consumes: the flow shape (Task 1)
- Produces: `textBlock`, `scriptureBlock`, `spacerBlock` — each takes its block's fields with defaults and returns a block; `bibleDocument` — takes blocks, passages and the envelope options plus `padding` (32) and `verticalAlignment` (`top`); `canvasBibleDocument` — today's `bibleDocument` signature and output

**Behaviour:**
- the samples' Bible page, top to bottom: citation "John 3:16", its scripture (verse 16), a note "This is the whole story in one line.", a 48 wu spacer, citation "John 1:3", its scripture (verse 3); two passages, each scripture with `reference`, `startNumber` and translation `ENGKJV` (D6, D9)
- `fixture-bible-1` keeps its text, highlight, sizes, colours and offsets as a citation block then a scripture block (D14)
- `fixture-bible-2` stays canvas on purpose: it is the page the walk converts; a comment says so (D14)
- no unsupported action kind is added to make a stale test pass (D5)

**Tests:**
- `Bible fixtures are valid flow pages, except the one kept for the conversion walk` (D14)

```ts
const byKey = new Map(acts.map((a) => [a.activityKey, a.document as any]))
expect(byKey.get('fixture-bible-1').content).toMatchObject({ type: 'flow', padding: 32, verticalAlignment: 'top' })
expect(byKey.get('fixture-bible-1').content.blocks.map((b: any) => [b.kind, b.text.slice(0, 8)])).toEqual([['text', 'John 3:1'], ['scripture', 'that he ']])
expect(byKey.get('fixture-bible-2').content.type).toBe('canvas')
for (const d of byKey.values()) expect(parseActivityDocument(d, 'bible')).toMatchObject({ ok: true })
```

- `the samples' Bible page is the six-block example` (D6, D9) — replaces the stale placements assertion in the same test

```ts
const bible = acts.find((a) => a.kind === 'bible')!.document as any
expect(bible.content.blocks.map((b: any) => b.role ?? b.kind)).toEqual(['citation', 'scripture', 'body', 'spacer', 'citation', 'scripture'])
expect(bible.content.passages).toHaveLength(2)
expect(parseActivityDocument(bible, 'bible')).toMatchObject({ ok: true })
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Commit verification on the two fixture files, watch them fail** — `type` is `canvas`
- [ ] **Step 3: Implement the builders and pages**
- [ ] **Step 4: `cd server && npx --no-install tsc --noEmit -p fixtures`, then commit verification, watch them pass**
- [ ] **Step 5: Commit** — `feat(activity-preview-edit): fixtures write flow Bible pages`
- [ ] **Step 6: Record the freeze, after the phase verifies** — `node "$BUILDER_DIR"/scripts/advance.mjs docs/features/activity-preview-edit --set "contract=frozen <YYYY-MM-DD>" --head --commit "chore({feature}): contract frozen"`

### Task 7: the app decodes flow pages, converts canvas ones and lays out the stack
App: iphone
Phase: 3
Recipe: test-driven-development
Decisions: D7, D9, D10, D18, D20, D24, D30

**Files:**
- Create: `iphone/MakeReady/State/Models/FlowContent.swift` — the decoded flow page and its passage pairing
- Create: `iphone/MakeReady/State/Models/BibleFlowConversion.swift` — the Swift port of the conversion
- Modify: `iphone/MakeReady/State/Models/ActivityDocument.swift:425-600` — `Renderable.flow`, the `bible` switch, a `flow` accessor
- Modify: `iphone/MakeReady/UI2/Viewer/ActivityViewerMapper.swift:288-325` — the exhaustive switch gets `.flow`, sharing the fallback branch until Task 8
- Modify: `iphone/MakeReady/UI2/Containers/Bible/BibleScripture.swift:255-385` — the stack layout beside today's one-scripture layout
- Modify: `iphone/MakeReady.xcodeproj/project.pbxproj` — the new files
- Test: `iphone/MakeReadyCaptureTests/FlowContentTests.swift`, `BibleStackLayoutTests.swift`

**Interfaces:**
- Consumes: the frozen contract; `server/test/fixtures/bible-flow-conversion-cases.json` (Task 2)
- Produces: `FlowContent` — `verticalAlignment`, `padding`, `blocks`, `passages`, and `passageIndex(ofBlock:)`, the first-unclaimed pairing by block id, nil when none
- Produces: `FlowBlock` — the contract's block fields under the same names, with `kind` (`text` · `scripture` · `spacer`), optional `lineHeight`, `verseNumbers` reading `.inline` when absent, and `rawIndex`, its place in the raw `blocks` array
- Produces: `ActivityDocument.flow` — the `FlowContent` or nil; `ActivityDocument.Renderable.flow`
- Produces: `BibleFlowConversion.flow(from:)` — takes and returns a `JSONValue`; not called by `ActivityDocument` until Task 12
- Produces: `BibleScripture.stack(of:)` — takes a document, returns nil or a `StackLayout`: `frames` (each `id`, `x`, `y` top-left, `width`, `height`, in wu), `contentBottom`, `height`

**Behaviour:**
- an unknown block kind, or a block missing its `id`, is skipped when reading and stays in `raw` (SPEC §Contract, D24)
- style fields decode as leniently as `TextObject`'s; an absent `lineHeight` stays nil (D24)
- `BibleFlowConversion` follows D18's nine rules; an undecodable `reference` counts as none (D18)
- the layout, one function for editor, player and thumbnail (D30):

```
width      = 440 − 2 × padding;  x = padding;  top = 107 + padding;  gap = 16 between blocks, none after the last
height(b)  = spacer → its height;  scripture → today's scriptureHeight measuring;  text → textHeight at its own lineHeight
content    = last block's bottom; with n ≥ 1 inline action rows add 48 + 44n + 24(n − 1)
sum        = content + 85 + padding + (46 when any action is pinned)
page       = max(956, sum);  slack = page − sum
shift      = top 0 · center slack/2 · bottom slack, added to every y and to contentBottom
```

- no blocks → no frames, height 956 (D20, D30)
- F8's build-time risk: the estimated heights are tested against drawn heights over 20 blocks here (D30)

**Pattern:**
- `iphone/MakeReady/UI2/Containers/Bible/BibleScripture.swift:318` — `scriptureHeight`, `textHeight`; generalise their inputs, never copy them
- `iphone/MakeReadyCaptureTests/ProfileStopgapTests.swift:37` — a repository file through `#filePath`
- `iphone/MakeReady.xcodeproj/project.pbxproj:1131` — the four entries a test file needs; after app files run `ruby iphone/scripts/capture-targets.rb`

**Tests:**
- `testEverySharedCaseConvertsAsTheServerDoes` (D18)

```swift
func testEverySharedCaseConvertsAsTheServerDoes() throws {
    for c in try Self.sharedCases() {
        XCTAssertEqual(BibleFlowConversion.flow(from: c.input), c.expected, c.name)
        XCTAssertEqual(BibleFlowConversion.flow(from: c.expected), c.expected, c.name)
    }
}
```

- `testFlowDecodesSkipsUnknownBlocksAndKeepsTheRawJSON` (D24) — text, kind `quote`, scripture, spacer 96, then the same scripture again with a second passage entry

```swift
func testFlowDecodesSkipsUnknownBlocksAndKeepsTheRawJSON() throws {
    let doc = try decode(Fixture.flowWithFutureBlock)
    let flow = try XCTUnwrap(doc.flow)
    XCTAssertEqual(flow.blocks.map(\.kind), [.text, .scripture, .spacer, .scripture])
    XCTAssertEqual(flow.blocks.map(\.rawIndex), [0, 2, 3, 4])
    XCTAssertEqual(flow.blocks[1].verseNumbers, .inline)
    XCTAssertEqual(flow.blocks[2].height, 96)
    XCTAssertEqual([flow.passageIndex(ofBlock: "s1"), flow.passageIndex(ofBlock: "s2")], [0, 1])
    XCTAssertNil(flow.passageIndex(ofBlock: "t1"))
    let back = try JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(doc))
    XCTAssertEqual(back, try JSONDecoder().decode(JSONValue.self, from: Data(Fixture.flowWithFutureBlock.utf8)))
}
```

- `testTheStackPlacesBlocksFromTheClearBand` (D7, D30) — `spacers(heights, …)` builds a flow page of spacers, whose heights are exact

```swift
func testTheStackPlacesBlocksFromTheClearBand() {
    func tops(_ d: ActivityDocument) -> [Double] { BibleScripture.stack(of: d)!.frames.map(\.y) }
    XCTAssertEqual(tops(spacers([100, 40], align: "top")), [139, 255])
    XCTAssertEqual(tops(spacers([100, 40], align: "center")), [411, 527])      // slack 544
    XCTAssertEqual(tops(spacers([100, 40], align: "bottom")), [683, 799])
    XCTAssertEqual(tops(spacers([100, 40], align: "bottom", pinned: 1)), [637, 753])
    XCTAssertEqual(tops(spacers([100, 40], align: "bottom", inline: 1)), [591, 707])
    let frame = BibleScripture.stack(of: spacers([100], align: "top", padding: 64))!.frames[0]
    XCTAssertEqual([frame.x, frame.y, frame.width], [64, 171, 312])
}

func testALongStackGrowsThePageAndHasNoSlack() {
    let long = BibleScripture.stack(of: spacers([240, 240, 240, 240], align: "bottom"))!
    XCTAssertEqual([long.height, long.frames[0].y], [1264, 139])
    XCTAssertEqual(BibleScripture.stack(of: spacers([], align: "center"))!.height, 956)
}
```

- `testEstimatedHeightsMatchDrawnHeightsOverTwentyBlocks` (D30, F8) — 20 blocks across the five faces, sizes 14–40, gutter · hidden · inline numbers and nil and set line heights; `drawnHeight` hosts the `CanvasTextObject` (viewer, page-laid-out, at the frame's width) in a `UIHostingController` and takes `sizeThatFits`

```swift
func testEstimatedHeightsMatchDrawnHeightsOverTwentyBlocks() {
    let doc = Self.twentyBlocks
    let frames = BibleScripture.stack(of: doc)!.frames
    let drawn = doc.flow!.blocks.map { drawnHeight($0, width: 376) }
    for (frame, height) in zip(frames, drawn) { XCTAssertEqual(frame.height, height, accuracy: 2, frame.id) }
    XCTAssertEqual(frames.map(\.height).reduce(0, +), drawn.reduce(0, +), accuracy: 12)
}
```

- [ ] **Step 1: Write the two test files and register them**
- [ ] **Step 2: Request commit verification (iphone-xctest, `FlowContentTests`, `BibleStackLayoutTests`), watch it fail** — unknown types
- [ ] **Step 3: Implement the model, the port and the layout**
- [ ] **Step 4: Run commit verification again with `ActivityDocumentTests`, `BibleScriptureTests`, watch them pass**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(activity-preview-edit): read and lay out flow Bible pages`

### Task 8: the player and thumbnails draw flow pages
App: iphone
Phase: 3
Recipe: test-driven-development
Decisions: D5, D9, D30, D35

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Bible/BibleScripture.swift` — `stackObjects(of:)`
- Modify: `iphone/MakeReady/UI2/Viewer/ActivityViewerMapper.swift:176-225, 288-345, 425-490` — flow pages and their heights
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityThumbnail.swift:22, 40-50, 184-215, 270-290` — flow rendering, `renderVersion` 7
- Test: `iphone/MakeReadyCaptureTests/ActivityViewerMapperTests.swift`, `ActivityThumbnailTests.swift`

**Interfaces:**
- Consumes: `ActivityDocument.flow`, `BibleScripture.stack(of:)` (Task 7)
- Produces: `BibleScripture.stackObjects(of:)` — takes a document, returns the drawable blocks in order, each with its `block` and an `object`: a `TextObject` at the frame's centre and width, scale 1, rotation 0, `listStyle` `bibleVerse` for scripture and nil for text

**Behaviour:**
- a flow page is page kind `bible`: one page-laid-out object per text and scripture block, spacers drawing nothing (D5, D9)
- line height, verse numbers and start number come from the block; a block with no `lineHeight` passes nil; highlights and marks go through for both kinds (D35)
- page height is the stack's; `pageHeights` gives `max(height × unit, viewport)` above 956 and the canvas placement otherwise, as for a Bible page today; the anchor stays `center` (D30)
- actions are appended as for any page (D30)
- a flow page's thumbnail kind is `.canvas`; it draws the same objects, and `renderVersion` 7 redraws cached ones (D5)
- nothing under `iphone/MakeReadyUI/` changes here: the screen already takes page-laid-out objects (D5)

**Tests:** `Self.flowDoc` is citation, scripture (gutter, from verse 16, one highlight), spacer 48, note
- `testAFlowPageDrawsItsBlocksAsThePagePlacesThem` (D5, D30, D35)

```swift
func testAFlowPageDrawsItsBlocksAsThePagePlacesThem() {
    let s = state(for: Self.flowDoc)
    let frames = BibleScripture.stack(of: Self.flowDoc)!.frames
    XCTAssertEqual(s.pageKinds, ["bible"])
    XCTAssertEqual(s.objectTexts, ["John 3:16", Self.v16, "A thought"])
    XCTAssertEqual(s.objectPageLaidOut, [true, true, true])
    XCTAssertEqual(s.objectListStyles, ["none", "bibleVerse", "none"])
    XCTAssertEqual(s.objectVerseNumbers[1], .gutter)
    XCTAssertEqual(s.objectStartNumbers[1], 16)
    XCTAssertEqual(s.objectYs[2], frames[3].y + frames[3].height / 2, accuracy: 0.01)
    XCTAssertEqual(s.highlightObjects, [1])
}

func testALongFlowPageIsAsTallAsItsStack() {   // tallFlowDoc's stack is over 956
    let height = BibleScripture.stack(of: Self.tallFlowDoc)!.height
    XCTAssertEqual(ActivityViewerMapper.pageHeights(payload(Self.tallFlowDoc), size: CGSize(width: 440, height: 956))[0], height, accuracy: 0.01)
}
```

- `testAFlowPageHasACanvasThumbnail` (D5)

```swift
func testAFlowPageHasACanvasThumbnail() {
    let summary = summary(kind: "bible", document: Self.flowDoc)
    XCTAssertEqual(ActivityThumbnail.kind(for: summary), .canvas)
    XCTAssertTrue(ActivityThumbnail.key(for: summary).contains("r=7"))
    XCTAssertEqual(ActivityThumbnail.objects(for: Self.flowDoc).map(\.text), ["John 3:16", Self.v16, "A thought"])
}
```

- [ ] **Step 1: Write the listed tests; the existing `r=6` assertion becomes `r=7`**
- [ ] **Step 2: Commit verification on the two suites, watch them fail** — the page is `fallback`
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: Commit verification passes**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(activity-preview-edit): player and thumbnails draw flow pages`

### Task 9: pure block commands on a flow document
App: iphone
Phase: 3
Recipe: test-driven-development
Decisions: D6, D8, D9, D10, D11, D12, D20, D21, D22, D24, D25, D33, D34

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Bible/BibleFlowEditing.swift` — every change a leader can make to a flow page, document in, document out
- Modify: `iphone/MakeReady/UI2/Containers/Bible/BibleScripture.swift:92-185` — `flowDocument(for:background:)`
- Modify: `iphone/MakeReady.xcodeproj/project.pbxproj`
- Test: `iphone/MakeReadyCaptureTests/BibleFlowEditingTests.swift`

**Interfaces:**
- Consumes: `ActivityDocument.flow`, `FlowBlock`, `passageIndex(ofBlock:)` (Task 7); `BibleScripture.title(for:bookName:)`, `startingSizes`, `BibleBookCatalog.book(_:)`
- Produces, all static on `BibleFlowEditing`, taking the document last and returning a document unless noted:
  - `apply(_:toBlock:in:)` with `BlockEdit` — cases `text`, `font`, `weight`, `size`, `lineHeight`, `color`, `alignment`, `verseNumbers`, `spacerHeight`, `highlights`, each carrying its value
  - `insertText(atGap:in:)`, `appendText(in:)`, `appendSpacer(in:)` — return the document and the new block's id
  - `move(_:by:in:)` — a block id and −1 or +1 · `remove(_:in:)` — a block id
  - `setPadding(_:in:)`, `setVerticalAlignment(_:in:)`
  - `addVerse(_:in:)` — a `BiblePick`
  - `pick(ofBlock:in:)` — the block's passage as a `BiblePick`, or nil
  - `replacePassage(ofBlock:with:highlights:in:)`
  - `limits(of:)` — returns `canAddBlock` and `canAddVerse`
  - `followingTitle(from:to:title:)` — old document, new document, current activity title; returns the document with its `fallback.title` settled and the activity title to save, nil when unchanged
- Produces: `BibleScripture.flowDocument(for:background:)` — a new page; Task 12 makes it the one `document(for:background:)`

**Behaviour:**
- every command addresses a block by id in the raw `blocks` array and touches only its own keys; unknown keys, unknown block kinds and unknown content keys survive (D24)
- a gap index counts the blocks this build shows: gap 0 is before the first, gap k sits just before shown block k, the last gap is the array's end (D11)
- move swaps the block with its nearest shown neighbour; at either end it changes nothing (D12)
- padding clamps to 16–64, spacer height to 8–240 (D9, D10)
- a new text block has text "" and D22's style; light or dark is the editor's existing `isLight` test (D22)
- a new spacer is 48 wu (D25)
- Add verse appends a `citation` text block, its scripture block and one passage entry, styled by D22; `verseNumbers` is `gutter` for several verses and `hidden` for one (D6, D21, D22)
- a new page is citation then scripture with D21's values, colour `#000000`, on `#FFFFFF` when no background is passed; envelope as today (D21)
- text and highlight edits never reach a scripture's words: `.text` on a scripture block changes nothing (D8)
- removing a scripture block removes its paired passage and keeps its citation (D33)
- replacing a passage writes the scripture's `text`, `reference`, `startNumber` and highlights, replaces its passage entry in place, and rewrites the text block directly above only when that block is a `citation` whose text equals the old reference (D33)
- `canAddBlock` is false at 40 blocks; `canAddVerse` is false at 39 blocks, 10 scripture blocks or 40 passages; unknown blocks count (D20)
- the title is the first scripture block's reference, its book named by `BibleBookCatalog` from the number; `fallback.title` and the activity title each follow only while they equal the previous first reference; with no scripture block both stay (D34)

**Tests:** `page` is citation `c1`, scripture `s1` (John 3:16-17), kind `quote`, spacer `g1`; `john1v3` is a one-verse pick; `ids` reads raw block ids
- `testInsertAndMoveStepOverBlocksThisBuildCannotShow` (D11, D12)

```swift
func testInsertAndMoveStepOverBlocksThisBuildCannotShow() {
    let first = BibleFlowEditing.insertText(atGap: 0, in: page)
    XCTAssertEqual(ids(first.document).first, first.id)
    let last = BibleFlowEditing.insertText(atGap: 3, in: page)
    XCTAssertEqual(ids(last.document).last, last.id)
    XCTAssertEqual(ids(BibleFlowEditing.move("g1", by: -1, in: page)), ["c1", "g1", "q1", "s1"])
    XCTAssertEqual(BibleFlowEditing.move("c1", by: -1, in: page), page)
    XCTAssertEqual(BibleFlowEditing.move("g1", by: 1, in: page), page)
}
```

- `testANewTextBlockMatchesThePage` (D22)

```swift
func testANewTextBlockMatchesThePage() {
    let added = BibleFlowEditing.appendText(in: page)
    let block = added.document.flow!.blocks.last!
    XCTAssertEqual([block.font, block.alignment, block.color, block.role], ["sans", "left", page.flow!.blocks[1].color, "body"])
    XCTAssertEqual([Double(block.weight), block.size], [400, 18])
    XCTAssertEqual(BibleFlowEditing.appendText(in: emptyPage(color: "#101010")).document.flow!.blocks[0].color, "#FFFFFF")
    XCTAssertEqual(BibleFlowEditing.appendSpacer(in: page).document.flow!.blocks.last!.height, 48)
}
```

- `testAddVerseAppendsACitationAndItsScripture` (D6, D22)

```swift
func testAddVerseAppendsACitationAndItsScripture() {
    let doc = BibleFlowEditing.addVerse(john1v3, in: page)
    let added = Array(doc.flow!.blocks.suffix(2)), old = page.flow!.blocks
    XCTAssertEqual(added.map(\.text), ["John 1:3", "All things were made by him."])
    XCTAssertEqual(added.map(\.size), [old[0].size, old[1].size])
    XCTAssertEqual(added[1].verseNumbers, .hidden)
    XCTAssertEqual(added[1].startNumber, 3)
    XCTAssertEqual(doc.passages.count, 2)
    XCTAssertEqual(doc.flow!.passageIndex(ofBlock: added[1].id), 1)
}
```

- `testBlockEditsPatchOnlyTheirOwnKeys` (D8, D9, D10)

```swift
func testBlockEditsPatchOnlyTheirOwnKeys() {
    XCTAssertEqual(BibleFlowEditing.apply(.text("changed"), toBlock: "s1", in: page), page)
    let edited = BibleFlowEditing.apply(.alignment("center"), toBlock: "c1", in: page)
    XCTAssertEqual(edited.flow!.blocks[0].alignment, "center")
    XCTAssertEqual(edited.raw[path: ["content", "blocks", .index(0), "glow"]], .string("soft"))
    XCTAssertEqual(BibleFlowEditing.apply(.spacerHeight(400), toBlock: "g1", in: page).flow!.blocks[2].height, 240)
    XCTAssertEqual(BibleFlowEditing.setPadding(4, in: page).flow!.padding, 16)
}
```

- `testRemoveAndReplaceActOnOnePassage` (D33) — `two` is `page` plus Add verse

```swift
func testRemoveAndReplaceActOnOnePassage() {
    let removed = BibleFlowEditing.remove("s1", in: two)
    XCTAssertEqual(removed.passages.map(\.chapterStart), [1])
    XCTAssertEqual(removed.flow!.blocks[0].id, "c1")
    let changed = BibleFlowEditing.replacePassage(ofBlock: "s1", with: john3v18, highlights: [], in: two)
    XCTAssertEqual(changed.flow!.blocks[0].text, "John 3:18")
    XCTAssertEqual(changed.passages.map(\.verseStart), [18, 3])
    let own = BibleFlowEditing.apply(.text("My heading"), toBlock: "c1", in: two)
    XCTAssertEqual(BibleFlowEditing.replacePassage(ofBlock: "s1", with: john3v18, highlights: [], in: own).flow!.blocks[0].text, "My heading")
}
```

- `testTheLimitsCloseTheAddControls` (D20) — `pageOf(blocks:scripture:)` builds exact counts

```swift
func testTheLimitsCloseTheAddControls() {
    func can(_ b: Int, _ s: Int) -> [Bool] { let l = BibleFlowEditing.limits(of: pageOf(blocks: b, scripture: s)); return [l.canAddBlock, l.canAddVerse] }
    XCTAssertEqual(can(38, 1), [true, true])
    XCTAssertEqual(can(39, 1), [true, false])
    XCTAssertEqual(can(40, 1), [false, false])
    XCTAssertEqual(can(20, 10), [true, false])
}
```

- `testTheTitleFollowsTheFirstPassageUntilTheLeaderTypesOne` (D34)

```swift
func testTheTitleFollowsTheFirstPassageUntilTheLeaderTypesOne() {
    let changed = BibleFlowEditing.replacePassage(ofBlock: "s1", with: john3v18, highlights: [], in: page)
    let followed = BibleFlowEditing.followingTitle(from: page, to: changed, title: "John 3:16-17")
    XCTAssertEqual(followed.title, "John 3:18")
    XCTAssertEqual(followed.document.raw[path: ["fallback", "title"]], .string("John 3:18"))
    XCTAssertNil(BibleFlowEditing.followingTitle(from: page, to: changed, title: "Grace").title)
    XCTAssertNil(BibleFlowEditing.followingTitle(from: page, to: BibleFlowEditing.remove("s1", in: page), title: "John 3:16-17").title)
}
```

- `testANewPageIsACitationOverItsScripture` (D21)

```swift
func testANewPageIsACitationOverItsScripture() {
    let doc = BibleScripture.flowDocument(for: BibleScriptureTests.pick16to17, background: nil), flow = doc.flow!
    XCTAssertEqual(flow.blocks.map(\.kind), [.text, .scripture])
    XCTAssertEqual([flow.blocks[0].role, flow.blocks[0].text], ["citation", "John 3:16-17"])
    XCTAssertEqual(flow.blocks.map(\.size), [18, 22])
    XCTAssertEqual(flow.blocks.map(\.font), ["classic", "classic"])
    XCTAssertEqual(flow.blocks[1].verseNumbers, .gutter)
    XCTAssertEqual([flow.padding, Double(doc.passages.count)], [32, 1])
    XCTAssertEqual(flow.verticalAlignment, .top)
    XCTAssertEqual(doc.background.color, "#FFFFFF")
}
```

- [ ] **Step 1: Write the test file and register it**
- [ ] **Step 2: Request commit verification for `BibleFlowEditingTests`, watch it fail** — unknown type
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: Commit verification passes**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(activity-preview-edit): block commands for flow Bible pages`

### Task 10: d2m builds Preview, Edit, the control bar and the block stack
App: iphone
Phase: 4
Recipe: REFERENCE §The project's own rules — the d2m-built views rule in the root CLAUDE.md (check, request, wait)
Decisions: D1, D2, D3, D5, D7, D8, D9, D10, D11, D12, D13, D20, D23, D25, D26, D27, D28, D29, D30, D32, D36

**Files:**
- Modify (by d2m): `iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift`, `iphone/MakeReadyUI/ActivityCanvas.swift`, `iphone/MakeReadyUI/ActivityNavBar.swift`, and any component file d2m mints
- Modify (by d2m): `iphone/MakeReadyCaptureTests/ViewRegistry.swift`, `iphone/MakeReadyCaptureTests/CaptureFixture.swift` — capture cases
- Modify: `iphone/MakeReadyCaptureTests/ActivitiesEditorScreenContractTests.swift` — the new surface below

**Interfaces:**
- Produces, on `ActivitiesEditorScreen.State`, every one defaulted so today's container compiles and draws exactly as before:
  - `pageMode` — `""` (today's behaviour) · `"preview"` · `"edit"`
  - `blocks` — list of `State.Block`: `id`, `kind` (`text` · `scripture` · `spacer`), `text`, `font`, `weight` (400 · 500 · 700), `size`, `lineHeight` (optional), `color`, `alignment`, `startNumber`, `verseNumbers`, `marks`, `highlights` (the C-092 element types) and `frame`, a `CGRect` in wu
  - `selectedBlockID`, `typingBlockID` — `""` = none
  - `pagePadding` (32), `pageVerticalAlignment` (`top`)
  - `canAddVerse`, `canAddBlock` — true
  - `textContentExtent` — optional range in wu: the text page's objects without action rows
- Produces, as callbacks: `onEnterEdit` (the tapped page point), `onExitEdit`, `onSelectBlock` (an id, `""` to deselect), `onTypeBlock` (an id), `onInsertBlock` (a gap index), `onPageCommand`, `onBlockCommand` (an id and a command)
- Produces: `PageCommand` — `addVerse`, `addText`, `addSpacer`, `padding(CGFloat)`, `verticalAlignment(String)`; `BlockCommand` — `text(String)`, `face(String)`, `weight(Int)`, `size(CGFloat)`, `lineHeight(CGFloat)`, `color(String)`, `alignment(String)`, `verseNumbers(String)`, `spacerHeight(CGFloat)`, `moveUp`, `moveDown`, `delete`, `highlight`, `changePassage`, `highlightRange(start: Int, end: Int)`

**Behaviour:** this list, with the D-rows it cites, is the request's intent
- Preview draws what D27 lists and scrolls when taller than the viewport; a tap anywhere enters Edit and selects nothing (D1, D23, D27)
- Preview → Edit is one transition in place: strip down, control bar up, the page gains the strip's height; ✓ reverses it (D2, D13)
- text pages: D3's control bar and D28's tool row, in those orders (D3, D28)
- Bible pages: D25's control bar in that order, ✓ fixed at the right, Padding a 16–64 slider (D10, D25)
- one bottom bar at a time, as D32 says; the header's Cancel · Done only while typing or highlighting (D32)
- the block edit bar holds D8's controls (a spacer D9's), no Move up on the first block, no Move down on the last; it scrolls sideways — F11's build-time risk, about 11 controls on a 440 wu page (D8, D9, D12)
- a tap selects a block; a second tap on a selected text block opens it for typing in place (plan ruling: D8 and D32 need a selected state without the keyboard); a scripture's words are never typed into (D8)
- a tap that hits no block reports the nearest gap; nothing is reported when `canAddBlock` is false, and the Add controls are disabled by their flags (D11, D20)
- blocks draw at `frame`; no drag, pinch, rotate or resize on any of them; spacers are a faint dashed band in Edit and nothing in Preview (D5, D9)
- Bible pages scroll in every Edit state, and the typing block stays above the keyboard and its bar (D32)
- text pages place themselves from `textContentExtent` plus inline rows through `ActivityCanvas.placement`, and scroll in Edit by D29's gesture rules (D29)
- sliders report on lift (D9, D10)
- accessibility as D36 lists (D36)
- the request names what it supersedes: activities-editor §3, §10.2, §11, §20.3, §22–24, §30.2, §33 and C-091 D49; the old page-laid-out Bible inputs stay until Task 15 (D29)

**Tests:** in `ActivitiesEditorScreenContractTests.swift`
- `testTheNewInputsDefaultToTodaysEditor` (D1)

```swift
func testTheNewInputsDefaultToTodaysEditor() {
    let s = Self.baseState
    XCTAssertEqual([s.pageMode, s.selectedBlockID, s.typingBlockID, s.pageVerticalAlignment], ["", "", "", "top"])
    XCTAssertTrue(s.blocks.isEmpty)
    XCTAssertNil(s.textContentExtent)
    XCTAssertEqual(s.pagePadding, 32)
    XCTAssertTrue(s.canAddVerse && s.canAddBlock)
}
```

- the bar swap and the rest of the Behaviour are proved by d2m's own captures, Tasks 11–12's model tests and the agent walk (D2, D32)

- [ ] **Step 1: Settle d2m's open items (F9)** — `list_project_changes`, `get_screen activities-editor`; resolve the draft's stop, the unrecorded YouTube header change `cmxbitnlh000qv09vaaln9bq3` and `OQ-activities-editor-040` through `answer_project_change` / `approve_project_change`
- [ ] **Step 2: `check_project_change`** — subject `activities-editor`, summary "Preview and Edit modes, page control bar, Bible block stack"
- [ ] **Step 3: `request_project_change`** — intent: the Interfaces and Behaviour above, with the D-rows quoted as rulings; reference `docs/features/activity-preview-edit/SPEC.md`; branch `builder/activity-preview-edit`
- [ ] **Step 4: `wait_project_change` until done, again on `timedOut`** — settle each handback from SPEC §Decisions
- [ ] **Step 5: Confirm the edits are in this worktree (F10)** — `git log -3 --stat`, `git status`; if they landed elsewhere, have d2m deliver them to this branch first
- [ ] **Step 6: Write the contract test; commit verification passes it**
- [ ] **Step 7: Commit only what d2m left uncommitted, with the tests** — `feat(activity-preview-edit): editor Preview, Edit and block stack views`, then `report_project_change` if the lane asks for it

### Task 11: text pages open in Preview and edit in place
App: iphone
Phase: 4
Recipe: test-driven-development
Decisions: D1, D2, D3, D13, D26, D27, D28, D29, D31, D32

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:130-190, 194-241, 356-425, 620-760, 1170-1260` — the mode and its wiring
- Create: `iphone/MakeReady/UI2/Containers/Shared/NewTextActivity.swift` — a one-shot note that a text activity was just created
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityNewContainer.swift:306-330` — leaves that note
- Modify: `iphone/MakeReady/UI2/Viewer/ActivityViewerMapper.swift:205, 330` — `objectExtent(of:)`
- Modify: `iphone/MakeReady.xcodeproj/project.pbxproj`
- Test: `iphone/MakeReadyCaptureTests/ActivitiesEditorContainerTests.swift`, `ActivityNewContainerTests.swift`, `ActivityViewerMapperTests.swift`

**Interfaces:**
- Consumes: `State.pageMode`, `State.textContentExtent`, `onEnterEdit`, `onExitEdit` (Task 10)
- Produces: `Model.PageMode` — `preview` · `edit`; `Model.pageMode`; `Model.enterEdit(at:)` — a page point; `Model.exitEdit()` — async
- Produces: `NewTextActivity.shared` — `note(_:)` an activity id, `take(_:)` returns whether it was noted, once
- Produces: `ActivityViewerMapper.objectExtent(of:)` — a canvas document's content extent without action rows, or nil

**Behaviour:**
- a text page opens in Preview; the state's `pageMode` is the model's for kind `text`, and `""` for every other kind until Task 12 (D1)
- `enterEdit` sets Edit; on a text page with no objects it also starts a new text at the point, as tapping an empty page does today (D2, D26)
- a text activity just created opens in Edit: `ActivityNewContainer` notes the id before it opens the editor or calls `onCreated`; the model takes the note in `onAppear` and in `open(_:)`, never in `Model.resolving`, which SwiftUI may run many times (D26)
- choosing another chip resets the mode to Preview; the image and passage pickers do not (D26)
- on a text page, `tapEmpty`, `tapObject`, `edit` and `dropDelete` do nothing in Preview; Bible pages wait for Task 12 (D27)
- `exitEdit` commits an open text edit, which saves as Done does today, and adds no save of its own (D13, D31)
- `textContentExtent` is `objectExtent(of:)`, the function the player's `pageHeights` uses, so Preview and the player agree (D29)
- `WatchLog.note` says "editor: preview" and "editor: edit" on each change, from the container (D2)
- changing the mode never bumps `screenGeneration`, which would cut the view's transition (D2)

**Pattern:**
- `iphone/MakeReady/UI2/Containers/Shared/ActivityBackgroundPick.swift:9` — a one-shot mailbox

**Tests:** existing tests that edit a text page call `enterEdit(at: .zero)` first
- `testATextPageOpensInPreviewAndATapEntersEdit` (D1, D2, D27)

```swift
func testATextPageOpensInPreviewAndATapEntersEdit() async {
    let model = textModel(objects: 1)
    XCTAssertEqual(screenState(model).pageMode, "preview")
    await model.tapObject(0)
    XCTAssertEqual(model.editingIndex, -1, "Preview selects nothing")
    model.enterEdit(at: CGPoint(x: 220, y: 300))
    XCTAssertEqual(screenState(model).pageMode, "edit")
    XCTAssertEqual(model.editingIndex, -1)
    await model.tapObject(0)
    XCTAssertEqual(model.editingIndex, 0)
}
```

- `testAnEmptyTextPageStartsANewTextAndACreatedOneOpensInEdit` (D26)

```swift
func testAnEmptyTextPageStartsANewTextAndACreatedOneOpensInEdit() {
    let empty = textModel(objects: 0)
    XCTAssertEqual(empty.pageMode, .preview)
    empty.enterEdit(at: CGPoint(x: 220, y: 300))
    XCTAssertEqual(empty.editingIndex, 0)
    NewTextActivity.shared.note("new1")
    let created = textModel(objects: 0)
    created.open(activity(id: "new1", kind: "text"))
    XCTAssertEqual(created.pageMode, .edit)
}
```

- `testLeavingEditCommitsTypingButAddsNoSave` (D13, D31)

```swift
func testLeavingEditCommitsTypingButAddsNoSave() async {
    let actions = ScriptedActivityActions()
    let model = textModel(objects: 1, actions: actions)
    model.enterEdit(at: .zero)
    model.changeBackground(.colour("#112233"))
    await model.exitEdit()
    XCTAssertEqual(model.pageMode, .preview)
    XCTAssertEqual(actions.savedDocuments.count, 0)
    model.enterEdit(at: .zero)
    await model.tapObject(0)
    model.edit(.init(index: 0, text: "Typed"))
    await model.exitEdit()
    XCTAssertEqual(actions.savedDocuments.count, 1)
    XCTAssertEqual(model.editingIndex, -1)
}
```

- `testAChipResetsToPreview` (D26) — in Edit, `selectSlide` to a second text activity

```swift
XCTAssertEqual(model.pageMode, .preview)
```

- `testThePreviewAndThePlayerUseOnePageHeight` (D29) — objects reaching y 1400, one rotated 30°, two inline actions (160 wu of rows)

```swift
let extent = try XCTUnwrap(ActivityViewerMapper.objectExtent(of: Self.tallText))
XCTAssertEqual(screenState(model).textContentExtent, extent)
let placed = ActivityCanvas<AnyView>.placement(viewportHeight: 956, contentExtent: extent.lowerBound...(extent.upperBound + 160), unit: 1)
XCTAssertEqual(ActivityViewerMapper.pageHeights(payload(Self.tallText), size: CGSize(width: 440, height: 956))[0], Double(placed.pageHeight), accuracy: 0.01)
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Commit verification on the three suites: watch the new cases fail** — no `pageMode`
- [ ] **Step 3: Implement to the Behaviour; `/transition-review` on the diff**
- [ ] **Step 4: Commit verification passes**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(activity-preview-edit): text pages open in Preview`

### Task 12: every Bible page is a flow page, edited as blocks
App: iphone
Phase: 5
Recipe: test-driven-development
Decisions: D5, D7, D8, D9, D10, D11, D12, D14, D20, D21, D23, D24, D25, D26, D27, D31, D32, D33

**Files:**
- Modify: `iphone/MakeReady/State/Models/ActivityDocument.swift:446-456` — `init(raw:)` converts a canvas `bible` document
- Modify: `iphone/MakeReady/UI2/Containers/Bible/BibleScripture.swift:92-185` — `document(for:background:)` becomes the flow one; the canvas builder goes
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift:20-125, 164-178` — flow → block state; `isEditable` accepts `.flow`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:194-241, 356-425, 620-800, 940-1010, 1120-1260` — block selection, typing, commands, highlighting by block
- Test: `iphone/MakeReadyCaptureTests/BibleEditorTests.swift` (rewritten), `BibleScriptureTests.swift`, `ActivitiesEditorMapperTests.swift`, `BiblePassageDecodingTests.swift`, `ActivityDocumentTests.swift`, `ActivityViewerMapperTests.swift`, `ActivityThumbnailTests.swift`, `ActivityNewContainerTests.swift`

**Interfaces:**
- Consumes: `BibleFlowConversion.flow(from:)`, `BibleScripture.stack(of:)` (Task 7); `BibleFlowEditing` and `BibleScripture.flowDocument(for:background:)` (Task 9); the view's `blocks`, `selectedBlockID`, `typingBlockID`, `pagePadding`, `pageVerticalAlignment`, `canAddVerse`, `canAddBlock` and block callbacks (Task 10); `Model.enterEdit(at:)`, `Model.exitEdit()` (Task 11)
- Produces: on `Model` — `selectedBlockID`, `typingBlockID`, `selectBlock(_:)` async, `typeBlock(_:)`, `insertBlock(atGap:)` async, `pageCommand(_:)` async, `blockCommand(_:_:)` async (block id, command)
- Produces: `BibleScripture.document(for:background:)` — same name and parameters, returning flow

**Behaviour:**
- a canvas `bible` document of schema version 1 becomes flow inside `ActivityDocument.init(raw:)`, so `raw` is flow for the editor, player, thumbnails and disk cache. A document whose objects this build can't decode stays the fallback page (D14, D24)
- opening a page never makes it dirty: nothing saves until the leader edits (D24)
- a new Bible page is flow and opens in Preview; `pageMode` is the model's for kind `bible` too (D21, D26)
- the state's blocks carry the stack's frames; padding and vertical alignment come from the document; the Add flags from `limits(of:)`; `selectedBlockID` survives every state build (D20)
- entering Edit selects nothing; selecting another block or none first ends typing (D23, D32)
- Add text, Add spacer and a gap insert select the new block; the two text ones also open it for typing (D10, D11, D25)
- an added text block left empty (trimmed) is removed when deselected, on ✓ and on leaving (D11)
- header Done while typing ends the edit and saves once; Cancel restores that block's text, or removes a block added by this edit, keeps every other change and saves nothing (D31)
- style, alignment, line height, verse numbers, spacer height, padding, vertical alignment, moves and Add spacer change the buffer only; header Done, Back or a chip change saves them (D31)
- deleting a text or spacer block is immediate and saves at once; a scripture block asks first with today's confirmation, then removes it with its passage and saves (D31, D33)
- Highlight selects ranges on the selected scripture block by id and saves when it ends, as today; a range inside a highlight removes it (D8, D31)
- every command is ignored in Preview (D27)
- `WatchLog.note` names the kind of block selected, never its text (D8)

**Tests:** old-layout tests in the listed suites are rewritten to blocks, never deleted without a block-shaped replacement. `bibleModel` opens citation, scripture, note (ids `c1`, `s1`, `n1`); `editing()` also enters Edit
- `testACanvasBiblePageIsReadAsFlowAndStaysClean` (D24)

```swift
func testACanvasBiblePageIsReadAsFlowAndStaysClean() async throws {
    let shared = try XCTUnwrap(FlowContentTests.sharedCases().first { $0.name == "legacy" })
    let doc = ActivityDocument(raw: shared.input)
    XCTAssertEqual(doc.raw, shared.expected)
    let actions = ScriptedActivityActions()
    let model = bibleModel(doc, actions: actions)
    XCTAssertFalse(screenState(model).canSave)
    await model.back()
    XCTAssertEqual(actions.savedDocuments.count, 0)
}
```

- `testTheStateCarriesTheStack` (D5, D7, D10, D20)

```swift
func testTheStateCarriesTheStack() {
    let model = bibleModel(), s = screenState(model), stack = BibleScripture.stack(of: model.document)!
    XCTAssertEqual(s.pageMode, "preview")
    XCTAssertEqual(s.blocks.map(\.id), ["c1", "s1", "n1"])
    XCTAssertEqual(s.blocks.map(\.frame.minY), stack.frames.map { CGFloat($0.y) })
    XCTAssertEqual(s.pageHeight, CGFloat(stack.height))
    XCTAssertEqual([s.pageVerticalAlignment, s.blocks[1].verseNumbers], ["top", "gutter"])
}
```

- `testTypingCommitsOnceAndCancelRestoresOnlyThatBlock` (D31)

```swift
func testTypingCommitsOnceAndCancelRestoresOnlyThatBlock() async {
    let (model, actions) = editing()
    await model.pageCommand(.padding(48))
    await model.selectBlock("n1"); model.typeBlock("n1")
    await model.blockCommand("n1", .text("Changed"))
    await model.cancel()
    XCTAssertEqual(model.document.flow!.blocks[2].text, "A thought")
    XCTAssertEqual(model.document.flow!.padding, 48)
    let before = actions.savedDocuments.count
    model.typeBlock("n1")
    await model.blockCommand("n1", .text("Changed"))
    await model.done()
    XCTAssertEqual(actions.savedDocuments.count, before + 1)
    XCTAssertEqual(actions.savedDocuments.last!.flow!.blocks[2].text, "Changed")
}
```

- `testAnEmptyInsertedBlockGoesWhenDeselected` (D11)

```swift
func testAnEmptyInsertedBlockGoesWhenDeselected() async {
    let (model, _) = editing()
    await model.insertBlock(atGap: 1)
    XCTAssertEqual(model.document.flow!.blocks[1].id, model.typingBlockID)
    await model.selectBlock("")
    XCTAssertEqual(model.document.flow!.blocks.map(\.id), ["c1", "s1", "n1"])
}
```

- `testStyleAndOrderWaitForDone` (D9, D12, D25, D31)

```swift
func testStyleAndOrderWaitForDone() async {
    let (model, actions) = editing()
    await model.blockCommand("c1", .alignment("center"))
    await model.blockCommand("n1", .moveUp)
    await model.pageCommand(.addSpacer)
    let spacer = model.selectedBlockID
    await model.blockCommand(spacer, .spacerHeight(96))
    await model.pageCommand(.verticalAlignment("center"))
    await model.exitEdit()
    XCTAssertEqual(actions.savedDocuments.count, 0)
    await model.done()
    let saved = actions.savedDocuments[0].flow!
    XCTAssertEqual(saved.blocks.map(\.id), ["c1", "n1", "s1", spacer])
    XCTAssertEqual(saved.blocks[0].alignment, "center")
    XCTAssertEqual(saved.blocks[3].height, 96)
    XCTAssertEqual(saved.verticalAlignment, .center)
}
```

- `testDeletingScriptureAsksAndTextDoesNot` (D33)

```swift
func testDeletingScriptureAsksAndTextDoesNot() async {
    let (model, actions) = editing()
    await model.blockCommand("n1", .delete)
    XCTAssertEqual(actions.savedDocuments.count, 1)
    await model.blockCommand("s1", .delete)
    XCTAssertTrue(model.isDeleteConfirmationOpen)
    XCTAssertEqual(model.document.passages.count, 1)
    await model.confirmDelete()
    XCTAssertEqual(model.document.flow!.blocks.map(\.id), ["c1"])
    XCTAssertTrue(model.document.passages.isEmpty)
}
```

- `testPreviewIgnoresBlockCommandsAndHighlightsSaveOnEnd` (D8, D27)

```swift
func testPreviewIgnoresBlockCommandsAndHighlightsSaveOnEnd() async {
    let preview = bibleModel()
    await preview.blockCommand("n1", .delete)
    XCTAssertEqual(preview.document.flow!.blocks.count, 3)
    let (model, actions) = editing()
    await model.selectBlock("s1")
    await model.blockCommand("s1", .highlight)
    await model.blockCommand("s1", .highlightRange(start: 0, end: 7))
    XCTAssertEqual(model.document.flow!.blocks[1].highlights.map(\.end), [7])
    await model.endHighlighting()
    XCTAssertEqual(actions.savedDocuments.count, 1)
}
```

- [ ] **Step 1: Write the listed tests and rewrite the old-layout ones**
- [ ] **Step 2: Commit verification on the listed suites, watch the new cases fail** — a canvas page still decodes as canvas
- [ ] **Step 3: Switch `init(raw:)` and `document(for:)`, then the mapper, then the model and its callbacks**
- [ ] **Step 4: Commit verification passes**; `/transition-review` on the diff; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(activity-preview-edit): edit Bible pages as blocks`

### Task 13: add a passage, change one passage, and titles that follow
App: iphone
Phase: 5
Recipe: /ios-error-surface
Decisions: D6, D20, D26, D31, D33, D34

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Bible/BiblePickFlow.swift:10-15` — the new caller
- Modify: `iphone/MakeReady/UI2/Containers/Bible/BibleBooksContainer.swift:110-125` — it clears `initial` as a new activity does
- Modify: `iphone/MakeReady/UI2/Containers/Bible/BibleSave.swift:40-70` — the change plan carries the document and title to PUT
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:150-165, 880-935, 1040-1120` — both pick flows, and the title on every save
- Test: `iphone/MakeReadyCaptureTests/BibleEditorTests.swift`, `BibleSaveTests.swift`, `ActivitiesEditorContainerTests.swift`

**Interfaces:**
- Consumes: `BibleFlowEditing.addVerse(_:in:)`, `pick(ofBlock:in:)`, `replacePassage(ofBlock:with:highlights:in:)`, `followingTitle(from:to:title:)` (Task 9); `Model.pageCommand(_:)`, `Model.blockCommand(_:_:)` (Task 12); `BibleScripture.reanchor(highlights:old:new:)`
- Produces: `BiblePickFlow.Caller.addToPage` — carries the activity id
- Produces: `Model.addVerse(pick:)` async; `Model.changePassage(pick:ofBlock:)` async
- Produces: `BibleSave.plan(change:document:title:version:)` — the activity id, the finished document and its title, or nil; `BibleSave.Plan.put` carries that title

**Behaviour:**
- Add verse pushes Books with a flow whose `used` is every passage in the lesson, this page's included, and no `initial`; it does nothing when `canAddVerse` is false (D6, D20)
- the pick is appended and saved at once, its scripture block selected, still in Edit; a failed save shows today's "Couldn't save activity" alert and keeps the blocks (D6, D31)
- Change passage opens the Reader at the selected block's passage; `used` is the rest of the lesson plus this page's other passages (D33)
- a change re-anchors only that block's highlights, asks first when any would be lost, then saves once with today's Retry banner; other passages are untouched (D33)
- every save sends the title from `followingTitle`, comparing the buffer with the last saved document and the activity's stored title; nil keeps today's untitled save, and a text page always saves with nil (D34)
- mode and selection survive the pickers (D26)

**Tests:** `ScriptedActivityActions` also records each save's title as `savedTitles`
- `testAddVerseSavesAtOnceAndStaysInEdit` (D6, D31)

```swift
func testAddVerseSavesAtOnceAndStaysInEdit() async {
    let (model, actions) = editing()
    await model.addVerse(pick: Self.pick1to2)
    XCTAssertEqual(actions.savedDocuments.count, 1)
    XCTAssertEqual(model.document.passages.count, 2)
    XCTAssertEqual(model.pageMode, .edit)
    XCTAssertEqual(model.selectedBlockID, model.document.flow!.blocks.last!.id)
    XCTAssertEqual(actions.savedTitles, [nil])
}
```

- `testAddVerseOpensThePickerForThisPage` (D20)

```swift
func testAddVerseOpensThePickerForThisPage() async throws {
    let (model, _) = editing()
    let nav = SpyNavigator(); model.navigator = nav
    await model.pageCommand(.addVerse)
    guard case .bibleBooks(let flowId?)? = nav.pushed.first else { return XCTFail("expected Books") }
    let flow = try XCTUnwrap(AppState.shared.biblePickFlows[flowId])
    XCTAssertEqual(flow.caller, .addToPage(activityId: "a1"))
    XCTAssertEqual(flow.used, model.document.passages)
    XCTAssertNil(flow.initial)
    AppState.shared.endBiblePickFlow(flowId)
}
```

- `testChangingTheSecondPassageLeavesTheFirstAlone` (D33) — a two-passage page

```swift
func testChangingTheSecondPassageLeavesTheFirstAlone() async {
    let model = twoPassageModel(), first = model.document.flow!.blocks[1]
    await model.changePassage(pick: Self.pick16to21, ofBlock: "s2")
    XCTAssertEqual(model.document.flow!.blocks[1], first)
    XCTAssertEqual(model.document.passages.map(\.verseEnd), [first.reference!.end.verse, 21])
    XCTAssertEqual(stub.log, ["PUT a1"])
}
```

- `testALostHighlightAsksBeforeChanging` (D33) — the existing test, by block

```swift
await model.changePassage(pick: Self.pick1to2, ofBlock: "s1")
XCTAssertTrue(model.isChangeConfirmationOpen)
XCTAssertEqual(model.document, before)
```

- `testTheTitleFollowsTheFirstPassageOnSave` (D34) — a page whose second passage is John 3:1-2, its stored title the first reference; a second run with the title "Grace" saves nil

```swift
await model.blockCommand("s1", .delete); await model.confirmDelete()
XCTAssertEqual(actions.savedTitles.last!, "John 3:1-2")
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Commit verification on the three suites: watch them fail** — no `addVerse(pick:)`
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: Commit verification passes**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(activity-preview-edit): several passages on a Bible page`

### Task 14: retire the freeform Bible layout from the app
App: iphone
Phase: 5
Recipe: test-driven-development
Decisions: D5, D24, D34

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Bible/BibleScripture.swift` — the one-scripture `layout(of:)`, `placed(_:aligned:)`, `pageHeight(scriptureHeight:pinned:)` and their constants go
- Modify: `iphone/MakeReady/UI2/Containers/Bible/BiblePassageMenu.swift` — the tap menu and the index- and role-based document edits go; the two confirmations stay
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift`, `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift`, `iphone/MakeReady/UI2/Viewer/ActivityViewerMapper.swift`, `iphone/MakeReady/UI2/Containers/Programs/ActivityThumbnail.swift` — their Bible-on-canvas branches go
- Test: `iphone/MakeReadyCaptureTests/BiblePassageEditingTests.swift`, `BibleScriptureTests.swift`, `BibleEditorTests.swift`

**Interfaces:**
- Consumes: `BibleFlowEditing.pick(ofBlock:in:)` (Task 9), which replaces `BiblePassageEditing.currentPick(of:)`
- Produces: nothing new

**Behaviour:**
- no app code reads `isLockedScripture`, `BiblePassageEditing`, `applyBibleLayout`, `setBibleStyle`, `isPageLaidOut(`, `BiblePassageMenu.items` or `lockedObjectMenuRows` afterwards (D5)
- `TextObject` keeps decoding every field (D24)
- the container stops passing `onBibleStyleChange`, `bible*`, `objectLocks` and `objectPageLaidOut` to the editor view (D5)

**Tests:**
- `testAMultiWordBookNameIsRecovered` and `testANumberedBookNameIsRecovered`, ported to blocks (D34)

```swift
let id = doc.flow!.blocks.first { $0.kind == .scripture }!.id
XCTAssertEqual(BibleFlowEditing.pick(ofBlock: id, in: doc)?.bookName, name)
```

- `testNoRetiredBibleNameRemainsInTheApp` (D5) — scans the Swift files under `iphone/MakeReady` through `#filePath`

```swift
func testNoRetiredBibleNameRemainsInTheApp() throws {
    for name in ["BiblePassageEditing", "isLockedScripture", "applyBibleLayout", "setBibleStyle", "lockedObjectMenuRows", "onBibleStyleChange"] {
        XCTAssertEqual(try Self.appFiles(containing: name), [], name)
    }
}
```

- [ ] **Step 1: Port the tests and write the sweep test**
- [ ] **Step 2: Commit verification on the three suites: watch the sweep fail** — it lists the files
- [ ] **Step 3: Delete the retired code, following the compiler**
- [ ] **Step 4: Commit verification passes**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `refactor(activity-preview-edit): retire the freeform Bible layout`

### Task 15: d2m retires the old Bible inputs of the editor view
App: iphone
Phase: 5
Recipe: REFERENCE §The project's own rules — the d2m-built views rule in the root CLAUDE.md (check, request, wait)
Decisions: D5, D8, D28, D32

**Files:**
- Modify (by d2m): `iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift`, `iphone/MakeReadyCaptureTests/ViewRegistry.swift`, `iphone/MakeReadyCaptureTests/CaptureFixture.swift`
- Modify: `iphone/MakeReadyCaptureTests/ActivitiesEditorScreenContractTests.swift` — cases for the retired surface

**Interfaces:**
- Consumes: the app no longer passes the old Bible inputs (Task 14)
- Produces: `ActivitiesEditorScreen` without `isBible`, `bibleFace`, `bibleWeight`, `bibleSize`, `bibleLineHeight`, `bibleInset`, `bibleVerseNumbers`, `bibleColor`, `bibleAlignment`, `bibleVerticalAlignment`, `objectPageLaidOut`, `objectLocks`, `BibleStyleChange`, `onBibleStyleChange`, `LockedObjectMenuRow`, `lockedObjectMenuRows`

**Behaviour:**
- the eight-tool idle Bible row and the page-laid-out freeform object go; Preview, Edit and the block stack draw exactly as after Task 10 (D5, D8)
- text pages and the `pageMode` `""` kinds are unchanged; the player keeps its page-laid-out inputs, which flow pages draw through (D5, D28)

**Tests:**
- `testTheEditorHasNoFreeformBibleSurface` (D5, D32)

```swift
func testTheEditorHasNoFreeformBibleSurface() {
    let names = Set(Mirror(reflecting: Self.baseState).children.compactMap(\.label))
    XCTAssertTrue(names.filter { $0.hasPrefix("bible") }.isEmpty)
    XCTAssertTrue(names.isDisjoint(with: ["isBible", "objectPageLaidOut", "objectLocks"]))
    XCTAssertTrue(names.isSuperset(of: ["pageMode", "blocks", "selectedBlockID"]))
}
```

- [ ] **Step 1: Write the test; request commit verification, watch it fail** — it names the `bible…` inputs
- [ ] **Step 2: `check_project_change`, then follow its lane** — `request_project_change` with the Interfaces and Behaviour above, reference the SPEC, branch `builder/activity-preview-edit`; `wait_project_change` until done
- [ ] **Step 3: Confirm the edits are in this worktree** — `git log -3 --stat`, `git status`
- [ ] **Step 4: Request commit verification for the whole iphone-xctest suite, watch it pass**
- [ ] **Step 5: Commit what d2m left uncommitted, with the test** — `refactor(activity-preview-edit): drop the old Bible inputs of the editor view`; `report_project_change` if the lane asks for it
