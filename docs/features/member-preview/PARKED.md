# member-preview — parked
parked: 2026-12-16 e519727c · by build phase 3
kind: human-step
blocked: "the new web app has no test suites or checks in the builder config yet, so its phases can't be gated (F10, D25) — next: apply the diff in PARKED.md to .claude/builder.md on feature/member-experience, then /builder:agent"

## What is stuck

Phases 1–2 (server) are built, reviewed and verifier-green, and the contract froze on 2026-12-16
(C1–C5 live, the old `POST /api/preview-token` removed, `packages/document` shared). Phase 3 is
the first `web` phase (`packages/viewer-core`). The verifier has no `web` suite or checks, so it
can't gate that phase. Adding them is a change to `.claude/builder.md`. The fleet reads the main
checkout's copy, and a run never edits it (SPEC F10, D25: "the build parks as a human step at that
phase's start while they are absent").

Two more preconditions come after this one, so do them now if you can:

- **Before phase 6** (`packages/web`, whose chrome-tokens check reads it): `packages/web/src/styles/tokens.css`
  must be committed on `feature/member-experience` by d2m's new CSS token output (C9, D13, D14, F12).
  It is absent today, so the build will park again at phase 6 without it.
- Phases 4–5 (iphone) need nothing from you.

## What was tried

- Checked the main checkout's `.claude/builder.md` and `feature/member-experience:.claude/builder.md`
  at phase 1 and again at phase 3's start: neither has `web-vitest` or any `web-*` check (0 matches).

## Evidence

- `docs/features/member-preview/SPEC.md` F10 carries the additions verbatim (quoted in the diff below).
- `node <builder>/scripts/docs.mjs config-key verify` (2026-12-16): `suites:` holds only
  `server-vitest` and `iphone-xctest`; `checks:` holds only `server-types`, `repo-layout`,
  `server-fixture-types`, `server-schema` and `iphone-swiftlint`.

## Where to dig

- F1 (stale `packages/document/dist`) was resolved in code during phase 1. The server's `tsc` and
  vitest now read `packages/document/src` through a tsconfig `paths` mapping and a vitest alias, and
  `scripts/builder-verify.mjs setup` builds `dist` as a belt. So F10's optional
  `verify.setup_inputs += packages/document/**` line is **not needed**.
- The walk server starts with `npx tsx src/index.ts`. tsx honours the server tsconfig's `paths`, so
  it should resolve `@makeready/document` from source. The `agent_walk.setup`/`sync` addition below
  builds `dist` anyway, in case something resolves through the package's `main`.

## Recommended next step

Apply this diff to `.claude/builder.md` on `feature/member-experience` (the main checkout), commit
it, then run `/builder:agent`. The build resumes at Task 7 from the ledger. The alternative is to
skip the web phases and build iphone phases 4–5 first. That isn't possible: phase 4 reads
`packages/viewer-core`'s vectors, which phase 3 creates.

```diff
 verify:
   ...
   suites:
     server-vitest: { … unchanged … }
     iphone-xctest: { … unchanged … }
+    web-vitest: { runner: vitest, app: web, cwd: packages/web, files: "**/*.{test,spec}.{ts,tsx}", needs: [verify-safe], tiers: [commit, phase, merge] }
   checks:
     … existing checks unchanged …
+    web-types: { cwd: packages/web, run: npx --no-install tsc --noEmit, needs: [verify-safe], tiers: [commit, phase, merge] }
+    web-build: { cwd: packages/web, run: npm run build, needs: [verify-safe], tiers: [phase, merge] }
+    web-playwright: { cwd: packages/web, run: npx --no-install playwright test, needs: [verify-safe], tiers: [phase, merge] }
+    web-chrome-tokens: { cwd: packages/web, run: node scripts/check-chrome-tokens.mjs, needs: [verify-safe], tiers: [commit, phase, merge] }
 agent_walk:
   ...
-  setup: npm ci && (cd packages/server && npx prisma generate)
-  sync: npm ci && (cd packages/server && npx prisma generate)
+  setup: npm ci && npm run build --prefix packages/document && (cd packages/server && npx prisma generate)
+  sync: npm ci && npm run build --prefix packages/document && (cd packages/server && npx prisma generate)
-  env: PORT=3110 NODE_ENV=development DATABASE_URL=… (unchanged) … R2_PUBLIC_URL="http://localhost:9010/makeready-walk"
+  env: PORT=3110 NODE_ENV=development DATABASE_URL=… (unchanged) … R2_PUBLIC_URL="http://localhost:9010/makeready-walk" MEMBER_APP_PORT=5190
-  start: mkdir -p .builder && cd packages/server && exec npx tsx src/index.ts > ../../.builder/walk-server.log 2>&1
+  start: mkdir -p .builder && (cd packages/web && MEMBER_API_TARGET=http://127.0.0.1:3110 npx vite --host --port 5190 > ../../.builder/walk-web.log 2>&1 &) && cd packages/server && exec npx tsx src/index.ts > ../../.builder/walk-server.log 2>&1
-  smoke: curl -sf -A 'Mozilla/5.0' localhost:3110/health && curl -sf -o /dev/null localhost:9010
+  smoke: curl -sf -A 'Mozilla/5.0' localhost:3110/health && curl -sf -o /dev/null localhost:9010 && curl -sf -o /dev/null localhost:5190
-  stop: lsof -ti tcp:3110 -sTCP:LISTEN | xargs kill 2>/dev/null; for u in …
+  stop: lsof -ti tcp:3110 -sTCP:LISTEN | xargs kill 2>/dev/null; lsof -ti tcp:5190 -sTCP:LISTEN | xargs kill 2>/dev/null; for u in …
```

`web-*` checks and `web-vitest` run before `packages/web` exists (phase 3 builds only
`packages/viewer-core`). If the verifier treats a missing `cwd` as env-broken rather than "nothing
to run", the web phase's first task (Task 7) must create `packages/web/package.json`, and the plan
already lists it in Task 7's Files. `packages/viewer-core`'s tests run in the web suite (D46), so
`web-vitest`'s `files` glob must reach them, or Task 7 wires them into `packages/web`'s vitest
config. Task 7's implementer settles which.

## History
- 2026-12-16 parked — the web phase's verifier gates (F10) are absent from the config
