# cover-editor-polish — spec
> lg · ticket none · follows cover-preview-mode (on main) and lesson-cover (_archive)

## Idea

**Why.** In the lesson editor the cover sheet is the lesson's first activity, but the leader can't treat it like one. In Preview it doesn't swipe to the next activity. Its colour panel offers nine colours where every other page offers six pages of swatches. Its title and subtitle can't be resized. Its Edit controls are a centred floating strip unlike any other page. And header Done in cover Edit leaves the whole editor instead of just finishing the cover. This is for leaders building a lesson on iPhone.

**What success looks like.** A leader swipes from the cover to activity 2 and back, as between any two pages. In cover Edit they see the Bible page's bar: page tools bottom-left, ✓ bottom-right. They pick text, background and wash colours from the same swatches a text page offers, resize the title and subtitle with the text page's right-edge size slider, reset the cover's look in one confirmed tap, and press header Done to return to Preview without leaving the editor.

**In your words.**
- "the cover activity should be able to swipe to the next activity if not in edit mode, just like a normal activity, the cover is an activity after all, it's just one that's always the first one" → D1, D2
- "the colors for the text should be the exact same options as we have for editing text on a text activity" → D3
- "We should still allow text sizing for title and subtitle" → D4, D5
- "the icon controls for the cover editor in edit mode should be just like the Bible activity editor where the control icon buttons are on bottom left and the checkmark button is bottom right" → D6
- "The pageheader should have an active "Done" button when editing the cover that simply exits edit mode for the cover" → D7, D8, D9
- "add an icon button to the controls for resetting the cover to defaults" → D10, D11, D12

**The concept.** The cover keeps its two modes (cover-preview-mode).

```mermaid
flowchart LR
  P[Preview: player-mode cover] -- swipe --> N[activity 2]
  N -- swipe back --> P
  P -- tap --> E[Edit: Background · Theme · Reset | ✓]
  E -- tap a text --> T[Typing: Font · Colour | ✓ + right-edge size slider for title / subtitle]
  T -- ✓ / tap off / header check --> E
  E -- ✓ or header Done --> P
  E -- Reset → confirm --> E
```

**How it fits today.** The editor's Preview swipe (activities-editor §47) moves only the canvas page of a text or Bible activity[^1]. The cover is hosted in the poll slot[^2], so it never swipes, and the page that slides in beside a cover is a blank ground[^3]. The cover's colours come from `CoverSwatches`, nine colours on one page[^4]. A text page uses the screen's six-page `palettePages`[^5] for text, background and wash. Cover text size is fixed per text in every theme — 13 / 40 / 18 pt[^6] — under lesson-cover D6 and cover-preview-mode C7. The stored cover text holds `font` and `color` only[^7]. The cover strip is one centred container of three[^8]; the Bible page bar is tools left, ✓ alone right[^9]. In cover Edit, header Done is enabled only by `canSave` and saves then leaves the editor[^10].

