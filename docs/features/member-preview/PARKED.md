# member-preview — parked
parked: 2026-12-16 50558713 · by build phase 3 (start)
kind: human-step
blocked: "the new web app has no test suites or checks in the builder config, so its phases can't be gated; adding them is the owner's job (F10, D25) — next: add F10's config lines to .claude/builder.md on feature/member-experience, then /builder:agent"

## What is stuck
Phase 3 (web: `packages/viewer-core`) and every later web phase need the verifier to run web tests and
checks at each commit and phase close. `.claude/builder.md` declares the `web` app (D25) but has no
`web-vitest` suite, no `web-*` checks and no web dev server in the walk env. A web phase closed now
would come back green without running a single test. The spec gives this step to the owner. D25, as
amended: "its suites, checks and walk-env additions are a config change, which is the owner's (the
fleet reads the main checkout's config and parks a branch that edits it) … the build parks as a human
step at that phase's start otherwise".

The earlier parks were recorded as `kind: stuck`, so the fleet kept unparking them for automatic
retries. No retry can clear this one: only the owner can, by editing the config. This record is
`human-step` so the fleet waits for the owner.

## What was tried
- Fleet runs 1–3 built phases 1–2 (server, 6 tasks, verifier green at e25b1cb, contract frozen
  2026-12-16) and parked at phase 3's start.
- Retry (this run, 2026-12-16): checked again whether the cause still holds. `grep web-vitest` finds
  nothing in the `.claude/builder.md` on `main`, on `feature/member-experience`, in the main checkout
  (`~/www/makeready`, on feature/member-experience, clean) or on this branch. Line 23 still reads
  `commit: auto  # … its suites and checks arrive with its first task`. The cause stands.
- Ruled out: building phases 4–5 (iPhone) first. They read the files phase 3 creates (viewer-core's
  vectors and render fixtures).
- Ruled out: adding the config lines on this branch. AGENT-MODE says a run never edits the config,
  and the fleet parks a branch that does (D25).

## Evidence
- `.claude/builder.md:20-23` on feature/member-experience: `- name: web` / `path: packages/web/` /
  `commit: auto  # member-preview D25 (2026-12-16): the new member web app; its suites and checks
  arrive with its first task`. There is no `verify.suites` or `verify.checks` entry for web.
- `git show feature/member-experience:packages/web/src/styles/tokens.css` → does not exist. This is
  the phase 6 precondition (C9, D13/D14, F12), and it is still missing.

## Where to dig
- SPEC §Findings F10 has the exact config additions, quoted:
  `verify.suites.web-vitest: { runner: vitest, app: web, cwd: packages/web, files: "**/*.{test,spec}.{ts,tsx}", needs: [verify-safe], tiers: [commit, phase, merge] }`;
  `verify.checks`: `web-types: { cwd: packages/web, run: npx --no-install tsc --noEmit, needs: [verify-safe], tiers: [commit, phase, merge] }`,
  `web-build: { cwd: packages/web, run: npm run build, needs: [verify-safe], tiers: [phase, merge] }`,
  `web-playwright: { cwd: packages/web, run: npx --no-install playwright test, needs: [verify-safe], tiers: [phase, merge] }`,
  `web-chrome-tokens: { cwd: packages/web, run: node scripts/check-chrome-tokens.mjs, needs: [verify-safe], tiers: [commit, phase, merge] }`;
  `agent_walk.env` += `MEMBER_APP_PORT=5190`; `agent_walk.start` launches
  `(cd packages/web && MEMBER_API_TARGET=http://127.0.0.1:3110 npx vite --host --port 5190 > ../../.builder/walk-web.log 2>&1 &)` before the server;
  `smoke` += `curl -sf -o /dev/null localhost:5190`; `stop` += `lsof -ti tcp:5190 -sTCP:LISTEN | xargs kill`.
  The `verify.setup_inputs += packages/document/**` line is not needed: phase 1 made the server read
  `packages/document` from source (F1 is settled).
- Phase 3 lives in `packages/viewer-core`, not `packages/web`. Check that the `app: web` suite's
  `cwd`/`files` also reach `packages/viewer-core` (Tasks 7–9). If they don't, add a second vitest
  suite for `packages/viewer-core`, or phase 3's tests won't run either.
- Not yet ruled out: nothing; the cause is a missing config entry.

## Recommended next step
Add F10's lines (above) to `.claude/builder.md` on feature/member-experience, plus a suite that
reaches `packages/viewer-core`, then run `/builder:agent --path docs/features/member-preview`. Before
phase 6, commit d2m's `packages/web/src/styles/tokens.css` on the target too, or the build parks again
there (F12). Other options: building iPhone phases 4–5 first doesn't work, because they depend on
phase 3. Editing the config on this branch breaks D25, and the fleet would park the branch.

## History
- 2026-12-16 parked — the web phase's verifier gates (F10) are absent from the config
- 2026-12-16 parked — the new web app has no test suites or checks in the builder config yet, so its phases cannot be gated (F10, D25)
- 2026-12-16 unparked by the fleet — automatic retry 1 of 2
- 2026-12-16 parked — cause unchanged; reclassified `human-step` so the fleet stops auto-retrying it
- 2026-12-16 unparked by a person — named to /builder:agent or /builder:fleet
