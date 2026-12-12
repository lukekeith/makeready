# image-source-picker — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** Background → Image on cover, text and Bible pages opens a full-screen chooser whose header title is a Photos / Media library dropdown, remembering the last source; the thumbnail rail is gone.

**Architecture:** d2m first adds a title-menu variant to C-040 `PageHeader` and reshapes `activities-editor` §54's Image option. The pick mailbox `ActivityBackgroundPick` then carries either a media id or a photo loader; `MediaHomeContainer` in `.pickActivityBackground` mode becomes the chooser (header dropdown, inline `PhotosPicker` or the library grid). Finally the editor's cover panel and text/Bible wiring switch to Choose image / Change image + wash and lose the rail and its feeders.

**Tech Stack:** iphone — SwiftUI (iOS 26 target), PhotosUI inline `PhotosPicker`, `@Observable` container models, XCTest (`MakeReadyCaptureTests`), d2m-built `MakeReadyUI`.

**Spec:** docs/features/image-source-picker/SPEC.md

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(image-source-picker): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | iphone | 1 | d2m has landed the PageHeader title-menu variant and the activities-editor §54 Image option (Choose image / Change image + wash, no rail) |
| 2 | iphone | 2–3 | the mailbox carries a photo loader and the editor uploads it under Uploading…; the "Choose image" page is the chooser with the source dropdown and inline Photos |
| 3 | iphone | 4–5 | the cover panel and the text/Bible pages open the chooser from Image; the rail, the editor's system picker and the rail's feeders are gone |

---

### Task 1: d2m handover — PageHeader title-menu, activities-editor §54 Image option
App: iphone
Phase: 1
Recipe: d2m-channel (`check_project_change` → `request_project_change` → `wait_project_change`); main context only — implementers have no MCP
Decisions: D5, D8, D9, D11, D12

**Files:**
- Create: `docs/features/image-source-picker/d2m-request.md` — the request reference (D5, D8, D9, D11, D12 rulings, the label strings below), committed before the request
- Modify (by d2m only): `iphone/MakeReadyUI/PageHeader.swift`, `iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift`, their fixtures/samples

**Interfaces:**
- Produces (names asked of d2m; Tasks 3 and 5 use what d2m lands, adjusting only names):
  - `PageHeader` title-menu variant — inputs: `menuItems` (each an id and a label), `selectedMenuID`, `onMenuSelect` (reports the picked id), plus the existing `onLeading`; back glyph leading, title left-aligned with `chevron.down`, dropdown under the title with a check on the current item (D8); an accessibility label input for the title (D11)
  - `ActivitiesEditorScreen` §54 Image option: no image → choosing Image reports `onBackground(.moreImages)` once and shows a **Choose image** chip; image set → **Change image** chip (reports `.moreImages`) then the wash swatches and slider; both chips read **Uploading…** and are disabled while `State.photoUploading` (D5, D9, D12)
  - removed from the screen: `State.libraryImages`, `State.hasMoreImages`, the thumbnails and the Photos chip; whichever of `BackgroundCommand.image`, `.photoLibrary`, `.loadMoreImages` d2m keeps are no longer sent (D9, D13)

**Behaviour:**
- the request is one `request_project_change` covering both subjects (C-040 page-header, activities-editor), references the committed `d2m-request.md` and `SPEC.md` (D8, D9)
- strings: "Photos", "Media library", "Choose image", "Change image", "Uploading…", "Image source, <name>" (D5, D11, D12)
- the variant is general — not named or styled for media (D8)

- [ ] **Step 1: Write `d2m-request.md` and commit it** — `docs(image-source-picker): d2m request`
- [ ] **Step 2: `check_project_change` per subject, then one `request_project_change`** (references: the request doc and SPEC.md on this branch)
- [ ] **Step 3: `wait_project_change`** — answer questions from the SPEC's rulings; approve held items; retry failures; call again on `timedOut`
- [ ] **Step 4: Owner approval of the rendered screens** (owner rule: d2m screens are approved before wiring) — in an unattended run, follow AGENT-MODE and carry it as owed in the hand-off
- [ ] **Step 5: Confirm d2m's landed commits build their previews (d2m's capture)** — no separate commit here

### Task 2: The mailbox carries a photo loader; the editor uploads it under Uploading…
App: iphone
Phase: 2
Recipe: ios-error-surface
Decisions: D6, D10

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Shared/ActivityBackgroundPick.swift:1-23` — the `Pick` enum store
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:1416-1467` — `takeBackgroundPick`, new `uploadBackgroundPhoto(loading:)`
- Test: `iphone/MakeReadyCaptureTests/MediaHomeContainerTests.swift:179-187` (mailbox test re-pointed), `iphone/MakeReadyCaptureTests/ActivitiesEditorContainerTests.swift:717-745, 1951-1960`

