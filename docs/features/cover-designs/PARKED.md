# cover-designs — parked
parked: 2026-12-12 86887c3d · by the build run (a fleet pause request, `requested 2026-12-12T21:14:42Z`, no reason given)
kind: human-step
blocked: "revising — next: /builder:revise --path docs/features/cover-designs"

## What is stuck
The fleet asked this feature to pause right after Task 5 closed. The request gave no reason. Main has not changed this spec: `git log main -- docs/features/cover-designs` is still `33592c9f`.

## Where the build stands
- Phase 1 (server, tasks 1–4): closed GREEN (`mxksj739-905a59`). Contract frozen 2026-12-12. SC1–5 and SC7 ticked.
- Phase 2 (iphone, task 5, the d2m handover): the task is complete and the commit tier is GREEN at `86887c3`. **The phase tier has not run yet.** Next, run `verify.mjs request … --tier phase --since 03debb92`, then start Task 6.
- Carried by ruling: d2m refused to delete C-172 because the container's `.design` panel still uses it. Task 10 swaps in ThemeSheet (C-174), then re-requests the C-172 deletion.

## What was tried
- 2026-12-12 first park ("spec changed on main"). On retry it was ruled out: SPEC.md never changed on main.
- 2026-12-12 this run: Tasks 1–5 built and reviewed. d2m wrote its edits into the main checkout. They were moved to the branch byte-for-byte and the main checkout was restored (ledger `## env notes`).

## Where to dig
- Ask whoever paused it what changed. If nothing in the spec changed, unpark and resume at the phase 2 close. The ledger is `.builder/cover-designs/progress.md`.

## Your choices
1. Revise it — `/builder:revise --path docs/features/cover-designs` (if a spec change prompted the pause)
2. Unpark and resume — `/builder:agent --path docs/features/cover-designs`

## Recommended next step
/builder:revise --path docs/features/cover-designs

## History
- 2026-12-12 parked — revising: its spec changed on main
- 2026-12-12 unparked by a person
- 2026-12-12 cause ruled out on retry — planned, then built through Task 5
- 2026-12-12 parked — fleet pause request after Task 5 (phase 2 close pending)
- 2026-12-12 unparked by a person — named to /builder:agent or /builder:fleet
- 2026-12-13 unparked by a person — the pause's cause no longer holds: the build ran on through every phase and the agent walk (round 1) after it
