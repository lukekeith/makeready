# text-edit-in-place — spec
> md · no ticket

## Idea

**Why.** Text pages now carry themes: a font, size, colour, placement and decorations chosen as a whole. In the lesson editor's Edit mode, tapping a text on a text page lifts it out of the themed layout and animates it into a separate 392-wide edit box in the middle of the page, level and at normal size. The leader types in a block that no longer looks like the page they are designing. And choosing a theme on a brand-new, empty text page sets only the theme and background — no text box appears, so the leader sees none of the theme's type until they tap the page to add one (which does take the theme's style), and an empty box on a themed page is thrown away when the edit ends.

**What success looks like.** A leader taps a text on a themed page and types right there, in the theme's font and size, at its angle; the page scrolls so the line they are typing sits just above the keyboard, as a Bible page already does. A leader who creates a text page and picks a theme sees the theme's text box appear in place, styled, with the theme's grey demo line, and the keyboard already up — the first key press starts their text.

**In your words.** "it makes more sense to edit the text in place than animating it to a new position … scroll up on the actual activity to where the text I'm editing will be in view above the keyboard" → D1, D2, D3. "if I select a theme from a new activity with no text added yet, I would expect the text from the theme to be added for me to edit. That way the font face, size, color etc. are all added to my activity" → D4, D5. "Every box that comes with the theme should be added with the demo text from the theme as a placeholder for each" → D5, D6.

**The concept.** Two changes to the lesson editor's text page, iPhone only.

1. *Edit in place.* Opening a text for typing no longer moves it. The object stays at its stored transform (centre, width, scale, rotation); its input, caret, selection and width handles are drawn there. The page scroll keeps the caret's line above the bar and the keyboard, using the mechanism block (Bible/flow) pages already use. Highlighting a text works in place the same way.
2. *Themes fill an empty page.* Applying a theme to a text page with no text objects adds the theme's boxes — every text theme today has exactly one — styled and placed by the theme engine, with empty text and the theme's demo line as a grey placeholder. Closing the themes sheet opens that box for typing.

**How it fits today.** The edit box ("edit slot") is the activities-editor screen's §2 item 3: the edited object is drawn alone at a 392 wu slot centred on 478 wu, animated from its transform over 150 ms, and lifted when tall¹. Flow/Bible pages (`blockPage`) are already edited in place, the page scrolled by `typingOffset` so the typed line stays above the keyboard². Applying a theme restyles only the objects the page already has³; the theme cards draw the page's own text⁴. C-092 shows one fixed placeholder, "Type something…", in white at 50%⁵, and draws the object level and at scale 1 while editing. The editor drops a new object left empty, and on a themed page drops ANY empty object, when the edit ends⁶; Preview hides an empty object⁷. On an empty page the theme cards already draw a sample — the proof's two-paragraph medium text⁴.

**Approaches considered.** *Chosen:* edit at the object's own transform and scroll the page — it reuses the block page's reveal, removes the animation entirely, and shows exactly what members see. *Rejected:* straightening and normal-sizing the text in place while typing — it keeps a small movement the owner asked to remove. *Rejected:* inserting the demo line as real saved text — members would see an untouched sample on a page the leader never finished. *Rejected:* a title-plus-body pair — the themes design one box each.

¹ `iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift:1764-1857`, `:4739`, `:4756-4758`, `openTextLift` `:4270` · ² `:913`, `typingOffset` `:2923` · ³ `iphone/MakeReady/UI2/Containers/Programs/TextThemeDocument.swift:13` · ⁴ `ActivitiesEditorContainer.swift:324-330` (`textThemeCardPage`) · ⁵ `iphone/MakeReadyUI/CanvasTextObject.swift:345`, `:431-437`, `:555` · ⁶ `ActivitiesEditorContainer.swift:1300-1322`, `:1585` · ⁷ `ActivitiesEditorScreen.swift:1855` · demo line: `docs/features/lesson-themes/design-proof.html:918-921`

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ⬜ | Nothing: a placeholder is never stored, and an empty text object is already a valid document object (no new field, no new endpoint). | — |
| client | ⬜ | Nothing: the web client has no renderer for canvas text documents (nothing under `client/` reads `verticalAnchor` or `themeOverrides`), so neither change reaches it. | — |
| iphone | ✅ | Text page Edit opens a text in place and scrolls to the caret; a theme on an empty text page adds its box with a demo placeholder and opens it for typing; theme cards on an empty page draw the demo line. | §iphone |

**Sequencing:** iPhone only. The d2m-built views (activities-editor screen, C-092) change first through d2m's handover lane; the container wiring follows against them.

**Backward compatibility:** No wire or document shape changes. A released build opening a page this build saved sees an ordinary text page — at most one text object with empty `text`, which it already draws as nothing in the player and shows with its own placeholder in Edit.

**Blast radius:** Every reader of a text page's document — the player, the rail and program-home thumbnails, the theme cards — reads the same objects as before; an empty object draws nothing in viewer mode (C-092 D9).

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
| D1 | Where a text is edited on a text page | On a `text` page in the lesson editor's Edit mode (`isPagedText`), opening a text object for typing (tap, or a new object added) draws its input, caret, selection and width handles at the object's stored transform — same centre, width, scale and rotation as in Preview. The edit slot (392 wu at 478 wu), the 150 ms move between transform and slot, and `openTextLift` are removed for text pages. Rejected: keeping the slot — it moves the text away from the themed layout the leader is designing. | Luke 2026-12-13 |
| D2 | Rotated or resized text | A rotated or scaled object is edited as it sits: rotation and scale are not reset while typing, and nothing animates when the edit opens or closes. Rejected: straightening it to level and scale 1 in place while typing — it keeps the movement the owner asked to remove. | Luke 2026-12-13 |
| D3 | Keeping the typed line in view | While a text on a text page is open for typing, the page scrolls (the existing `CanvasScrollDriver` reveal) so the end of the open text (where C-092 draws the caret) sits at least `typingClearance` above the bottom bar and the keyboard; when it is already visible the page does not move. Measured on the bottom of the object's drawn frame after scale and rotation. A text page that otherwise does not scroll takes the bottom scroll inset (bars + keyboard) while a text is open or highlighting, as block pages do, so the reveal can reach. The sideways nudges (`draftCentreX`, `slotCentreX`) are dropped on text pages. Rejected: lifting the object above the keyboard — that is the movement D1 removes. | (assumed at spec) 2026-12-13 |
| D4 | A theme on an empty text page | Applying a text theme (any card except Blank slate) to a `text` canvas page with zero text objects adds the theme's text boxes, then styles and places them with the theme engine exactly as for a page that had them. Every text theme in the catalogue defines one box, so one object is added. Rejected: setting only the theme id and background (today) — the theme's type never reaches the page. | Luke 2026-12-13 |
| D5 | What the added box holds | Each added object has empty `text` and shows the theme's demo line as its placeholder, drawn in the object's own font, size, weight and colour at the placeholder opacity C-092 uses today. The placeholder is never written to the document. In viewer mode (player, Preview, thumbnails) an empty object draws nothing. Rejected: real saved demo words — members would see an untouched sample. | Luke 2026-12-13 |
| D6 | The demo line | The demo line is the one every text theme shares in the design proof, short tier: "Are you walking with God, or just walking near Him?". It lives on the theme catalogue (C-175) as the theme's placeholder so a later theme may carry its own. Rejected: C-092's generic "Type something…" — it doesn't show the theme's look. | Luke 2026-12-13 (grounded in design-proof.html:920) |
| D7 | Opening the added box | When the themes sheet closes and the page holds exactly the box D4 added and it is still empty, that box opens for typing with the keyboard up. Picking themes while the sheet is open never opens the keyboard. Rejected: waiting for a tap — on an empty page typing is the only next step. | Luke 2026-12-13 |
| D8 | An added box left empty | Today any empty object on a themed page is dropped when an edit ends (`isThemedObjectEmpty`), and the document has no marker that a box was added by a theme. Ruling (narrowed at build 2026-12-13): on a THEMED text page, keep the page's ONLY text object when an edit leaves it empty (it carries the theme's style and placeholder, and survives a reload); an empty box beside another object is still dropped, and an unthemed page keeps text-activity-v2's drop of a new empty object. Superseded wording 2026-12-13: "keep an empty object when every text object on the page is empty" — it would also keep empty boxes on unthemed pages and let empty boxes accumulate. Rejected: a stored theme-added marker — a document change for a transient fact; a memory-only flag — lost on reload, so the box vanishes the next time it is edited empty. | Luke 2026-12-13 |
| D9 | Blank slate on an empty page | Blank slate on a text page with zero objects adds one box on the plain defaults with C-092's generic placeholder "Type something…". Rejected: adding nothing — inconsistent with D4. | (assumed at brainstorm) 2026-12-13 |
| D10 | Theme cards on an empty page | While the page has no text, or only empty text objects, each theme card draws the demo line (D6) in that theme's style, as a non-empty page's cards draw its own text. Rejected: cards showing only the ground — nothing to compare. | (assumed at brainstorm) 2026-12-13 |
| D11 | Bible and other page kinds | Bible/flow pages (`blockPage`) and every non-`text` kind are unchanged: they already edit in place or have no canvas text. Rejected: changing Bible pages too — they already edit in place, so there is nothing to change. | (assumed at brainstorm) 2026-12-13 |
| D12 | Highlighting | Highlighting a text on a text page (§20.2) also happens at the object's transform, with its spans; the same reveal (D3) keeps the selection visible. Rejected: keeping highlighting in the slot — two different places for the same text. | (assumed at spec) 2026-12-13 |
| D13 | Furniture while editing | Other objects keep today's dimming while one is open, the tool bar and size slider stay where they are today, and the width handles sit on the object's drawn frame. Rejected: hiding the other objects while editing — the leader loses the layout context the in-place edit exists to keep. | (assumed at spec) 2026-12-13 |
| D15 | Lists and marks while typing | Opening a text for editing draws it without its list markers, start number, inline marks and highlights (`ActivitiesEditorScreen.swift:1778-1798`), so a list or a marked text reflows when opened in place. Ruling: accept the reflow for now — the text stays at its place, angle and size; only those decorations hide while typing. Rejected: drawing markers and marks live while typing — C-092's editor would need list-aware input, a much larger change. | Luke 2026-12-13 |
| D14 | Who changes the d2m views | The activities-editor screen and C-092 (placeholder text as a prop) are d2m-built; their change is requested through d2m's handover lane (`request_project_change`), never edited in place. The container (theme apply, auto-open, keep-empty) changes in `MakeReady/UI2`. Rejected: a container-only workaround — the house rule forbids it. | (assumed at spec) 2026-12-13 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| C-092 `placeholder: String?` prop — the text shown when `text` is empty in editor mode, drawn in the object's own colour at placeholder opacity; nil = "Type something…". And editor mode keeps the object's scale and rotation (today `:435-436` force identity) | d2m (iphone/MakeReadyUI) | iphone `ActivitiesEditorContainer` via the activities-editor screen state | — | — | — | — |
| activities-editor State: one page-level `placeholder` (from `TextTheme.named(themeId)?.placeholder`); text pages edit and highlight at the object transform (no edit slot) | d2m (iphone/MakeReadyUI) | iphone `ActivitiesEditorContainer` / `ActivitiesEditorMapper` | — | — | — | — |
| C-175 `TextTheme.placeholder: String`, defaulted in its private init so the 24 entries need no edit | d2m (iphone/MakeReadyUI) | iphone `TextThemeDocument`, `TextThemeCard` | — | — | — | — |