**Interfaces:**
- Produces: `ActivityBackgroundPick.Pick` — `.media(String)` · `.photo(@MainActor () async throws -> Data)`; `deliver(mediaId:for:)` (unchanged signature, stores `.media`); `deliver(photo:for:)` taking the loader; `take(for:)` returns `Pick?` once (D10)
- Produces: `ActivitiesEditorContainer.Model.uploadBackgroundPhoto(loading:)` — async, takes the loader; `uploadBackgroundPhoto(_ data: Data)` stays for the retry (D10)

**Behaviour:**
- `takeBackgroundPick`: `.media(id)` sets `background.image.mediaId` as today; `.photo(loader)` starts a `Task` running `uploadBackgroundPhoto(loading:)` (D10)
- `uploadBackgroundPhoto(loading:)` sets `isPhotoUploading = true` **before** calling the loader, so Uploading… covers read + upload; it stays true through the upload and is false after (D6, D10)
- a loader that throws (not a cancellation), or data `CoverImageRendering.uprightDownsampled` cannot read → `recordError(…, surface: true, friendlyMessage: "Couldn't read that photo")`, background unchanged, `isPhotoUploading` false (D6, D10)
- a failed upload keeps today's surfaced "Couldn't upload the photo" with Retry calling `uploadBackgroundPhoto(data)` (D6)
- the editor's system picker (`isPhotoPickerOpen`, `openPhotoLibrary()`, `photoPick`, `.photosPicker`) is left for Task 4 — this task only adds

**Tests:**
- `testTheBackgroundPickIsHandedToItsCallerOnce` — media still round-trips once (D10)

```swift
func testTheBackgroundPickIsHandedToItsCallerOnce() {
    let pick = ActivityBackgroundPick()
    XCTAssertNil(pick.take(for: "a"))
    pick.deliver(mediaId: "m1", for: "a")
    XCTAssertNil(pick.take(for: "b"))
    guard case .media("m1")? = pick.take(for: "a") else { return XCTFail("media pick lost") }
    XCTAssertNil(pick.take(for: "a"))
}
```

- `testAPhotoLoaderIsHandedToItsCallerOnce` (D10)

```swift
func testAPhotoLoaderIsHandedToItsCallerOnce() async throws {
    let pick = ActivityBackgroundPick()
    pick.deliver(photo: { Data([1, 2, 3]) }, for: "a")
    guard case .photo(let load)? = pick.take(for: "a") else { return XCTFail("photo pick lost") }
    let data = try await load()
    XCTAssertEqual(data, Data([1, 2, 3]))
    XCTAssertNil(pick.take(for: "a"))
}
```

- `testAPhotoPickReadsAndUploadsUnderUploading` — Uploading… is on before the loader returns; the upload sets the background (D6, D10)

```swift
func testAPhotoPickReadsAndUploadsUnderUploading() async {
    let (model, _) = coverModel()
    model.enterCoverEdit()
    let png = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).pngData { $0.fill(CGRect(x: 0, y: 0, width: 4, height: 4)) }
    var uploadingWhileReading = false, uploadingDuringUpload = false
    model.uploadPhoto = { _, _ in
        uploadingDuringUpload = model.isPhotoUploading
        return try JSONDecoder().decode(MediaActions.UploadedPhoto.self,
                                        from: Data(#"{"id":"m-up","url":"https://r2/up.jpg","thumbnailUrl":null}"#.utf8))
    }
    await model.uploadBackgroundPhoto(loading: { uploadingWhileReading = model.isPhotoUploading; return png })
    XCTAssertTrue(uploadingWhileReading)
    XCTAssertTrue(uploadingDuringUpload)
    XCTAssertFalse(model.isPhotoUploading)
    XCTAssertEqual(model.document.background.image?.mediaId, "m-up")
}
```

- `testAPhotoThatCannotBeReadLeavesTheBackground` — throw and unreadable data both banner the read message (D6, D10)

```swift
func testAPhotoThatCannotBeReadLeavesTheBackground() async {
    let (model, _) = coverModel()
    model.enterCoverEdit()
    let before = model.document.background
    AppState.shared.activeSurfacedError = nil
    await model.uploadBackgroundPhoto(loading: { throw URLError(.cannotDecodeContentData) })
    XCTAssertEqual(AppState.shared.activeSurfacedError?.message, "Couldn't read that photo")
    AppState.shared.activeSurfacedError = nil
    await model.uploadBackgroundPhoto(loading: { Data("not an image".utf8) })
    XCTAssertEqual(AppState.shared.activeSurfacedError?.message, "Couldn't read that photo")
    XCTAssertEqual(model.document.background, before)
    XCTAssertFalse(model.isPhotoUploading)
}
```

