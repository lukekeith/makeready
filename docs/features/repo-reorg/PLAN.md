# repo-reorg — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** Take the legacy web app out of the repo (kept at `~/www/makeready-legacy/`) and move the two remaining apps to `packages/server` and `packages/iphone`, with everything that names the old paths repointed.

**Architecture:** One app at a time, in the order client → server → iphone, one commit per task on `main`, nothing pushed until the owner has walked the result (D7). A small guard script, written first, fails while any old path remains and is the test every later task turns green. Nothing in any app's behaviour changes.

**Tech Stack:** git, Node (guard script, root workspace), Docker Compose (local API), GitHub Actions YAML, Ruby (iPhone project scripts), Xcode build, Postgres (d2m's local database).

**Spec:** `docs/features/repo-reorg/SPEC.md`. The line-by-line inventory every task works from is `docs/features/repo-reorg/inventory-repo.md` (inside the repo, sections A–G and a per-app Code map) and `docs/features/repo-reorg/inventory-external.md` (d2m, verifier state, worktrees, Docker, saved notes). **Their line numbers are as of commit `f7d9a62b`: re-grep before each edit and trust the text, not the number.**

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(repo-reorg): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

**Specific to this plan, and overriding where they differ:** never `git push`; never stop, remove or redeploy anything on Railway, and no task writes a Railway setting (D18's settings change comes right after the push, which follows the owner's walk); never play audio; never open Simulator.app; a step marked 🔒 stops and waits for the owner.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | client | 1–2 | The guard exists, the preconditions hold, the old worktrees are gone, a working copy of the web app is at `~/www/makeready-legacy/`, and `client/` and everything that only served it are out of the repo |
| 2 | server | 3 | The API lives at `packages/server`, runs locally from there, and its gates pass |
| 3 | iphone | 4–6 | The iPhone app lives at `packages/iphone` and builds; commands, skills, guides and live specs name the new paths; d2m and the verifier's state follow |

---

### Task 1: Layout guard, preconditions and the October worktrees
App: client
Phase: 1
Recipe: test-driven-development
Decisions: D6, D13, D17

**Files:**
- Create: `scripts/check-repo-layout.mjs` — exits 0 when the repo layout matches the stage asked for, otherwise prints each offending `file:line` and exits 1

**Interfaces:**
- Produces: `scripts/check-repo-layout.mjs` — run from the repo root with one or more of `--client`, `--server`, `--iphone`, `--all` (`--all` implies the other three). No flag prints usage and exits 2.

**Behaviour:**
- 🔒 Before anything else the preconditions are checked, and the task stops and reports if any fails (D6, D17): `.builder/fleet/fleet.json` has no feature with `status` `building`; `git status --short -- server iphone client` is empty; `git log origin/main..main --oneline` is empty; no process matches `d2m:` builds against this repo (`pgrep -fl "d2m:"`); `git worktree list` shows only the main checkout, `makeready-verify/co/*` and the two October worktrees.
- 🔒 The owner is shown `git show builder/image-fixtures:iphone/MakeReadyCaptureTests/CaptureImagePreloadTests.swift` and asked whether to keep it. Keep → the file is added to `iphone/MakeReadyCaptureTests/` in this task's commit. Then `git worktree remove ~/www/makeready.fleet/image-fixtures`, `git worktree remove ~/www/makeready.fleet/video-captures`, `git branch -D builder/image-fixtures builder/video-captures` (D13).
- The guard's **config set** is: `.github/workflows/*.yml`, `docker-compose.yml`, `docker-compose.override.yml`, `package.json`, `.railwayignore`, `.gitignore`, `.claude/builder.md`, `run-iphone.sh`, and `scripts/*` except the guard itself.
- The guard's **docs set** (checked only by `--all`) is: `.claude/CLAUDE.md`, `.claude/commands/**`, `.claude/skills/**`, `.claude/scripts/**`, `README.md`, `GETTING_STARTED.md`, `.project/**`, `docs/ui2/**`, and files named `SPEC.md`, `PLAN.md` or `PROGRAM.md` directly inside a `docs/features/<name>/` folder, excluding `docs/features/_archive/` and `docs/features/repo-reorg/`.
- `--client` fails when `git ls-files client` lists anything, or when a config-set file contains `client/`, `--workspace=client`, `context: client`, `working-directory: client` or `cwd: client`.
- `--server` fails when `git ls-files server` lists anything, when `packages/server/package.json` is not tracked, or when a config-set file matches an old-path pattern for `server` (below).
- `--iphone` is the same for `iphone`, requiring `packages/iphone/MakeReady.xcodeproj/project.pbxproj` tracked.
- `--all` also applies the `server` and `iphone` old-path patterns to the docs set. It does not flag `client/` in the docs set: live specs may still name the legacy app.

The old-path patterns, for `X` in `server`, `iphone` — exact, because a looser or tighter one changes what the move must touch:

```js
const oldPath = (X) => [
  new RegExp(`(?<![\\w./-])${X}/`),                 // server/src, "iphone/MakeReady"
  new RegExp(`/www/makeready/${X}/`),               // absolute paths
  new RegExp(`(?<![\\w.:-])/${X}/`),                // repo-rooted "/iphone/MakeReady"
  new RegExp(`(--workspace=|--prefix |context: |working-directory: |cwd: |cd )${X}\\b(?!/)`),
]
```

**Tests:**
- `the guard fails before the move` — every stage reports old paths while the old layout stands

```bash
node scripts/check-repo-layout.mjs --client; test $? -eq 1
node scripts/check-repo-layout.mjs --server; test $? -eq 1
node scripts/check-repo-layout.mjs --iphone; test $? -eq 1
node scripts/check-repo-layout.mjs;          test $? -eq 2
```

- `the old worktrees and branches are gone` (D13)

```bash
test "$(git worktree list | grep -c -E 'image-fixtures|video-captures')" -eq 0
test "$(git branch --list 'builder/image-fixtures' 'builder/video-captures' | wc -l)" -eq 0
```

- [ ] **Step 1: 🔒 Check the preconditions** — stop and report the first that fails
- [ ] **Step 2: Write `scripts/check-repo-layout.mjs`** to the Behaviour and the patterns above
- [ ] **Step 3: Run the four guard commands** — exit codes 1, 1, 1, 2
- [ ] **Step 4: 🔒 Show the owner the one unmerged test file and take their answer**
- [ ] **Step 5: Remove the two worktrees and delete the two branches; run the worktree test**
- [ ] **Step 6: Commit** — `chore(repo-reorg): layout guard; retire the October worktrees`

### Task 2: Copy the web app out and remove it
App: client
Phase: 1
Recipe: verification-before-completion
Decisions: D1, D2, D3, D11, D12, D16

**Files:**
- Delete: `client/` (all tracked files), `.github/workflows/build-web-image.yml`, `Dockerfile.storybook`, `tsconfig.json`, `scripts/dev-all.sh`, `.claude/commands/{component,page,store,architect,boot}.md`, `ARCHITECTURE_COMPLIANCE.md`, `SUB_AGENT_STRATEGY.md`, `.project/TAILWIND_SHADCN_SETUP.md`, `.project/GIT_MULTI_REPO.md`
- Modify: `.github/workflows/ci.yml` — remove the `client-test` and `client-docker` jobs and the `client/**` filters; `.github/workflows/promote.yml` — API only; `docker-compose.yml`, `docker-compose.override.yml` — remove the client service and block; `package.json` and `package-lock.json`; `.gitignore`, `.railwayignore`; `.claude/builder.md`; `scripts/builder-verify.mjs:40` — the composer install; `scripts/restore-workspace-deps.mjs` — comments; `README.md`, `GETTING_STARTED.md`, `.project/*.md` — web sections
- Outside the repo: `~/www/makeready-legacy/` created; `.mcp.json` on disk loses `makeready-client`

**Interfaces:**
- Consumes: `scripts/check-repo-layout.mjs` — `--client` must exit 0 at the end of this task
- Produces: a repo with no `client/`, in which `server/` and `iphone/` are still at the root and still work

**Behaviour:**
- The copy comes first and is checked before anything is deleted: `cp -a client ~/www/makeready-legacy`, then the entry counts match and `.env` is present (D2). If `~/www/makeready-legacy` already exists, stop and report.
- Apply every `client` row of `inventory-repo.md` §A1 (workflows, compose, package.json, ignore files), §E (things that exist only for the web app) and the client lines of `.claude/builder.md` in §A2: the `client` app row, the five client checks (`client-vitest`, `client-phpunit`, `client-build`, `client-stories`, `client-tokenization`), the WEB clause of the walk driver, `client/.env` in `copy:`, `composer install` in `setup:` and `sync:`, `client/composer.lock` in `setup_inputs`, the `:8102` client start, smoke and stop clauses, the Client constraint line and house rules, "client docker `:8001`" (D11, D12).
- `package.json`: `workspaces` becomes `["server"]` for now; scripts `dev`, `dev:client`, `dev:all`, `storybook`, `build-storybook`, `build:client`, `build:preview` are removed; `clean` drops its client paths; dev dependencies `shadcn` and `vite-plugin-svgr` are removed. Then `npm install` regenerates `package-lock.json` (D16).
- `promote.yml` keeps only the API option and step: the `Web` and `All` options, `WEB_SERVICE_ID` and the Web step go (D3). Nothing on Railway is touched.
- Do not edit anything under `server/` or `iphone/` in this task; their references to the web app are Tasks 3 and 4.
- `CLIENT_URL` values in compose and `.claude/builder.md` are left as they are (SPEC D9).

**Tests:**
- `the legacy copy is complete` (D2)

```bash
test "$(find client | wc -l)" -eq "$(find ~/www/makeready-legacy | wc -l)"   # run BEFORE git rm
test -f ~/www/makeready-legacy/.env
```

- `no web app remains in the repo or its config` (D1, D11, D12)

```bash
node scripts/check-repo-layout.mjs --client
test -z "$(git ls-files client)"
test ! -e .github/workflows/build-web-image.yml
docker compose config -q
node -e "const p=require('./package.json'); if (p.workspaces.join()!=='server') process.exit(1)"
npm ci --ignore-scripts --dry-run
```

- `the API still starts from the old path` — the phase leaves a working tree

```bash
docker compose up -d --build server && curl -fsS http://localhost:3010/health
```

- [ ] **Step 1: Run `node scripts/check-repo-layout.mjs --client`** — exit 1
- [ ] **Step 2: Copy `client/` to `~/www/makeready-legacy/` and run the copy test**
- [ ] **Step 3: `git rm -r -q client`, then remove the untracked remainder of `client/`**
- [ ] **Step 4: Delete and edit the files listed, per the inventory rows named in Behaviour**
- [ ] **Step 5: `npm install`; edit `.mcp.json` on disk**
- [ ] **Step 6: Run the remaining tests** — all pass
- [ ] **Step 7: Commit** — `chore(repo-reorg): move the legacy web app out of the repo`

### Task 3: Move the API to packages/server
App: server
Phase: 2
Recipe: verification-before-completion
Decisions: D4, D7, D9, D14, D16

**Files:**
- Move: `server/` → `packages/server/` (`git mv`)
- Modify (inside the app): `packages/server/fixtures/__tests__/reset-workflow.test.ts:8`, `packages/server/test/helpers/invitations-migration-db.ts:40-47`, `packages/server/fixtures/refresh-images.ts:15`, `packages/server/scripts/media-makeready-import.ts:23`, `packages/server/src/routes/public.ts:593`, `packages/server/.claude/CLAUDE.md`, `packages/server/.claude/commands/dev.md`, `packages/server/.claude/commands/api.md`
- Modify (root): `.github/workflows/build-api-image.yml`, `ci.yml`, `backfill-bible-search.yml`, `reset-staging-fixtures.yml`; `docker-compose.yml`; `package.json`, `package-lock.json`; `.gitignore`, `.railwayignore`; `scripts/builder-verify.mjs`; `.claude/builder.md`
- Outside the repo: `.mcp.json` on disk (`makeready-api` path); untracked files moved (D14)

**Interfaces:**
- Consumes: `scripts/check-repo-layout.mjs` — `--client --server` must exit 0 at the end
- Produces: the API at `packages/server`; `workspaces` equal to `["packages/server"]`

**Behaviour:**
- `mkdir -p packages && git mv server packages/server` (D4).
- The five source files reach the repo root by a fixed number of `../` and gain one level, exactly as `inventory-repo.md` §B "Must change" states. `invitations-migration-db.ts` also changes its `repoPath` to `packages/server/atlas/migrations` and its `git` working directory to the repo root. No other source file changes. **No file under `packages/server/atlas/migrations/` is edited, comments included.**
- `packages/server/.claude/CLAUDE.md` loses its "MakeReady Client MCP Server" section; `dev.md` and `api.md` are repointed and `dev.md` loses its client step.
- Root config: every `server` row of `inventory-repo.md` §A1 and the server lines of `scripts/builder-verify.mjs` and `.claude/builder.md` in §A2. In `.claude/builder.md`, the three places that step out of the app folder gain a level: `node ../../scripts/builder-verify.mjs lease`, `… release`, and `../../.builder/walk-server.log`. `cd packages/server/atlas && ../scripts/atlas.sh` keeps its `../scripts` (it is inside the app).
- `workspaces` is the explicit `["packages/server"]`, never a glob; `npm install` regenerates the lockfile (D16).
- Untracked files that `git mv` leaves in `server/` are moved to `packages/server/` (D14): `.env.development`, `.env.production`, `.env.staging`, `.env.test`, `bin/atlas`, `certs/`, `.agents/`, `.mcp.json`, `.claude/settings.local.json`, `.gsd/`, `.bg-shell/`. `node_modules/` and `dist/` are deleted. Afterwards `server/` must not exist.
- 🔒 `server/.env` is a 1Password mount. Stop and ask the owner to change its target to `packages/server/.env`; continue only when `test -e packages/server/.env` passes.
- `railway link -p b69d7c6d-dedf-44f9-a416-3949f32d2870 -s f5dc2315-9c49-4c85-b32d-99418eeba49d -e 47a94190-6ea6-48fd-b9db-9973f4f5912a` is run once from `packages/server` (the CLI stores links per folder). No other Railway command is run in this task: the API service's folder settings follow right after the push (D18).
- `CLIENT_URL` references are untouched (D9).

**Tests:**
- `the two suites that reach the repo root pass from the new path`

```bash
cd packages/server && npx vitest run fixtures/__tests__/reset-workflow.test.ts
cd packages/server && npx vitest run src/routes/__tests__/invitations-migration.test.ts
```

- `types and the full server suite pass from packages/server`

```bash
cd packages/server && npx --no-install tsc --noEmit
cd packages/server && npx --no-install tsc --noEmit -p fixtures
cd packages/server && npx vitest run --exclude=test/integration/production.test.ts
```

- `the layout and the local API` (D4, D14, D16)

```bash
node scripts/check-repo-layout.mjs --client --server
test ! -e server
test -z "$(find packages/server/.claude/skills -type l ! -exec test -e {} \; -print)"
node -e "const p=require('./package.json'); if (p.workspaces.join()!=='packages/server') process.exit(1)"
docker compose up -d --build server && curl -fsS http://localhost:3010/health
```

- [ ] **Step 1: Run `node scripts/check-repo-layout.mjs --server`** — exit 1
- [ ] **Step 2: `git mv`, then move the untracked files and delete `node_modules/` and `dist/`**
- [ ] **Step 3: 🔒 The owner repoints the 1Password mount**
- [ ] **Step 4: Edit the five source files and the three `.claude` files**
- [ ] **Step 5: Edit the root config per the inventory; `npm install`; edit `.mcp.json` on disk**
- [ ] **Step 6: Find the invitations suite's file with `git grep -l invitations-migration-db -- packages/server` and use it in the first test if its name differs**
- [ ] **Step 7: Rebuild the local container; run every test** — all pass; the local test database on `:5433` must be up for the full suite
- [ ] **Step 8: `railway link` from `packages/server`**
- [ ] **Step 9: Commit** — `chore(repo-reorg): move the API to packages/server`

### Task 4: Move the iPhone app to packages/iphone
App: iphone
Phase: 3
Recipe: verification-before-completion
Decisions: D4, D7, D14

**Files:**
- Move: `iphone/` → `packages/iphone/` (`git mv`)
- Modify (inside the app): `packages/iphone/scripts/capture-targets.rb`, `makereadyui-sync.rb`, `remove-legacy-ui.rb`; `packages/iphone/capture/capture.sh`, `record.sh` — usage text only; `packages/iphone/.claude/CLAUDE.md`, `.claude/commands/deploy.md`, `.claude/commands/rebuild-iphone.md`, `.claude/SWIFTUI_PREVIEW_ERRORS.md`, `.claude/CARD_COMPONENT_REQUIREMENTS.md`, `.claude/ENVIRONMENT_SETUP_GUIDE.md`; `packages/iphone/README.md:288`; `packages/iphone/Staging.xcconfig:18`, `Debug.xcconfig:26` — comments
- Modify (root): `run-iphone.sh:6`, `scripts/ios-build-check.sh:43`, `scripts/builder-verify.mjs` (the `iphone` lines), `.claude/scripts/list-ui2-refs.mjs:238`, `.claude/builder.md` (the `iphone` lines), `.github/workflows/ci.yml` (the `iphone/**` filter), `.gitignore`, `.railwayignore`
- Outside the repo: untracked files moved (D14)

**Interfaces:**
- Consumes: `scripts/check-repo-layout.mjs` — `--client --server --iphone` must exit 0 at the end
- Produces: the iPhone app at `packages/iphone`, building from `packages/iphone/MakeReady.xcodeproj`

**Behaviour:**
- `git mv iphone packages/iphone` (D4). `MakeReady.xcodeproj/project.pbxproj` is not edited: it uses only project-relative paths.
- The three Ruby scripts take their root from their own folder (`Pathname.new(__dir__).parent`) and stop joining `iphone/...`; their messages name `packages/iphone/...`.
- **Do not edit any file under `packages/iphone/MakeReadyUI/`.** Three views there hold absolute preview-image paths; they change through d2m in Task 6.
- Root config: every `iphone` row of `inventory-repo.md` §A1 and §A2 for the files listed. In `.claude/builder.md`: the app path, `cwd: packages/iphone` on `iphone-xctest` and `iphone-swiftlint`, `node ../../scripts/builder-verify.mjs swiftlint`, and every path in the walk driver (`-project packages/iphone/MakeReady.xcodeproj`, `packages/iphone/MakeReadyCaptureUITests/AgentWalk.swift`, `ruby packages/iphone/scripts/capture-targets.rb`, both `git checkout --` paths). "`swiftlint` runs from `iphone/`" becomes `packages/iphone/`.
- `.gitignore`: all `iphone/…` lines gain the prefix; `build-device/` is added.
- Untracked files moved to `packages/iphone/` (D14): `Staging.local.xcconfig`, `capture/fixtures/ztmp-ui2`, `.mcp.json`, `.claude/settings.local.json`, `MakeReady.xcodeproj/xcuserdata`, `.agents/`, `.gsd/`. `build/` is deleted. Root `build-device/` stays where it is. Afterwards `iphone/` must not exist.
- The build bumps `CFBundleVersion`: after any `xcodebuild`, run `git checkout -- packages/iphone/MakeReady/Info.plist` before committing.
- Never open Simulator.app and never play audio: builds use `-destination 'generic/platform=iOS Simulator'`.

**Tests:**
- `the project scripts work from the new path and change nothing`

```bash
ruby packages/iphone/scripts/makereadyui-sync.rb && git diff --quiet -- packages/iphone/MakeReady.xcodeproj
(cd packages/iphone && swiftlint lint --quiet --baseline .swiftlint-baseline.json)
```

- `the app builds and its tests pass from packages/iphone`

```bash
cd packages/iphone && xcodebuild -project MakeReady.xcodeproj -scheme MakeReady -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath "$TMPDIR/reorg-dd" API_BASE_URL=http://127.0.0.1:1 build
cd packages/iphone && xcodebuild test -project MakeReady.xcodeproj -scheme MakeReady -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -derivedDataPath "$TMPDIR/reorg-dd" \
  API_BASE_URL=http://127.0.0.1:1 -only-testing:MakeReadyCaptureTests
```

- `the layout` (D4, D14)

```bash
node scripts/check-repo-layout.mjs --client --server --iphone
test ! -e iphone
git check-ignore -q build-device
```

- [ ] **Step 1: Run `node scripts/check-repo-layout.mjs --iphone`** — exit 1
- [ ] **Step 2: `git mv`, then move the untracked files and delete `build/`**
- [ ] **Step 3: Edit the three Ruby scripts and the in-app docs and comments**
- [ ] **Step 4: Edit the root files per the inventory**
- [ ] **Step 5: Run the script and lint tests, then the build and the test suite** — if the named simulator does not exist, use the newest iPhone simulator `xcrun simctl list devices available` shows and say which
- [ ] **Step 6: `git checkout -- packages/iphone/MakeReady/Info.plist`; run the layout test**
- [ ] **Step 7: Commit** — `chore(repo-reorg): move the iPhone app to packages/iphone`

### Task 5: Repoint commands, skills, guides and live specs
App: iphone
Phase: 3
Recipe: verification-before-completion
Decisions: D10, D12

**Files:**
- Modify: `.claude/CLAUDE.md`; every file under `.claude/commands/` and `.claude/skills/` listed in `inventory-repo.md` §A2; `README.md`, `GETTING_STARTED.md`; `.project/ACTIVITIES.md`, `MONOREPO_GUIDE.md`, `SUMMARY.md`, `QUICKSTART.md`, `README.md`; `docs/ui2/**`; `SPEC.md`, `PLAN.md`, `PROGRAM.md` in each live folder under `docs/features/` (not `_archive/`, not `repo-reorg/`); `docs/monday/tickets/*.md` for tickets still open; `.claude/builder.md` — the prose and the new check
- Outside the repo: the saved notes under `~/.claude/projects/-Users-lukekeith-www-makeready/memory/` that name an app path (`inventory-external.md` §5)

**Interfaces:**
- Consumes: `scripts/check-repo-layout.mjs` — `--all` must exit 0 at the end
- Produces: a `repo-layout` check in `.claude/builder.md`

**Behaviour:**
- `.claude/CLAUDE.md` is rewritten for the new layout per `inventory-repo.md` §A2: two apps under `packages/`, no Client section, no Capture section, a `packages/` folder tree, and `packages/web` named as reserved for the new web app (SPEC D5). It keeps the `/builder:*` section and the d2m rule, with `packages/iphone/MakeReadyUI` (D10).
- `.claude/commands/` and `.claude/skills/`: each line listed in the inventory is edited by hand. Where a command runs `git log` or `git diff` on an app folder (`release`, `iphone-release-notes`, `progress-archive`, `progress-archive-summary`), it names both the old and new path and says why: history before the move is under the old one (SPEC F8). `release/SKILL.md` drops Web promotion and its `-exportOptionsPlist` path gains a level.
- Docs (`docs/ui2/**`, the live feature folders, open ticket dossiers) are repointed mechanically with the guard's first two patterns: an old-form `server/` or `iphone/` gains `packages/`, including in absolute paths. `client/` mentions in docs are left: they describe the legacy app. Nothing under `docs/features/_archive/`, `docs/progress`, `docs/qa`, `docs/audit`, `docs/capture`, `docs/superpowers` or a closed ticket's dossier is touched (D10).
- A ticket is open when its dossier is listed by `ls docs/monday/tickets` and its front matter or first lines do not say Done; when that cannot be told from the file, leave it and list it in the report.
- `.claude/builder.md`: the remaining prose is brought up to date (two apps; no `capture` app; no reference to `.project/ARCHITECTURE_SPEC.md`, which does not exist; the companion-skills row for web removed), and one check is added beside `server-types` (D12):

```yaml
    repo-layout: { cwd: packages/server, run: node ../../scripts/check-repo-layout.mjs --all, needs: [verify-safe], tiers: [commit, phase, merge] }
```

- The saved notes are edited in place so each path is true again; `project_member_rebuild_scope.md` records that `repo-reorg` has landed.

**Tests:**
- `nothing live names an old path` (D10)

```bash
node scripts/check-repo-layout.mjs --all
```

- `history and the archive were left alone` (D10)

```bash
git diff --quiet HEAD -- docs/features/_archive docs/progress docs/qa docs/audit docs/capture docs/superpowers
git diff --quiet HEAD -- 'packages/server/atlas/migrations'
```

- `builder still reads its config` (D12)

```bash
node ~/.claude/plugins/cache/claude-builder/builder/6.4.0/scripts/list-features.mjs --json > /dev/null
grep -c "repo-layout:" .claude/builder.md | grep -qx 1
```

- [ ] **Step 1: Run `node scripts/check-repo-layout.mjs --all`** — exit 1, listing the docs set
- [ ] **Step 2: Rewrite `.claude/CLAUDE.md`; edit the commands and skills line by line from the inventory**
- [ ] **Step 3: Repoint the guides and `.project/` files**
- [ ] **Step 4: Repoint the docs with the two patterns; review the diff for false matches before staging**
- [ ] **Step 5: Update `.claude/builder.md` prose and add the `repo-layout` check**
- [ ] **Step 6: Edit the saved notes**
- [ ] **Step 7: Run the three tests** — all pass
- [ ] **Step 8: Commit** — `docs(repo-reorg): repoint commands, skills, guides and live specs`

### Task 6: Repoint d2m and the verifier's remembered failures
App: iphone
Phase: 3
Recipe: verification-before-completion
Decisions: D8, D15

**Files:**
- Modify, through d2m's change channel only: `packages/iphone/MakeReadyUI/Screens/Enrollments/EnrollmentHomeScreen.swift`, `Screens/Groups/GroupsDetailScreen.swift`, `Screens/Programs/StudyProgramHomeScreen.swift` — absolute preview-image paths
- Outside the repo: d2m's local database (container `d2m-postgres`, database `d2m`); `.builder/verify/known-failures.json`, `.builder/verify/flakes.json` (git-ignored)

**Interfaces:**
- Consumes: the iPhone app at `packages/iphone` (Task 4)
- Produces: d2m writing to `packages/iphone/MakeReadyUI/`

**Behaviour:**
- 🔒 Before the first write to d2m's database, state to the owner exactly what will change (the rows below) and wait for a yes. d2m is another project (D8).
- d2m must be idle: no `d2m:` build process, and no change in a running state. Otherwise stop and report.
- A backup comes first: `docker exec d2m-postgres pg_dump -U d2m -d d2m -t '"ProjectSettings"' -t '"BuildState"' -t '"ProjectChange"' > .builder/repo-reorg/d2m-backup.sql`, and the file is non-empty.
- `ProjectSettings` for project `makeready`: `previewDir`, `tokensOutPath`, `registryCasePath`, `renderJobDir` gain the `packages/` prefix; in `renderCmd`, `recordCmd`, `targetSyncCmd` each `iphone/` becomes `packages/iphone/`; in `featureSources`, entries starting `client/` or `capture/` are removed and entries starting `iphone/` or `server/` gain the prefix; `repoPath` is unchanged (D8).
- `BuildState.lastBuildHashes` for that project: every key starting `iphone/` gains the prefix; values are unchanged. `ProjectChange.files` gains the prefix on rows whose status is not a finished one (`recorded`, `failed`, `cancelled`). Read the column types from `~/www/d2m/packages/db/prisma/schema.prisma` first and write each update as one transaction; no other table is written (D8).
- No file under `~/www/d2m` is edited.
- The three views change through d2m: `check_project_change` for each, edit only the files it lists, changing `/Users/lukekeith/www/makeready/iphone/capture/` to `/Users/lukekeith/www/makeready/packages/iphone/capture/`, commit, then `report_project_change` with the sha. If d2m returns the `handover` lane, use `request_project_change` and `wait_project_change` instead and make no direct edit.
- `.builder/verify/known-failures.json` and `flakes.json`: in every test id, `::server/` becomes `::packages/server/` and `::iphone/` becomes `::packages/iphone/`; ids whose suite starts `client-` are removed. A copy of each file is kept beside it with the suffix `.pre-reorg` (D15).

**Tests:**
- `d2m points at the new path` (D8)

```bash
docker exec d2m-postgres psql -U d2m -d d2m -Atc "select \"previewDir\" from \"ProjectSettings\" where \"repoPath\"='/Users/lukekeith/www/makeready'" | grep -qx 'packages/iphone/MakeReadyUI'
test -s .builder/repo-reorg/d2m-backup.sql
```

- `d2m hands out files under the new path` — call `check_project_change` on `EnrollmentHomeScreen` and confirm every file it lists starts with `packages/iphone/`
- `no view holds an old absolute path` (D8)

```bash
test -z "$(git grep -l '/www/makeready/iphone/' -- packages/iphone/MakeReadyUI)"
```

- `the verifier's ids follow the move` (D15)

```bash
test -z "$(grep -o '::server/\|::iphone/\|"client-' .builder/verify/known-failures.json .builder/verify/flakes.json)"
node -e "JSON.parse(require('fs').readFileSync('.builder/verify/known-failures.json','utf8'))"
```

- [ ] **Step 1: Confirm d2m is idle; read its schema for the three tables**
- [ ] **Step 2: 🔒 Tell the owner the exact rows and wait for a yes**
- [ ] **Step 3: Take the backup; apply the three updates, one transaction each**
- [ ] **Step 4: Run the first test, then `check_project_change`**
- [ ] **Step 5: Change the three views through d2m and report the commit**
- [ ] **Step 6: Rewrite the two verifier files, keeping `.pre-reorg` copies; run the last tests**
- [ ] **Step 7: Commit** — the d2m fast-lane commit is this task's commit: `fix(repo-reorg): preview image paths under packages/iphone`. Report afterwards, for the owner's hand-off: the stray folders `~/www/makeready.fleet/ui2-groups-edit` and `video-naming`, the `makeready-s3mock` container bound to a deleted folder, and the push sequence after the owner's walk (SPEC D18, F1): push `main`; then, after a 🔒 confirm of the values, `serviceInstanceUpdate` on the API service in staging and production (`rootDirectory` `packages/server`, `railwayConfigFile` `packages/server/railway.toml`, `watchPatterns` `["packages/server/**"]`) and a `serviceInstance` read-back showing the three values and an unchanged `latestDeployment.id`; then the API image workflow and its staging deploy must both complete
