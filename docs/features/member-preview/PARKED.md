# member-preview — parked
parked: 2026-12-16 9998d03f · by build phase 5 (Task 15)
kind: human-step
blocked: "d2m accepted the request to make its six catalogue views read the served catalogue but has not built anything in 80 min: its worker isn't running (Task 15, F11) — next: restart d2m so change cmxqax3jo0005v0v2ac09ktrj runs, then /builder:agent"

## What is stuck
Task 15 needs d2m to change six d2m-built iPhone views (TextTheme C-175, CoverPage C-173,
ActivityCanvas C-091, CoverEditorScreen, ActivitiesEditorScreen, FlowThemeStyle) so they read the
served design catalogue instead of id-keyed switches (D11). Builder agents may not edit those files.
d2m took the request, asked one question (answered), then reported "Building (1/8 steps done)" and
stopped. Its `updatedAt` has not moved since the request was filed at 15:44Z. No d2m build process
(claude, xcodebuild, simctl) exists on the machine, and the d2m server's CPU time is flat.
Task 16 builds on Task 15's view inputs, so phase 5 can't go on without it.

Phases 6–7 (the web app) can't run in its place either: phase 6 needs d2m's
`packages/web/src/styles/tokens.css` on the target (C9, D13/D14, F12), and it is still missing.
So everything left in the build waits on d2m.

The previous park's cause (the web verifier gates, F10) is cleared. The owner's 5803cf9 added
guarded web-* and viewer-core-types checks. Phase 3's verdict shows `check::web-vitest` running
viewer-core's tests.

## What was tried
- Phases 3 (web/viewer-core, Tasks 7–9) and 4 (iPhone, Tasks 10–13) built, reviewed and closed on
  green phase-tier verdicts (mxq8kfoj-3b9932 at c035722, mxqaha78-1d12d5 at ef90de9). Task 14 is complete (fbb30d2f).
- Task 10's bounce needed a d2m-view input (ActivitiesPlayerScreen `State.overshoot`). d2m cleared
  it as a fast-lane change cmxq9dpvf0001v0v27lugbozv. It was committed in 184e58ae and reported to d2m.
- Task 15: the reference doc was committed (9998d03f, `docs/features/member-preview/d2m-catalogue-request.md`).
  The request was filed as cmxqax3jo0005v0v2ac09ktrj (subject C-175, lane handover, branch
  builder/member-preview).
- d2m asked OQ-C-175-1: MakeReadyUI is a separate framework and can't import the app's
  `DesignCatalogue`. Answered: option 1. d2m defines a public `DesignCatalogue` in MakeReadyUI shaped
  exactly like `packages/iphone/MakeReady/State/Models/DesignCatalogue.swift`, and the app's own copy is
  deleted by the next app task (Task 16). d2m's question also claimed the contract was open and the
  app type missing. Both were stale: C5 froze on 2026-12-16 and the type is on this branch.
- Waited about 80 minutes across six `wait_project_change` calls. The change stayed at 1/8 every time.
- `retry_project_change` → CONFLICT `not_retryable` ("no stopped, failed or refused step").
- `list_project_changes open:true` shows several older changes stuck at `escalated` ("d2m's chat is
  turning the reported diff into a change card") since 2026-12-14/15, so d2m's background
  processing looks stopped across the project, not only for this change.
- Not tried: restarting d2m. It is outside this repo, and its processes weren't started by this run.

## Evidence
- `ps`: d2m processes are the API (`tsx watch apps/server/src/server.ts`, pid 65197/65239, up since
  Friday, CPU 75:24 unchanged over 20 s) and two MCP servers. There is no build worker.
- `get_project_change cmxqax3jo0005v0v2ac09ktrj`: `"status":"applying"`, `"next":"Building (1/8 steps
  done) — now: C-175: TextTheme: Decodable; textCase, lineHeight, default lineArt held per tie…"`,
  `"updatedAt":"2026-12-16T15:44:48.369Z"`.
- `git show feature/member-experience:packages/web/src/styles/tokens.css` → does not exist (F12).

## Where to dig
- The d2m server (`~/www/d2m`, `apps/server/src/services/update-turn.ts`, `projectChanges.ts`) is
  where the change should be picked up and built. Check why the turn `cmxqax3oq0014v0v2eopsv744` isn't
  running.
- Task 15's remaining steps after d2m lands: pull d2m's commits onto builder/member-preview. Add the
  two tests parked at `.builder/member-preview/task-15-tests.swift`
  (`testTextThemeDecodesWithBehaviourAsData`, `testCoverPageUnknownDesignDrawsMiddle`) to
  `MakeReadyCaptureTests/DesignCatalogueD2MTests.swift`. Run the iPhone suite through the verifier.
  Commit `test(member-preview): d2m views read the served catalogue`. Task 16 then deletes the app's
  `DesignCatalogue.swift` in favour of MakeReadyUI's.
- Not yet ruled out: d2m committed to a different checkout or branch. No new commit appears on
  builder/member-preview or in `~/www/makeready`.

## Recommended next step
Restart d2m's server and worker so change cmxqax3jo0005v0v2ac09ktrj (and the stuck escalated ones)
run. Then `/builder:agent --path docs/features/member-preview`, which resumes at Task 15 by waiting on
that change. Commit d2m's `packages/web/src/styles/tokens.css` on feature/member-experience too, or
the build parks again at phase 6 (F12).

Alternatives:
- Skipping Task 15 leaves the d2m-drawn editor and viewer on the built-in catalogue, which breaks D11.
- Jumping to the web phases fails for want of tokens.css.

## History
- 2026-12-16 parked — the web phase's verifier gates (F10) are absent from the config
- 2026-12-16 parked — the new web app has no test suites or checks in the builder config yet (F10, D25)
- 2026-12-16 unparked by the fleet — automatic retry 1 of 2
- 2026-12-16 parked — cause unchanged; reclassified `human-step`
- 2026-12-16 unparked by a person — owner added the F10 gates (5803cf9)
- 2026-12-16 parked — phases 3–4 closed green; d2m's handover for Task 15 stalled with no worker running, and tokens.css (F12) is still missing
- 2026-12-16 unparked by a person — named to /builder:agent or /builder:fleet