- `testAFailedPhotoUploadLeavesTheBackgroundAsItWas` — kept, its call re-pointed to `uploadBackgroundPhoto(loading: { png })` (D6)
- `testThePickersLeaveThePageMode` — kept unchanged (`deliver(mediaId:)` still compiles)

- [ ] **Step 1: Write the tests** (re-point the existing two; drop `openPhotoLibrary`/`isPhotoPickerOpen` from `testAPhotoFromThePhoneBecomesTheBackgroundAfterItUploads` by folding it into `testAPhotoPickReadsAndUploadsUnderUploading`)
- [ ] **Step 2: Run them (`iphone-xctest`), watch them fail** — `deliver(photo:for:)` / `uploadBackgroundPhoto(loading:)` not found
- [ ] **Step 3: Implement `Pick`, `deliver(photo:for:)`, `take(for:)`, `uploadBackgroundPhoto(loading:)` and the `.photo` branch of `takeBackgroundPick` to the Behaviour**
- [ ] **Step 4: Run them, watch them pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(image-source-picker): the background pick carries a photo loader, read and uploaded under Uploading…`

### Task 3: The "Choose image" page becomes the chooser — source dropdown and inline Photos
App: iphone
Phase: 2
Recipe: push-page
Decisions: D2, D3, D4, D7, D10, D11

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Media/ImageChooserSource.swift` — the source enum and its `UserDefaults` persistence
- Modify: `iphone/MakeReady/UI2/Containers/Media/MediaHomeContainer.swift:115-125` — the title-menu header for `.pickActivityBackground`; `:126-190` — the body switches on the source; a Photos pick delivers its loader and pops (beside `pickBackground` at `:503-512`)
- Modify: `iphone/MakeReady.xcodeproj/project.pbxproj` — the new file in the app target (and in MakeReadyCapture, as `MediaHomeContainer.swift` is)
- Test: `iphone/MakeReadyCaptureTests/MediaHomeContainerTests.swift`

**Interfaces:**
- Consumes: the `PageHeader` title-menu variant (Task 1); `ActivityBackgroundPick.deliver(photo:for:)` (Task 2)
- Produces: `ImageChooserSource` — `String` raw-value enum, cases `photos` ("photos") and `library` ("library"), `CaseIterable` in that order; `static let defaultsKey = "imageChooser.source"`; `static func stored(in defaults: UserDefaults) -> ImageChooserSource` (Photos when unset or unknown); `func store(in defaults: UserDefaults)`; `var title: String` ("Photos" · "Media library"); `var accessibilityLabel: String` ("Image source, Photos" · "Image source, Media library")
- Produces: `MediaHomeContainer.showsSourceMenu(_ mode: Mode) -> Bool`

**Behaviour:**
- `showsSourceMenu` is true only for `.pickActivityBackground`; `.browse`, `.pushed`, `.pick(owner)` keep their headers exactly ("Choose image" for `.pick`) (D7)
- in `.pickActivityBackground` the header is the title-menu `PageHeader`: items `ImageChooserSource.allCases` in order (Photos, Media library), selected = the current source, title = its `title`, a11y = its `accessibilityLabel`; back pops (D2, D8, D11)
- the source is `@State`, seeded from `ImageChooserSource.stored(in: .standard)`; a menu pick sets it and stores it at once (D4)
- `.library` body: today's `MediaHomeScreen` untouched (D3)
- `.photos` body: `PhotosPicker(selection:matching: .images)` with `.photosPickerStyle(.inline)`, selection limit 1, `.photosPickerDisabledCapabilities(.selectionActions)`, `.photosPickerAccessoryVisibility(.hidden, edges: .all)`; no availability guard (F7, target iOS 26); its selection binding is the container's own `@State PhotosPickerItem?` (D3)
- a selected item → `ActivityBackgroundPick.shared.deliver(photo: { guard let data = try await item.loadTransferable(type: Data.self) else { throw <a local unreadable error> }; return data }, for: activityId)` then `navigator.pop()` at once — never awaits the read (D10, F3)
- no `.sheet` / `.fullScreenCover` — the picker is a view in the page body (house rule)
- ⚠ build-time risk (F6): the inline `PhotosPicker` is out-of-process; XCUITest may not reach its cells on the agent walk's simulator. If unreachable, walk step 4's Photos-pick leg is `owed to a real iPhone` and the loader path stands on Task 2's unit tests