## Schema & API changes

No schema change (established 2026-12-13). An empty `text` on a text object is already valid.

## iphone

**d2m (handover lane, D14)** — one request covering:
- **activities-editor screen**: on `isPagedText` pages, the edited (and highlighting) object is drawn at its transform, not the edit slot; remove the slot move and `openTextLift` for text pages; the caret reveal of D3 drives `CanvasScrollDriver.revealOffset` for text pages as `typingOffset` does for block pages; width handles on the drawn frame; grab areas and hit testing follow the object's frame. Per-object placeholder passed to C-092.
- **C-092**: a `placeholder` prop (D5), drawn in the object's own style.
- **C-175**: a `placeholder` value per theme (D6).

**Container (`MakeReady/UI2/Containers/Programs/`)**:
- `TextThemeDocument.apply` / `blankSlate`: when the page has zero text objects, insert one object (D4, D9) before resolving, so the engine places and styles it; mark it theme-added.
- `ActivitiesEditorContainer`: theme-added empty objects are kept on Done/commit (D8); on themes-sheet close, open the theme-added empty box for typing (D7); pass the placeholder per object into the screen state.
- `TextThemeCard` state: an empty page's card copy uses the demo line (D10).
- Rules from `iphone/.claude/CLAUDE.md` § Every activity behaves the same outside Edit are unaffected — this changes Edit mode only; Preview drawing, swipe and Done are untouched.

