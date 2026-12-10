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
already edits in place above the lesson strip (`ActivityNavBar`)²: a tap enters Editing, a drag enters
Manipulating. A text page shows its tool row (Colour · Background · Align · Font · Actions) only while
editing; a Bible page shows its eight Bible tools while idle. The Highlight and Animation text tools exist
in the view but are switched off. On Bible pages the one scripture object is page-laid-out — no drag, with Padding (inset
16–64), line height, verse numbers and top/center/bottom alignment — while the citation and other text
stay freeform³. Every Bible page scrolls in the editor; a text page never does, though the player scrolls a tall one⁴. The web client renders no activity
documents. The server validates documents on every write⁵ and derives share text, AI prompt text,
reading time, passages and the lesson content hash from them⁶; lesson search reads the stored JSON directly in SQL⁷.

¹ server/src/services/activity-document.ts:30-80 · ² iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift:367, :2002 ·
³ ActivitiesEditorScreen.swift:205-232, ActivitiesEditorMapper.swift:101 · ⁴ ActivitiesEditorScreen.swift:3020 (`canvasScrolls`), ActivityCanvas.swift:397 (`placement`) ·
⁵ activity-document.ts:284 (callers templates.ts:132,:604 · lesson-version.service.ts:224 · program-export.ts:240) ·
⁶ activity-document.ts:310-368 · ⁷ master-search-text.ts:17, lesson-search.ts:46

**Approaches considered.** One design followed from the rulings — no fork. Rejected along the way:
text pages as a flow too (D4), converting Bible pages when read instead of once on the server (D14),
keeping guessed old-style positions for older builds (D15), two specs (text half, Bible half) — the
owner chose one spec.

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | Bible `flow` content shape and validation; canvas-shaped Bible input still accepted, and converted to flow on write once the switch is on (D17); lesson search, share text, reading time and export counts read blocks; one-time conversion script with backups and a dry run; fixtures produce flow Bible pages | §server |
| client | ⬜ | The web renders no activity documents (no reader of the document shape in client/); its member player uses the old step model. Nothing changes there | — |
| iphone | ✅ | Preview and edit modes for text and Bible pages (d2m handover of the editor view); page control bar; Bible block editor; flow rendering in the player, thumbnails and editor; new Bible pages created as flow | §iphone |

**Sequencing:** contract settled → server implements and verifies (contract FREEZES) → iphone builds
against the frozen contract → cross-app walk → release order (D16): server deploy with its migrations
(accepts both shapes, changes nothing stored) → the new iPhone build on TestFlight → the conversion and
its write switch, staging before production.

**Backward compatibility:** the read shape is breaking for released builds (2.1.0 and earlier); every
other change is additive. What a released build does with a flow Bible page: the player shows the
fallback page with the document's own title ("John 3:16 — Update the app to see this.",
ActivityDocument.swift:598); opened from the program page the editor says "Couldn't load this activity."
and goes back; reached by the lesson strip it says "This activity can't be edited yet."; thumbnails show
the Bible glyph. It can never overwrite the flow document (`leave()` saves canvas content only), and the
lesson's other pages are unaffected. The transition: until the switch (D17) is on, a Bible page saved by
an older build stays canvas and keeps working for it; a page saved by the new build becomes flow at once.
A released build that creates or saves a canvas Bible page after the switch is accepted and stored as
flow. Text pages are unchanged in shape.