**Tests:**
- `testOnlyTheActivityBackgroundPickShowsTheSourceMenu` (D7)

```swift
func testOnlyTheActivityBackgroundPickShowsTheSourceMenu() {
    XCTAssertTrue(MediaHomeContainer.showsSourceMenu(.pickActivityBackground(activityId: "a")))
    XCTAssertFalse(MediaHomeContainer.showsSourceMenu(.browse))
    XCTAssertFalse(MediaHomeContainer.showsSourceMenu(.pushed))
    XCTAssertFalse(MediaHomeContainer.showsSourceMenu(.pick(.program("p"))))
}
```

- `testTheChooserSourceDefaultsToPhotosAndRemembersAChange` (D4)

```swift
func testTheChooserSourceDefaultsToPhotosAndRemembersAChange() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "image-chooser-test"))
    defaults.removePersistentDomain(forName: "image-chooser-test")
    XCTAssertEqual(ImageChooserSource.stored(in: defaults), .photos)
    ImageChooserSource.library.store(in: defaults)
    XCTAssertEqual(defaults.string(forKey: "imageChooser.source"), "library")
    XCTAssertEqual(ImageChooserSource.stored(in: defaults), .library)
    defaults.set("nonsense", forKey: "imageChooser.source")
    XCTAssertEqual(ImageChooserSource.stored(in: defaults), .photos)
}
```

- `testTheSourceMenuListsPhotosThenMediaLibrary` (D2, D11)

```swift
func testTheSourceMenuListsPhotosThenMediaLibrary() {
    XCTAssertEqual(ImageChooserSource.allCases.map(\.title), ["Photos", "Media library"])
    XCTAssertEqual(ImageChooserSource.library.accessibilityLabel, "Image source, Media library")
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run them (`iphone-xctest`), watch them fail**
- [ ] **Step 3: Add `ImageChooserSource` (and to the project), `showsSourceMenu`, the header, the body switch and the Photos delivery to the Behaviour**
- [ ] **Step 4: Run them, watch them pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(image-source-picker): the Choose image page switches between Photos and Media library`

### Task 4: The cover panel's Image option — Choose image / Change image + wash; the editor's system picker removed
App: iphone
Phase: 3
Recipe: test-driven-development
Decisions: D1, D5, D6, D10, D12

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:2798-2810` — `backgroundTool`: choosing Image with no image calls `model.selectImageOption()`; `:2874-2915` — `imageRail` replaced by `imagePanel`, `libraryThumbnail` deleted
- Modify: same file `:47, :90-105, :1418-1429` — `photoPick`, `.photosPicker` + `.onChange(of: photoPick)`, `isPhotoPickerOpen`, `openPhotoLibrary()` removed (D10)
- Test: `iphone/MakeReadyCaptureTests/ActivitiesEditorContainerTests.swift`

**Interfaces:**
- Consumes: `isPhotoUploading`, `pickImage()` (existing)
- Produces: `ActivitiesEditorContainer.Model.selectImageOption()` — pushes the chooser when the page has no background image, else does nothing; `ActivitiesEditorContainer.imageButton(hasImage: Bool, uploading: Bool) -> (label: String, enabled: Bool)`

**Behaviour:**
- tapping Image with no background image opens the chooser (`pickImage()`); with an image set it opens nothing (D5)
- no image (after a back-out) → one C-035 `FilterChip(type: .button)` labelled "Choose image", no wash, no slider; image set → "Change image" chip, then the wash swatches and opacity slider as today; either chip opens the chooser (D5, D12)
- while `isPhotoUploading` the chip reads "Uploading…" and is disabled (D6, D12)
- `pickedOption` stays "image" after a back-out so the panel keeps Image selected; Gradient/Colour behave as today (D12)
- nothing on the cover panel opens the system photo picker any more (D10)

**Tests:**
- `testImageWithNoImageOpensTheChooserAndWithOneDoesNot` (D5)

```swift
func testImageWithNoImageOpensTheChooserAndWithOneDoesNot() {
    let model = starterModel(ScriptedActivityActions())
    let nav = RecordingEditorNavigator()
    model.navigator = nav
    model.selectImageOption()
    XCTAssertEqual(nav.pushed, [.chooseActivityBackground(activityId: "a1")])
    let mailbox = ActivityBackgroundPick()
    mailbox.deliver(mediaId: "m1", for: model.activityId)
    model.takeBackgroundPick(mailbox)
    model.selectImageOption()
    XCTAssertEqual(nav.pushed.count, 1)
}
```

- `testTheImageButtonReadsChooseChangeOrUploading` (D5, D6, D12)

```swift
func testTheImageButtonReadsChooseChangeOrUploading() {
    XCTAssertEqual(ActivitiesEditorContainer.imageButton(hasImage: false, uploading: false).label, "Choose image")
    XCTAssertEqual(ActivitiesEditorContainer.imageButton(hasImage: true, uploading: false).label, "Change image")
    let busy = ActivitiesEditorContainer.imageButton(hasImage: false, uploading: true)
    XCTAssertEqual(busy.label, "Uploading…"); XCTAssertFalse(busy.enabled)
    XCTAssertFalse(ActivitiesEditorContainer.imageButton(hasImage: true, uploading: true).enabled)
    XCTAssertTrue(ActivitiesEditorContainer.imageButton(hasImage: true, uploading: false).enabled)
}
```

- [ ] **Step 1: Write the listed tests** (the image is set through the mailbox, not `.image(_)`, which Task 5 turns into a no-op)
- [ ] **Step 2: Run them (`iphone-xctest`), watch them fail**
- [ ] **Step 3: Implement `selectImageOption`, `imageButton`, `imagePanel`; delete `libraryThumbnail` and the system-picker pieces**
- [ ] **Step 4: Run them, watch them pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(image-source-picker): the cover's Image option opens the chooser; Change image and the wash replace the rail`

