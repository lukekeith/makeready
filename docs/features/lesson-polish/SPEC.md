# lesson-polish — spec
> md · no ticket

## Idea

**Why.** The owner tested lesson-sort (merged 21a1c4c2) on the phone. The sort grid's captions crowd the cards, the
preview's sideways swipe moves one page per drag and feels sticky, and the sort entry points hide instead of telling the
leader they are unavailable. Separately, a leader on the iPhone has no way to rename a lesson in UI 2.0, so most lessons
keep the default title "Day n" and the program page reads "DAY 1 Day 1".

**What success looks like.** In Sort lessons the cards stand alone. In the preview a flick glides through a lesson's
activities with momentum and settles with one page centred, the side pages dimmed and brightening as they reach the
centre. Both sort icons are always visible, dimmed when there is nothing to sort. Each lesson has a sort icon beside its
▾; ▾ offers Edit lesson, and tapping the lesson title does the same, opening a one-field page that renames the lesson.
A title that only repeats its day is not shown.

**In your words.**
- "remove the labels and titles below the lesson thumbnail on the sort screen" → D1
- "it needs to support flicking and momentum … if I flick hard I should be able to skip past a couple activities even … always snap to an activity in the center" → D2
- "the screenshot to the left and right of it should be lower opacity, and as they move toward the center they should go from current opacity to 100%" → D3
- "Instead of hiding the sort icon next to the + icon on the lesson, just mute it at 20% white" → D4
- "add the sort icon to the left of the lesson's down chevron for sorting, same rules for muting and active" → D5
- "Add an \"Edit lesson\" action to the lesson's down chevron action menu" · "Tapping the lesson's name" → D7
- "if the lesson name is the same as the day number, do not display it" → D9
- "a normal edit text value page that has a single text field for the lesson's title" → D8

**The concept.** d2m polishes four built pieces (`activity-sort`, `lesson-preview`, C-020 SectionHeader, C-063
LessonCard); the app wires a new `editLessonTitle` destination that reuses the program field editor's page
(`EditTextSingleFieldScreen`) and the existing lesson title PATCH.

```mermaid
flowchart LR
  H[Program page] -->|Lessons header ↕| LS[Sort lessons]
  H -->|lesson ↕| AS[Sort activities]
  H -->|lesson ▾ → Edit lesson| E[Edit lesson title]
  H -->|tap lesson title| E
  E -->|Save · PATCH …/lessons/:lessonId| H
  LS -->|tap card| P[Preview · momentum + fade]
```

**How it fits today.** `LessonSortContainer` passes `itemCaptions`/`slotCaptions` to `activity-sort`[^sort].
`LessonPreviewScreen` turns pages with its own `DragGesture`, one page per release past 112 pt or 224 predicted[^prev].
C-020's `meta` accessory draws its secondary glyph only when `secondaryGlyph` is non-nil, and the mapper sets
`showsSortLessons` only at 2+ lessons[^hdr]. C-063's title block is a button whose `onOpen` the program page never wires;
its ▾ is `onActions`[^card]. The ▾ menu is Add activity · Sort activities (2+ activities) · Delete lesson (2+ lessons)[^menu].
`ProgramActions.updateLessonTitle` PATCHes `/api/programs/:id/lessons/:lessonId` (title ≤ 200, nullable) but stores
nothing[^title]; only the legacy `EditDay` page calls it. `ProgramFieldEditContainer` is the pattern for a one-field page
over `EditTextSingleFieldScreen`[^field]. C-063 prints "DAY n" (accent) then the title; a new lesson's title is "Day n".

