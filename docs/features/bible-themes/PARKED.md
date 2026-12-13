# bible-themes — parked
parked: 2026-12-12 4a6a9fd2 · by the fleet (the run that parked it wrote no record)
kind: human-step
blocked: "revising — next: /builder:revise --path docs/features/bible-themes"

## What is stuck
revising

## What was tried
- 0 fleet run(s) in all — `git log --oneline -- docs/features/bible-themes` lists what each changed
- 2026-12-12 retry: the cause no longer held — the revision the park waited on had already landed (e6741619, 556ea62f: the open theme catalogue, D7). Audited instead (2b69af57)
- 2026-12-12 second retry: the cause still does not hold — manifest at `audited`, no OPEN decision, no `blocked:` finding. Planned (3 phases, iPhone only); F2 (cover-designs / text-themes not yet on this branch) rides as Task 1's precondition, not a park

- 2026-12-13 third retry (build): the cause still does not hold — no `requests/bible-themes.pause`, no `blocked:` line, text-themes merged (bf7bb1a7). Built all 3 phases (5 tasks, 2 d2m changes); phases closed, awaiting the walk lane
- 2026-12-13 fourth retry (walk fix): the cause still does not hold — no `blocked:` line. Agent walk round 1 found Indigo/Violet (weight 600) fail to save; root cause: BibleTheming wrote theme.weight raw, server accepts 400/500/700. Snapped with TextThemeEngine.snapWeight; phase tier GREEN on fa9769c3; handed to the walk lane for the re-walk

## Evidence
- no run log

## Where to dig
- start from the run's last lines above and the evidence it names; nothing has been ruled out yet

## Your choices
1. Revise it — `/builder:revise --path docs/features/bible-themes`
2. Leave it for now

## Recommended next step
/builder:revise --path docs/features/bible-themes

## History
- 2026-12-12 parked — revising
- 2026-12-12 unparked by a person — named to /builder:agent or /builder:fleet
- 2026-12-12 retried by the fleet — cause gone (revision landed); audited, on to the plan
- 2026-12-12 unparked again for a fleet retry — cause gone; planned
- 2026-12-13 unparked again for a fleet retry — cause gone; built, phases closed (6a12d5ae)
- 2026-12-13 unparked again for a fleet retry — cause gone; walk fix landed (fa9769c3), awaiting re-walk
