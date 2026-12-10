# activity-preview-edit — spec
> lg · ticket none

## Idea

**Why.** Leaders build lessons on iPhone in the activities editor. Text and Bible pages open straight
into editing above the lesson strip, so a leader never sees a long page the way a member will, and the
tool rows crowd the page. Bible pages are half hand-placed: the verse is placed by the page, but the
reference and any notes are dragged by hand, there is one passage per page, and nothing lets a leader
build a page like "passage · a thought · another passage".

**What success looks like.** A leader opens a text or Bible page and sees it exactly as members will,
scrolling the whole of a long page. One tap switches to editing in place: the lesson strip slides off
the bottom and a small page control bar slides up. A Bible page is an ordered stack of blocks — several
passages, the leader's own notes and spacers — that lines itself up, scrolls while editing, and never
needs dragging.

**In your words.**
- "The preview of the text activity, it's not editable, it's for preview only" → D1
- "the edit view is not a modal that slides in from the right" → D2
- "background color (remove it from the text edit toolbar)" → D3
- "on the bible verse edit pages, I no longer want to allow freeform text dragging, I want the bible verse pages to confirm to a layout" → D5
- "Each thing will be it's own text block in the flow. The verse reference, the verse itself, and any other verses or custom text blocks" → D6
- "tapping the verse in the editor only gives the user the ability to change font style and size options, no more dragging around" → D8
- "tap anywhere in the flow that isn't a text layer to insert a new text block" → D11
- "Padding (set the padding for all the edges)" → D10

**The concept.**

```mermaid
flowchart LR
  P[Preview: page as members see it, scrolls] -- tap page --> E[Edit mode in place]
  E -- strip slides down, control bar slides up --> E
  E -- ✓ on control bar --> P
  E -- text page --> T[free-placed text, tool row without Background/Actions]
  E -- Bible page --> B[block stack: tap block = block edit bar · tap gap = new text block]
```

Both kinds share the preview/edit shell. Text pages keep free placement inside it (D4). Bible pages
become a new stored shape — a `flow` of blocks (§Contract) — which the server checks, the app draws in
the editor, the player and thumbnails, and older app builds show as "Update the app" (D15). Every
existing Bible page is converted once on the server (D14).

**How it fits today.** Text and Bible activities are both a `canvas` document: a background plus text
objects with a free x/y/width/scale/rotation transform¹. The d2m-built editor (`ActivitiesEditorScreen`)
already edits in place: Idle shows a tool row (Colour · Background · Align · Font · Highlight ·
Animation · Actions) above the lesson strip (`ActivityNavBar`)²; a tap enters Editing, a drag enters
Manipulating. On Bible pages the one scripture object is page-laid-out — no drag, with Padding (inset
16–64), line height, verse numbers and top/center/bottom alignment — while the citation and other text
stay freeform³. Bible pages taller than 956 wu already scroll⁴. The web client renders no activity
documents. The server validates documents on every write⁵ and derives search text, reading time,
passages and the lesson content hash from them⁶.

¹ server/src/services/activity-document.ts:30-80 · ² iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift:367, :2002 ·
³ ActivitiesEditorScreen.swift:205-232, ActivitiesEditorMapper.swift:101 · ⁴ ActivitiesEditorScreen.swift:201 ·
⁵ activity-document.ts:284 (callers templates.ts:132,:604 · lesson-version.service.ts:224 · program-export.ts:240) ·
⁶ activity-document.ts:310-368

**Approaches considered.** One design followed from the rulings — no fork. Rejected along the way:
text pages as a flow too (D4), converting Bible pages when read instead of once on the server (D14),
keeping guessed old-style positions for older builds (D15), two specs (text half, Bible half) — the
owner chose one spec.

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | Bible `flow` content shape and validation; canvas-shaped Bible input converted to flow on write; search text / reading time / passages read blocks; one-time conversion script with backups and a dry run; fixtures produce flow Bible pages | §server |
| client | ⬜ | The web renders no activity documents (no reader of the document shape in client/); its member player uses the old step model. Nothing changes there | — |
| iphone | ✅ | Preview and edit modes for text and Bible pages (d2m handover of the editor view); page control bar; Bible block editor; flow rendering in the player, thumbnails and editor; new Bible pages created as flow | §iphone |

