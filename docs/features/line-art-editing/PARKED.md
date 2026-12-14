# line-art-editing — parked
parked: 2026-12-14 2cbf8661 · by the fleet (the run that parked it wrote no record)
kind: human-step
blocked: "revising: its spec changed on main — next: /builder:revise --path docs/features/line-art-editing"

## What is stuck
revising: its spec changed on main

## What was tried
- 0 fleet run(s) in all — `git log --oneline -- docs/features/line-art-editing` lists what each changed
- 2026-12-14 resume (fleet retry, at 5f271856) — checked whether the cause still holds: it does not. `SPEC.md` has one commit ever (ae8a1ec3, the design) and is byte-identical on main and on this branch; what moved on main was only the manifest's `tests:` line (test plan risk·slice → none·end → none·app, b7d8680d). Main is merged into this branch (5f271856, 0 commits behind) and the manifest already carries `tests: walk=none review=app`. `git diff main -- docs/features/line-art-editing` shows only `MANIFEST.md` (+1 line) and this record. No revision is needed — carried on to the audit.

## Evidence
- no run log

## Where to dig
- start from the run's last lines above and the evidence it names; nothing has been ruled out yet

## Your choices
1. Revise it — `/builder:revise --path docs/features/line-art-editing`
2. Leave it for now

## Recommended next step
/builder:revise --path docs/features/line-art-editing

## History
- 2026-12-14 parked — revising: its spec changed on main
- 2026-12-14 unparked by a person — named to /builder:agent or /builder:fleet
- 2026-12-14 cause gone — the spec never changed, only the test plan line, and main is merged in; resumed at the audit
