# member-preview — parked
parked: 2026-12-16 51e71542 · by build phase 6 (Task 17 start)
kind: human-step
blocked: "the web preview app can't start: its design tokens file (packages/web/src/styles/tokens.css) isn't on the target branch, and d2m doesn't produce it yet (D13, D14, F12) — next: have d2m write and commit tokens.css on feature/member-experience, then /builder:agent"

## What is stuck
Phase 6 builds the new web app (`packages/web`). Its chrome styles read only CSS custom properties from
`packages/web/src/styles/tokens.css`, a file the owner decided d2m generates from its token register, in the
same step that writes `Tokens.swift` (D13). D14 says it is built in the d2m project, by the owner or a d2m
session, **before** this phase, with "No interim tokens file" and "doing it inside this build" rejected.
Task 17's block says: "absent → stop and park as a `human-step` naming F12". The file is absent on every
branch, and d2m has no code that writes it.

Everything before it is done. Phases 1–5 (server, viewer-core, iPhone) are built, reviewed and closed green.
The contract froze on 2026-12-16. Phases 6–7 (Tasks 17–23, all web) remain, and all of them sit on tokens.css.

## What was tried
- This run: the previous park's cause (d2m's worker not running, Task 15) had cleared. d2m was restarted at
  11:30, finished change cmxqax3jo0005v0v2ac09ktrj after the owner answered OQ-C-175-2, and Task 15 completed.
- d2m wrote that change into the **main checkout** (`~/www/makeready`, branch feature/member-experience),
  uncommitted, not onto builder/member-preview. It was carried here as 051ede1e. The pbxproj was merged by
  union, and d2m's build-number bump was left out. The main checkout was restored to clean, with a backup
  patch in the workspace.
- Review fixes went through d2m's fast lane and were reported: cmxqfwvgv0001v0w38ksxdnes (CoverDesign.resolve
  keeps a known design whose only unknown value is its line art) and cmxqgx8770005v0w3onsw6jcd
  (ActivitiesPlayerScreen passes the catalogue to its canvases).
- One regression was fixed. A server fixtures test read BibleThemeCatalog.swift by its old path, and it now
  reads the moved file (1ba412b6).
- Task 16 completed, and phase 5 closed with verify phase GREEN mxqi160u-0fe019 at 51e7154.
- tokens.css was checked on feature/member-experience, main, origin/main, origin/feature/member-experience,
  this branch and the main checkout's working tree. It is missing in every one.
- d2m's source (`~/www/d2m`) was searched for a tokens.css writer. The only tokens.css files are d2m's own UI
  styles (`apps/web/src/styles/_tokens.css`), and nothing writes a project's web tokens file.
  `apps/server/src/services/colorToken.ts` is where it writes `Tokens.swift`.

## Evidence
- `git show feature/member-experience:packages/web/src/styles/tokens.css` → "fatal: path … does not exist".
- SPEC D14: "In the d2m project, by the owner or a d2m session, before the web viewer-page phase starts …
  No interim tokens file. Rejected: … doing it inside this build (two repos, one walk)".
- SPEC F12: "build-time risk — the web viewer-page phase starts only when `packages/web/src/styles/tokens.css`
  is committed on the target branch (D14); absent → the build parks as a human step there".

## Where to dig
- `~/www/d2m/apps/server/src/services/colorToken.ts`: the step that writes `Tokens.swift`. D13 has it
  write `packages/web/src/styles/tokens.css` too, with the property names in the "Web mapping" column of
  `docs/ui2/design-system/tokens.md`.
- Once the file is committed on feature/member-experience, the next run merges the target into this branch
  and starts Task 17.
- Not yet ruled out: whether d2m writes the file into the main checkout uncommitted, as it did for the
  Task 15 change. If it does, someone must commit it on feature/member-experience.

## Recommended next step
Add tokens.css output to d2m (D13), run it for makeready, and commit
`packages/web/src/styles/tokens.css` on feature/member-experience. Then run `/builder:agent --path
docs/features/member-preview`, which resumes at Task 17.

Alternatives:
- An interim hand-written tokens file was rejected by D14, because it opens a drift window.
- Building the web phases without tokens would fail D41's chrome-token check and leave the chrome unstyled.

## History
- 2026-12-16 parked — the web phase's verifier gates (F10) are absent from the config
- 2026-12-16 parked — the new web app has no test suites or checks in the builder config yet (F10, D25)
- 2026-12-16 unparked by the fleet — automatic retry 1 of 2
- 2026-12-16 parked — cause unchanged; reclassified `human-step`
- 2026-12-16 unparked by a person — owner added the F10 gates (5803cf9)
- 2026-12-16 parked — phases 3–4 closed green; d2m's handover for Task 15 stalled with no worker running, and tokens.css (F12) is still missing
- 2026-12-16 unparked by a person — named to /builder:agent or /builder:fleet
- 2026-12-16 parked — d2m restarted and Task 15–16 landed; phase 5 closed green; phase 6 waits on tokens.css, which d2m doesn't produce yet (F12)
- 2026-12-16 unparked by a person — named to /builder:agent or /builder:fleet