**Sequencing:** contract settled → server implements and verifies (contract FREEZES) → iphone builds
against the frozen contract → cross-app walk → release order: the new iPhone build ships to TestFlight
**before** the conversion runs on staging/production (D16).

**Backward compatibility:** released builds (2.1.0 and earlier) decode `bible` content as
`CanvasContent`, which requires `objects`; a flow document has none, so they show the existing
fallback page "A new activity — Update the app to see this." (ActivityDocument.swift:431, :584) for
every Bible page once it is flow. An older build that creates or saves a Bible page still sends the
canvas shape; the server converts it to flow on write (D17), so it is accepted. Text pages are
unchanged in shape, so older builds keep rendering them.

**Blast radius:** Bible documents are read by `documentText`, `documentPassages`,
`estimateDocumentSeconds`, `hashLessonContent` (lesson-version.service.ts:269,
program-publish.service.ts:178, enrollment-lessons.ts:169), program export/import (program-export.ts),
the iPhone player (`ActivityViewerMapper`), thumbnails (`ActivityThumbnail`), the editor and the Bible
save path (`BibleScripture`, `BibleSave`), and the fixtures (`activity-documents.ts`,
`activity-samples.ts`, `screens/bible-reader.ts`).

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
| D1 | Preview | A text or Bible page in the activities editor opens in Preview: drawn exactly as the member player draws it, not editable, the lesson strip shown, the page scrolling vertically whenever it is taller than the viewport. Why: the leader sees what members see. Not edit-on-open (today) — it hides how a long page reads. | owner 2026-12-09 |
| D2 | Entering edit mode | A tap anywhere on the page in Preview enters Edit in place on the same screen: the lesson strip slides down off-screen and the page control bar slides up in its place (one combined transition), freeing the strip's height for the page. Not a modal or push from the right — the owner ruled it out. | owner 2026-12-09 |
| D3 | Control bar — text pages | Text page control bar, left to right: Background · Actions · ✓ Done. Background and Actions are removed from the text tool row, which keeps Colour · Align · Font · Highlight · Animation. Why: both are page settings, not text settings. Not leaving Actions in the tool row — same reason as Background. | owner 2026-12-09 |
| D4 | Text page layout | Text pages keep free placement (drag, resize, rotate, effects, animation) inside Edit. The page height is max(956 wu, lowest object bottom + 96 wu) so Preview and the player scroll to every object. Not a flow like Bible pages — it would remove rotation and placed effects and convert every text page. | owner 2026-12-09 |
| D5 | Bible layout | Bible pages are a top-to-bottom stack of blocks (the `flow` shape, §Contract): no drag, pinch, rotate or resize handle on any block, in any mode. Why: a consistent layout and scrolling while editing. Not freeform — the owner removed it. | owner 2026-12-09 |
| D6 | Block kinds | Exactly three block kinds: `text` (a reference line, a heading or the leader's own words), `scripture` (one passage's verses) and `spacer` (empty height). Add verse inserts two blocks at the end: a `text` block prefilled with the reference (e.g. "John 1:3", role `citation`) and its `scripture` block. Why: the owner's example layout. Not a single combined reference+verse block — the owner listed them as separate blocks. | owner 2026-12-09 |
| D7 | Alignment | Each `text` and `scripture` block has its own horizontal alignment `left` · `center` · `right`; the stack as a whole has one vertical alignment `top` · `center` · `bottom` (control bar), which applies only when the stack is shorter than the page. Not per-block vertical alignment — blocks would need fixed heights; not page-wide only — a centred reference over left-aligned verses must be possible. | owner 2026-12-09 |
| D8 | Block edit bar | Tapping a `text` or `scripture` block selects it and shows its edit bar: Font (face + weight) · Size · Colour · Align · Move up · Move down · Delete. A `text` block's words are editable in place. A `scripture` block adds Line height · Verse numbers (`gutter` · `hidden` · `inline`) · Highlight · Change passage (today's tools, kept). Its words are never editable. Not typeface-and-size only — alignment is per block (D7) and the verse tools exist today. | owner 2026-12-09 |
| D9 | Spacer | Tapping a spacer selects it and shows a height slider (8–240 wu, default 48) plus Move up · Move down · Delete. Spacers are invisible in Preview and the player; in Edit they show as a faint dashed band. Not presets or one fixed height — same slider pattern as Size and Padding. | owner 2026-12-09 |
| D10 | Control bar — Bible pages | Bible page control bar, left to right: Add verse · Add text · Padding · Background · Actions · Vertical alignment · ✓ Done. Padding is one value (16–64 wu, default 32) applied to all four edges of the stack. Add text appends an empty `text` block (role `body`) at the end and opens it for typing. Not separate per-edge padding — the owner asked for all edges. | owner 2026-12-09 |
| D11 | Tap empty space | In Edit, a tap on the page that hits no block inserts a new empty `text` block (role `body`) at the gap nearest the tap (between the blocks above and below it; before the first or after the last) and opens it for typing. A new block left empty when deselected is removed. Why: the owner's insert gesture. | owner 2026-12-09 |
| D12 | Reorder | Move up / Move down in a block's edit bar swap it with its neighbour; the first block has no Move up, the last no Move down. Not long-press drag — it competes with scrolling; not no reordering — a misplaced block would have to be rebuilt. | owner 2026-12-09 |
| D13 | Leaving Edit | ✓ Done on the control bar returns to Preview: the control bar slides down and the lesson strip slides back. The header's Done still saves the activity (unchanged, `canSave`). Not saving on leaving Edit — one save moment, as today. | owner 2026-12-09 |
| D14 | Existing Bible pages | Every stored Bible document (`ContentActivity` and `LessonTemplateActivity`, kind `bible`, content type `canvas`) is converted once on the server by a script, on dev, staging and production, per D18. Not converting on read — the owner chose one stored shape everywhere; not leaving old pages freeform — two editors forever. | owner 2026-12-09 |
| D15 | Older app builds | Flow documents carry no `objects`, so builds that predate this feature show the existing "A new activity — Update the app to see this." fallback for Bible pages; no old-style positions are stored. Not guessed positions too — the server can't measure text, so they would overlap or clip. | owner 2026-12-09 |
| D16 | Rollout order | The iPhone build that reads flow ships to TestFlight before the conversion runs on staging, and staging is checked before production. Why: from conversion day older builds show the fallback on every Bible page. | (assumed at spec) 2026-12-09 |
| D17 | Canvas Bible input after the change | `parseActivityDocument` converts any `bible` document whose content type is `canvas` to `flow` (the D18 conversion) before validating it, on every write path (activity create/replace, templates, program import). Why: older builds and old exports keep working. Not rejecting canvas Bible input — an older build could no longer save or create Bible pages. | (assumed at spec) 2026-12-09 |
| D18 | Conversion rules | canvas → flow: objects ordered by `transform.y` (ties by `transform.x`); each keeps `id`, text, font, weight, size, lineHeight, color, alignment, marks, highlights, role, reference, startNumber; the `role: scripture` object becomes a `scripture` block, every other object a `text` block; rotation, scale, width, x/y, animation, effect, label and listStyle are dropped; `padding` = the scripture object's `inset` (else 32), `verticalAlignment` = its `verticalAlignment` (else `top`), `verseNumbers` kept on the block; `passages` kept; background and actions untouched. Idempotent: a flow document is left alone. Why: nearest stack to what the leader built. Not by array order — array order is creation order, not page order. | (assumed at brainstorm) 2026-12-09 |
| D19 | Conversion safety | The script runs with `--dry-run` by default, printing per document: id, kind, block count, and any dropped rotation/effect/animation; `--apply` writes. Before overwriting a row it stores the original in `activity_document_backups` (SC2) in the same transaction, and recomputes `LessonVersion.contentHash` for every version whose activities changed. `--restore` puts the originals back. Not a bare rewrite — a bulk change to stored lessons must be undoable. | (assumed at brainstorm) 2026-12-09 |
| D20 | Limits | A flow holds at most 40 blocks and at most 10 `scripture` blocks; each `scripture` block pairs with exactly one passage (today's pairing rule, kept); a passage stays within one chapter (kept). Why: bounded page size under the 256 KB cap. Not unlimited — layout cost on device grows per block. | (assumed at spec) 2026-12-09 |
| D21 | New Bible pages | Creating a Bible activity (verse picker → `BibleScripture` save) writes a flow document: a `citation` text block, the `scripture` block, `padding` 32, `verticalAlignment` `top`, the bible-activity-defaults scripture style. Why: no new canvas Bible page after this ships. | (assumed at spec) 2026-12-09 |
| D22 | Block style defaults | Add text and tap-to-insert blocks: face `sans`, weight 400, size 18, colour the page's current text colour (the scripture's colour, else `#FFFFFF`), alignment `left`. Reference blocks from Add verse: face `sans`, weight 700, size 16, alignment `left`. | (assumed at spec) 2026-12-09 |
| D23 | Bible Preview → Edit tap target | In Preview a tap anywhere enters Edit without selecting a block; the first tap in Edit selects. Why: one predictable entry, no accidental block edit on a scroll-stop tap. | (assumed at spec) 2026-12-09 |
| D24 | New build, unconverted pages | The new iPhone build reads a `canvas` Bible document by converting it in memory with the D18 rules (a Swift port of `canvasBibleToFlow`, tested against the same cases) and saves it as flow. Why: the build ships before the conversion runs (D16), so it meets canvas Bible pages on staging and production. Not showing the old freeform editor for them — two editors again. | (assumed at spec) 2026-12-09 |