**Approaches considered.** One design, no fork: every part reuses an existing editor pattern (§47 swipe, the Bible page bar, the text page's C-093 size slider, `palettePages`, the ActionMenuOverlay confirm). For size storage, points were chosen over a scale factor (a second way to express size, only useful if themes ever differ) and over S·M·L steps (coarser, and not "the same as text"). One spec was chosen over two (a device-only half, then sizing): both halves change the same bar and the same d2m views, so splitting costs two d2m requests and two walks on one screen.

[^1]: iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift:862-875, :2206
[^2]: iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:526-530
[^3]: ActivitiesEditorContainer.swift:601-624; ActivitiesEditorScreen.swift:2280-2284
[^4]: ActivitiesEditorContainer.swift:2675-2728
[^5]: ActivitiesEditorScreen.swift:4143-4148, :3249, :3273, :3042
[^6]: iphone/MakeReadyUI/CoverPage.swift:113-120, :319-325
[^7]: server/src/services/activity-document.ts:313-317; iphone/MakeReady/State/Models/CoverContent.swift:7-15
[^8]: iphone/MakeReadyUI/Screens/Activities/CoverEditorScreen.swift:129-172
[^9]: ActivitiesEditorScreen.swift:2686-2711
[^10]: ActivitiesEditorScreen.swift:1321; ActivitiesEditorContainer.swift:940-956

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | the cover document's `title` and `subtitle` accept an optional integer `size` in a per-text range; tests | §server |
| client | ⬜ | no web surface draws or edits a cover activity: the `'cover'` hits in client/ are themed-content and group-cover images, not the activity kind | — |
| iphone | ✅ | one d2m handover (C-173 CoverPage, CoverEditorScreen, ActivitiesEditorScreen), then the container: swipe, palette, Size, header Done, Reset; CoverContent decodes `size`; the activities-editor fixture gains a cover | §iphone |

**Sequencing:** contract settled → server phase (schema + tests) verifies and the contract FREEZES → the d2m handover lands and the owner approves its screens → the iPhone wiring phases → the walk.

**Backward compatibility:** `size` is an additive optional field. A RELEASED iPhone build decodes the cover without it (`CoverContent` reads named keys only), so it draws every resized cover at 40 / 18 pt until it updates. A released build that edits a cover keeps `size`: `CoverEditModel` writes by JSON path, so keys it doesn't know survive the save. A released build has no cover Reset, so it can't clear `size`. The server keeps `.passthrough()`, so nothing a consumer sends is stripped.

**Blast radius:** cover documents are read by the iPhone editor (`CoverEditorScreen`, Preview), the iPhone player (`ActivityViewerContainer.coverPage`), the chip thumbnails (`ActivityThumbnail`), lesson copy and templates (whole-document copies, unaffected) and search text (`activity-document.ts:460`, texts only, unaffected).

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
| D1 | Cover swipes in Preview | In the activities editor, while the cover is in Preview (`coverPageMode == .preview`) and no overlay or panel is up, a sideways swipe on the cover follows the finger and commits to activity 2 exactly as §47 does for a text page: the same commit distance and velocity, rubber band past the first page (the cover is first, so a right swipe rubber-bands), the chips' active chip following, and `onSelectSlide` reporting once the page arrives. In cover Edit no swipe is recognised. Rejected: swiping in Edit too (it would fight text taps and the Background focal drag). | (assumed at brainstorm) 2026-12-11 |
| D2 | The cover as the incoming page | When activity 2 (or any page whose previous activity is the cover) is in Preview and swiped right, the page sliding in is the cover drawn as Preview draws it (C-173 `player` mode, from the stored activity), not the blank `color-background-alt` ground. Rejected: the blank ground (reads as a broken page). | (assumed at brainstorm) 2026-12-11 |
| D3 | Cover colour swatches | The cover's three colour rows — text Colour (all three texts), the Background colour row, and the image-wash colour row — offer exactly the activities editor's text swatch set, `palettePages` (six pages with C-097 page dots, the same order and hexes as a text page's Colour tool), with no colour well. `CoverSwatches` is deleted. The outlined swatch is the one whose hex equals the stored colour, case-insensitively; a stored colour on none of the pages outlines none. Rejected: changing text Colour only (it would leave the cover with a palette no other page has; a text page's background and wash already use `palettePages`). | owner 2026-12-11 |
| D4 | How size is stored | A cover's `content.title` and `content.subtitle` each take an optional `size`: an integer, in points. A missing `size` draws today's size (title 40, subtitle 18). `content.eyebrow` has no `size`. Size is the same in all four themes, so a theme change keeps it. Rejected: a scale factor of the theme size (a second way to express size, only useful if themes differ); S·M·L steps (coarser, not the text page's sizing). | owner 2026-12-11 |
| D5 | Size control and ranges | ~~Bible block's docked Size slider behind a Size tool~~ — superseded owner 2026-12-11 (spec review): while the title or subtitle is being typed, the text activity's C-093 TextSizeSlider shows, placed exactly as a text page places it (activities-editor C-093 §2: trailing edge, `sliderInset` from the right, centred in the free height between the header's bottom and the top of the bar or keyboard, length `min(263.5, free − 32)`). It is linear, top = the range's largest size, and maps to whole points. Title range 24–56 pt, subtitle range 12–28 pt. It doesn't show for the small line or with nothing typed. The page follows every frame (display only), and the value is written and saved once, from `onEnded`. There is no Size tool in the bar. The server rejects a `size` outside its text's range or not an integer. Rejected: the Bible Size slider behind a bar tool (the owner wants the text page's right-edge control); one 12–64 range for both (an absurd title or subtitle is one drag away). | owner 2026-12-11 |
| D6 | The Edit bar layout | CoverEditorScreen's bar is the Bible page control bar's layout (§41.5): a leading tool container hugging its tools against the left page margin, and the ✓ alone in its own container against the right page margin, both `space-page-margin` above the bottom safe area (or, while a text is typed, riding the keyboard's top as today's `stripLift` does). Tools, left to right — nothing typed: Background · Theme · Reset; any text typed: Font · Colour (size is D5's right-edge slider, not a tool). The centred strip is removed. Rejected: keeping the centred strip (it is the only page whose ✓ isn't bottom-right). | (assumed at brainstorm) 2026-12-11 |
| D7 | Header Done in cover Edit | While the cover is in Edit and no text is typed, the header is the Idle `backAndLink` header with Done always enabled. Done closes any open cover panel, saves the cover (and a pending lesson rename, lesson-cover D8), and returns the cover to Preview — the same as the bar's ✓ — and never leaves the editor. Supersedes lesson-cover's "Done saves the cover, then leaves" for cover Edit only. Rejected: Done leaving the editor (the owner wants a way out of cover Edit from the header). | owner 2026-12-11 |
| D8 | Header Done in cover Preview | Unchanged: in cover Preview, header Done saves and leaves the editor, as on text pages. Rejected: Done doing nothing in Preview (no other page does that). | (assumed at brainstorm) 2026-12-11 |
| D9 | Header while a cover text is typed | Unchanged (activities-editor §50.2): Cancel at the left and the purple C-159 check at the right. Rejected: a Done text action here (the check already ends the edit). | (assumed at brainstorm) 2026-12-11 |
| D10 | Reset placement | Reset is a C-102 IconButton with the library glyph `rotate-ccw`, accessibility label "Reset", third in the leading container of the nothing-typed bar (Background · Theme · Reset). It doesn't show while a text is typed. Tapping it closes any open cover panel first. Rejected: Reset in the typing bar (it acts on the whole cover, not the typed text). | (assumed at brainstorm) 2026-12-11 |
| D11 | What Reset puts back | Reset sets: `background` to `{ "color": "#1C1C1E" }` (image and wash removed, gradient removed); and for each of `eyebrow`, `title`, `subtitle` it removes `font`, `color` and `size`. It keeps `content.theme`, `content.eyebrow.text` (typed or automatic) and `content.subtitle.text`. The title text is the lesson's and is never touched. Rejected: resetting everything, including small line → automatic, subtitle emptied and theme → middle (it wipes what the leader wrote). | owner 2026-12-11 |
| D12 | Reset asks first | Reset presents a confirm through the container's existing `.actionMenuPresentation` + `ActionMenuOverlay` pattern, exactly as the Remove-cover confirm (`ActivitiesEditorContainer.swift:77-86`) does: title "Reset the cover?", message "The background and every text's font, colour and size go back to the defaults. Your words and the theme stay.", one destructive action "Reset", and Cancel. Reset applies D11 and saves; Cancel changes nothing. Rejected: an instant reset (the cover has no undo). | owner 2026-12-11 |
| D13 | Size wire validation | Server zod for cover `title`: `size: z.number().int().min(24).max(56).optional()`; for `subtitle`: `size: z.number().int().min(12).max(28).optional()`. A violation returns the existing `VALIDATION` code with the path message (`content.title.size: …`). `.passthrough()` stays on every object. Rejected: no server change, relying on passthrough (an unbounded number would reach every player). | (assumed at spec) 2026-12-11 |
| D14 | Size in the iPhone model | `CoverContent.Style` gains `size: Int?`, decoded from `title.size` / `subtitle.size` (always nil for the eyebrow). `CoverEditModel` gains `setSize(_:slot:)` (title or subtitle only; clamped to D5's range) and `resetLook()` (D11), both writing by JSON path like its other writes. C-173 `CoverPage.TextStyle` gains `size: CGFloat?`; nil draws the geometry size. The title keeps its 4-line limit and the subtitle stays stacked under it (cover-preview-mode C5). Rejected: a separate size store beside the document (two sources for one value). | (assumed at spec) 2026-12-11 |
| D15 | The d2m handover | One d2m request (handover lane) covers all three views: C-173 CoverPage (`TextStyle.size`); the cover-editor screen (D6 layout, the `size` and `reset` tools, Size's slider rail, the `palettePages` row); and activities-editor (D1 swipe for the hosted cover page, D2 cover as the incoming neighbour, D7 Done enabled by a new cover-Edit state input, `palettePages` readable by the cover). The owner approves the rendered screens before any container wiring starts. Rejected: hand-editing `iphone/MakeReadyUI` (d2m owns it). | (assumed at spec) 2026-12-11 |
| D16 | Fixtures | `server/fixtures/screens/activities-editor.ts` gains, in its `full` scenario, a **second lesson** "Cover Samples" in the same program (the existing sample lesson is left unchanged, so its activity order and ids don't shift): its draft holds a cover first — typed subtitle, title with a non-default font, colour and size 52, an image background with a wash — then one text page. Its id is exported beside `ids.activitiesEditor`. Rejected: putting the cover into the existing sample lesson (a cover must be first, so every existing sample would move one position); walking on hand-made data (house rule: a wired screen has a full fixture). | (assumed at spec) 2026-12-11 |
| D17 | Supersedes | D4–D5 supersede lesson-cover D6 and cover-preview-mode C7 ("size is the theme's") for the title and subtitle only. Weight, alignment and position stay the theme's; the small line stays fixed size. Rejected: full text-activity styling (weight, alignment, effects) — not asked for, and more stored fields. | owner 2026-12-11 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `PUT /api/content-activities/:id` with a `kind: "cover"` document | server | iphone | session; `canManageOrgContent` (unchanged) | `content.title` and `content.subtitle` may carry `size` (integer; title 24–56, subtitle 12–28); everything else per lesson-cover §Contract | unchanged: the stored document, `size` included | 400 `VALIDATION` `content.title.size: …` / `content.subtitle.size: …` |
| `GET /api/lessons/:id/draft` and the player's lesson reads — cover documents | server | iphone | unchanged | — | cover `content.title.size` / `content.subtitle.size` returned as stored, absent when never set | unchanged |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | ContentActivity.document (JSON) → `content.title.size` | `content.title.size?: int 24–56` | D4, D13 — title sizing | planned |
| SC2 | ADD | ContentActivity.document (JSON) → `content.subtitle.size` | `content.subtitle.size?: int 12–28` | D4, D13 — subtitle sizing | planned |

**Data plan:** no database migration — the cover document is a JSON column validated in `activity-document.ts`; no Prisma or schema-YAML change. Existing covers have no `size` and draw as today. Nothing is backfilled.

## server

- `src/services/activity-document.ts`: the cover `title` and `subtitle` objects gain `size` per D13; `.passthrough()` kept.
- `src/services/__tests__/activity-document.test.ts` (`cover kind`): a title at 24 and 56 and a subtitle at 12 and 28 validate; title 23, 57 and 40.5, subtitle 11 and 29 fail with `VALIDATION` and the path message; `eyebrow.size` passes through untouched (passthrough, not validated); a document without `size` validates as before.
- `docker restart makeready-server` after the edit (landmine).

## iphone

**d2m handover (D15), before any wiring** — one `request_project_change`, with this SPEC committed as its reference:
- **C-173 CoverPage**: `TextStyle.size: CGFloat?` (nil → `Geometry.titleSize` / `subtitleSize`; ignored for the eyebrow). Stacking (`titleBlock`) and the 4-line limits hold at every size, in all three modes.
- **cover-editor**: D6 layout; `Tool` gains `reset`; tool sets per D6; while the title or subtitle is typed, C-093 TextSizeSlider placed per D5 (inputs: `sizeValue: CGFloat?` 0…1, nil hides it; `onSizeChange` per frame, `onSizeEnded` once), clear of the lifted bar and keyboard; `onReset` callback; `toolIds` fixture updated. Previews: idle, typing-title (slider shown), typing-eyebrow (no slider), light-ground.
- **activities-editor**: (a) the hosted cover page follows a Preview swipe as the canvas does, under a new input (e.g. `coverPreview: Bool`), with the same §47 commit, rubber band and chip tracking; (b) a neighbour page that is a cover is drawn from a container-provided view, not the blank ground; (c) a `coverEditing: Bool` input enables header Done (D7); (d) `palettePages` is readable by the container.

**Container (`ActivitiesEditorContainer`)**, after the owner approves the screens:
- Swipe: pass the cover-Preview flag and the neighbours; the neighbour of activity 2 that is a cover is built from the stored activity like `coverPreviewState`. A committed swipe saves via `selectSlide` as for any page.
- Palette: `swatchRow` and the text Colour panel use the screen's `palettePages`; delete `CoverSwatches`; keep the light-ground `toolbarTone` rule.
- Size: while the title or subtitle is typed, map its size (stored or 40 / 18) into the slider's 0…1 over D5's range; per-frame values update the page only; `onSizeEnded` calls `CoverEditModel.setSize` and saves.
- Header Done: `done()` with `canvasContent == .cover && coverPageMode == .edit && coverEditingSlot == nil` → `coverDone()`; map `coverEditing` into the screen state.
- Reset: `onReset` → close any panel → present the D12 confirm (`/present-overlay` pattern used by the editor's confirmations) → `CoverEditModel.resetLook()` → `saveCover()`.
- `CoverContent` decodes `size`; `ActivityViewerMapper.coverState`'s `style(_:)` (`ActivityViewerMapper.swift:182`) passes it into `CoverPage.TextStyle` — the one mapper behind the editor, Preview, the player and the chip thumbnails, so no other call site changes.
- Fixtures: D16.

## Testing

**server** — the vitest cases in §server.

**iphone (XCTest, `MakeReadyCaptureTests`)**
- `CoverContent` decodes `title.size` / `subtitle.size`, and nil when absent.
- `CoverEditModel.setSize` writes `content.title.size` and clamps to the range; eyebrow ignored; `resetLook()` yields exactly D11 (theme and texts kept, unknown keys kept).
- Container model: header `done()` in cover Edit with nothing typed → `coverPageMode == .preview`, saved, navigator not popped; in cover Preview → pops; while typing → ends the text edit.
- Reset: confirm Cancel leaves the document unchanged; Reset applies D11 and saves.
- Mapper: `coverEditing` true only in cover Edit with nothing typed; cover neighbour built for activity 2's previous page.
- `CoverToolStripFixture.toolIds` for the three bar states.

**The cross-app E2E walk** — server on the branch with fixtures (D16); iPhone Debug on Local signed in as Fixtures:
1. Open the fixture lesson in the editor: the cover shows in Preview. Swipe left → activity 2 slides in; the chip follows. Swipe right → the cover slides back in, drawn, not blank. On the cover, a right swipe rubber-bands.
2. Tap the cover → Edit. Bar: Background · Theme · Reset bottom-left, ✓ bottom-right. Header Done is enabled.
3. Background → colour row shows six pages with dots; pick a colour → page updates. Image → wash row shows the same six pages.
4. Tap the title → typing bar Font · Colour | ✓ and the size slider on the right edge, above the keyboard. Drag it to the top → title grows to 56 pt, subtitle moves down; lift. Tap the subtitle → the slider's range is 12–28. Tap the small line → no slider.
5. Colour on a text → the same six pages a text page shows.
6. ✓ to end typing, then header Done → Preview, still in the editor; reopen → size and colours persisted.
7. Edit → Reset → "Reset the cover?" → Cancel: nothing changes. Reset → background #1C1C1E, default fonts/colours/sizes; theme, small line and subtitle words kept.
8. In cover Preview, header Done → leaves the editor.
9. Player: open the lesson as a member → the cover shows the stored size.

**Human verification** — the owner walks steps 1–9 on the simulator (their call to launch), plus step 1 and 4 on the phone for swipe feel and slider.

## Out of scope

- Sizing the small line; weight, alignment, line height, position or effects on any cover text.
- Swipe on poll, write and YouTube pages.
- A web (client) cover editor or player.
- Undo for cover edits.
- Resetting the theme or the words (D11 rejected option).

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | Released iPhone builds draw resized covers at 40 / 18 until they update | accepted: additive field; noted in §Apps backward compatibility |
| F3 | C-093 TextSizeSlider draws its line and dot in `Token.white100` only (`TextSizeSlider.swift:42,49`), so on a light cover ground it is white on white — the same as on a light text page today | build-time risk — the d2m handover task: keep parity with the text page unless d2m's render shows it unreadable, then raise it as a C-093 change, not a cover-only fork |
| F4 | Server copy paths never carry a cover: lesson copy skips `kind: 'cover'` (`lesson-copy.ts:32`) and templates refuse one (`templates.ts:128`) | no change needed; confirms §Apps blast radius |
| F5 | §Apps ⬜ client re-derived: no `kind === 'cover'` activity rendering under client/ (the hits are themed-content and group-cover images) | confirmed ⬜ |
| F2 | ActivitiesEditorScreen §47 swipe is built around the canvas; hosting the cover page in it is a d2m design change, not a wiring task | build-time risk — settled by the d2m handover task; the owner approves its screens before wiring |

## Plan

The plan, task by task: `docs/features/cover-editor-polish/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · Cover `size` in the server's document validation
- Phase 1 · Task 2 · Cover Samples fixture lesson, and the contract freeze
- Phase 2 · Task 3 · d2m handover — CoverPage, cover-editor, activities-editor
- Phase 3 · Task 4 · Cover size and Reset in the iPhone model and mapper
- Phase 4 · Task 5 · Palette and the right-edge size slider in the cover editor
- Phase 4 · Task 6 · Header Done in cover Edit, and Reset with its confirm
- Phase 4 · Task 7 · The cover swipes in Preview and slides back in
