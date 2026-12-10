# activity-sort — spec
> md · no ticket

## Idea

**Why.** A leader building a lesson on the iPhone cannot rearrange its activities. The only way to set the order today is to
add an activity after a chosen one, or to duplicate one. Once a lesson has a handful of pages, putting one in the right
place means deleting and re-adding it. Leaders and admins editing a program need to move any activity to any position.

**What success looks like.** On a lesson's row on the program page, the down chevron offers **Sort activities**. The leader
sees the lesson's activity previews in a grid, long-presses one, drags it to a new place, taps **Save**, and is back on the
program page with the rail in the new order.

**In your words.**
- "The screen will be invoked from the down chevron action on the lesson's row on this program home page. So it will have two actions "Add activity" and "Sort activities"." → D1, D2
- "a grid of the same activity previews exactly like the horizontal list of activities on program home, but it will wrap in a grid instead of being a single row that extends off screen" → D4
- "as many as will fit in the view based on the screen size" → D5
- "The pageHeader will have a back chevron to return program home and a "Save" button that saves and also returns to program home." → D6, D9
- "The only thing the user can do on this screen is tap and hold an activity preview and drag it around to sort anywhere in the grid" → D7, D8
- "The save button in the pageheader is only active if the user has made changes to the sort." → D6
- "first, let's do a screen to sort the activities for a lesson" → Out of scope (lesson sorting)

**The concept.** A new pushed page, `activity-sort`, built by d2m and wired by a container. It reads the lesson's draft
activities from the store, lets the leader drag them into a new order held only on the screen, and on Save sends that order
through the reorder the app already uses.

```mermaid
flowchart LR
  A[Program page<br/>lesson chevron] -->|Sort activities| B[activity-sort<br/>grid of C-079 previews]
  B -->|long-press + drag| B
  B -->|Save| C[ActivityActions.reorder<br/>PATCH …/activities/order]
  C -->|stores updated| A
  B -->|back, no changes| A
  B -->|back, changes| D[Discard changes?]
  D -->|Discard| A
  D -->|stay| B
```