## Contract

The document shape is the contract: the server validates and produces it, the iPhone app reads and writes it.

**`bible` content, `type: "flow"`** (envelope unchanged: `schemaVersion: 1`, `kind: "bible"`, `background`, `actions`):

```
content: {
  type: "flow",
  verticalAlignment: "top" | "center" | "bottom",     // D7
  padding: number 16…64,                               // D10, all edges
  blocks: Block[1…40],                                 // page order, top to bottom (D20)
  passages: BiblePassage[0…10]                         // unchanged shape; one per scripture block
}
Block = TextBlock | ScriptureBlock | SpacerBlock
TextBlock      { id, kind: "text", role?: "eyebrow"|"heading"|"body"|"citation"|"prayer",
                 text, font, weight, size, lineHeight?, tracking?, color, alignment, marks? }
ScriptureBlock { id, kind: "scripture", text, font, weight, size, lineHeight? (1–2), color, alignment,
                 startNumber, reference, verseNumbers?: "gutter"|"hidden"|"inline", marks?, highlights? }
SpacerBlock    { id, kind: "spacer", height: number 8…240 }
```
`font`, `weight`, `color`, `alignment`, `marks`, `highlights`, `reference` keep today's text-object
types; every object stays `.passthrough()`. `text` pages keep `type: "canvas"` unchanged.

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `POST /api/lesson-versions/:id/activities` (kind `bible`) | server | iphone | leader session | `{kind:'bible', title, document}` — flow, or canvas (converted, D17) | 201 `{activity, media}`, document flow | 400 VALIDATION (flow rules, D20) · TOO_LARGE (as today) · 409 NOT_DRAFT · 404 |
| `PUT /api/content-activities/:id` (bible) | server | iphone | leader session | `{title?, document}` — flow, or canvas (D17) | 200 `{activity, media}`, document flow | 400 VALIDATION · 409 NOT_DRAFT · 404 |
| lesson version / draft reads (`GET /api/lesson-versions/:id`, `GET /api/lessons/:id/draft`) | server | iphone (editor, player, thumbnails) | leader / member session | unchanged | each `bible` activity's document is flow after the conversion | unchanged |
| template activity writes (templates.ts:132, :604) | server | iphone (lesson templates) | leader session | canvas or flow Bible document | stored flow | 400 VALIDATION |
| program export/import (program-export.ts) | server | server (import of older exports) | leader session | export files may hold canvas Bible documents | imported as flow (D17) | unchanged |
| `npm run convert:bible-flow [--apply | --restore]` | server | ops (owner) | server env | — | per-document report; counts converted / skipped / restored | non-zero exit on any document that fails flow validation after conversion (none written for it) |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | EDIT | `bible` content schema: accepts `type:"flow"` (§Contract); a `canvas` Bible input is converted to flow before validation | activity create/replace, templates, program import (400 VALIDATION) | D5–D10, D17, D20 | open |
| SC2 | ADD | `ActivityDocumentBackup` (id, sourceTable string, sourceId string, kind string, document Json, reason string, createdAt) | `activity_document_backups` — not exposed by any endpoint | D19 | open |
| SC3 | ADD | npm script `convert:bible-flow` → `src/scripts/convert-bible-flow.ts` | ops only | D14, D18, D19 | open |
| SC4 | EDIT | `documentText` · `documentPassages` · `estimateDocumentSeconds` read `content.blocks` for flow documents | derived fields (search text, reading time, passages, content hash) | D5 | open |

