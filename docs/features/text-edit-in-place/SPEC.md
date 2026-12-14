# text-edit-in-place — spec
> md · no ticket

## Idea

**Why.** Text pages now carry themes: a font, size, colour, placement and decorations chosen as a whole. In the lesson editor's Edit mode, tapping a text on a text page lifts it out of the themed layout and animates it into a separate 392-wide edit box in the middle of the page, level and at normal size. The leader types in a block that no longer looks like the page they are designing. And choosing a theme on a brand-new, empty text page sets only the theme and background — there is no text for the theme to style, so the font, size and colour the leader picked never reach the page until they add text and re-apply.

**What success looks like.** A leader taps a text on a themed page and types right there, in the theme's font and size, at its angle; the page scrolls so the line they are typing sits just above the keyboard, as a Bible page already does. A leader who creates a text page and picks a theme sees the theme's text box appear in place, styled, with the theme's grey demo line, and the keyboard already up — the first key press starts their text.

**In your words.** "it makes more sense to edit the text in place than animating it to a new position … scroll up on the actual activity to where the text I'm editing will be in view above the keyboard" → D1, D2, D3. "if I select a theme from a new activity with no text added yet, I would expect the text from the theme to be added for me to edit. That way the font face, size, color etc. are all added to my activity" → D4, D5. "Every box that comes with the theme should be added with the demo text from the theme as a placeholder for each" → D5, D6.

**The concept.** Two changes to the lesson editor's text page, iPhone only.

1. *Edit in place.* Opening a text for typing no longer moves it. The object stays at its stored transform (centre, width, scale, rotation); its input, caret, selection and width handles are drawn there. The page scroll keeps the caret's line above the bar and the keyboard, using the mechanism block (Bible/flow) pages already use. Highlighting a text works in place the same way.
2. *Themes fill an empty page.* Applying a theme to a text page with no text objects adds the theme's boxes — every text theme today has exactly one — styled and placed by the theme engine, with empty text and the theme's demo line as a grey placeholder. Closing the themes sheet opens that box for typing.

**How it fits today.** The edit box ("edit slot") is the activities-editor screen's §2 item 3: the edited object is drawn alone at a 392 wu slot centred on 478 wu, animated from its transform over 150 ms, and lifted when tall¹. Flow/Bible pages (`blockPage`) are already edited in place, the page scrolled by `typingOffset` so the typed line stays above the keyboard². Applying a theme restyles only the objects the page already has³; the theme cards draw the page's own text⁴. C-092 shows one fixed placeholder, "Type something…"⁵. The editor drops a NEW object left empty when the edit ends⁶, and Preview hides an empty object⁷.

**Approaches considered.** *Chosen:* edit at the object's own transform and scroll the page — it reuses the block page's reveal, removes the animation entirely, and shows exactly what members see. *Rejected:* straightening and normal-sizing the text in place while typing — it keeps a small movement the owner asked to remove. *Rejected:* inserting the demo line as real saved text — members would see an untouched sample on a page the leader never finished. *Rejected:* a title-plus-body pair — the themes design one box each.

