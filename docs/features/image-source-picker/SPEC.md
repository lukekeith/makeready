# image-source-picker — spec
> md · ticket none

## Idea

**Why.** In the lesson editor, a leader setting a page's background image today gets a cramped
sideways strip in the Background panel: a "Photos" chip, then 44pt thumbnails of the org's recent
library photos, then a "Media library" chip. The two real sources are tucked at either end of a rail
that is mostly tiny thumbnails. Leaders editing lessons on iPhone (cover, text and Bible pages) want
to land straight in a full grid of the source they use and switch source the way Instagram does.

**What success looks like.** The leader taps Background → Image and is on a full-screen "Choose
image" page showing the source they used last. A dropdown at the top left of its header switches
between **Photos** (the phone's library, inline) and **Media library** (the org's MakeReady library
grid with its filters). A tap on a photo returns them to the page with that image as the background.
The thumbnail strip is gone from every page kind.

**In your words.**
- "it should let me choose where I want to get the images from, or like apps like instram do, open
  up the preferred method and top left bar is a dropdown to change the source" → D2, D3, D4
- "Currently it shows some weird horizontal view of images, but that is wrong" → D1, D5

**The concept.** The existing Media library pick page (`MediaHomeContainer` in
`.pickActivityBackground` mode) becomes the one chooser. Its `PageHeader` gains a title-menu: the
title reads the current source with a ▾, and a tap drops a two-item menu. On **Media library** the
page is today's grid; on **Photos** the grid is replaced by iOS 17's embedded photo picker. A Photos
pick is handed back to the editor (as a library pick already is, through `ActivityBackgroundPick`),
and the editor uploads it to the org library and sets it — the upload path commit 460c093c built.

```mermaid
flowchart LR
  P[Background panel · Image] -->|no image set: tap Image| C
  P -->|image set: Change image| C
  C["Choose image page\nheader: ‹  Photos ▾ / Media library ▾"]
  C -->|Media library tap| M[deliver mediaId → pop]
  C -->|Photos tap| F[deliver photo data → pop]
  M --> E[editor sets background]
  F --> U[editor uploads to org library\nChange image reads Uploading…] --> E
```

**How it fits today.** The cover's Background panel is drawn by the container (`CoverToolPanel.imageRail`,
ActivitiesEditorContainer.swift:2876)[^1]; text and Bible pages draw the same rail in d2m's
`ActivitiesEditorScreen.backgroundDetails` (§54)[^2]. "Media library" pushes
`.chooseActivityBackground(activityId:)` → `MediaHomeContainer(mode: .pickActivityBackground)`[^3],
whose header is a `PageHeader(style: .default, title: "Choose image")`[^4] and whose tap delivers the
media id through `ActivityBackgroundPick` and pops[^5]. "Photos" opens the system picker from the
editor and `Model.uploadBackgroundPhoto(_:)` uploads and sets the pick[^6]. No `PageHeader` style has
a title menu today (C-040: Default, Text buttons, Two icons, Back and link)[^7].

**Approaches considered.** Chosen: extend the existing "Choose image" page with a source dropdown and
show Photos inline (iOS embedded `PhotosPicker`) — it reuses the library grid, filters and pick
mailbox as they are, and the out-of-process picker needs no photo-access prompt. Rejected: the same
dropdown with Photos opening Apple's sheet over the page (the dropdown becomes a launcher, not a
switch); a new chooser screen with our own grid per source (rebuilds the library grid and filters and
needs a photo-access permission prompt).

[^1]: iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:2876
[^2]: iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift:3307
[^3]: iphone/MakeReady/UI2/Shell/UI2Shell.swift:362
[^4]: iphone/MakeReady/UI2/Containers/Media/MediaHomeContainer.swift:121
[^5]: iphone/MakeReady/UI2/Containers/Media/MediaHomeContainer.swift:506
[^6]: iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:1418-1456
[^7]: iphone/MakeReadyUI/PageHeader.swift:21 · docs/ui2/design-system/components/C-040-page-header.md

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ⬜ | nothing — the Photos pick uploads through the existing media upload endpoint (`MediaActions.uploadPhoto`) and the library loads through the existing list endpoint, both unchanged | — |
| client | ⬜ | no web surface edits a lesson page's background image in the iPhone lesson editor's way; the web editor is out of scope (owner: iPhone app is primary) | — |
| iphone | ✅ | the chooser's source dropdown and inline Photos, the Background panel's Image option on cover/text/Bible pages, Photos delivery through the pick mailbox | §iphone |

**Sequencing:** d2m handover (PageHeader title-menu variant; activities-editor Image option) lands and
the owner approves its screens → container wiring (chooser, mailbox, cover panel, text/Bible
wiring) → the walk.