**Blast radius:** Bible documents are read by `documentText` (og-meta.ts:134, claude.ts:249, :300),
`documentPassages`, `estimateDocumentSeconds`, `hashLessonContent` (lesson-version.service.ts:269,
program-publish.service.ts:178, enrollment-lessons.ts:106, :169), lesson search SQL and its GIN index
(master-search-text.ts:17, lesson-search.ts:46, master-search.ts:261), program export/import
(program-export.ts), the 1.0 content import (`scripts/content-import.ts`), the iPhone player
(`ActivityViewerMapper`), thumbnails (`ActivityThumbnail`), the editor and the Bible save path
(`BibleScripture`, `BibleSave`, `BiblePassageMenu`, `BiblePickFlow`), and the fixtures
(`activity-documents.ts`, `activity-samples.ts`, `screens/bible-reader.ts`).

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
| D1 | Preview | A text or Bible page in the activities editor opens in Preview: drawn exactly as the member player draws it, not editable, the lesson strip shown, the page scrolling vertically whenever it is taller than the viewport. Why: the leader sees what members see. Not edit-on-open (today) — it hides how a long page reads. Amended by D26 (new empty text page) and D27 (what Preview draws). | owner 2026-12-09 |
| D2 | Entering edit mode | A tap anywhere on the page in Preview enters Edit in place on the same screen: the lesson strip slides down off-screen and the page control bar slides up in its place (one combined transition), freeing the strip's height for the page. Not a modal or push from the right — the owner ruled it out. | owner 2026-12-09 |
| D3 | Control bar — text pages | Text page control bar, left to right: Background · Actions · ✓ Done. Background and Actions are removed from the text tool row, which keeps Colour · Align · Font · Highlight · Animation. Why: both are page settings, not text settings. Not leaving Actions in the tool row — same reason as Background. Clarified by D28. | owner 2026-12-09 |
| D4 | Text page layout | Text pages keep free placement (drag, resize, rotate, effects, animation) inside Edit. The page height is max(956 wu, lowest object bottom + 96 wu) so Preview and the player scroll to every object. Not a flow like Bible pages — it would remove rotation and placed effects and convert every text page. The height formula is superseded by D29. | owner 2026-12-09 |
| D5 | Bible layout | Bible pages are a top-to-bottom stack of blocks (the `flow` shape, §Contract): no drag, pinch, rotate or resize handle on any block, in any mode. Why: a consistent layout and scrolling while editing. Not freeform — the owner removed it. | owner 2026-12-09 |
| D6 | Block kinds | Exactly three block kinds: `text` (a reference line, a heading or the leader's own words), `scripture` (one passage's verses) and `spacer` (empty height). Add verse inserts two blocks at the end: a `text` block prefilled with the reference (e.g. "John 1:3", role `citation`) and its `scripture` block. Why: the owner's example layout. Not a single combined reference+verse block — the owner listed them as separate blocks. | owner 2026-12-09 |
| D7 | Alignment | Each `text` and `scripture` block has its own horizontal alignment `left` · `center` · `right`; the stack as a whole has one vertical alignment `top` · `center` · `bottom` (control bar), which applies only when the stack is shorter than the page. Not per-block vertical alignment — blocks would need fixed heights; not page-wide only — a centred reference over left-aligned verses must be possible. | owner 2026-12-09 |
| D8 | Block edit bar | Tapping a `text` or `scripture` block selects it and shows its edit bar: Font (face + weight) · Size · Colour · Align · Move up · Move down · Delete. A `text` block's words are editable in place. A `scripture` block adds Line height · Verse numbers (`gutter` · `hidden` · `inline`) · Highlight · Change passage (today's tools, kept). Its words are never editable. Not typeface-and-size only — alignment is per block (D7) and the verse tools exist today. | owner 2026-12-09 |
| D9 | Spacer | Tapping a spacer selects it and shows a height slider (8–240 wu, default 48) plus Move up · Move down · Delete. Spacers are invisible in Preview and the player; in Edit they show as a faint dashed band. Not presets or one fixed height — same slider pattern as Size and Padding. | owner 2026-12-09 |
| D10 | Control bar — Bible pages | Bible page control bar, left to right: Add verse · Add text · Padding · Background · Actions · Vertical alignment · ✓ Done. Padding is one value (16–64 wu, default 32) applied to all four edges of the stack. Add text appends an empty `text` block (role `body`) at the end and opens it for typing. Not separate per-edge padding — the owner asked for all edges. Amended by D25 (Add spacer) and D30 (top and bottom insets). | owner 2026-12-09 |
| D11 | Tap empty space | In Edit, a tap on the page that hits no block inserts a new empty `text` block (role `body`) at the gap nearest the tap (between the blocks above and below it; before the first or after the last) and opens it for typing. A new block left empty when deselected is removed. Why: the owner's insert gesture. | owner 2026-12-09 |
| D12 | Reorder | Move up / Move down in a block's edit bar swap it with its neighbour; the first block has no Move up, the last no Move down. Not long-press drag — it competes with scrolling; not no reordering — a misplaced block would have to be rebuilt. | owner 2026-12-09 |
| D13 | Leaving Edit | ✓ Done on the control bar returns to Preview: the control bar slides down and the lesson strip slides back. The header's Done still saves the activity (unchanged, `canSave`). Not saving on leaving Edit — one save moment, as today. Clarified by D31 (what already saves at once stays). | owner 2026-12-09 |
| D14 | Existing Bible pages | Every stored Bible document (`ContentActivity` and `LessonTemplateActivity`, kind `bible`, content type `canvas`) is converted once on the server by a script, on dev, staging and production, per D18. Not converting on read — the owner chose one stored shape everywhere; not leaving old pages freeform — two editors forever. | owner 2026-12-09 |
| D15 | Older app builds | Flow documents carry no `objects`, so builds that predate this feature show the existing "A new activity — Update the app to see this." fallback for Bible pages; no old-style positions are stored. Not guessed positions too — the server can't measure text, so they would overlap or clip. | owner 2026-12-09 |
| D16 | Rollout order | Per environment: (1) server deploy with its migrations, the write switch off; (2) the iPhone build that reads flow on TestFlight; (3) `convert:bible-flow` dry run reviewed; (4) switch on (D17) and `--apply`, re-run until it reports 0 left. Staging is checked before production. Why: the new build's flow saves are refused by an old server, and from step 4 older builds show the fallback on every Bible page. Not converting at server deploy — released builds would lose pages before a fixed build exists. | auto (recommended) 2026-12-09 |
| D17 | Canvas Bible input after the change | `parseActivityDocument` accepts a `bible` document as `flow` or `canvas`. A canvas one is validated with today's canvas rules first (same error paths). With the server env `BIBLE_FLOW_CONVERT_ON_WRITE=true` it is then converted (D18) and validated as flow, and the flow document is returned; with it unset (the default) the canvas document is returned unchanged. Every write path stores the RETURNED document: activity create/replace, the three template writes, program import, `scripts/content-import.ts`. Why: without a switch, the first save from a released build after the server deploy would turn its page into one it can't open. Not always-on conversion — that breaks released builds at deploy; not rejecting canvas — an older build could no longer save Bible pages. | auto (recommended) 2026-12-09 |
| D18 | Conversion rules | `canvasBibleToFlow(document)` is pure and deterministic, in TypeScript and Swift, both tested against one shared JSON case file. Input: a valid canvas Bible document; a flow document and any other kind return unchanged. (1) Drop objects whose trimmed text is empty. (2) Order by key, ties by `transform.x`, then array index; the key is `transform.y`, except an object with `role: scripture` AND a valid `reference`, whose key is fixed by its `verticalAlignment`: top/absent 143, center 507, bottom 871 (the page places it, so its stored y is stale). (3) An object with `role: scripture` and `reference` becomes a `scripture` block; every other object a `text` block — a scripture object without `reference` becomes `text` with role `body`. (4) Copy every key, unknown ones included, except `transform`, `animation`, `effect`, `label`, `listStyle`, `inset`, `verticalAlignment`, and on text blocks also `reference`, `startNumber`, `verseNumbers`. (5) Text blocks: `size` = round(size × transform.scale, 2 decimals). (6) A repeated id gets `-2`, `-3`… (7) `padding` and `verticalAlignment` come from the first referenced scripture, else the first scripture-role object, else 32 and `top`. (8) `passages` kept (else `[]`); other content keys kept; `objects` and `verticalAnchor` removed. (9) Envelope untouched. No objects → `blocks: []`. Why: nearest stack to what the leader built. Not by array order — that is creation order, not page order; not by raw y for scripture — changing its alignment never updates it. | auto (recommended) 2026-12-09 |
| D19 | Conversion safety | The script is a dry run by default (unlike `backfill-note-titles.ts`, stated in its header), printing per document: id, kind, block count, and dropped rotation/effect/animation/label/list style, changed ids and removed empty objects. `--apply` writes in one transaction per PROGRAM — `study_programs` row `FOR UPDATE` (publish's lock), then its version rows — converting every version of every lesson, enrollment-owned and soft-deleted included; templates one transaction each. Each original goes to `activity_document_backups` (SC2) first. `contentHash` is recomputed only for versions that are PUBLISHED or enrollment-owned (program drafts keep `''`). A document over the D20 limits is reported, left as canvas, and makes the exit non-zero. `--restore` puts an original back only where the current document deep-equals `canvasBibleToFlow(backup)`; others are reported `edited since, skipped` or `gone`; restored rows lose their backup and hashes are recomputed. Not one transaction per version — a publish in between would see a false change and notify groups; not a bare rewrite — it must be undoable. | auto (recommended) 2026-12-09 |
| D20 | Limits | A flow holds 0–40 blocks, of which at most 10 are `scripture`, and at most 40 `passages`. Each `scripture` block pairs with the first unclaimed matching passage (today's matching rule), so the same passage may appear twice; a paired passage stays within one chapter. Passages with no block are allowed and kept (imported 1.0 pages have them). Block ids are unique. In Edit, at 40 blocks Add verse, Add text and Add spacer are disabled and tap-to-insert does nothing; at 39 blocks or 10 scripture blocks Add verse is disabled. Why: bounded page size under the 256 KB cap. Not a minimum of 1 block — empty Bible pages exist today and deleting the last block must save; not unlimited — layout cost grows per block. | auto (recommended) 2026-12-09 |
| D21 | New Bible pages | Creating a Bible activity (verse picker → `BibleScripture` save) writes a flow document: a `citation` text block, then the `scripture` block, `padding` 32, `verticalAlignment` `top`, with today's starting styles (`BibleScripture.startingSizes`, default face, weight and colour, line height 1.4). Why: no new canvas Bible page after this ships. Not new default styles — the owner set them in bible-activity-defaults. | auto (recommended) 2026-12-09 |
| D22 | Block style defaults | Add text and tap-to-insert blocks: face `sans`, weight 400, size 18, alignment `left`, colour = the first scripture block's colour, else the first text block's, else `#000000` on a light background and `#FFFFFF` on a dark one (the editor's existing light/dark test). Add verse: its citation and scripture copy face, weight, size, colour, alignment and line height from the page's first citation and first scripture block; where there is none, D21's starting styles. Why: added passages match the page. Not a fixed sans 16 bold reference or a white fallback — neither matches the first reference, and white is invisible on the default white page. | auto (recommended) 2026-12-09 |
| D23 | Bible Preview → Edit tap target | In Preview a tap anywhere enters Edit without selecting a block; the first tap in Edit selects. Why: one predictable entry, no accidental block edit on a scroll-stop tap. | (assumed at spec) 2026-12-09 |
| D24 | New build, unconverted pages | The new iPhone build converts a `canvas` Bible document to flow in `ActivityDocument.init(raw:)`, so `raw` itself is flow everywhere (editor, player, thumbnails, disk cache), using the Swift port of D18. Opening a page does not mark it changed; it is saved as flow only when the leader edits it. Why: the build ships before the conversion runs (D16). Not showing the old freeform editor for them — two editors again. | auto (recommended) 2026-12-09 |
| D25 | Adding a spacer | The Bible control bar is: Add verse · Add text · Add spacer · Padding · Background · Actions · Vertical alignment · ✓ Done. Add spacer appends a 48 wu spacer at the end and selects it; it scrolls sideways if it does not fit, ✓ staying fixed at the right. Why: D6 and D9 define spacers but nothing created one. Not a tap-a-gap menu — D11 gives that tap to text. | auto (recommended) 2026-12-09 |
| D26 | New, empty text page | A text page just created opens in Edit. In Preview, a tap on a text page with no objects enters Edit and starts a new text, as tapping an empty page does today. Every other page, including a new Bible page, opens in Preview. Preview/Edit is held by the container's model: it resets to Preview when another chip is chosen and survives the image and passage pickers. Not Preview for a blank page — there is nothing to preview and typing would take an extra tap. | auto (recommended) 2026-12-09 |
| D27 | What Preview draws | Preview draws background, text, label, effect, marks, highlights, verse numbers and action rows or pill like the player, with animations at rest. Links and actions do not respond in Preview: every tap enters Edit. Not playing animations — no control sets them today. Not live actions — a tap must always mean Edit. | auto (recommended) 2026-12-09 |
| D28 | Text tool row contents | The text tool row shows Colour · Align · Font. Highlight and Animation stay switched off, as today (`showsHighlightTool` is Bible-only, `showsEffectsTool` false). Not turning them on — unbuilt features stay hidden. | auto (recommended) 2026-12-09 |
| D29 | Text page height and scrolling | Preview, Edit and the player all take page height and offset from `ActivityCanvas.placement` with the player's `contentExtent` (rotated and scaled boxes plus inline action rows), replacing D4's 956 / +96 formula. In Edit a text page taller than the viewport scrolls from a one-finger drag that starts on empty page; a drag that starts on an object moves it; two-finger gestures never scroll; the height is frozen while an object is moved. Supersedes activities-editor §11 (D24: text pages never scroll) and C-091 D49 (scroll locked outside idle). Not D4's own formula — it ignores action rows and would make Preview differ from the player, breaking D1. | auto (recommended) 2026-12-09 |
| D30 | Stack geometry | Blocks are separated by a fixed 16 wu gap (not stored). Stack top = 107 wu (the clear band under the header / player chrome) + padding; stack bottom = 85 wu + padding, +46 wu when an action is pinned; left and right = padding. Inline action rows follow the last block and count in the height. Page height = max(956 wu, the sum). Editor, player and thumbnail all use one layout function in `BibleScripture`. Not padding alone at the top — the first block would sit under the header. | auto (recommended) 2026-12-09 |
| D31 | What saves when | ✓ adds no save. What saves at once today still does: finishing a text edit, closing the Background or Actions rail, ending highlighting, deleting a block, changing or adding a passage. Style, alignment, spacer height, padding, reorder and Add spacer wait for header Done, Back or a chip change, all of which save. Cancel while typing restores that block's text. Not delaying every save to header Done — it would lose work that is safe today. | auto (recommended) 2026-12-09 |
| D32 | Which bottom bar shows | Edit, nothing selected: the page control bar. A block or text object selected: the control bar is swapped for the block edit bar (Bible) or tool row (text). Deselecting brings the control bar back. The header's Cancel · Done shows only while typing or highlighting. Bible pages scroll in every Edit state, and the block being typed scrolls to stay above the keyboard and its bar. Not two bars stacked — the strip's height was freed for the page. | auto (recommended) 2026-12-09 |
| D33 | Change passage and delete per block | Both act on the selected `scripture` block by id. Change passage replaces its passage, text, reference and startNumber, re-anchors highlights as today, and updates the `citation` block directly above only when that block's text still equals the old reference. Delete removes the block and its paired passage, keeps its citation, and asks first (today's confirmation); text and spacer blocks delete without asking. Not clearing every passage (today) — a page may hold several. | auto (recommended) 2026-12-09 |
| D34 | Activity title | The activity title and `fallback.title` follow the first scripture block's reference and update when that block changes, moves or is deleted; with no scripture block the last title stays. Book names come from `bookNumber`, not from the title text. Not listing every passage — titles stay short in the strip. A title the leader typed is never overwritten: it follows only while it equals the previous reference. | auto (recommended) 2026-12-09 |
| D35 | Highlights on text blocks | `highlights` is allowed on `text` blocks, kept on save and drawn; the Highlight tool is on `scripture` blocks only. Not dropping them — imported 1.0 Bible pages carry highlights with notes on passages that become text blocks. | auto (recommended) 2026-12-09 |
| D36 | Accessibility | Preview has an `Edit page` action; each block reads its kind and text; Move up, Move down, Delete and every bar control are labelled; the spacer slider speaks its height. Not deferred — every control needs a label under the design rules. | auto (recommended) 2026-12-09 |

## Contract

The document shape is the contract: the server validates and produces it, the iPhone app reads and writes it.

**`bible` content, `type: "flow"`** (envelope unchanged: `schemaVersion: 1`, `kind: "bible"`, `background`, `actions`):

```
content: {
  type: "flow",
  verticalAlignment: "top" | "center" | "bottom",     // D7
  padding: number 16…64,                               // D10, all edges
  blocks: Block[0…40],                                 // page order, top to bottom; ids unique (D20)
  passages: BiblePassage[0…40]                         // unchanged shape; each scripture block pairs with one, extras allowed (D20)
}
Block = TextBlock | ScriptureBlock | SpacerBlock
TextBlock      { id, kind: "text", role?: "eyebrow"|"heading"|"body"|"citation"|"prayer",
                 text, font, weight, size, lineHeight?, tracking?, color, alignment, marks?, highlights? }
ScriptureBlock { id, kind: "scripture", text, font, weight, size, lineHeight? (1–2), color, alignment,
                 startNumber, reference, verseNumbers?: "gutter"|"hidden"|"inline", marks?, highlights? }
SpacerBlock    { id, kind: "spacer", height: number 8…240 }
```
Absent `verseNumbers` draws as `inline`, as today. Text block `lineHeight` is unbounded, scripture 1–2, as today.
An unknown block kind is refused by the server and skipped (kept in `raw`) by the app.
`font`, `weight`, `color`, `alignment`, `marks`, `highlights`, `reference` keep today's text-object
types; every object stays `.passthrough()`. `text` pages keep `type: "canvas"` unchanged.

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `POST /api/lesson-versions/:id/activities` (kind `bible`) | server | iphone | leader session | `{kind:'bible', title, document}` — flow or canvas (D17) | 201 `{activity, media}`; document as stored | 400 VALIDATION (flow rules, D20) · 413 TOO_LARGE · 409 NOT_DRAFT / LOCKED / CONFLICT · 404 |
| `PUT /api/content-activities/:id` (bible) | server | iphone | leader session | `{title?, document}` — flow or canvas (D17) | 200 `{activity, media}`; document as stored | 400 VALIDATION · 413 TOO_LARGE · 409 NOT_DRAFT / LOCKED / CONFLICT · 404 |
| document reads: `GET /api/lesson-versions/:id` · `GET /api/lessons/:id/draft` · `GET /api/scheduled-lessons/:id/version` · `GET /api/programs/:id` · enrollment and schedule responses · template reads | server | iphone (editor, player, thumbnails) | leader session | unchanged | each `bible` document is flow or, until converted, canvas | unchanged |
| `POST /api/templates` · `POST /api/templates/:id/activities` | server | iphone (lesson templates) | leader session | canvas or flow Bible document | the parsed document, stored (D17) | 400 `{error:'Invalid request', details}` |
| `PATCH /api/templates/:id/activities/:activityId` | server | iphone (lesson templates) | leader session | canvas or flow Bible document | the parsed document, stored (D17) | 400 VALIDATION · 413 TOO_LARGE |
| program export/import (program-export.ts) | server | server (import of older exports) | leader session | export files may hold canvas Bible documents | imported per D17 | unchanged |
| `convert:bible-flow` with `--apply` or `--restore` (deployed: `node dist/scripts/convert-bible-flow.js`) | server | server (run by the owner) | server env | — | per-document report; counts converted / skipped / restored / left | non-zero exit on any document that can't convert (none written for it) |

No write has an optimistic version check; last write wins under the row lock, as today.

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | EDIT | `bible` content schema: accepts `type:"flow"` (§Contract) beside today's `canvas`; with the D17 switch on, a valid canvas input is converted to flow | activity create/replace, templates, program import (400 VALIDATION) | D5–D10, D17, D20 | landed d7eed0d2 |
| SC2 | ADD | `ActivityDocumentBackup` (id, sourceTable string, sourceId string, kind string, document Json, reason string, createdAt), unique (sourceTable, sourceId), no foreign key (it spans two tables) | `activity_document_backups` — not exposed by any endpoint | D19 | landed 20261209220000_activity_document_backups |
| SC3 | ADD | npm script `convert:bible-flow` → `src/scripts/convert-bible-flow.ts` | ops only | D14, D18, D19 | landed 3d07a7ce |
| SC4 | EDIT | `documentText` · `estimateDocumentSeconds` read `content.blocks` for flow documents (`documentPassages` already works); program export's `readBlocks` counts `text` and `scripture` blocks | derived fields (share text, AI prompt text, reading time, export preview) | D5 | landed 45ff0c33 |
| SC5 | EDIT | `content_activities_search_idx` (GIN), `LESSON_SEARCH_TEXT_SQL`, lesson-search `documentTexts`: add `jsonb_path_query_array("document", '$.content.blocks[*].text')` | lesson search results and snippets | flow Bible pages stay findable | landed 20261209210000_bible_flow_search_index |
| SC6 | ADD | server env `BIBLE_FLOW_CONVERT_ON_WRITE` (default off) | not exposed | D17 | landed d7eed0d2 |

**Data plan:** SC2 is an additive table (model in `schema/schema.yaml` beside ContentActivity, Prisma and
the Atlas migration generated from it); undone by dropping it. SC5 is a second, hand-managed migration in
the pattern of `20261107221726_text_activity_search_indexes.sql` (new file, different suffix; drop and
recreate the index; the old file is not edited), because atlas keeps hand-managed indexes out of its diff.
The two are independent. The conversion (SC3) rewrites `content_activities.document` and
`lesson_template_activities.document` rows of kind `bible` with canvas content per D19, originals kept in
SC2. Backups are kept until the owner drops them after production is confirmed. Order per environment:
D16. Dev first (fixtures regenerate flow directly), then staging, then production.

## server

- `activity-document.ts`: today's `bibleContent` stays as the canvas schema; a `bibleFlowContent` zod
  schema is added (blocks a discriminated union on `kind`; D20 limits and pairing). `bible` dispatches on
  `content.type`, never `z.union` (it loses error paths). `parseActivityDocument` follows D17.
  `canvasBibleToFlow` (D18) is one exported pure function, shared with the script; its cases live in one
  JSON file the iPhone tests read too.
- `documentText`, `estimateDocumentSeconds`: flow documents read `blocks` (`text`/`scripture` text in
  order; spacers contribute nothing); `'flow'` joins the estimate's type check.
- `routes/templates.ts`: the two creates and the PATCH store the parsed document (today they store the raw
  input, :216, :515, :613). `scripts/content-import.ts` replaces each bundle document with the parsed one
  before hashing and writing.
- Search (SC5): both SQL constants and the new index migration; the two search tests that read the old
  migration file point at the new one.
- `program-export.ts:177`: preview counts per SC4.
- `src/scripts/convert-bible-flow.ts` + `convert:bible-flow` (D14, D18, D19): exported function + main
  guard as in `backfill-note-titles.ts`; deployed as `node dist/scripts/convert-bible-flow.js` (the image
  has no tsx); never prefixed with `dotenv --`.
- `ActivityDocumentBackup` model + migration (SC2).
- Fixtures: `bibleDocument` in `fixtures/activity-documents.ts` produces flow; `activity-samples.ts`
  and `screens/bible-reader.ts` follow, except `legacyDocument()` (`fixture-bible-2`), kept canvas on
  purpose as the page the walk converts; the samples' Bible page shows the owner's example (two
  passages, a citation each, a note, a spacer).

## iphone

All `iphone/MakeReadyUI/` changes go through d2m (`check_project_change` → handover →
`request_project_change`): the editor view's new states are d2m's to spec and build. The request names the sections it
supersedes (activities-editor §3, §10.2, §11, §20.3, §22–24, §30.2, §33; C-091 D49) and this worktree's branch.
`ActivityThumbnail.swift` and everything under `iphone/MakeReady/` is app-owned.

- **Editor view (d2m handover, `ActivitiesEditorScreen` + components)** — new **Preview** state for text
  and Bible pages (D1); the Preview → Edit transition with the strip/control bar swap (D2, D13); the
  page control bar (new component: text D3, Bible D25); text tool row without Background and Actions
  (D28); bar swapping (D32); what Preview draws (D27); text page scrolling (D29); accessibility (D36); Bible **block stack** in Edit — block selection, block edit bar (D8), spacer slider (D9),
  tap-a-gap insert (D11), Move up/down (D12), vertical scroll while editing (D5); Bible's
  page-laid-out freeform objects removed. Report-only callbacks for every block command; the container
  owns the document.
- **Containers / mappers** — `ActivityDocument` gains `FlowContent` (decode §Contract; `bible` with
  `type:"flow"` → `.flow`; a `canvas` Bible document is converted in `init(raw:)`, D24); `ActivitiesEditorContainer` / `ActivitiesEditorMapper` map flow → the
  view's block state and apply block commands to the raw document by block id (unknown fields and unknown block kinds kept);
  `BibleScripture` lays out the stack (D30) and writes
  new Bible pages as flow (D21); `BibleSave` adds a passage as citation + scripture blocks (D6), through a new
  `BiblePickFlow.Caller` case for adding to a page; `BiblePassageEditing` works per block (D33); titles per D34.
- **Player and thumbnails** — `ActivityViewerMapper` and `ActivitiesPlayerScreen` draw a flow page as
  the stack (same measuring as the editor, D7 vertical alignment); `ActivityThumbnail` renders flow, with
  `renderVersion` raised so cached thumbnails redraw. Actions show on Bible pages too (D30).
- **Text pages** — page height and scrolling per D29 in Preview, Edit and the player; new pages per D26.
- **Watch mode** — `WatchLog.note` lines for Preview ↔ Edit and block selection (container only).

## Testing

**server** — `activity-document.test.ts`: flow accepted (each block kind, empty `blocks`, limits D20,
extra passages, the same passage twice); rejected shapes (41 blocks, 11 scripture blocks, spacer 300,
padding 8, scripture without passage, duplicate ids, unknown kind); canvas input returned unchanged with
the switch off and equal to `canvasBibleToFlow` with it on; malformed canvas → 400, never 500.
`canvasBibleToFlow` on the shared cases: order by key with stale scripture y at each vertical alignment,
ties, scale, scripture without `reference`, empty objects, duplicate ids, kept and dropped fields, empty
page, idempotence. `documentText` / `estimateDocumentSeconds` / `documentPassages` on flow. All three
template writes and content-import store the parsed document. Search finds text in a flow page and the index
equals its SQL constant. Export preview counts flow blocks. Script test (db): dry run writes nothing;
`--apply` converts both tables, writes backups, recomputes hashes for published and group-owned versions
only, skips flow rows and text pages, and a publish afterwards reports no change; re-running changes
nothing; `--restore` returns originals and skips edited and deleted rows. Fixture tests: bible fixtures
parse and are flow except `fixture-bible-2`; `activities-screens.db.test.ts` follows the samples' current
actions. `npm run schema:validate` with the migration.

**iphone** — XCTest: `FlowContent` decode/encode round-trip keeps unknown fields; an older-shape
canvas Bible document is read as flow by the D18 port (the server's shared case file) and saved as flow only when edited (D24); mapper: flow → block state; block commands (insert at gap, move up/down at the ends, delete,
spacer height, padding, vertical alignment, add verse = citation + scripture, add spacer, change passage, delete with its passage) produce the expected raw
document; new Bible page is flow (D21); text page height per D29; the stack
layout (D30), including measured against drawn height over a 20-block page; limits disable the Add controls (D20);
titles (D34). `BibleEditorTests`, `BibleScriptureTests`, `BiblePassageEditingTests` and the Bible parts of the viewer and
thumbnail tests assert the old layout and are rewritten.

**Cross-app walk (one, on the owner's phone, Fixtures identity):** open the samples lesson → the Bible
page opens in Preview, scrolls, matches the player → tap → strip slides away, control bar up → Add
verse (John 1:3) → tap the gap between passages → type a note → Add spacer, drag its height → move
the note up → centre the reference → Padding 48 → ✓ → Preview shows the stack → header Done saves →
reopen: unchanged → the player (Calendar → the lesson → Preview) shows the same page. Text page: Preview scrolls to its lowest text →
tap → Background is on the control bar, not the tool row → change it → ✓ → Done. Conversion: the canvas
fixture page (`fixture-bible-2`) already opens as a stack; `convert:bible-flow` dry run lists it, `--apply`
stores it as the same stack, `--restore` brings the canvas document back.

**Human verification:** the walk above on the owner's phone (watch mode on); the release order (D16)
is the owner's call at release time.

## Out of scope

- Text pages as a flow (D4).
- The web client — it renders no activity documents.
- Video, YouTube, write and poll pages.
- Making Add to Prayer List and the other actions work (Monday backlog item 13756651551), and hiding
  unbuilt action kinds in the Actions rail (a separate fix).
- Per-edge padding, per-block vertical alignment, block drag-reorder.
- Export preview's `scriptureReferences` reading top-level `passages` (an existing bug, unrelated).
- Writing a note on a highlight from the editor (drawn, not wired today).
- Running the staging/production conversion — the owner's release step (D16, Data plan).

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | contract: converting on write would break released builds at server deploy, not on conversion day | D16, D17 — both shapes accepted, conversion behind a switch |
| F2 | contract: imported 1.0 Bible pages hold scripture without `reference`, unpaired or cross-chapter passages, and no objects at all; D18/D20 as first written would refuse them | D18, D20, D35 |
| F3 | contract: lesson search reads `content.objects` in SQL and a GIN index, so flow pages would vanish from search | SC5 |
| F4 | contract: template writes and content-import store the raw input, not the validated document | D17, §server |
| F5 | data: one transaction per version let a publish see a false change and notify groups; restore could overwrite newer edits | D19 |
| F6 | the client ⬜ row was checked: no reader of the document, endpoint or shape in client/ | holds |
| F7 | build-time risk: whether any real page exceeds 40 blocks or 10 scripture blocks is unknown until the script's dry run meets staging data | the conversion-script task reports over-limit pages separately; the owner reads the dry run before `--apply` (D16) |
| F8 | build-time risk: the player places blocks from estimated text heights, so errors add up over many blocks | the stack-layout task tests estimated against drawn height over 20 blocks |
| F9 | build-time risk: d2m holds `activities-editor` as a draft with an open stop, an unrecorded change about the YouTube page's header (`cmxbitnlh000qv09vaaln9bq3`, unrelated to this feature) and OQ-activities-editor-040 open | the first iphone handover task settles these through the d2m channel before requesting the new states |
| F10 | build-time risk: d2m's recent edits landed uncommitted in the main checkout, not a worktree | the handover task names this branch in the request and confirms the edits are in this worktree before its commit |
| F11 | build-time risk: the scripture block edit bar holds about 11 controls on a 440 wu page | the handover asks for a sideways-scrolling bar; the walk checks every control is reachable |

## Plan

The plan, task by task: `docs/features/activity-preview-edit/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · the `flow` Bible content shape validates
- Phase 1 · Task 2 · one pure conversion from canvas to flow, behind the write switch
- Phase 1 · Task 3 · share text, reading time, lesson search and export counts read blocks
- Phase 2 · Task 4 · template writes and the content import store the parsed document
- Phase 2 · Task 5 · the undoable conversion script and its backups
- Phase 2 · Task 6 · fixtures write flow Bible pages; freeze the contract
- Phase 3 · Task 7 · the app decodes flow pages, converts canvas ones and lays out the stack
- Phase 3 · Task 8 · the player and thumbnails draw flow pages
- Phase 3 · Task 9 · pure block commands on a flow document
- Phase 4 · Task 10 · d2m builds Preview, Edit, the control bar and the block stack
- Phase 4 · Task 11 · text pages open in Preview and edit in place
- Phase 5 · Task 12 · every Bible page is a flow page, edited as blocks
- Phase 5 · Task 13 · add a passage, change one passage, and titles that follow
- Phase 5 · Task 14 · retire the freeform Bible layout from the app
- Phase 5 · Task 15 · d2m retires the old Bible inputs of the editor view

## Fixes

Evidence: `.builder/activity-preview-edit/agent-walk/round-1/` (report.md and the numbered screenshots).
`iphone/MakeReadyUI/` is d2m's: `check_project_change` before any edit there.

- [x] iphone: I6 — the Bible page follows every block command after a slider was dragged — expected Move up/down and Delete to show at once and ✓ Preview to show the new order, saw the page keep the old order after any drag of spacer Height, Padding or Size while the new order was saved (without a drag the same buttons work; lead, not traced: `stackSliding` in `ActivitiesEditorScreen.swift`, the `.onChange(of: state)` re-seed and `stackSlider`) (agent walk round 1) — fixed 7f2204fc: iOS 26's slider sends a value after the lift, which SwiftUI reports as an edit that never ends; a changed stack is now always taken
- [x] iphone: E1 — same cause as I6: after the spacer-height drag, Move up on the note — expected the note to move on the page and ✓ Preview to show the stack as saved, saw both keep the old order until the lesson was reopened (agent walk round 1) — fixed with I6, 7f2204fc
- [x] iphone: I8 — typing in a block near the page's bottom — expected the block to stay above the keyboard and above its edit bar, also as it grows, saw the last block behind the edit bar and its second line touching the keyboard until the page was dragged by hand (lead: `typingOffset` in `ActivitiesEditorScreen.swift`) (agent walk round 1) — fixed 7d54c41b: the canvas's own re-anchor undid the reveal; it now runs after it and follows the page as it grows
- [x] iphone: I9 — the samples lesson's "Long text" page — expected its text in Preview, Edit and the player, scrolling to the lowest line (D1, D29), saw a blank page in the editor and the player; text draws at 2,707 pt tall (8,122 px) and not at 2,817 pt (8,451 px), which points to an 8,192 px layer limit in the simulator (not confirmed; not known whether main or a real iPhone does the same) (agent walk round 1) — fixed cedc38e0 by d2m (C-092, change cmxhdu0bc): a text over 2,048 pt draws in slices, because one render layer past the texture limit draws nothing. A real iPhone's own limit is not measured
- [x] iphone: I9 — typing in a tall text page (samples lesson → Long text → tap the page, tap the text, type one letter) — expected the page to keep its colour and the typed words to stay in view above the tool row and keyboard, saw the page scroll past its own end (canvas top at −4,266 for a 3,510 pt page), the text on black and the typed words at the text's end out of sight until the page was dragged or Done tapped; nothing is lost. Both tries, and also with a 1,701 pt page, so not the slicing of cedc38e0. Leads, not traced: `typingOffset` answers nil for text pages (`guard isBlockPage`), so something else scrolls — the text view's own caret scroll, `editSlotShift`, or C-091's re-anchor when the column resizes; check whether it predates 7d54c41b. The test types into the seeded text and checks the caret's line and the page's end. Evidence: `.builder/activity-preview-edit/agent-walk/round-2/` 31–33 (agent walk round 2) — fixed 6932f88a: the open text follows the page's scroll (§33.2), so the system's scroll to the caret, hidden far below the keyboard, never reached it and ran the page past its end; a text too tall for the edit slot is now lifted until its last line clears the tool row, its width handles staying beside the part that shows. Older than 7d54c41b: that scroll driver does nothing on text pages
- [x] iphone: I9 — dragging a tall text right after resizing it (samples lesson → Long text → Edit, open the text, make it much taller with the width handle or size slider, Done, then drag near the text's top without reopening the page) — expected the drag to move the text, saw nothing move, page or text, until the page was reopened (7 of 7 drags over 4 launches, by width handle and by size slider; the same drag works before the resize and far down the resized text). Cause, read in the code and not yet proven by a test: in `ActivitiesEditorScreen.swift` the height reported by `.onGeometryChange` reaches `measuredHeights` only while the object is not being edited, and closing the edit changes no height, so `grabAreas` → `objectHeight` tests touches against the height from before the edit (3,318 of 6,581 pt, centred); `drawnHeights` already holds the right value. Older than 6932f88a. The test resizes an open text, closes it and checks its grab area covers the text's first and last lines. Evidence: `.builder/activity-preview-edit/agent-walk/round-3/` 22–25 and report.md Found 1 (agent walk round 3) — fixed a5fc0d6d: closing an edit changes no layout, so the height from before it stayed in use; closing now takes what is drawn. Snapping had the same fault (a text narrowed while open snapped by its old width) and is fixed with it