**Approaches considered.** One design. Rejected: a UIKit paging scroll view for the preview (a `ScrollView` with
`.scrollTargetBehavior(.viewAligned)` gives momentum and centring natively on iOS 17, the app's minimum).

[^sort]: `iphone/MakeReady/UI2/Containers/Programs/LessonSortContainer.swift:63-70`
[^prev]: `iphone/MakeReadyUI/Screens/Programs/LessonPreviewScreen.swift:104-105,308-330`
[^hdr]: `iphone/MakeReadyUI/SectionHeader.swift:36-41,122-130`, `iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeMapper.swift:59`
[^card]: `iphone/MakeReadyUI/LessonCard.swift:52-60,99-139`, `iphone/MakeReadyUI/Screens/Programs/StudyProgramHomeScreen.swift:469`
[^menu]: `iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeContainer.swift:517-535`
[^title]: `iphone/MakeReady/State/Actions/ProgramActions+Lessons.swift:19-31`, `server/src/routes/programs.ts:1375`
[^field]: `iphone/MakeReady/UI2/Containers/Programs/ProgramFieldEditContainer.swift`

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ⬜ | Nothing: the lesson title PATCH (`programs.ts:1375`) exists and is unchanged; the walk uses the lesson-sort fixture | — |
| client | ⬜ | Nothing: the web has its own lesson rename; C-063 is iPhone-only | — |
| iphone | ✅ | d2m: `activity-sort` captions unused, `lesson-preview` momentum + fade, C-020 muted secondary glyph, C-063 sort glyph + day-repeat rule; app: menu rows, title tap, `editLessonTitle` destination + container, title action stores the lesson | §iphone |

**Sequencing:** d2m's changes first (the container compiles against C-063's and C-020's new inputs), then the app wiring.

**Backward compatibility:** no API or data change; a released build sees nothing new.

**Blast radius:** C-063 renders on the program page, group detail and enrollment home. D9 changes the program page and
enrollment home; group detail's card is `linked` (no day number), so nothing there can repeat. The day timeline does not use C-063. C-020's muted state is opt-in and changes nothing elsewhere.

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
| D1 | Sort lessons cards | `LessonSortContainer` passes no `itemCaptions` and no `slotCaptions`, so cards draw without the Day and title lines at activity-sort's caption-less size. The `activity-sort` inputs stay (default empty). VoiceOver still reads the title and "position n of m" (lesson-sort D21). Rejected: removing the inputs from the screen (a d2m contract change for no gain) | owner 2026-12-10 |
| D2 | Preview sideways motion | The page carousel is a horizontal `ScrollView` of the pages with `.scrollTargetBehavior(.viewAligned(limitBehavior: .never))` and `.scrollTargetLayout()` (the default `.viewAligned` limits a flick to one page on iPhone), so a release keeps the system's momentum and deceleration, a hard flick passes several pages, and it always settles with one page centred (side insets of half the spare width). The current page is read back with `.scrollPosition(id:anchor: .center)` and reported through `onPage(Int)`; the container still owns `pageIndex` (setting it scrolls). The vertical lesson step stays a separate vertical drag with lesson-sort's thresholds (80 pt or 160 predicted), decided by axis after 10 pt; a horizontal start belongs to the scroll view. At the first and last page the system bounce applies. A touch that stops a glide and lifts without dragging still ends with a page centred. A lesson step starts the new lesson at its page 0 with no sideways motion, and a glide still running on the old lesson reports no page for the new one. Rejected: tuning the existing one-page drag (cannot skip pages and has no momentum) | owner 2026-12-10; mechanism (assumed at spec) 2026-12-10 |
| D3 | Preview page opacity | Each page's opacity is `1 − 0.6 × min(1, abs(offset from centre) / page pitch)` — 100% centred, 40% one page away and beyond — computed live from its frame (`.scrollTransition` or a geometry read), so it brightens continuously as it slides in. Rejected: a fixed dim on non-current pages (jumps at the snap) | owner 2026-12-10; 40% (assumed at brainstorm) |
| D4 | Lessons header sort icon | study-program-home always passes the `arrow-up-down` secondary glyph. Under 2 lessons (`showsSortLessons` false) it draws at 20% white (`Color.white.opacity(0.2)`), is not a button (no tap, VoiceOver "Sort, dimmed"); at 2+ it is active as today. C-020 gains `secondaryEnabled: Bool` (default true). Rejected: hiding it (owner wants it discoverable) | owner 2026-12-10 |
| D5 | Lesson sort icon | C-063 gains an optional sort glyph button (`arrow-up-down`, 24, `color-accent` when enabled) immediately left of the ▾ in the title row, 20 between the two glyphs (C-020's button gap, so their 44-wide targets do not overlap), a sibling of the title button, VoiceOver label "Sort lesson n activities", shown only when `onSort` is set; `sortEnabled: Bool` dims it to 20% white and makes it inert. The program page sets it on every lesson: enabled at 2+ activities, opening `activitySort(programId:lessonId:)`. Hosts that don't pass `onSort` are unchanged. Rejected: only in the ▾ menu (the owner wants one tap) | owner 2026-12-10 |
| D6 | ▾ menu | Add activity · Edit lesson (glyph `edit`/pencil as the field rows use) · Delete lesson (2+ lessons, destructive). The Sort activities row is removed (`LessonMenuChoice.sortActivities` deleted); D5's icon is the only way in. Rejected: keeping both (two ways to the same screen crowd a three-row menu) | owner 2026-12-10 |
| D7 | Opening Edit lesson | Edit lesson (D6) and a tap on the C-063 title block on the program page both push `UI2Destination.editLessonTitle(programId:lessonId:)`. Other C-063 hosts keep their title tap unchanged. Rejected: a modal (the field pages are pushed) | owner 2026-12-10 |
| D8 | Edit lesson page | `LessonTitleEditContainer` over `EditTextSingleFieldScreen`, page title "Edit lesson", field label "Title", the current title prefilled (empty when nil), `maxLength` 200. Save is enabled only when the trimmed text is non-empty and differs from the stored title. Save calls `ProgramActions.updateLessonTitle`, which now decodes the returned `lesson` and upserts it into `AppState.lessons`, so the program page shows the new title at once; then it pops if still on top. While saving: spinner, input blocked. A failure shows "Couldn't save the title" inline with the field page's error slot, the text kept; 401 signs out; 404 removes the lesson from `AppState`, shows the banner "This lesson is no longer available" and pops. `updateLessonTitle` sends through `api.requestWithStatus` so a 404 arrives as `APIHTTPError` (`api.patch` loses the status). Back discards silently (as ProgramFieldEditContainer). Rejected: allowing a blank title (sending null) — the owner asked for a title field; clearing would re-create "Day n" | owner 2026-12-10; Save rule (assumed at brainstorm); errors (assumed at spec) 2026-12-10 |
| D9 | Day-repeat title | C-063 (every host) hides the title text when, trimmed and case-insensitive, it equals "Day n" for its own number n; "DAY n" alone remains, and the title button's VoiceOver label reads "Day n, {meta}". An empty title is treated the same way. When the title is hidden the number always draws as "DAY n", also in a host that draws a bare "n" (enrollment-home, `showsDayLabel` false). A `linked` header has no number, so the rule never applies to it (group detail). Any other title is shown as today. Rejected: program page only (the other hosts would still read "DAY 1 Day 1") | owner 2026-12-10 |
| D10 | Watch lines | The container logs `WatchLog.note("lesson title: save ok|failed")`; the menu's existing `menu:` lines cover Edit lesson; the shell logs the push. No titles or ids. | (assumed at spec) 2026-12-10 |
| D11 | Apps | iPhone only; no server or fixture change | (assumed at brainstorm) |
| D12 | Edit lesson page chrome | `editLessonTitle` is not full screen (`isFullScreen` false), as `editProgramField` is, so the TabBar stays. Rejected: full screen (the program's own field pages are not) | auto (recommended) 2026-12-10 |
| D13 | The ▾ menu heading and the preview's title row | Unchanged: they keep "Day 2 · Day 2" and "Day 2 … DAY 2" for a title that repeats its day; D9 binds C-063 only. Rejected: extending D9 to both (the owner's ruling names the card) | auto (recommended) 2026-12-10 |
| D14 | Saving look on Edit lesson | The shared field page's own saving state: Save disabled, the input locked, no spinner (ui2-members-edit D26), as every program field page. This supersedes the word "spinner" in D8. Rejected: adding a spinner to the shared page (changes every field page) | auto (recommended) 2026-12-10 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `PATCH /api/programs/:id/lessons/:lessonId` (existing, unchanged) | server | iphone | userSession; the program's manager | `{ title: string ≤ 200 }` | `{ success: true, lesson, media }` | 401 · 400 validation · 404 · 500 |

## Schema & API changes

No schema change (established 2026-12-10).

## iphone

- **d2m (handover), one request with this SPEC as the reference:** `lesson-preview` D2 + D3 (keeping its inputs and
  callbacks); C-020 `secondaryEnabled` (D4); C-063 `onSort` + `sortEnabled` (D5) and the D9 rule; study-program-home
  passes `onSortLesson(Int)`, `lessonSortEnabled: [Bool]` and always shows the header glyph with `showsSortLessons` as its
  enabled flag (D4). Nothing under `MakeReadyUI/` is hand-edited.
- **`LessonSortContainer`:** drops the two caption arguments (D1).
- **`StudyProgramHomeContainer` / mapper:** menu rows per D6; `onOpenLesson` and the Edit lesson row push D7;
  `onSortLesson` pushes `activitySort`; per-lesson enabled from activity counts.
- **`UI2Destination.editLessonTitle(programId:lessonId:)`** routed in `UI2Shell.page(for:)`, not full screen (D12); **`LessonTitleEditContainer`**
  (D8) builds its state with `FieldEditRules.single` (label set to "Title") and its Save check with `FieldEditRules.nameCanSave`; **`ProgramActions.updateLessonTitle`** stores the returned lesson and media (D8). The legacy `EditDay` caller is outside the app target; its call keeps compiling.

## Testing

**iphone (`iphone-xctest`):**
- `StudyProgramHomeContainerTests`: menu rows for 1/2+ activities and 1/2+ lessons have no Sort row and have Edit lesson
  (D6); per-lesson sort enabled at 2+ activities (D5); header glyph enabled only at 2+ lessons (D4).
- `LessonTitleEditContainerTests` (or model): Save disabled for blank/unchanged, enabled otherwise; success stores and pops;
  failure keeps text with the D8 wording (D8).
- `ProgramActionsTests`: `updateLessonTitle` upserts the returned lesson so `lessonsFor(programId:)` shows the new title; a 404 reaches the caller as `APIHTTPError` and changes no store.
- `LessonCard` contract test: "Day 3" / " day 3 " / "" on lesson 3 hides the title, "Day 3" on lesson 4 does not, and a `linked` header never hides it (D9).
- `LessonSortContainer`: no captions passed (D1). `UI2ShellModelTests`: `.editLessonTitle` routes.
- d2m captures: lesson-preview mid-scroll showing the fade; C-063 with the sort icon enabled and muted; C-020 muted.

**Human walk (the owner's phone):**
1. "YouTube Samples" (one lesson): the Lessons header ↕ is dimmed and does nothing. "Lesson Sort Samples": it is active.
2. On a lesson with one activity the lesson ↕ is dimmed and a tap on it does nothing (it does not open Edit lesson); with 2+ it opens Sort activities. ▾ shows Add activity, Edit lesson, Delete lesson.
3. Sort lessons: cards with no labels under them.
4. Tap a card: flick sideways hard — it glides past several pages and settles centred; side pages dim and brighten as they come in; up/down still changes lesson.
5. Tap a lesson's title: Edit lesson opens with the title; clear it — Save is off; type "Day 2" on lesson 2 and save: the card shows only "DAY 2".
6. ▾ → Edit lesson, rename to something else, save: the program page shows it at once.

**Cross-app E2E:** none, one app.

## Out of scope

- Editing anything but the lesson title (description, cover).
- A rename from Sort lessons or the preview.
- The day-repeat rule on the ▾ menu heading and the preview's title row (D13).
- The web client.

## Findings & risks

| # | Finding | Where it lands |
|---|---|---|
| F1 | `updateLessonTitle` stores nothing, so the program page would keep the old title after Save | D8, §iphone |
| F2 | build-time risk: the preview's horizontal `ScrollView` and the vertical lesson drag share one surface; SwiftLint requires `HorizontalRail`/`horizontalPan` or a `// pan-ok:` reason for drags. Captures cannot show momentum | agent walk, then the owner's phone |
| F3 | C-063 is shared by three hosts (program page, group detail, enrollment home), not four; D9 reaches two, D5 only where `onSort` is passed | §Apps corrected; d2m captures |
| F4 | `.scrollTargetBehavior(.viewAligned)` limits a flick to one page in a compact width, which would have kept the fault D2 removes | D2 |
| F5 | Enrollment home draws a bare "n", so hiding the title would have left a lone digit; its mapper also fills a missing title with "Day n" | D9 |
| F6 | `updateLessonTitle` uses `api.patch`, which loses the 404 status D8 acts on | D8 |
| F7 | A rename writes the lesson's draft (creating one on a published program), as every content edit does: enrolled groups see it after the next publish. The returned lesson carries the new draft id, so storing it also keeps later edits on the right draft | no change; existing server behaviour |
| F8 | build-time risk: `HorizontalRail` stops a glide at touch-down by setting the offset, which can leave the pages off-centre; a raw `ScrollView(.horizontal` needs a lint exception. d2m picks one; either way D2's centring rule holds | the d2m task; agent walk |
| F9 | build-time risk: d2m's records do not yet carry lesson-sort's `showsSortLessons`, `onSortLessons`, captions and `compositingGroup` (changes cmxiav7aq…, cmxif35xy…, cmxif36az… still open). A d2m rebuild of these screens must keep them; diff its edits against HEAD | the d2m task |
| F10 | `StudyProgramHomeContainerTests` (the Sort activities rows) and `LessonSortContainerTests` (captions) assert today's behaviour and change with D6 and D1 | the app tasks |
| F11 | A loaded draft in `AppState.lessonVersions` keeps the old title, and `refreshLessonSummary` (`AppState.swift:749`) copies it back over the lesson on the next activity save: the rename would appear to undo itself | Plan Task 3: the action also sets the title on the cached draft |
| F12 | D10 counts on existing `menu:` watch lines, but only the calendar's lesson menu writes them; the program page's ▾ menu writes none | Plan Task 5 adds one line for the chosen row |

## Plan

The plan, task by task: `docs/features/lesson-polish/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · d2m gives the Lessons header and the lesson card their sort icons
- Phase 1 · Task 2 · d2m makes the lesson preview glide
- Phase 2 · Task 3 · the title action stores the renamed lesson
- Phase 2 · Task 4 · the Edit lesson page
- Phase 2 · Task 5 · the program page opens the rename and the sorts

## Fixes

- [x] iphone: walk item 4, the lesson preview's diagonal drag — expected a drag that starts mostly vertical to move only the lesson up or down, the pages staying centred until release (D2: one axis per drag, decided after 10 pt), saw the pages slide sideways with it (110 pt right / 130 pt down moved the lesson about 120 pt and the pages about 90 pt); the end state after release is right, and mostly sideways drags are clean (agent walk round 1). Where: `iphone/MakeReadyUI/Screens/Programs/LessonPreviewScreen.swift:262` — `.scrollDisabled(sliding)` only applies after release; the final review suggested `.scrollDisabled(sliding || drag?.axis == .vertical)`, not yet tried. A d2m-built view: call `check_project_change` first. Keep what passed: hard flicks glide, a touched glide ends centred, a lesson step during a glide opens on page 0. **Fixed in ef298ca0:** the pages are held, with the current page centred, from the moment the drag locks vertical until release (`movingLesson`); `testAVerticalDragHoldsThePagesCentred` failed before the fix and passes after, phase tier green on ef298ca0. A real finger drag is the re-walk's to confirm: diagonal drags, then hard flicks, a touched glide and a lesson step during a glide.