**How it fits today.** The lesson chevron opens an action menu with Add activity and, when the program has more than one
lesson, Delete lesson[^menu]. Each lesson row (C-063 LessonCard) shows a rail of C-079 ActivityScreenshot previews, 112 wide: rendered
screenshots of text, Bible, poll, write and YouTube pages, and posters for videos (the kind's glyph when there is no image). Long-pressing one opens Edit · Duplicate · Delete activity[^slide].
The reorder already exists end to end: `PATCH /api/lesson-versions/:id/activities/order` takes exactly the version's
activity ids[^route], and `ActivityActions.reorder` sends it and puts the returned activities in the store[^action]. It acts on
the lesson's draft version, the one the editor and the rail edit. The "Discard changes" confirm is the C-066 one used by
the group-cover and member-avatar editors[^discard].

**Approaches considered.** One design, no fork: a new d2m screen wired by a container, saving through the existing reorder.
Rejected: reordering in place on the program page's horizontal rail. The rail already uses long-press for the activity
menu, and dragging along a row that runs off screen is hard to control.

[^menu]: `iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeContainer.swift:510-522`
[^slide]: `iphone/MakeReady/UI2/Containers/Programs/ActivitySlideMenu.swift:3-16`
[^route]: `server/src/routes/lesson-versions.ts:34-41`, `server/src/services/lesson-version.service.ts:361-367`
[^action]: `iphone/MakeReady/State/Actions/ActivityActions.swift:148-155`
[^discard]: `iphone/MakeReady/UI2/Containers/Groups/EditGroupCoverContainer.swift:144,173`

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | Fixtures only: one lesson with 9 activities for the multi-row grid walk (D17). No route, service or schema change; the existing draft and reorder endpoints are used as they are | §server |
| client | ⬜ | Nothing: this is the iPhone UI 2.0 program page. The web's own activity reorder calls routes removed before this feature (F6) and neither endpoint used here; both are unchanged | — |
| iphone | ✅ | New `activity-sort` screen (d2m), its destination and container, and the Sort activities row in the lesson menu | §iphone |

**Sequencing:** the server fixture first (nothing depends on it at compile time). On iphone, d2m builds the screen; the
container and the menu row are wired against its inputs.

**Backward compatibility:** no API or data shape changes. A released build sees nothing new and behaves as before.

**Blast radius:** the new order is the lesson's draft. The program page rail, the activities editor's strip and anything
else reading the draft show it at once; members see it only after the program is published, as with any draft edit.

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
| D1 | Entry point | The study-program-home lesson menu lists, in order: Add activity (`add-large-carbon`) · Sort activities (`arrow-up-down`) · Delete lesson (`trash-2`, destructive). Choosing Sort activities pushes `activity-sort` for that lesson once the menu has slid away, as the other rows do. Rejected: a separate button on the lesson row (crowds the row, and the menu is where lesson actions live) | owner 2026-12-10 |
| D2 | Delete lesson stays | Delete lesson keeps its place and its rule: shown only when the program has 2 or more lessons. Rejected: removing it (leaves no way to delete a lesson in the app) | owner 2026-12-10 |
| D3 | When Sort activities shows | The row is listed only when the lesson row in the store holds 2 or more activities (the rail's count: the draft's, else the published version's, which a new draft copies); with 0 or 1 it is absent (not disabled). Rejected: shown disabled (clutter for an action that can't run); always shown (opens to nothing to do) | owner 2026-12-10 |
| D4 | The grid | The lesson's draft activities as C-079 ActivityScreenshot previews (not C-061, the editor strip's 33×72 chip with no image), the same images the program page rail shows for each (rendered screenshot, poster or still), ordered left to right, then row by row, top to bottom. The grid scrolls vertically when it is taller than the screen. Rejected: a single scrolling row like the rail (runs off screen, hard to drag across) | owner 2026-12-10 |
| D5 | Grid density | Each preview is the rail's preview size; the number per row is as many as fit the screen width between the page margins at the rail's spacing (112 wide, 4 apart, between 16 margins: `floor((width − 32 + 4) / 116)`, so 3 at 440 and 390 and 2 at 375; rows 4 apart too, the block leading-aligned). Rejected: a fixed 4 per row (previews too small to recognise) | owner 2026-12-10 |
| D6 | Header | C-040 PageHeader: back chevron leading, title "Sort activities", trailing text action **Save**. Save is muted and not tappable until the order differs from the order the screen opened with; dragging back to the original order mutes it again | owner 2026-12-10 (title assumed at spec 2026-12-10) |
| D7 | The only interaction | A long-press (system long-press duration) on a preview lifts it: it scales up slightly, shows a shadow and the phone gives a light haptic. While held it follows the finger; the other previews slide to open a gap at the slot under the finger, and dropping puts it there. Taps do nothing; there is no edit, delete or menu on this screen. Rejected: a tap-to-select then tap-to-place mode (the owner asked for drag) | owner 2026-12-10 (lift/haptic details assumed at spec 2026-12-10) |
| D8 | Dragging a long grid | While a preview is held within 64 pt of the top or bottom of the visible grid, the grid scrolls that way, faster nearer the edge, and the held preview stays under the finger | (assumed at spec) 2026-12-10 |
| D9 | Save | Save sends the full new order through `ActivityActions.reorder(versionId:activityIds:)` (the existing `PATCH /api/lesson-versions/:id/activities/order`). While it runs, Save shows progress and further drags are blocked. On success the screen pops, only if it is still the top page (`popIfTop`), back to the program page, whose rail reads the updated store. Rejected: saving each drop as it happens (a half-finished sort would be live, and back could not discard) | owner 2026-12-10 (progress/blocking assumed at spec 2026-12-10) |
| D10 | Save failure | On a failure the screen stays with the leader's order on it and the top error banner shows "Couldn't save the order" with Retry (/ios-error-surface, `surface: true`); this covers 500, 409 `CONFLICT` and network errors. When the draft changed or went away elsewhere (400 `VALIDATION`, 409 `NOT_DRAFT` after another leader published, 404) the banner shows "This lesson changed. Reopen Sort activities to try again." with no Retry, since the same request can never succeed. A 401 signs out, and a cancelled request is silent, as on the program page | (assumed at spec) 2026-12-10; 409, 404, 401 added auto (recommended) 2026-12-10 |
| D11 | Back with unsaved changes | Back with the order unchanged pops at once. Back with a changed order opens the C-066 confirm: "Discard changes" as the main button, and a second button that closes the confirm and keeps the screen, exactly as `EditGroupCoverContainer` does. Discard pops without saving. The edge swipe follows the same rule through `ui2BackSwipeGuard`; while a save runs, back and the swipe do nothing. Rejected: discard silently (loses work); save on back (no way out of a bad sort) | owner 2026-12-10 |
| D12 | Which version | The screen reads and writes the lesson's draft version, loaded the way `ActivitySlideMenu` loads it before it acts; it never touches a published version. Rejected: the published version (the editor and rail edit the draft) | (assumed at brainstorm) |
| D13 | Apps | iPhone only, plus one server fixture. The web client is unchanged | (assumed at brainstorm) |
| D14 | Destination | A new `UI2Destination.activitySort(programId:lessonId:)`, full screen (no TabBar), pushed from study-program-home only — no deep link, no notification target | (assumed at spec) 2026-12-10 |
| D15 | Screen purity | `activity-sort` (d2m) is controlled: it takes the previews in display order and emits `onMove(from:to:)`, `onBack`, `onSave`; the container owns the working order, the changed flag and the save. Each preview is an id, an image, a glyph and a label. `onMove` fires once, on the drop. Its other inputs are `saving`, `saveEnabled` and `dragEnabled` | (assumed at spec) 2026-12-10 |
| D16 | Watch line | The shell already logs every push as `nav: … › activitySort`, so the container adds no nav line; it logs one `WatchLog.note("sort: …")` per drop (from and to positions) and per save result, with no ids or titles. Rejected: a second nav line on open (duplicates the shell's) | (assumed at spec) 2026-12-10; corrected auto (recommended) 2026-12-10 |
| D17 | Fixture | A new layer `server/fixtures/screens/activity-sort.ts`: program 217 "Sort Samples", led by the dev-login fixture leader, unpublished, with two draft lessons: day 1 holds 9 activities (text, Bible and video mixed, each title and page distinct), day 2 holds 1. Rejected: adding to "Lesson Rail Samples" (its exact lesson and activity counts are another feature's walk and test) | (assumed at spec) 2026-12-10; placed auto (recommended) 2026-12-10 |
| D18 | Save progress in the header | The header is C-040 `backAndLink`, the only style with a back chevron and a text action. d2m makes that style honour the existing `trailingLoading` input: the C-076 spinner replaces Save and takes no taps; default false, so no existing screen changes. Rejected: `textButtons` (it has a Cancel label, not the chevron D6 rules); muting Save with no progress (D9 asks for progress) | auto (recommended) 2026-12-10 |
| D19 | Opening and loading | The grid shows at once from the lesson row the rail reads, with `dragEnabled` false and Save muted, while the draft loads. When it lands, its order becomes both the starting and the working order and dragging turns on. A failed load: 401 signs out, cancelled is silent, 404 pops with the banner "Couldn't load the activities", anything else shows that banner with Retry and the grid stays still. Rejected: a spinner page (the images are already on hand); dragging before the draft is in (its activity ids may differ from the published ones on the row) | auto (recommended) 2026-12-10 |
| D20 | Identity of a preview | The screen's preview id is the `activityKey`, which the draft copy keeps, so the grid does not rebuild when the draft lands; Save maps the order to the draft's activity ids. Rejected: the activity id (changes when a draft is created from a published version) | auto (recommended) 2026-12-10 |
| D21 | VoiceOver | Each preview reads its title and "position n of m" and offers two accessibility actions, "Move earlier" and "Move later", which emit `onMove` like a drop (absent at the ends and while dragging is off). Nothing visible is added. Rejected: drag only (VoiceOver users could not sort) | auto (recommended) 2026-12-10 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `PATCH /api/lesson-versions/:id/activities/order` (existing, unchanged) | server | iphone | userSession; the program draft's manager | `{ activityIds: string[] }`, exactly the version's set | `{ activities: ContentActivity[] }` | 401 no session · 400 `VALIDATION` set mismatch · 404 `NOT_FOUND` version gone or not manageable · 409 `NOT_DRAFT` published meanwhile · 409 `CONFLICT` concurrent write · 500 `INTERNAL` |
| `GET /api/lessons/:id/draft` (existing, unchanged) | server | iphone | userSession; the program's manager | — | `{ version, activities, media }`; creates the draft from the published version when there is none | 401 · 404 · 500 |

## Schema & API changes

No schema change (established 2026-12-10).

## server

- The fixture layer `server/fixtures/screens/activity-sort.ts` (D17), fixed ids (program 217) clear of other layers, documented in `server/fixtures/README.md`, and added to the layer list that `server/fixtures/__tests__/home-dashboard.test.ts` asserts. Only supported activity kinds (owner rule: samples show supported features only).

## iphone

- **d2m (handover, `new:activity-sort`):** the screen — C-040 header, the D4/D5 grid of C-079 ActivityScreenshot previews, the D7/D8 drag, the D21 accessibility actions, and inputs per D15. It also needs C-040's `backAndLink` style to honour `trailingLoading` (D18). Both go through d2m; nothing under `MakeReadyUI/` is hand-edited. Requirements from this SPEC committed as its reference.
- **`UI2Destination.activitySort(programId:lessonId:)`:** routed in `UI2Shell.page(for:)`, listed in `isFullScreen` (D14).
- **`ActivitySortContainer` (new), `UI2/Containers/Programs`:** maps the lesson's draft activities from `AppState` to the screen's previews (the same image sources the rail uses), holds the working order, computes `saveEnabled`, loads the draft (D19), runs the save (D9, D10) and the discard confirm (D11), logs D16. The load and reorder calls are injectable, as `ActivitySlideMenu.Ops` does it; the order, changed-flag and failure rules are pure functions. `ActivityActions.reorder` is unchanged; `loadDraft` starts keeping the HTTP status so D19's 404 can be told apart (F9).
- **`StudyProgramHomeContainer`:** `LessonMenuChoice.sortActivities`, the D1 order and the D3 rule in `lessonMenuRows`, pushing the destination when chosen.

## Testing

**server:** the fixture's own test in the existing fixtures test form: ids clear of other layers, 9 and 1 activities in its two lessons, both DRAFT.

**iphone (`iphone-xctest`):**
- `StudyProgramHomeContainerTests`: menu rows for a lesson with 0, 1 and 3 activities and programs with 1 and 2 lessons (D1, D2, D3 order and presence).
- A new `ActivitySortContainerTests`: a move changes the order and enables Save; moving back disables it (D6); Save sends exactly the full id list in the new order (D9); a failure keeps the order and surfaces the banner, and 400, 404 and 409 `NOT_DRAFT` use the D10 wording without Retry while 409 `CONFLICT` and 500 keep it; the load rules (D19) and the id mapping (D20); the edge-swipe veto; back with and without changes (D11).
- `UI2ShellModelTests`: `.activitySort` is full screen (D14).
- d2m captures of the screen: rest, drag off, an item lifted mid-drag, saving, and the grid at 375, 390 and 440 widths (D5).

**Cross-app E2E:** none, one app.

**Human walk (the owner's phone):**
1. Open "Sort Samples" day 1's chevron menu: Add activity · Sort activities · Delete lesson.
2. Open day 2's menu (1 activity): no Sort activities.
3. Sort activities shows all 9 previews, as many per row as fit, matching the rail's images; Save is muted.
4. Long-press the 8th, drag it between the 1st and 2nd: it lifts with a haptic, the others make room, and it drops second. Save enables.
5. Drag it back to 8th: Save mutes again. Move it again, tap Save: back on the program page, the rail shows the new order.
6. Reopen, move one, tap back: "Discard changes" appears; Done stays, Discard leaves with the rail unchanged. Swiping back from the edge does the same.
7. Drag in a grid taller than the screen: holding near the bottom edge scrolls it.

## Out of scope

- Sorting lessons within a program (a later screen; `POST /api/programs/:id/reorder-lessons` exists for it).
- Moving an activity to another lesson.
- Any other action on this screen: edit, duplicate, delete, add.
- The web client, including its existing activity reorder, which calls a removed route (F6).

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | The rail's previews are C-079 ActivityScreenshot (`iphone/MakeReadyUI/LessonCard.swift`, `rail`), not C-061 ActivitySlide, which is an imageless 33×72 chip | corrected in place: D4, D5, §iphone |
| F2 | C-040's `backAndLink` style ignores `trailingLoading` (`iphone/MakeReadyUI/PageHeader.swift`, `styleTrailing`), so a back-chevron header cannot show a save in progress | D18 |
| F3 | contract: the reorder also answers 409 `NOT_DRAFT`, 409 `CONFLICT` and 404 (`server/src/services/lesson-version.service.ts:74-85,212`); it never answers 403 | corrected in place: §Contract, D10 |
| F4 | The spec named no loading or load-failure behaviour, and the row's activity ids can be the published version's until the draft loads | D19, D20 |
| F5 | "Lesson Rail Samples" is pinned by `server/fixtures/__tests__/activity-new.test.ts` to 2, 1 and 0 activities, and the house rule wants a layer named after the screen | D17 |
| F6 | client: the ⬜ row's reason was wrong. The web does have activity reorder code (`client/resources/js/islands/leader-app/stores/leader-program.store.ts:1008`, `client/resources/js/islands/admin-island/stores/domain/programs.domain.ts:389`), but it posts to `/api/programs/:id/lessons/:id/reorder-activities`, which the server already removed (`server/test/old-activity-routes-removed.test.ts:27`). It is broken today and this feature neither causes nor changes that | §Apps reason corrected; repairing the web reorder is out of scope |
| F7 | build-time risk: a long-press drag inside a vertical ScrollView must not take a plain vertical swipe, and edge auto-scroll must keep the held preview under the finger. Captures cannot show it | settled by the container wiring task's drag check in the agent walk, then the owner's phone |
| F8 | build-time risk: the screen and the C-040 change come from d2m; the container cannot compile until both land | settled by the d2m task, which comes before the container task |
| F9 | found at plan: `ActivityActions.loadDraft` reads through `APIClient.get`, which turns a 404 into a plain `APIError.serverError` (`iphone/MakeReady/State/API/APIClient.swift:170-203`), so D19's 404 rule could never fire | corrected in place: §iphone; `loadDraft` uses `requestWithStatus`, as `ProgramActions.loadProgram` does (plan Task 3) |
| F10 | found at plan: D5's examples disagreed with its own formula, which gives 3 per row at 390 (3 × 112 + 2 × 4 = 344 in 358), not 2 | corrected in place: D5's examples; the formula is unchanged |

## Plan

The plan, task by task: `docs/features/activity-sort/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · the "Sort Samples" fixture
- Phase 2 · Task 2 · d2m builds the Sort activities screen and the header's save spinner
- Phase 2 · Task 3 · the sort model — order, draft load, save
- Phase 2 · Task 4 · the Sort activities page
- Phase 2 · Task 5 · Sort activities in the lesson menu