**Backward compatibility:** no wire or stored shape changes. A released build keeps its strip; a new
build reads and writes the same `background.image.mediaId`.

**Blast radius:** `MediaHomeContainer` also serves the Media tab (`.browse`), search pushes
(`.pushed`) and program/group cover picking (`.pick`) — all unchanged (D7). `ActivityBackgroundPick`
is read only by the lesson editor.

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
| D1 | Which pages get the chooser | The Background → Image option on **cover, text and Bible pages** opens the chooser; the sideways rail (Photos chip, library thumbnails, Media library chip) is removed from all three. Rejected: cover only for now — the same Image button would behave two ways in one editor until a follow-up. | Luke 2026-12-12 |
| D2 | Where the chooser lives | The existing "Choose image" page — `MediaHomeContainer` in `.pickActivityBackground` mode — is the chooser; its header title becomes a source dropdown with exactly two items, in this order: **Photos**, **Media library**. Rejected: a new chooser screen — rebuilds the library grid and filters and needs a photo-access prompt. | Luke 2026-12-12 |
| D3 | What Photos shows | With Photos selected, the page body under the header is iOS 17's embedded `PhotosPicker` (`.photosPickerStyle(.inline)`, images only, selection limit 1, its own navigation and selection-action chrome hidden); one tap on a photo picks it. With Media library selected, the body is today's `MediaHomeScreen` grid with its search and filters. Rejected: Photos opens Apple's sheet over the page — the dropdown becomes a launcher rather than a switch. | Luke 2026-12-12 |
| D4 | Which source the chooser opens on | The source last selected in the dropdown, stored per phone in `UserDefaults` under `imageChooser.source` (`photos` · `library`); **Photos** when nothing is stored. Changing the dropdown stores it at once, whether or not a photo is then picked. Rejected: always Photos / always Media library — a fixed default costs one extra tap for leaders who work the other way. | Luke 2026-12-12 (storage: assumed at spec 2026-12-12) |
| D5 | The Background panel's Image option | Tapping **Image** when the page has no background image opens the chooser directly (the panel shows the Image option selected and nothing under it while the chooser is up). With an image set, the panel shows a **Change image** button (C-035 FilterChip, button type) and, under it, the wash swatches and opacity slider as today; Change image opens the chooser. Rejected: a thumbnail of the current image as the button (more UI, same job); always opening the chooser with the wash moved to its own option (moves a working control). | Luke 2026-12-12 |
| D6 | What happens after a Photos pick | The chooser hands the picked photo's data to the editor through `ActivityBackgroundPick` (keyed by activity id, as a library pick is) and pops at once. The editor then runs `uploadBackgroundPhoto(_:)`: while it uploads, Change image reads **Uploading…** and is disabled; on success the photo is the background; on failure the background is unchanged and an error banner offers Retry. A photo that cannot be read banners "Couldn't read that photo". | (assumed at brainstorm) 2026-12-12 |
| D7 | Which modes get the dropdown | Only `.pickActivityBackground`. `.browse` (Media tab), `.pushed` (search) and `.pick(CoverOwner)` (program/group covers) keep their headers and behaviour unchanged. Rejected: adding it to program/group cover picking too — not asked for; a follow-up if wanted. | (assumed at brainstorm) 2026-12-12 |
| D8 | The header dropdown component | d2m adds a title-menu to C-040 `PageHeader`: back glyph leading, then the title text left-aligned beside it with a `chevron.down` glyph; a tap opens a dropdown anchored under the title listing the items with a check on the current one; picking reports the item id. Requested through `request_project_change` as a general variant, not a media-only one. The container never hand-builds a header. Rejected: a container-drawn HStack header — breaks the component-reuse rule and d2m ownership of MakeReadyUI. | (assumed at brainstorm) 2026-12-12 |
| D9 | The text/Bible pages' Image option | d2m changes `activities-editor` §54's Image option to D5's shape: no image → `onBackground(.moreImages)` + `onPickImage()` when Image is chosen; image set → Change image (reports `.moreImages`) then the wash. `.photoLibrary`, `.image(id)` and `.loadMoreImages` are no longer reported by the Image option; `photoUploading` now drives Change image's "Uploading…". Requested through `request_project_change`. | (assumed at spec) 2026-12-12 |
| D10 | Photos delivery shape | *Superseded 2026-12-12 (audit, F3):* ~~`deliver(photo: Data, …)`~~ — reading a photo's `Data` is async, so a chooser that popped at once would deliver after the editor's `onAppear` take and the pick would be lost. **Now:** `ActivityBackgroundPick` stores an enum `Pick` — `.media(String)` · `.photo(@MainActor () async throws -> Data)` — with `deliver(mediaId:for:)` unchanged and a new `deliver(photo:for:)` taking the loader (the chooser passes `{ try await item.loadTransferable(type: Data.self) ?? throw }`); `take(for:)` returns `Pick?` once. The chooser delivers and pops at once (D6). The editor's `takeBackgroundPick` sets `.media` as today and passes `.photo` to a new `uploadBackgroundPhoto(loading:)` that sets `isPhotoUploading = true` **before** reading, so Uploading… covers read + upload; a read that throws or returns nil banners "Couldn't read that photo" and leaves the background unchanged. `uploadBackgroundPhoto(_ data:)` stays for the retry. The editor's own system picker (`isPhotoPickerOpen`, `photoPick`, `.photosPicker`, `openPhotoLibrary()`) is removed. Rejected: the chooser waits for the data before popping — no feedback while an iCloud photo downloads, and a progress view on the page would be container-drawn UI. | auto (recommended) 2026-12-12 |
| D11 | Header title wording | Title text is the selected source's name, **Photos** or **Media library** — "Choose image" is no longer shown in this mode. Accessibility label: "Image source, <name>". | (assumed at spec) 2026-12-12 |
| D12 | Backing out of the chooser without a pick | When the chooser pops with no pick and the page has no background image, the panel keeps the Image option selected and shows one **Choose image** button (C-035 FilterChip, button type) that opens the chooser — no wash, no slider. While `isPhotoUploading`, that button reads **Uploading…** and is disabled, as Change image does (D6). Choosing Gradient or Colour leaves Image as today. Applies to the cover panel and to d2m's §54 (part of the D9 request). Rejected: snapping the option back to what the page holds — the leader loses their place and has to find Image again. | auto (recommended) 2026-12-12 |
| D13 | The library rail's leftovers | With the rail gone, the editor removes what only fed it: `libraryThumbnail`, `pickLibraryImage`, `loadImages()` and its `.task`, `loadMoreImages()`, the `libraryImages`/`hasMoreImages` mapping into the screen state and its image seeding. `changeBackground` keeps compiling against whatever `BackgroundCommand` cases d2m leaves: a case the screen no longer sends is a no-op, never a crash. Rejected: keeping the library preload as a warm-up for the chooser — `MediaHomeContainer` loads the library itself, cache-first. | auto (recommended) 2026-12-12 |