## Testing

- **iphone unit (MakeReadyCaptureTests):** `TextThemeDocument.apply` on an empty text page adds one object with empty text, the theme's font/size/colour and the engine's transform; on a page with text it adds nothing; `blankSlate` on empty adds one plain object; the editor keeps a theme-added empty object on commit and still drops a user-added one; the theme card state for an empty page carries the demo line; the reveal offset for a text page with a caret below the keyboard line equals the overlap and is nil when visible.
- **d2m renders:** activities-editor text page Editing state — a rotated, scaled themed text open in place with the keyboard; the empty themed box with its grey demo line. Owner approves renders before wiring.
- **Walk (device, the owner's iPhone, Local):**
  1. Open a lesson → a themed text page → Edit → tap the text. It does not move; the keyboard comes up; type a long paragraph — the page scrolls so the line you type stays above the keyboard.
  2. Rotate and pinch a text in Edit, then tap it — it opens at its angle and size.
  3. Add a new text page → Theme → pick three themes (the box appears styled with the grey demo line each time, no keyboard) → close the sheet — the keyboard comes up on the box; type — the demo line disappears and your words take the theme's style.
  4. Leave a new themed page without typing → Preview and the player show the themed ground with no text; return to Edit — the box with the grey demo line is still there.
  5. Blank slate on an empty page → one plain box with "Type something…".
  6. A Bible page edits exactly as before.

## Out of scope

- The blank text and cover thumbnails on program home and the Edit lesson rail — a separate bug fixed outside this feature.
- Per-theme demo lines (the catalogue gets the field; every theme uses the shared line for now).
- Editing in place on the web client.
- Cover pages' title/subtitle editing (already in place, cover-designs).

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | Typing on rotated/scaled text: C-092's input is a clear SwiftUI `TextField(axis: .vertical)` overlay (`CanvasTextObject.swift:823-840`); the caret is self-drawn at the end of the text and follows the transform, but the system selection UI acts on the field inside `scaleEffect`/`rotationEffect`. | build-time risk — the d2m render of a rotated, scaled open text settles it. |
| F2 | The size slider (`sizeLine` `:1686-1698`) and the Selection row (`:2342-2364`) are fixed to the screen, not the slot — unaffected. Only the D40 nudge (`draftHandleLayout` `:4225-4243`) leans on the slot; D3 drops it. | resolved |
| F3 | Width handles: C-091 supports `rotation` but the screen passes `.zero` (`:4291`); on a scaled object the frame is width × scale, and `resizeDraft` (`:4295`) / C-091 `clampedWidth` must work in unscaled units. Pinch and rotate while editing now visibly change the open text (agrees with D2). | d2m task |
| F4 | `typingOffset` covers block pages only; text pages need the reveal from the object's drawn bottom, and highlighting (`editedIndex` nil) needs `highlightingIndex`. A short text page has no scroll insets (`pagedInsets` `:2860-2870`) — the reason `openTextLift` exists. | written into D3 |
| F5 | Auto-open (D7) must run from the sheet's own close (`onDone`), not `closeThemeSheet` — `exitEdit` also calls it (`ActivitiesEditorContainer.swift:1175`) — and focus requested while the sheet is dismissing may be dropped. | build-time risk — the container auto-open task |
| F6 | The engine measures empty text as `" "` (`TextThemeEngine`): short tier, one line at the zone's middle; the placeholder may wrap to more lines in Edit only. On an empty page the theme cards move from the medium sample to the short demo line (D10). | as intended |
| F7 | `appendObject` (`ActivitiesEditorMapper.swift:302-323`) already re-resolves a new object on a themed page — D4 reuses it rather than building a second default-object path. | plan input |
| F8 | d2m state: C-092's build step is blocked (5 references changed after its contract); activities-editor has an open run stop (InlineActionRow / PinnedActionPill) and `updateNeeded`. | build-time risk — the d2m request task |
| F9 | Viewer side: player and thumbnails draw C-092 in viewer mode, which draws nothing for empty text (`ActivityThumbnail.swift:469-470`); an empty object still counts as one invisible line in the extent (`ActivityViewerMapper.swift:334`). Server accepts empty `text` (`server/src/services/activity-document.ts:57`). | confirmed |

## Plan

The plan, task by task: `docs/features/text-edit-in-place/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · d2m — edit in place, placeholder prop, theme demo line
- Phase 2 · Task 2 · Theme on an empty text page inserts its box
- Phase 2 · Task 3 · Keep the only empty box, pass the placeholder, open on sheet close, demo cards
