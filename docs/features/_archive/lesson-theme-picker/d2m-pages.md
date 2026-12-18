# lesson-theme-picker — d2m request: poll, write and YouTube pages draw their ground and style

Feature spec: `docs/features/lesson-theme-picker/SPEC.md` (this branch). A lesson theme gives a poll and a write page a
ground colour and a `style` (ink, accent, font), and a YouTube page a ground colour. Today the phone's poll, write and
YouTube views paint `Token.backgroundAlt` and white text whatever the document says. This request asks d2m to make those
views draw the stored ground and style. Placement, sizes not listed here, swipe, scroll, the chips rail, Done and
tap-to-edit do not change.

Subjects: `PollActivityScreen`, `WriteActivityScreen`, `YoutubeActivityScreen` (`MakeReadyUI/Screens/Activities/`),
`PollActivityView`, `WriteActivityView`, C-162 `PollZeroState`, and the poll, write and YouTube slots of
`ActivitiesPlayerScreen`.

**Interfaces:**
- Produces (asked of d2m):
  - `ActivityPageStyle` — a public `Equatable` value in `MakeReadyUI`: `ink`, `accent` (hex strings), `font` (`serif`, `classic`, `display`, `mono` or `sans`); `ActivityPageStyle.tone(onGround:)` — a hex → `.light` or `.dark` text, whichever contrasts more (WCAG relative luminance); an unreadable hex is `.light`
  - `PollActivityScreen.State` and `WriteActivityScreen.State` gain `ground` (optional hex) and `style` (optional `ActivityPageStyle`), default nil; `YoutubeActivityScreen.State` gains `ground`
  - the same inputs on `PollActivityView`, `WriteActivityView`, `PollZeroState` and the player's poll, write and YouTube slots

**Behaviour:**
- the page ground is `ground` when set and `Token.backgroundAlt` when nil — in the editor, Preview, the player and the zero state (D44)
- drawn only when `style` is set, from the proof (`lesson-themes-proof.html:551-561`): poll question, option title, write title and typed text — ink, theme font; descriptions — ink at 80%; poll hint — ink at 55%, UI font; unselected ring — ink at 55%; a selected option — ring in ink with a 12 pt accent dot; under each option a 1 pt divider, ink at 14%; the write caret (drawn and native) — accent; placeholder — ink at 50% (D43)
- a page with no `style` draws its text exactly as today, with no dividers (D43)
- text with no `style` over a `ground` — the YouTube title and channel — takes light or dark by `tone(onGround:)` (D44)
- placement, swipe, scroll, the chips rail, Done and tap-to-edit are untouched (house rule)

Every new input has a default (nil), so every existing call site compiles and draws exactly as today.

## Renders asked for

- Poll: unstyled (today's look, must equal today's capture); in Evergreen — ground `#2D5A50`, ink `#F3EAD6`, accent
  `#C9A96A`, font `classic`, one option selected.
- Write: unstyled (today's look); in Evergreen — ground `#1A2E25`, the same ink, accent and font, with a prompt, a
  description and some typed text, and one with the placeholder showing.
- YouTube: on ground `#1F3B2F` (light title and channel) and on ground `#DCEEF2` (dark title and channel).

## The decisions this implements (SPEC §Decisions, verbatim rows)

| # | Decision | Ruling | Who / date |
|---|---|---|---|
| D29 | d2m | Every file under `packages/iphone/MakeReadyUI/` is changed through d2m (`check_project_change` first: lane `fast` → edit only the files it lists and `report_project_change`; lane `handover` → `request_project_change` with the spec as a committed reference), never edited freely. The closed list: the new screen `new:lesson-theme-sheet` (frames 4953:13415, 4953:13634; flow 4940:12313) with accessibility identifiers `lesson-theme-<id>`, `lesson-theme-none`, `lesson-theme-select`, `lesson-theme-cancel` and one per chip; `LessonCard` (C-063) and `StudyProgramHomeScreen.State` gaining the theme label; `PollActivityView`, `WriteActivityView`, `PollZeroState` (C-162), `PollActivityScreen`, `WriteActivityScreen`, `YoutubeActivityScreen` and the `ActivitiesPlayerScreen` poll/write/YouTube slots drawing the stored ground and `style` (D43, D44); `DesignCatalogue.swift`, `TextTheme.named`, `BibleTheme.named` (`FlowThemeStyle.swift`) decoding and searching the lesson lists; `CoverPage.swift` reading `block` and `lineArtMore`; `LineArtLibrary` gaining the eleven drawings it lacks (D21 + hills). | (assumed at spec) 2026-12-17 · list closed by audit |
| D43 | What `style` colours (refines D24) | Drawn only when `style` is present, on web and phone alike, from the proof (`lesson-themes-proof.html:551–561,1578–1587`). **Poll:** question — ink, theme font; description — ink 80%, theme font; hint — ink 55%, UI font; option title — ink, theme font; unselected ring — ink 55%; selected — ring ink, dot accent 12 px; a 1 px divider, ink 14%, under each option. **Write:** title — ink, theme font; description — ink 80%; caret (drawn and native) — accent; typed text — ink, theme font; placeholder — ink 50%. Placement, sizes not listed, swipe and chrome are unchanged; a page without `style` draws exactly as today. This supersedes D24's "accent colours the selected option ring". Why: D8 makes the proof normative. Rejected: colours only without the dividers and dot — the walk compares against the proof renders. | auto (recommended) 2026-12-17 |
| D44 | Grounds the phone ignores today, and what sits on them | On the phone, poll, write and YouTube pages draw their document's `background.color` in the editor, Preview, the player and thumbnails (`Token.backgroundAlt` when the document has none). Text with no `style` over a ground — the YouTube title and channel (web and phone), the editor header and chips rail for poll/write/YouTube (`ActivitiesEditorMapper.toolbarTone`) — takes a light or dark tone by contrast with that ground (web: `markTone`), as the rail already does. `style` stays poll/write only. Why: half the themes' base colours give under 3:1 against fixed white. Rejected: `style` on YouTube — a wider contract for one line of text. | auto (recommended) 2026-12-17 |

## The proof's values (`lesson-themes-proof.html:551–561,1578–1587`)

Poll — question: ink, theme font; description: ink 80%, theme font; hint: ink 55%, UI font; option title: ink, theme
font; unselected ring: ink 55%; selected: ring ink, dot accent 12 pt; a 1 pt divider, ink 14%, under each option.
Write — title: ink, theme font; description: ink 80%; caret (drawn and native): accent; typed text: ink, theme font;
placeholder: ink 50%.