### Task 5: Text and Bible pages wired to d2m's new Image option; the rail's feeders removed
App: iphone
Phase: 3
Recipe: test-driven-development
Decisions: D1, D9, D13

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:147` (the `loadImages` `.task`), `:180-197` (library image seeding), `:565-566, :732` (`withBackgroundRail` calls), `:1330-1388` (`changeBackground` cases, `pickLibraryImage`, `loadImages`, `loadMoreImages`)
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift:373` — `withBackgroundRail` loses its `library` and `hasMoreImages` parameters (or is removed if nothing remains for it to set)
- Test: `iphone/MakeReadyCaptureTests/ActivitiesEditorContainerTests.swift:383-391`, `iphone/MakeReadyCaptureTests/ActivitiesEditorMapperTests.swift:240-255`

**Interfaces:**
- Consumes: the landed §54 Image option and `BackgroundCommand` cases (Task 1); `isPhotoUploading` → `State.photoUploading` (existing, `:580`)

**Behaviour:**
- `.moreImages` → `pickImage()`, one push; `onPickImage` stays unwired so the chooser is never pushed twice (D9)
- any `BackgroundCommand` case d2m left but no longer sends (`.image`, `.photoLibrary`, `.loadMoreImages`) is a no-op in `changeBackground`, never a crash (D13)
- removed: `pickLibraryImage`, `loadImages()` and its `.task`, `loadMoreImages()`, the `libraryImages`/`hasMoreImages` mapping, the library thumbnail seeding (D13)
- `photoUploading` keeps mapping from `isPhotoUploading` so §54's chips read Uploading… (D9)

**Tests:**
- `testMoreImagesPushesTheChooserOnceAndTheOldCommandsAreNoOps` — replaces `testMoreImagesPushesThePickPageAndAThumbnailSetsTheImage` (D9, D13); drop each no-op line for a case d2m removed

```swift
func testMoreImagesPushesTheChooserOnceAndTheOldCommandsAreNoOps() {
    let model = starterModel(ScriptedActivityActions())
    let nav = RecordingEditorNavigator()
    model.navigator = nav
    model.changeBackground(.moreImages)
    XCTAssertEqual(nav.pushed, [.chooseActivityBackground(activityId: "a1")])
    let before = model.document
    model.changeBackground(.image("m9"), app: AppState())
    model.changeBackground(.photoLibrary)
    model.changeBackground(.loadMoreImages)
    XCTAssertEqual(model.document, before)
    XCTAssertEqual(nav.pushed.count, 1)
}
```

- the `ActivitiesEditorMapperTests` `withBackgroundRail` cases (`:245`, `:252`) re-pointed to the new signature, keeping their non-library assertions (D13)

- [ ] **Step 1: Write / re-point the tests**
- [ ] **Step 2: Run them (`iphone-xctest`), watch them fail** — `.image` still sets the image
- [ ] **Step 3: Make the old cases no-ops and delete the feeders to the Behaviour**; `grep -n "pickLibraryImage\|loadMoreImages\|libraryImages\|hasMoreImages\|openPhotoLibrary\|isPhotoPickerOpen" iphone/MakeReady` → zero hits
- [ ] **Step 4: Run them, watch them pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `refactor(image-source-picker): text and Bible pages open the chooser; the library rail's feeders removed`
