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
  A[Program page<br/>lesson chevron] -->|Sort activities| B[activity-sort<br/>grid of C-061 previews]
  B -->|long-press + drag| B
  B -->|Save| C[ActivityActions.reorder<br/>PATCH …/activities/order]
  C -->|stores updated| A
  B -->|back, no changes| A
  B -->|back, changes| D[Discard changes?]
  D -->|Discard| A
  D -->|stay| B
```

**How it fits today.** The lesson chevron opens an action menu with Add activity and, when the program has more than one
lesson, Delete lesson[^menu]. Each lesson row (C-063 LessonCard) shows a rail of C-061 ActivitySlide previews: rendered
screenshots of text and Bible pages, and posters for videos. Long-pressing one opens Edit · Duplicate · Delete activity[^slide].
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
| server | ✅ | Fixtures only: one lesson with 9 activities for the multi-row grid walk (D17). No route, service or schema change; the existing reorder endpoint is used as it is | §server |
| client | ⬜ | Nothing: this is the iPhone UI 2.0 program page; the web app has no activity-sort surface and the one endpoint used is unchanged | — |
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
| D1 | Entry point | The study-program-home lesson menu lists, in order: Add activity (`add-large-carbon`) · Sort activities (glyph from the library, chosen by d2m) · Delete lesson (`trash-2`, destructive). Choosing Sort activities pushes `activity-sort` for that lesson once the menu has slid away, as the other rows do. Rejected: a separate button on the lesson row (crowds the row, and the menu is where lesson actions live) | owner 2026-12-10 |
| D2 | Delete lesson stays | Delete lesson keeps its place and its rule: shown only when the program has 2 or more lessons. Rejected: removing it (leaves no way to delete a lesson in the app) | owner 2026-12-10 |
| D3 | When Sort activities shows | The row is listed only when the lesson's draft has 2 or more activities; with 0 or 1 it is absent (not disabled). Rejected: shown disabled (clutter for an action that can't run); always shown (opens to nothing to do) | owner 2026-12-10 |
| D4 | The grid | The lesson's draft activities as C-061 ActivitySlide previews, the same images the program page rail shows for each (rendered screenshot, poster or still), ordered left to right, then row by row, top to bottom. The grid scrolls vertically when it is taller than the screen. Rejected: a single scrolling row like the rail (runs off screen, hard to drag across) | owner 2026-12-10 |
| D5 | Grid density | Each preview is the rail's preview size; the number per row is as many as fit the screen width between the page margins at the rail's spacing (3 on a 440-wide phone, fewer or more on others). Rejected: a fixed 4 per row (previews too small to recognise) | owner 2026-12-10 |
| D6 | Header | C-040 PageHeader: back chevron leading, title "Sort activities", trailing text action **Save**. Save is muted and not tappable until the order differs from the order the screen opened with; dragging back to the original order mutes it again | owner 2026-12-10 (title assumed at spec 2026-12-10) |
| D7 | The only interaction | A long-press (system long-press duration) on a preview lifts it: it scales up slightly, shows a shadow and the phone gives a light haptic. While held it follows the finger; the other previews slide to open a gap at the slot under the finger, and dropping puts it there. Taps do nothing; there is no edit, delete or menu on this screen. Rejected: a tap-to-select then tap-to-place mode (the owner asked for drag) | owner 2026-12-10 (lift/haptic details assumed at spec 2026-12-10) |
| D8 | Dragging a long grid | While a preview is held within 64 pt of the top or bottom of the visible grid, the grid scrolls that way, faster nearer the edge, and the held preview stays under the finger | (assumed at spec) 2026-12-10 |
| D9 | Save | Save sends the full new order through `ActivityActions.reorder(versionId:activityIds:)` (the existing `PATCH /api/lesson-versions/:id/activities/order`). While it runs, Save shows progress and further drags are blocked. On success the screen pops back to the program page, whose rail reads the updated store. Rejected: saving each drop as it happens (a half-finished sort would be live, and back could not discard) | owner 2026-12-10 (progress/blocking assumed at spec 2026-12-10) |
| D10 | Save failure | On any failure the screen stays with the leader's order on it and the top error banner shows "Couldn't save the order" with Retry (/ios-error-surface, `surface: true`). A 400 `VALIDATION` (the lesson's activities changed elsewhere, so the set no longer matches) shows "This lesson changed. Reopen Sort activities to try again." with no Retry | (assumed at spec) 2026-12-10 |
| D11 | Back with unsaved changes | Back with the order unchanged pops at once. Back with a changed order opens the C-066 confirm: "Discard changes" as the main button, and a second button that closes the confirm and keeps the screen, exactly as `EditGroupCoverContainer` does. Discard pops without saving. Rejected: discard silently (loses work); save on back (no way out of a bad sort) | owner 2026-12-10 |
| D12 | Which version | The screen reads and writes the lesson's draft version, loaded the way `ActivitySlideMenu` loads it before it acts; it never touches a published version. Rejected: the published version (the editor and rail edit the draft) | (assumed at brainstorm) |
| D13 | Apps | iPhone only, plus one server fixture. The web client is unchanged | (assumed at brainstorm) |
| D14 | Destination | A new `UI2Destination.activitySort(programId:lessonId:)`, full screen, pushed from study-program-home only — no deep link, no notification target | (assumed at spec) 2026-12-10 |
| D15 | Screen purity | `activity-sort` (d2m) is controlled: it takes the previews in display order and emits `onMove(from:to:)`, `onBack`, `onSave`; the container owns the working order, the changed flag and the save. Its inputs include `saving` and `saveEnabled` | (assumed at spec) 2026-12-10 |
| D16 | Watch line | The container logs `WatchLog.note("nav: activity-sort …")` on open, and one line per drop and per save result, for `/phone-watch` | (assumed at spec) 2026-12-10 |
| D17 | Fixture | A fixture lesson with 9 activities (mixed kinds: text, Bible, video) in a program the dev-login leader manages, for the multi-row grid and the drag walk | (assumed at spec) 2026-12-10 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `PATCH /api/lesson-versions/:id/activities/order` (existing, unchanged) | server | iphone | userSession; the program draft's manager | `{ activityIds: string[] }`, exactly the version's set | `{ activities: ContentActivity[] }` | 401 no session · 400 `VALIDATION` set mismatch · 403/404 not manageable or not found · 500 |

## Schema & API changes

No schema change (established 2026-12-10).

## server

- A fixture layer (or an addition to `server/fixtures/screens/activity-new.ts`'s "Lesson Rail Samples") with one lesson of 9 draft activities of mixed kinds (D17), fixed ids clear of other layers, documented in `server/fixtures/README.md`. Only supported activity kinds (owner rule: samples show supported features only).

## iphone

- **d2m (handover, `new:activity-sort`):** the screen — C-040 header, the D4/D5 grid of C-061 ActivitySlide previews, the D7/D8 drag, and inputs per D15. Requirements from this SPEC committed as its reference.
- **`UI2Destination.activitySort(programId:lessonId:)`:** routed in `UI2Shell.page(for:)`, listed in `isFullScreen` (D14).
- **`ActivitySortContainer` (new), `UI2/Containers/Programs`:** maps the lesson's draft activities from `AppState` to the screen's previews (the same image sources the rail uses), holds the working order, computes `saveEnabled`, runs the save (D9, D10) and the discard confirm (D11), logs D16.
- **`StudyProgramHomeContainer`:** `LessonMenuChoice.sortActivities`, the D1 order and the D3 rule in `lessonMenuRows`, pushing the destination when chosen.

## Testing

**server:** the fixture's own test in the existing fixtures test form: ids clear of other layers, 9 activities in the lesson.

**iphone (`iphone-xctest`):**
- `StudyProgramHomeContainerTests`: menu rows for a lesson with 0, 1 and 3 activities and programs with 1 and 2 lessons (D1, D2, D3 order and presence).
- A new `ActivitySortContainerTests`: a move changes the order and enables Save; moving back disables it (D6); Save sends exactly the full id list in the new order (D9); a failure keeps the order and surfaces the banner, and a 400 uses the D10 wording without Retry; back with and without changes (D11).
- d2m captures of the screen: rest, an item lifted mid-drag, saving, and the grid at 375, 390 and 440 widths (D5).

**Cross-app E2E:** none, one app.

**Human walk (the owner's phone):**
1. Open the 9-activity fixture lesson's chevron menu: Add activity · Sort activities · Delete lesson.
2. Open a lesson with 1 activity: no Sort activities.
3. Sort activities shows all 9 previews, as many per row as fit, matching the rail's images; Save is muted.
4. Long-press the 8th, drag it between the 1st and 2nd: it lifts with a haptic, the others make room, and it drops second. Save enables.
5. Drag it back to 8th: Save mutes again. Move it again, tap Save: back on the program page, the rail shows the new order.
6. Reopen, move one, tap back: "Discard changes" appears; keep editing stays, Discard leaves with the rail unchanged.
7. Drag in a grid taller than the screen: holding near the bottom edge scrolls it.

## Out of scope

- Sorting lessons within a program (a later screen; `POST /api/programs/:id/reorder-lessons` exists for it).
- Moving an activity to another lesson.
- Any other action on this screen: edit, duplicate, delete, add.
- The web client.
