# lesson-theme-picker — d2m request: the Lesson theme sheet screen and the lesson card's label

Feature spec: `docs/features/lesson-theme-picker/SPEC.md` (this branch). A leader taps **+** under a program's Lessons
and picks one of 100 lesson themes in a sheet before the lesson is created. This doc is the requirements of that new
screen (`new:lesson-theme-sheet`) and of one small addition to C-063 `LessonCard` and the `study-program-home` screen.

Figma file `nVva9a2WvYmcWQo6zlHupO`: the sheet's frames `4953:13415` (at rest) and `4953:13634`; flow `4940:12313`;
the lesson card with its theme label `4946:12772`. The owner approved section `4953:14129` on 2026-12-17.

**Interfaces:**
- Consumes: `SearchFilterHeader` (C-131), `FilterChip` (C-035), `FilterMenuOverlay` (C-036); Figma `nVva9a2WvYmcWQo6zlHupO` frames `4953:13415`, `4953:13634`, flow `4940:12313`
- Produces (asked of d2m):
  - `LessonThemeSheetScreen<Page: View>` — `init(state:onQuery:onChip:onMark:onSelect:onCancel:onRetry:menu:page:)`: `onChip` takes `"group"`, `"look"` or `"tags"`; `onMark` a row id; `menu` a view builder drawn over the screen's content, inside the sheet's layer; `page` a view builder taking a row id and a kind (`"cover"`, `"text"`, `"bible"`, `"poll"`, `"write"`)
  - `LessonThemeSheetScreen.State` — `query`; `groupLabel`, `lookLabel`, `tagsLabel` (nil = the chip at rest); `rows` (`id`, `title`, `subtitle`); `markedID`; `scrollTo` (optional); `loadFailed`; `emptyMessage` (optional)
  - `LessonThemeSheetScreen.noneID` — `"lesson-theme-none"`, the *None* row's id
  - `LessonCard.themeName`, `themeColor` (optional, default nil); `StudyProgramHomeScreen.State.lessonThemeNames`, `lessonThemeColors` — parallel to `lessonTitles`, `""` = no label

**Behaviour:**
- the sheet is D2's, on Figma `4953:13415` / `4953:13634`: its own header (C-174's is private), `SearchFilterHeader`, then a lazily built list — *None* first, then a row per `rows` entry with a horizontally swipeable row of five pages labelled Cover · Text · Bible · Poll · Write, drawn by `page` (D2, D3, D27)
- a tap on a row calls `onMark`; Select is always enabled (D4)
- `loadFailed`: under *None*, a row "Themes couldn't load" with **Retry**; `emptyMessage` with no rows: the message under *None* (D47, D25)
- accessibility identifiers `lesson-theme-<id>`, `lesson-theme-none`, `lesson-theme-select`, `lesson-theme-cancel`, `lesson-theme-chip-group`, `-look`, `-tags` (D29)
- **build-time risk (F10):** a filter menu must appear over the sheet although the overlay host shows one overlay — prove the `menu` slot with a d2m capture holding an open `FilterMenuOverlay` (D48)
- the card label (Figma `4946:12772`): a dot in `themeColor` and `themeName` under the title; none when nil (D13, D49)

Notes for the build:

- The screen performs no side effects and reads no store: search text, the chips' labels, the rows, the mark and the
  load state are all inputs; every action is a closure. The container (app code, a later task) owns search, filters,
  the mark and what the sheet opens on.
- The five example pages of a row are drawn by the caller through `page(id, kind)`; the screen only lays them out in a
  horizontally swipeable row with their labels (Cover · Text · Bible · Poll · Write). For captures, `page` may draw a
  plain coloured page.
- The list is built lazily (D27: 100 rows × 5 live pages). The app presents the screen through `.hostedOverlay` →
  `.ui2OverlayHost()` (D48), so the lazy stack sits inside overlay content: the swiftlint rule
  `lazy_container_in_overlay_content` gets this screen's file added to its excluded list as a recorded exception.
- The *None* row is always first, with the subtitle "Every page starts with today's defaults" (D3); its id is
  `LessonThemeSheetScreen.noneID`. `markedID == noneID` checks it.
- `scrollTo`, when set, is scrolled into view when the screen appears (D5).
- The no-match text is passed in as `emptyMessage` ("No themes match. Try another look or group, or clear the search.").
- Header: **Cancel · Lesson theme · Select** (C-174's header look and its mark-then-Select pattern; C-174's header is
  private to `ThemeSheet`, so this screen has its own). Select is always enabled.
- Chips follow C-035: resting label = the dimension name (Group, Look, Tags); active = the label passed in.
- `LessonCard` (C-063): `themeName` and `themeColor` default nil; with both set, a dot in `themeColor` and the name sit
  under the title as in `4946:12772`. Only the study program home passes them (D49); enrollment home, group detail and
  `DayTimeline` pass none and draw exactly as today.

## Captures asked for (fixture `lesson-theme-sheet`)

1. At rest with *Evergreen* marked (and scrolled into view).
2. No match: the *None* row and the message.
3. `loadFailed`: the *None* row and "Themes couldn't load" with **Retry**.
4. A row swiped to its Poll page.
5. A filter menu open — a `FilterMenuOverlay` (C-036) passed through `menu`, drawn above the rows (F10, D48).
6. `LessonCard` with a theme label, and `study-program-home` with themed lessons.

