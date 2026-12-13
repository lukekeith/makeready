# bible-themes — parked
parked: 2026-12-12 4a6a9fd2 · by the fleet (the run that parked it wrote no record)
kind: human-step
blocked: "revising — next: /builder:revise --path docs/features/bible-themes"

## What is stuck
revising

## What was tried
- 0 fleet run(s) in all — `git log --oneline -- docs/features/bible-themes` lists what each changed
- 2026-12-12 retry: the cause no longer held — the revision the park waited on had already landed (e6741619, 556ea62f: the open theme catalogue, D7). Audited instead (2b69af57)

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