## Contract

No cross-app interface changes: iphone is the only app in scope and it calls only existing
endpoints, unchanged.

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| existing media photo upload (via `MediaActions.uploadPhoto`) — unchanged | server | iphone | session | as today | as today | as today |

## Schema & API changes

No schema change (established 2026-12-12).

## iphone

**d2m handover (MakeReadyUI — never hand-edited; `check_project_change` / `request_project_change`):**
- C-040 `PageHeader`: the title-menu variant (D8) — inputs: items (id + label), selected id, an
  on-select callback; the existing back glyph and `onLeading`.
- `activities-editor` §54: the Image option's shape (D5, D9) — Change image chip + wash; the rail,
  thumbnails and Photos chip removed; the screen's sample/fixture updated.

**Containers (MakeReady/UI2):**
- `MediaHomeContainer`: in `.pickActivityBackground` mode only, the title-menu header (D2, D11); a
  `source` state seeded from `imageChooser.source` (D4); the body switches between `MediaHomeScreen`
  and the inline `PhotosPicker` (D3); a Photos pick delivers its loader (D10) and pops at once; the inline picker's selection binding is the chooser's own `@State`.
- `ActivityBackgroundPick`: the `Pick` enum, the photo loader delivery and the `take` enum (D10).
- `ActivitiesEditorContainer`: `CoverToolPanel.imageRail` → D5 (Change image + wash; Image with no
  image calls `pickImage()`); `takeBackgroundPick` handles `.photo` through `uploadBackgroundPhoto(loading:)` (D6, D10); the `.photosPicker`
  modifier, `photoPick`, `isPhotoPickerOpen` and `openPhotoLibrary()` removed; the back-out state's Choose image
  button (D12); the rail's leftovers removed (D13).

**House rules:** the chooser is a pushed page already (`chooseActivityBackground`), so no new Route;
the inline `PhotosPicker` is a view, not a presentation (no `.sheet` / `.fullScreenCover`); errors
through `recordError` (`/ios-error-surface`); new strings and tokens through d2m.

## Testing

**Per app — iphone (XCTest, `MakeReadyCaptureTests`):**
- `ActivityBackgroundPick` delivers and takes a photo loader once; a media pick still round-trips.
- Editor: a `.photo` pick sets `isPhotoUploading` before the loader returns; a loader that throws or
  returns nil leaves the background unchanged and records "Couldn't read that photo".