¹ `iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift:1816`, `:4738`, `:4755`, `openTextLift` `:4270` · ² `:913`, `typingOffset` `:2923` · ³ `iphone/MakeReady/UI2/Containers/Programs/TextThemeDocument.swift:13` · ⁴ `TextThemeCard.swift` · ⁵ `iphone/MakeReadyUI/CanvasTextObject.swift:345` · ⁶ `ActivitiesEditorContainer.swift:1257`, `:1293` · ⁷ `ActivitiesEditorScreen.swift:1855` · demo line: `docs/features/lesson-themes/design-proof.html:918-920`

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ⬜ | Nothing: a placeholder is never stored, and an empty text object is already a valid document object (no new field, no new endpoint). | — |
| client | ⬜ | Nothing: the web lesson editor has no text themes and no edit slot; the player already draws an empty text as nothing. | — |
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
| D3 | Keeping the typed line in view | While a text on a text page is open for typing, the page scrolls (the existing `CanvasScrollDriver` reveal) so the caret's line sits at least `typingClearance` above the bottom bar and the keyboard; when the caret is already visible the page does not move. Measured on the object's drawn (scaled, rotated) frame. Rejected: lifting the object above the keyboard — that is the movement D1 removes. | (assumed at spec) 2026-12-13 |
| D4 | A theme on an empty text page | Applying a text theme (any card except Blank slate) to a `text` canvas page with zero text objects adds the theme's text boxes, then styles and places them with the theme engine exactly as for a page that had them. Every text theme in the catalogue defines one box, so one object is added. Rejected: setting only the theme id and background (today) — the theme's type never reaches the page. | Luke 2026-12-13 |
| D5 | What the added box holds | Each added object has empty `text` and shows the theme's demo line as its placeholder, drawn in the object's own font, size, weight and colour at the placeholder opacity C-092 uses today. The placeholder is never written to the document. In viewer mode (player, Preview, thumbnails) an empty object draws nothing. Rejected: real saved demo words — members would see an untouched sample. | Luke 2026-12-13 |
| D6 | The demo line | The demo line is the one every text theme shares in the design proof, short tier: "Are you walking with God, or just walking near Him?". It lives on the theme catalogue (C-175) as the theme's placeholder so a later theme may carry its own. Rejected: C-092's generic "Type something…" — it doesn't show the theme's look. | Luke 2026-12-13 (grounded in design-proof.html:920) |
| D7 | Opening the added box | When the themes sheet closes and the page holds exactly the box D4 added and it is still empty, that box opens for typing with the keyboard up. Picking themes while the sheet is open never opens the keyboard. Rejected: waiting for a tap — on an empty page typing is the only next step. | Luke 2026-12-13 |
| D8 | An added box left empty | A box added by D4 stays on the page when an edit ends empty — it is not dropped as a new empty object is today — so its theme styling and placeholder survive. It is saved with empty `text`. Choosing another theme restyles it; Blank slate restyles it to the plain defaults. Rejected: dropping it on Done — the theme's type would vanish again. | (assumed at spec) 2026-12-13 |
| D9 | Blank slate on an empty page | Blank slate on a text page with zero objects adds one box on the plain defaults with C-092's generic placeholder "Type something…". Rejected: adding nothing — inconsistent with D4. | (assumed at brainstorm) 2026-12-13 |
| D10 | Theme cards on an empty page | While the page has no text, or only empty text objects, each theme card draws the demo line (D6) in that theme's style, as a non-empty page's cards draw its own text. Rejected: cards showing only the ground — nothing to compare. | (assumed at brainstorm) 2026-12-13 |
| D11 | Bible and other page kinds | Bible/flow pages (`blockPage`) and every non-`text` kind are unchanged: they already edit in place or have no canvas text. Rejected: changing Bible pages too — they already edit in place, so there is nothing to change. | (assumed at brainstorm) 2026-12-13 |
| D12 | Highlighting | Highlighting a text on a text page (§20.2) also happens at the object's transform, with its spans; the same reveal (D3) keeps the selection visible. Rejected: keeping highlighting in the slot — two different places for the same text. | (assumed at spec) 2026-12-13 |
| D13 | Furniture while editing | Other objects keep today's dimming while one is open, the tool bar and size slider stay where they are today, and the width handles sit on the object's drawn frame. Rejected: hiding the other objects while editing — the leader loses the layout context the in-place edit exists to keep. | (assumed at spec) 2026-12-13 |
| D14 | Who changes the d2m views | The activities-editor screen and C-092 (placeholder text as a prop) are d2m-built; their change is requested through d2m's handover lane (`request_project_change`), never edited in place. The container (theme apply, auto-open, keep-empty) changes in `MakeReady/UI2`. Rejected: a container-only workaround — the house rule forbids it. | (assumed at spec) 2026-12-13 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| C-092 `placeholder: String?` prop — the text shown when `text` is empty in editor mode; nil = "Type something…" | d2m (iphone/MakeReadyUI) | iphone `ActivitiesEditorContainer` via the activities-editor screen state | — | — | — | — |
| activities-editor State: per-object placeholder; text pages edit at the object transform (no edit slot) | d2m (iphone/MakeReadyUI) | iphone `ActivitiesEditorContainer` / `ActivitiesEditorMapper` | — | — | — | — |
| C-175 `TextTheme.placeholder: String` | d2m (iphone/MakeReadyUI) | iphone `TextThemeDocument`, `TextThemeCard` | — | — | — | — |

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
| F1 | Typing on rotated text: the caret and selection handles must follow the rotation, and a hit test on a rotated frame must map the touch back into the object's space. | build-time risk — the d2m request's activities-editor task settles it with a render of a rotated open text. |
| F2 | The size slider and Selection row are positioned from the edit slot today (§33.1 D51). | build-time risk — the d2m task re-anchors them to the object's frame or keeps them fixed to the screen. |