**Data plan:** SC2 is an additive table (Atlas migration, `schema/schema.yaml` and `prisma/schema.prisma`
together, per server house rules); undone by dropping it. The conversion (SC3) rewrites
`content_activities.document` and `lesson_template_activities.document` rows of kind `bible` whose
content type is `canvas`, each original kept in SC2 first, `lesson_versions.contentHash` recomputed for
touched versions; `--restore` reverses it. Order per environment: migration → iPhone build on
TestFlight (D16) → `--dry-run` reviewed → `--apply`. Dev first (fixtures regenerate flow directly),
then staging, then production.

## server

- `activity-document.ts`: a `bibleFlowContent` zod schema (§Contract, D20 limits, passage pairing per
  scripture block as today's `bibleContent` refine does per scripture object); `CONTENT_BY_KIND.bible`
  becomes flow; `parseActivityDocument` runs `canvasBibleToFlow` (D18) on a canvas Bible input first
  (D17). `canvasBibleToFlow` is one exported pure function, shared with the script.
- `documentText`, `documentPassages`, `estimateDocumentSeconds`: flow documents read `blocks`
  (`text`/`scripture` text; spacers contribute nothing).
- `src/scripts/convert-bible-flow.ts` + `convert:bible-flow` (D14, D18, D19): dry run by default,
  `--apply` in batches with one transaction per lesson version (rows + backups + contentHash),
  `--restore` from backups; idempotent.
- `ActivityDocumentBackup` model + Atlas migration (SC2).
- Fixtures: `bibleDocument` in `fixtures/activity-documents.ts` produces flow; `activity-samples.ts`
  and `screens/bible-reader.ts` follow; the samples' Bible page shows the owner's example (two
  passages, a citation each, a note, a spacer).

## iphone

All `iphone/MakeReadyUI/` changes go through d2m (`check_project_change` → handover →
`request_project_change`): the editor view's new states are d2m's to spec and build.

- **Editor view (d2m handover, `ActivitiesEditorScreen` + components)** — new **Preview** state for text
  and Bible pages (D1); the Preview → Edit transition with the strip/control bar swap (D2, D13); the
  page control bar (new component: text D3, Bible D10); text tool row without Background and Actions
  (D3); Bible **block stack** in Edit — block selection, block edit bar (D8), spacer slider (D9),
  tap-a-gap insert (D11), Move up/down (D12), vertical scroll while editing (D5); Bible's
  page-laid-out freeform objects removed. Report-only callbacks for every block command; the container
  owns the document.
- **Containers / mappers** — `ActivityDocument` gains `FlowContent` (decode §Contract; `bible` with
  `type:"flow"` → `.flow`; a `canvas` Bible document → `.flow` via the D18 port, D24); `ActivitiesEditorContainer` / `ActivitiesEditorMapper` map flow → the
  view's block state and apply block commands to the raw document (unknown fields kept);
  `BibleScripture` measures the stack (page height = padding + blocks + padding, min 956) and writes
  new Bible pages as flow (D21); `BibleSave` adds a passage as citation + scripture blocks (D6).
- **Player and thumbnails** — `ActivityViewerMapper` and `ActivitiesPlayerScreen` draw a flow page as
  the stack (same measuring as the editor, D7 vertical alignment); `ActivityThumbnail` renders flow.
- **Text pages** — page height per D4 in Preview, Edit and the player.
- **Watch mode** — `WatchLog.note` lines for Preview ↔ Edit and block selection (container only).

## Testing

**server** — `activity-document.test.ts`: flow accepted (each block kind, limits D20, pairing);
rejected shapes (41 blocks, 11 scripture blocks, spacer 300, padding 8, scripture without passage);
canvas Bible input converted then accepted (D17) and the result equals `canvasBibleToFlow`;
`canvasBibleToFlow` ordering by y then x, kept and dropped fields, idempotence; `documentText` /
`estimateDocumentSeconds` / `documentPassages` on flow. Script test (db): dry run writes nothing;
`--apply` converts canvas Bible rows in both tables, writes backups, recomputes contentHash, skips flow
rows and text pages; `--restore` returns the originals; re-running `--apply` changes nothing.
Fixture tests: bible fixtures are flow and parse. `npm run schema:validate` with the migration.

**iphone** — XCTest: `FlowContent` decode/encode round-trip keeps unknown fields; an older-shape
canvas Bible document is read as flow by the D18 port (same cases as the server test) and saved as flow (D24); mapper: flow → block state; block commands (insert at gap, move up/down at the ends, delete,
spacer height, padding, vertical alignment, add verse = citation + scripture) produce the expected raw
document; new Bible page is flow (D21); text page height per D4; layout measuring of the stack.

**Cross-app walk (one, on the owner's phone, Fixtures identity):** open the samples lesson → the Bible
page opens in Preview, scrolls, matches the player → tap → strip slides away, control bar up → Add
verse (John 1:3) → tap the gap between passages → type a note → add a spacer, drag its height → move
the note up → centre the reference → Padding 48 → ✓ → Preview shows the stack → header Done saves →
reopen: unchanged → member player shows the same page. Text page: Preview scrolls to its lowest text →
tap → Background is on the control bar, not the tool row → change it → ✓ → Done. Conversion: on dev,
`convert:bible-flow` dry run then `--apply` on a pre-change canvas Bible page → it opens as a stack in
the same order; `--restore` brings it back.

**Human verification:** the walk above on the owner's phone (watch mode on); the release order (D16)
is the owner's call at release time.

## Out of scope

- Text pages as a flow (D4).
- The web client — it renders no activity documents.
- Video, YouTube, write and poll pages.
- Making Add to Prayer List and the other actions work (Monday backlog item 13756651551), and hiding
  unbuilt action kinds in the Actions rail (a separate fix).
- Per-edge padding, per-block vertical alignment, block drag-reorder.
- Running the staging/production conversion — the owner's release step (D16, Data plan).