- Cover panel: Image selected with no image after a back-out shows Choose image (D12), disabled while uploading.
- Editor: a `.photo` pick uploads (`isPhotoUploading` true during, false after) and sets
  `background.image.mediaId`; a failed upload leaves the background unchanged (existing tests,
  re-pointed at the mailbox path).
- Editor: Image with no image set calls `pickImage()` (navigator push recorded); with an image set it
  does not until Change image.
- Chooser source: seeded from `imageChooser.source`, defaults to Photos when unset, stores on change.
- d2m captures for the PageHeader variant and the activities-editor Image option (d2m's lane).

**The cross-app E2E walk** — iPhone Debug on Local signed in as Fixtures (activities-editor `full`
fixture — the "Cover Samples" lesson):
1. Open a lesson's cover → Background → Image with a gradient background → the chooser opens on
   Photos the first time, phone photos inline, header "‹ Photos ▾" at the top left.
2. Tap the title → dropdown lists Photos ✓ · Media library → pick Media library → the library grid
   with its filters.
3. Tap a library photo → back on the cover with it as the background; the panel shows Change image,
   wash swatches, slider.
4. Change image → the chooser opens on Media library (last used). Switch to Photos, tap a photo →
   back on the cover, Change image reads Uploading…, then the photo is the background.
5. A text page and a Bible page: Background → Image behaves as 1–4; no thumbnail strip anywhere.
6. Media tab, and a program cover's image pick: unchanged headers, no dropdown.

**Human verification** — the owner walks 1–6 in the simulator (their call to launch); step 4's
Photos pick on the phone too, for the real camera roll.

## Out of scope

- Taking a new photo with the camera from the chooser.
- The source dropdown on program/group cover picking and the Media tab (D7).
- The web client's editors.
- Server changes of any kind.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | The inline `PhotosPicker` is drawn by iOS; its grid cannot be styled to match the library grid, and its hidden-chrome options are limited. | accepted at brainstorm (D3); judged on the walk |
| F3 | contract (in-app): the spec's D10 handed `Data` through the mailbox and D6 popped at once — but `PhotosPickerItem.loadTransferable` is async and the editor takes the pick only in `onAppear` (ActivitiesEditorContainer.swift:127), so the delivery would land after the take and be lost. | D10 superseded: the chooser delivers a loader; the editor reads and uploads under Uploading… |
| F4 | Backing out of the chooser with no image set left the panel undefined (D5 covered only "while the chooser is up"). | D12 |
| F5 | The library rail's feeders (`loadImages`, `loadMoreImages`, `pickLibraryImage`, `libraryImages` seeding — ActivitiesEditorContainer.swift:147, 189, 566, 1360–1388, 2876–2915) become dead with the rail. | D13 |
| F6 | `build-time risk` — the inline `PhotosPicker` is an out-of-process view; XCUITest may not reach its cells on the agent walk's simulator, so walk step 4's Photos pick may be UNVERIFIABLE by agents. | settled by the walk task: if unreachable, the Photos-pick leg is `owed to a real iPhone` and the loader path stands on its unit tests |
| F7 | Deployment target is iOS 26.0 (project.pbxproj:6303), so `.photosPickerStyle(.inline)`, `.photosPickerDisabledCapabilities` and `.photosPickerAccessoryVisibility` (iOS 17) need no availability guard. | no action |
| F8 | §Apps ⬜ rows re-derived: server — `MediaActions.uploadPhoto` and the library list are called unchanged; client — the web editors (`block-style-editor.vue`, leader-app activity panes) set images their own way and share no code or wire with this chooser. Both ⬜ stand. The activity-behaviour rules (iphone CLAUDE.md) are untouched: the Background panel is Edit-mode tooling and the chooser is a pushed page. No UI 2.0 screen is newly wired, so no fixture is owed. | no action |
| F2 | cover-editor-polish (state: built, unwalked) carries the Photos chip and rail from its 2026-12-12 walk fix (460c093c); this feature supersedes that UI. | its walk should be read against this feature once it lands, or walked first and this replaces the rail after |

## Plan

The plan, task by task: `docs/features/image-source-picker/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · d2m handover — PageHeader title-menu, activities-editor §54 Image option
- Phase 2 · Task 2 · The mailbox carries a photo loader; the editor uploads it under Uploading…
- Phase 2 · Task 3 · The "Choose image" page becomes the chooser — source dropdown and inline Photos
- Phase 3 · Task 4 · The cover panel's Image option — Choose image / Change image + wash; the editor's system picker removed
- Phase 3 · Task 5 · Text and Bible pages wired to d2m's new Image option; the rail's feeders removed