## The decisions this implements (SPEC §Decisions, verbatim rows)

| # | Decision | Ruling | Who / date |
|---|---|---|---|
| D2 | The sheet | Figma 4953:13415 / 4953:13634: header **Cancel · Lesson theme · Select** (C-174's header and mark-then-Select); below it `SearchFilterHeader` (C-131) — `SearchField` "Search" and chips **Group · Look · Tags**; then a vertical list: a *None* row, then one row per lesson theme — name (title), "<group> · <what it's for>" (subtitle), a check when marked, and a horizontal, swipeable row of five example pages labelled Cover · Text · Bible · Poll · Write. Why: the owner's layout. Rejected: a 3-column grid of covers (owner rejected 2026-12-17). | Luke 2026-12-17 |
| D3 | No theme | *None* is the first row ("Every page starts with today's defaults"); Select on it creates the lesson with `theme: null` and today's behaviour everywhere. Why: a leader can opt out. Rejected: no opt-out — forces a look on every lesson. | Luke 2026-12-17 |
| D4 | Choosing | A tap on a row marks it (and unmarks the previous); **Select** creates the lesson in the marked theme and closes the sheet; **Cancel** closes it and creates nothing. Select is always enabled (a row is always marked, D5). Why: C-174's pattern. Rejected: tap-to-create — no chance to swipe a row's pages first. | Luke 2026-12-17 |
| D13 | Theme on program home | A lesson with a theme shows a read-only label under its title on the study program home: a dot in the theme's base colour and the theme's name (Figma 4946:12772); none for `theme: null`. Why: the theme can't change, so the leader can see it. Rejected: not shown — invisible until a page is opened. | Luke 2026-12-17 |
| D25 | Search and filters | Search matches name, group, the "for" line, tags and the tag file's synonyms, case- and accent-insensitive, as the leader types. Group: single-select of Church year · Topics · Scripture · People · Moods & places; Look: single-select of Light · Dark · Photo · Bright; Tags: D12. Chips follow C-035 (resting label = the dimension name, active = the selection; Tags active reads "<first tag> +<n−1>", as Media home's `sourceLabel` does, `MediaHomeContainer.swift:349`). *None* is always shown. No match → "No themes match. Try another look or group, or clear the search." | (assumed at spec) 2026-12-17 |
| D27 | Example pages | Each row's five examples are drawn live, small, by the same views that draw the pages, from the theme's catalogue entries with the proof's sample words; rows are built lazily as they scroll in. Why: one renderer, always in step. Rejected: shipping 500 images (stale on any catalogue change). | (assumed at spec) 2026-12-17 |
| D29 | d2m | Every file under `packages/iphone/MakeReadyUI/` is changed through d2m (`check_project_change` first: lane `fast` → edit only the files it lists and `report_project_change`; lane `handover` → `request_project_change` with the spec as a committed reference), never edited freely. The closed list: the new screen `new:lesson-theme-sheet` (frames 4953:13415, 4953:13634; flow 4940:12313) with accessibility identifiers `lesson-theme-<id>`, `lesson-theme-none`, `lesson-theme-select`, `lesson-theme-cancel` and one per chip; `LessonCard` (C-063) and `StudyProgramHomeScreen.State` gaining the theme label; `PollActivityView`, `WriteActivityView`, `PollZeroState` (C-162), `PollActivityScreen`, `WriteActivityScreen`, `YoutubeActivityScreen` and the `ActivitiesPlayerScreen` poll/write/YouTube slots drawing the stored ground and `style` (D43, D44); `DesignCatalogue.swift`, `TextTheme.named`, `BibleTheme.named` (`FlowThemeStyle.swift`) decoding and searching the lesson lists; `CoverPage.swift` reading `block` and `lineArtMore`; `LineArtLibrary` gaining the eleven drawings it lacks (D21 + hills). | (assumed at spec) 2026-12-17 · list closed by audit |
| D47 | Sheet states and a failed Select | No lesson themes in the catalogue (still loading, or the load failed): the sheet shows *None* and one row "Themes couldn't load" with **Retry** (`DesignCatalogueActions().load()`); Select on *None* works. **Select** closes the sheet at once, then creates (under the existing `addingLesson` guard, so a double tap creates one lesson); on failure the existing error banner shows and its Retry re-posts with the same theme without reopening the sheet. Afterwards program home reloads as today (no navigation). | auto (recommended) 2026-12-17 |
| D48 | Presenting the sheet and its menus | The sheet is presented as the editor's Theme sheet is: `.hostedOverlay` → `.ui2OverlayHost()` (`ActivitiesEditorContainer.swift:4231`) — not `OverlayManager`, never `.sheet`/`.fullScreenCover`. Its three filter menus attach inside the sheet's own layer (the host shows one overlay, first wins). The screen's lazy row stack is added to `lazy_container_in_overlay_content`'s excluded list in `.swiftlint.yml` as a recorded exception (D27 needs lazy rows). | auto (recommended) 2026-12-17 |
| D49 | Where the label shows | Only on the study program home's lesson cards; `LessonCard`'s other users (enrollment home, group detail, `DayTimeline`) pass none. | auto (recommended) 2026-12-17 |
