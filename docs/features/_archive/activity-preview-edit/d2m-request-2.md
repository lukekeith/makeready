# activities-editor: retire the freeform Bible page

Second request for `docs/features/activity-preview-edit/SPEC.md` (D5, D8, D28, D32), following `d2m-request.md`. The app no longer sends any of the inputs below: every Bible page is now a stack of blocks (`pageMode` `"preview"` / `"edit"`).

**Base: branch `builder/activity-preview-edit`, checked out at `/Users/lukekeith/www/makeready.fleet/activity-preview-edit`.** The app on `main` still passes the old inputs, so the removal compiles only on that branch. Please edit the files there. If you can only edit your own checkout, its copies of the four files (`ActivitiesEditorScreen.swift`, `ActivitiesPlayerScreen.swift`, `ViewRegistry.swift`, `CaptureFixture.swift`) already equal the branch's; edit those, and do not change anything under `iphone/MakeReady/` to make the app compile — the branch does that, and its whole test suite is run there afterwards.

## Remove from `ActivitiesEditorScreen`
- `State`: `isBible`, `bibleFace`, `bibleWeight`, `bibleSize`, `bibleLineHeight`, `bibleInset`, `bibleVerseNumbers`, `bibleColor`, `bibleAlignment`, `bibleVerticalAlignment`, `objectPageLaidOut`, `objectLocks`
- `BibleStyleChange`, `onBibleStyleChange`, `LockedObjectMenuRow`, `lockedObjectMenuRows`
- Everything only they reach: the eight-tool idle Bible row and its panels, the locked-object menu, the page-laid-out freeform object, the Bible-only canvas branches with `pageMode == ""`, and the previews, capture fixtures and `ViewRegistry` decoding that show them.

No property of `State` may start with `bible` afterwards.

## Add
- `State.blockPage: Bool = false` — the page is a stack of blocks. It replaces `isBible` in `pageMode` `"preview"`/`"edit"`, where it tells an EMPTY Bible page (no blocks yet) from a text page. Today's `isBlockPage` becomes `isPaged && state.blockPage`. The Bible Preview/Edit captures send `blockPage` instead of `isBible`.

## Must not change
- Preview, Edit, the page control bar, the block edit bar and its panels, and the block stack draw and report exactly as now.
- Text pages, and every page with `pageMode` `""` (type grid, read-only, recorder, poll, write, YouTube).
- `ActivitiesPlayerScreen` keeps `objectPageLaidOut` and `pageContentBottoms`: block pages draw through them in the player.
- C-091 and C-092 keep their inputs.

## Also on the branch since the first request (record as built)
Commits `f3a79410` (editor) and `a4dddea8` (player); d2m turned both fast reports (`cmxh558s3000gv07o8ebtnuvo`, `cmxh559tg000iv07ogfyd7iih`) into cards only because the same commits hold app code or tests.
- Editor: `State.Block.verseNumbers` defaults to `inline`. In Preview and Edit a text page also scrolls while a text is open or being highlighted, except from a touch on the open text or its width handles; scrolling never dismisses the keyboard. Inline action rows start under the last block's frame, a closing spacer included.
- Player: `State.pageContentBottoms: [CGFloat?] = []` (wu per page; inline action rows start at the lower of the drawn bottom and this value).
