# member-preview — parked
parked: 2026-12-16 c193eafb · by the fleet (the run that parked it wrote no record)
kind: stuck
blocked: "the new web app has no test suites or checks in the builder config yet, so its phases cannot be gated (F10, D25) — next: apply the diff in PARKED.md to .claude/builder.md on feature/member-experience, then /builder:agent"

## What is stuck
the new web app has no test suites or checks in the builder config yet, so its phases cannot be gated (F10, D25)

## What was tried
- 3 fleet run(s) in all — `git log --oneline -- docs/features/member-preview` lists what each changed

## Evidence
- the run that parked it: /Users/lukekeith/www/makeready/.builder/fleet/logs/member-preview-03.log — its last lines:

```
**What's built** (6 tasks, all reviewed, on `builder/member-preview`):
- **Phase 1:** the lesson document schema now lives in `packages/document`, shared by the server and the coming web app. The API Docker image and the dev image build from the repo root. A new endpoint serves the theme and cover catalogue (C5). Verifier green at 5924965.
- **Phase 2:** the two preview-token endpoints (C1 for a lesson, C2 for a scheduled lesson) use signed 15-minute tokens. The read-only preview payload (C3) and WebVTT captions (C4) are live, and the old `POST /api/preview-token` is gone. Verifier green at e25b1cb. The contract froze on 2026-12-16.
- The verifier caught two regressions along the way, both fixed and re-reviewed:
  - the fixtures type-check couldn't reach `packages/document`;
  - an existing test pinned the old Dockerfile path for `data/`.

**To unblock:**
1. Apply the config diff in `docs/features/member-preview/PARKED.md` to `.claude/builder.md` on `feature/member-experience`. It adds the `web-vitest` suite and four `web-*` checks, puts the web dev server on :5190 in the walk env, and builds `packages/document` in walk setup.
2. Plan ahead for phase 6: `packages/web/src/styles/tokens.css`, which d2m's new CSS output writes (D13/D14), must be committed on the target first, or the build stops again there.

The iPhone phases (4–5) can't go first, because they read the files phase 3 creates.

**Rulings I made:**
- **Pre-flight scan:** every file outside its task's app is one D21/D46 assigns to that phase, and plan order holds for shared files and interfaces. If wrong, an implementer reaching outside its app would surface in review.
- **Phase 3 park (F10):** I checked the config at phase 1 and again at phase 3's start; neither copy had the web gates. If wrong, nothing is lost: the check repeats on resume.
- **Catalogue shape (C5):** below the top-level keys, the shape is the implementer's port of the Swift catalogues, and it froze with the contract. If the web or iPhone consumers need it different, that's a `/builder:revise`.
- **`scheduledDate` in the preview payload (C3):** it now carries the full send timestamp rather than a date. The stored value is a send time, so cutting it to a UTC date would show evening lessons a day late in US time zones. If wrong, only the web cover's date formatting changes.

The phase 1 work also removed the need for the optional `setup_inputs` line in F10: the server's type-check and tests now read `packages/document` from source. Twelve minor review findings are logged in the ledger for the final review.

Full spec: docs/features/member-preview/SPEC.md
Pick up where you left off any time: /builder:resume --path docs/features/member-preview

📍 member-preview: building — phase 3/7 (web), parked: the web app's test gates aren't in the builder config — next: apply the diff in PARKED.md to .claude/builder.md on feature/member-experience, then /builder:agent
```

## Where to dig
- start from the run's last lines above and the evidence it names; nothing has been ruled out yet

## Recommended next step
apply the diff in PARKED.md to .claude/builder.md on feature/member-experience, then /builder:agent

## History
- 2026-12-16 parked — the web phase's verifier gates (F10) are absent from the config
- 2026-12-16 parked — the new web app has no test suites or checks in the builder config yet, so its phases cannot be gated (F10, D25)
- 2026-12-16 unparked by the fleet — automatic retry 1 of 2
