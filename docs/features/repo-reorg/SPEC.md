# repo-reorg — spec
> lg · no ticket

## Idea

**Why.** The new web app is being built on a new architecture, starting with the member lesson
experience (`docs/features/member-experience/PROGRAM.md`). The existing Laravel + Vue web app will not
survive that rebuild, and while it sits in the repo it shapes every plan, audit and agent brief that
reads the tree. The owner also wants the apps out of the repo root.

**What success looks like.** The repo root holds no app folders. `packages/server` and
`packages/iphone` build, test and deploy exactly as `server/` and `iphone/` did, and `packages/web` is
free for the new web app. `client/` is gone from the repo and a working copy of it sits at
`~/www/makeready-legacy/`. `app.makeready.org` is still up, unchanged.

**In your words.**
- "The current web app can be moved outside this repo to ~/www/makeready-legacy/ where we can reference it if we need to" → D1, D2
- "that way it will not influence anything we're doing right now with the new member lesson experience" → D1, D9
- "reorganize this repo so all the apps live in ./packages, I don't like individual apps living in the root" → D4, D5
- "don't forget we'll have to update railway build folders" → D18

**The concept.** One move, made when nothing else is in flight: copy `client/` out, delete it here,
`git mv` the two remaining apps under `packages/`, and repoint everything that names the old paths,
an app at a time, pushing only once all of it is done and walked (D7).

```mermaid
flowchart LR
  C[client/] -- copy --> L[~/www/makeready-legacy/]
  C -- git rm --> X((gone))
  S[server/] -- git mv --> PS[packages/server]
  I[iphone/] -- git mv --> PI[packages/iphone]
  PS & PI --> R[repoint: CI · Docker · package.json · builder.md · MCP · scripts · d2m]
```

**How it fits today.** Three apps sit in the root: `client/` (1,352 tracked files, member and admin
web, deployed as `app.makeready.org`), `server/` (1,011) and `iphone/` (1,974)[^1]. Images are built by
GitHub workflows from `server/` and `client/`, and CI filters and runs on those paths[^2]. Docker
Compose mounts both[^3]; the root `package.json` lists both as workspaces[^4]. `.claude/builder.md`
names the three apps, their gate commands and the walk driver's paths[^5]. `.mcp.json` starts two MCP
servers from absolute paths inside `client/` and `server/`[^6]. d2m, a separate project at
`~/www/d2m`, writes the iPhone design-system views into `iphone/MakeReadyUI/`. The server has 23
`CLIENT_URL` references[^7].

**Approaches considered.** Chosen: one move after in-flight work lands. Rejected: moving now and
stopping the lesson-cover fleet (every in-flight branch would conflict on every path); removing
`client/` now and moving the rest later (two disruptive commits and two rounds of config edits instead
of one).

[^1]: `git ls-files | cut -d/ -f1 | sort | uniq -c`
[^2]: `.github/workflows/build-api-image.yml:25-62`, `build-web-image.yml:23-60`, `ci.yml:7-298`
[^3]: `docker-compose.yml:48-98`
[^4]: `package.json:5-8`
[^5]: `.claude/builder.md:10-23,36,65-71`
[^6]: `.mcp.json`
[^7]: `git grep -i CLIENT_URL -- server/src`

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | Moves to `packages/server`. Five source files that reach the repo root by a fixed number of `../` are corrected; every path that names the app is repointed | §server |
| client | ✅ | Copied to `~/www/makeready-legacy/`, then removed from the repo with its workflow, CI jobs, Compose service, MCP server and config row | §client |
| iphone | ✅ | Moves to `packages/iphone`. Three Ruby scripts stop hard-coding `iphone/`; three d2m-owned views with absolute preview paths change through d2m; scripts, builder config and d2m's stored settings are repointed | §iphone |

**Sequencing:** preconditions met (D6, D17) and old worktrees retired (D13) → legacy copy made and
checked → `client/` removed → `server/` moved, untracked files with it (D14), local API verified →
`iphone/` moved and built → commands, skills and live docs repointed → d2m and verifier state
repointed (D8, D15) → the owner's walk → push → the API service's Railway folder settings repointed
(D18) → CI, the API image build and its staging deploy verified.

**The inventory.** Every line to edit is listed in `inventory-repo.md` (inside the repo) and
`inventory-external.md` (d2m, the verifier, worktrees, Docker, saved notes), both written by the audit
at commit `f7d9a62b`. Line numbers are as of that commit; the plan re-greps before each edit.

**Backward compatibility:** a released iPhone build sees nothing: no endpoint, payload or URL changes.
The deployed web app is not redeployed and keeps calling the same API.

**Blast radius:** every in-flight branch and worktree that touches `server/`, `iphone/` or `client/`
(why D6 exists); the verifier's checkouts; d2m; local Docker containers; the saved notes and
instruction files that name old paths.

## Decisions

<!-- The one place rulings live. Record the DECISION — and, in one line, why, and why the rejected option lost. A stated preference
     is the INPUT to a row, not the row. Write each Ruling as something later code can be checked
     against without re-interpretation:
       · positive and specific — "store the full number, mask at render", not "don't truncate"
       · scope named — which apps, screens or endpoints it binds
       · "etc." / "and so on" expanded into the list, or the test for membership stated
       · the rejected alternative named, with the reason it lost (check-obligations warns on a bare one)
       · the enforcement hook, where one exists (lint rule, script, test)
     🔴 NEVER quote the user's prompt as the ruling. Operationalize it: a closed list, a measured
     value, an enumerated set of deviations. A ruling a stranger could implement two ways is not
     written yet.
     Who/date carries the provenance, so the Ruling itself needs no quote marks.
     The owner's own words go in §Idea "In your words", linked to this row — never in the Ruling.
     OPEN rows block the build go-ahead. Never delete a ruling; supersede it in place with a date. -->

| # | Decision | Ruling | Who / date |
|---|---|---|---|
| D1 | The existing web app | `client/` is removed from this repo in full: no file under `client/` remains tracked. Rejected: keeping it in the repo untouched (it keeps shaping plans and agent briefs) | Luke 2026-12-12 |
| D2 | The legacy copy | Before removal, the working directory `client/` is copied to `~/www/makeready-legacy/` as it stands, including untracked files (`.env`, `vendor/`, `node_modules/`), so it can still be run. It is a plain folder with no git repository of its own; its history stays in this repo's log. The copy is verified by file count and a spot diff before `client/` is deleted. Rejected: a separate repository with extracted history (it is reference material, not a maintained project) | (assumed at brainstorm) 2026-12-12 |
| D3 | The live web app | Nothing on Railway is stopped, removed or redeployed. `app.makeready.org` and `staging.app.makeready.org` keep serving their last image. `build-web-image.yml` is deleted so no new web image is built. Rejected: taking the site offline now (admin web and web sign-in would stop) | Luke 2026-12-12 |
| D4 | Where apps live | `server/` → `packages/server`, `iphone/` → `packages/iphone`, by `git mv`, so history follows. No app folder remains in the repo root. Rejected: leaving `iphone/` in the root because of d2m (the owner asked for all apps) | Luke 2026-12-12 |
| D5 | The new web app's folder | `packages/web` is reserved for the new web app. This feature does not create it; `member-preview` does. Shared code (the viewer engine, the document schema) will be further folders under `packages/`. Rejected: `packages/member` (misleading once it is the whole web app); `packages/client` (confusable with the legacy copy) | Luke 2026-12-12 |
| D6 | When it runs | The build starts only when all of these hold: the lesson-cover fleet has landed and merged; no fleet is running; `git worktree list` shows no worktree with unmerged work on `server/`, `iphone/` or `client/` (image-fixtures and video-captures are checked, then merged or deliberately set aside by the owner); the main checkout has no uncommitted app changes; `main` is pushed. Rejected: moving now and stopping the fleet (every in-flight branch would conflict on every path it touches); removing `client/` now and the rest later (two disruptive commits and two rounds of config edits) | Luke 2026-12-12 |
| D7 | How it lands | One commit per plan task, in the order client → server → iphone, made directly on `main` and **not pushed** until the owner has walked the result. Each commit leaves a tree in which the apps that have not moved yet still build and run, and both remaining apps move before anything is pushed, so no deployed or shared state is ever half-moved. The move itself is built in one session, not by a fleet or parallel phases. Rejected: a single commit for everything (the pipeline gates one app at a time, and one unreviewable commit would hide which step broke); a pushed commit per app (staging would deploy a half-moved repo) | (assumed at spec) 2026-12-12; superseded at plan 2026-12-12 (was: one commit for everything) |
| D8 | d2m | d2m keeps MakeReady's paths in its database, not its code (audit, `inventory-external.md` §1). With d2m idle, Claude updates, in d2m's local database: the `ProjectSettings` row for `makeready` (`previewDir`, `tokensOutPath`, `registryCasePath`, `renderJobDir`, `renderCmd`, `recordCmd`, `targetSyncCmd` gain the `packages/` prefix; `featureSources` loses its `client/**` and `capture/**` entries and its `iphone/` and `server/` entries gain the prefix; `repoPath` is unchanged), the path keys in `BuildState.lastBuildHashes`, and `files` on `ProjectChange` rows that are not finished. History tables and logs are left. A backup of the affected tables is taken first. The three d2m-owned views with absolute preview paths change through d2m's own change channel. Claude confirms once more with the owner immediately before the first write, because it is another project. No file under `~/www/d2m` needs editing. Rejected: the owner updating d2m by hand (the move and the repoint would land at different times, leaving d2m writing to a folder that no longer exists); letting stored build records heal as each view is rebuilt (d2m would hand out the old paths as editable files until then) | Luke 2026-12-12; mechanism corrected by the audit 2026-12-12 (was: edit d2m's config and rules files) |
| D9 | Server references to the web app | The server's `CLIENT_URL` uses are left as they are; they keep pointing at the frozen site. No redirect, link or CORS entry changes. Rejected: removing them now (web sign-in on the frozen site would break) | (assumed at spec) 2026-12-12 |
| D10 | What gets repointed in docs | Updated: `.claude/CLAUDE.md`, the per-app `.claude/CLAUDE.md` files that move with their apps, `.claude/builder.md`, `README.md`, `GETTING_STARTED.md`, `.project/` guides, every live feature folder's SPEC, PLAN and PROGRAM, the live UI 2.0 contracts under `docs/ui2/`, the open ticket dossiers under `docs/monday/tickets/` (their affected-area paths are what `/monday-resolve` enforces), every `.claude/commands/*.md` and `.claude/skills/*/SKILL.md` that names an app path, and the owner's saved notes that name one. Left as written: everything under `docs/features/_archive/`, `docs/progress`, `docs/qa`, `docs/audit`, `docs/capture`, `docs/superpowers`, closed ticket dossiers, since they record what was true when written. The root instructions stop describing a `capture` app, which no longer exists | (assumed at spec) 2026-12-12; widened by the audit |
| D11 | Root leftovers that belonged to the web app | Removed with `client/`: `Dockerfile.storybook`, the root `storybook`, `build-storybook`, `build:preview`, `dev:client` and `build:client` scripts, and the `makeready-client` entry in `.mcp.json`. `server/.claude/CLAUDE.md`'s instruction to consult that MCP server is removed. Also removed (audit): root `tsconfig.json` (it only references `client/` and folders that don't exist), `scripts/dev-all.sh` and the `dev:all` script (they start a `capture` tool that no longer exists), the root `dev` script's client half, the `shadcn` and `vite-plugin-svgr` root dev dependencies, the Web option and step in `promote.yml`, and the web-only commands `.claude/commands/{component,page,store,architect,boot}.md`. `ARCHITECTURE_COMPLIANCE.md`, `SUB_AGENT_STRATEGY.md` and the web sections of `GETTING_STARTED.md` and `.project/*.md` are deleted as web-only | (assumed at spec) 2026-12-12 |
| D12 | builder's app list | `.claude/builder.md` `apps:` becomes `server` (`packages/server/`) and `iphone` (`packages/iphone/`); the `client` row and its gates (`client-vitest`, `client-phpunit`) are removed; the walk driver's paths and ports are repointed. Features in flight keep their existing `client` rows as history | (assumed at spec) 2026-12-12 |
| D13 | The two October worktrees | Before the move, the worktrees `~/www/makeready.fleet/image-fixtures` and `~/www/makeready.fleet/video-captures` are removed (`git worktree remove`) and the branches `builder/image-fixtures` and `builder/video-captures` are deleted (`git branch -D`). First the owner is shown `iphone/MakeReadyCaptureTests/CaptureImagePreloadTests.swift` from `builder/image-fixtures`, the one file that exists nowhere else, and says whether to save it; a saved copy is committed to main before the branch is deleted. Rejected: rebasing and merging both first (two idle branches about 2,000 commits behind, most of the larger one already on main); keeping the branches without worktrees (they could never merge cleanly after the move) | Luke 2026-12-12 |
| D14 | Untracked files | `git mv` moves tracked files only. In the same step the build moves by hand, from `server/` to `packages/server/`: `.env.development`, `.env.production`, `.env.staging`, `.env.test`, `bin/atlas`, `certs/`, `.agents/` (13 tracked skill symlinks point into it), `.mcp.json`, `.claude/settings.local.json`, `.gsd/`, `.bg-shell/`; `node_modules/` and `dist/` are deleted and reinstalled. From `iphone/` to `packages/iphone/`: `Staging.local.xcconfig`, `capture/fixtures/ztmp-ui2`, `.mcp.json`, `.claude/settings.local.json`, `MakeReady.xcodeproj/xcuserdata`, `.agents/`, `.gsd/`; `build/` is deleted. Root `build-device/` stays at the root and is added to `.gitignore`. `server/.env` is a 1Password mount: the owner changes its target to `packages/server/.env` (a human step; the build stops for it) | (assumed at audit) 2026-12-12 |
| D15 | The verifier's remembered failures | `.builder/verify/known-failures.json` and `flakes.json` key each test by a path that starts with the app folder (67 `server/` and 3 `iphone/` ids; 16 on `main`). After the move those ids no longer match, so known failures would be reported as new. The build rewrites the `server/` and `iphone/` prefixes in both files to `packages/server/` and `packages/iphone/` and drops `client-*` ids. `results.jsonl` and other history are left | (assumed at audit) 2026-12-12 |
| D16 | Dependencies and lockfile | Root `workspaces` becomes the explicit list `["packages/server"]`, not a glob (`scripts/restore-workspace-deps.mjs` joins each entry literally). `package-lock.json` is regenerated with `npm install` in the same commit, since `npm ci` at the root fails otherwise | (assumed at audit) 2026-12-12 |
| D17 | Extra preconditions | D6 also requires: no d2m build or change is running against this repo (a component build was running at audit time), and d2m has no open change on a branch that is about to be merged | (assumed at audit) 2026-12-12 |
| D18 | Railway's folder settings | On Railway's **API** service (`f5dc2315-9c49-4c85-b32d-99418eeba49d`), in **staging** (`2175d60b-5e6e-49e1-bee1-5a4903ae1920`) and **production** (`47a94190-6ea6-48fd-b9db-9973f4f5912a`), exactly three settings change: `rootDirectory` `server` → `packages/server`; `railwayConfigFile` `server/railway.toml` → `packages/server/railway.toml`; `watchPatterns` `["server/**"]` → `["packages/server/**"]`. Nothing else on the service changes: its image source, variables, domains, replicas and deployments stay as they are, and no deploy is started. Claude makes the change through Railway's GraphQL API (`serviceInstanceUpdate`, one call per environment, using the Railway CLI's own login) **right after `main` is pushed**, before the API image workflow reaches its staging deploy, and only after a 🔒 confirm of these exact values with the owner. Checked by reading back `serviceInstance` in both environments: the three new values present, and `latestDeployment.id` unchanged by the update. The **Web** service's settings (`/client`, `client/railway.toml`, `client/**`) are left as they are (D3). Why: they are live settings naming the old folder (read 2026-12-15, F1). Railway reads none of them while the service deploys an image, but a service switched back to building from the repo would look in a folder that no longer exists. Rejected: leaving them (a dead path on a production service, found only when it bites); changing them before the push (GitHub's `main` would still hold `server/`, so the settings would name a folder that isn't there yet); repointing Web too (it is frozen, and its folder leaves the repo altogether) | Luke 2026-12-15 (that Railway follows the move); values, timing and mechanism (assumed at revise) 2026-12-15 |

## Contract

No interface changes: no endpoint, payload, schema or URL is added, changed or removed. Nothing is
frozen by this feature.

## Schema & API changes

No schema change (established 2026-12-12).

## server

- `git mv server packages/server`.
- Five files reach the repo root with a fixed number of `../` and gain one more level:
  `fixtures/__tests__/reset-workflow.test.ts:8` and `test/helpers/invitations-migration-db.ts:43-47`
  (both fail their suites otherwise; the second also names `server/atlas/migrations` for `git show`),
  `fixtures/refresh-images.ts:15`, `scripts/media-makeready-import.ts:23` and
  `src/routes/public.ts:593` (these three fail silently).
- `mcp/api-docs.ts`, the Dockerfiles, `railway.toml`, Atlas config and every other in-app relative
  path are unchanged. Committed migrations are never edited, including their comments.
- `.claude/CLAUDE.md` loses its makeready-client MCP section; `.claude/commands/dev.md` and `api.md`
  are repointed.
- `.github/workflows/build-api-image.yml`: path filter, build context and Dockerfile path.
- `.github/workflows/ci.yml`: path filters and every `working-directory: server`.
- `docker-compose.yml` and `docker-compose.override.yml`: build context, the five source mounts and
  the env file. The local containers are rebuilt on the new paths.
- Root `package.json`: `workspaces` (D16), `dev:server`, `build:server`, `clean`; `package-lock.json`
  regenerated.
- `scripts/builder-verify.mjs` (twelve lines), `.gitignore`, `backfill-bible-search.yml` and
  `reset-staging-fixtures.yml` working directories.
- `.claude/builder.md`: every `cwd: server`, and the three places that step out of the app folder gain
  a level (`node ../../scripts/builder-verify.mjs`, `../../.builder/walk-server.log`).
- Railway's API service, staging and production: root directory, config-file path and watch paths
  repointed to `packages/server` right after the push (D18). The Web service is left as it is (D3).
- After the move: `railway link` is run again from `packages/server` (the CLI stores links per folder),
  and the release skill's first migration diff names both the old and new paths, since a rename makes
  every migration look new.
- `.mcp.json`: `makeready-api` path. `.railwayignore`: entries.
- Local test database and fixture commands in `.claude/builder.md` (`cwd: server` → `packages/server`).

## client

- Copy, verify, then `git rm -r client` (D2).
- Delete `.github/workflows/build-web-image.yml`; remove the client jobs and path filters from
  `ci.yml`; check `promote.yml` no longer promotes a web image.
- Remove the client service from Docker Compose and the override file.
- Remove D11's leftovers and D12's config row and gates.
- `promote.yml` keeps only the API option. The frozen site is never promoted again.
- `twilio/` cites four pages served by the legacy site (`/pages/sms-opt-in`, `/pages/privacy`,
  `/pages/terms`, the join opt-in). They stay live only while the frozen site does (D3).

## iphone

- `git mv iphone packages/iphone`. The Xcode project uses only project-relative paths (audit), so it
  is not edited. The first build after the move is a full rebuild.
- `scripts/capture-targets.rb`, `makereadyui-sync.rb` and `remove-legacy-ui.rb` take their root from
  their own folder and stop joining `iphone/...`. They would still work by coincidence; this makes them
  independent of the folder's name.
- `run-iphone.sh`, `scripts/ios-build-check.sh:43`, `.claude/scripts/list-ui2-refs.mjs:238` (it would
  silently report no component as built), and the iPhone commands and skills (`release`, `phone-watch`,
  `version-increment`, the `ui2-*` commands).
- Three d2m-owned views hold absolute `file://` preview-image paths
  (`EnrollmentHomeScreen`, `GroupsDetailScreen`, `StudyProgramHomeScreen`); they change through d2m
  (D8), not by direct edit.
- `FlowContentTests` reads a fixture from the sibling `server` folder; it keeps working because both
  apps move in the same commit (D7).
- `.claude/builder.md`: the app path, the `iphone-xctest` gate's `cwd`, and the walk driver's
  `xcodebuild -project`, `AgentWalk.swift`, `capture-targets.rb` and `git checkout --` paths.
- `ci.yml`: the `iphone/**` path filter.
- d2m (D8), then one d2m round trip to prove it: `check_project_change` on an existing view resolves
  under `packages/iphone/MakeReadyUI/`.
- The owner's device build commands and `build-device/` location are re-stated in the hand-off.

## Testing

**server.** `server-vitest`, `server-types` and `server-fixture-types` green from `packages/server`.
The local API container comes up on `:3010` and answers `/health`. The API image builds from the new
context.

**client.** `git ls-files client` is empty. `~/www/makeready-legacy/` has the same file count as
`client/` had, and its `.env` is present. `grep -rn "client/" .github docker-compose*.yml package.json .mcp.json .claude/builder.md`
returns nothing.

**iphone.** `iphone-xctest` green from `packages/iphone`. The app builds for a simulator from the new
path. `ruby packages/iphone/scripts/makereadyui-sync.rb` runs clean. d2m's `check_project_change` on an
existing view lists files under `packages/iphone/MakeReadyUI/`.

**The cross-app walk.** With the local stack up from the new paths, the iPhone app on Local signs in
with the fixture identity and loads the program home, then opens a lesson in the editor: the same
screens as before the move. After the push, D18's read-back shows the API service's three new
folder settings in staging and production with no deployment started by the change; then CI is green
and the API image workflow completes, its staging deploy included.

**Human verification.** The owner builds to their phone from `packages/iphone`, confirms the app runs
against Local, opens d2m and sees it writing to the new path, and loads `app.makeready.org` to
confirm it is still up.

## Out of scope

- Creating anything in `packages/web`, or any shared package.
- Stopping or redeploying anything on Railway, and every Railway setting except the API service's
  three folder settings (D18).
- Changing the server's `CLIENT_URL` behaviour.
- Rewriting git history, or giving the legacy copy a repository.
- Updating archived specs and historical docs.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | Railway root directory or watch path: nothing in the repo sets one, and staging and production run a published image (`build-api-image.yml:70-72`, `promote.yml:7`), which overrides any GitHub source. The dashboard itself was not checked. **Checked 2026-12-15** (Railway GraphQL `serviceInstance`, read-only): API and Web deploy from GHCR images (`source.repo` null) in both environments, but each still carries settings naming its old folder — API: `rootDirectory` `server`, `railwayConfigFile` `server/railway.toml`, `watchPatterns` `["server/**"]`; Web: `/client`, `client/railway.toml`, `["client/**"]`. The image itself is built by GitHub Actions from the repo (`build-api-image.yml`, Task 3) | Settled 2026-12-15: D18 repoints the API service's three settings right after the push; Web left under D3 |
| F2 | The spec said neither app's source changes. Five server files and three iPhone scripts do (§server, §iphone) | Corrected in §Apps, §server, §iphone |
| F3 | d2m's paths are database rows, 160 build records and open change records, not files | D8 rewritten |
| F4 | `git mv` leaves untracked files behind, including env files, `bin/atlas`, certificates and 13 symlink targets | D14 |
| F5 | The verifier's known-failure ids embed the app folder | D15 |
| F6 | A glob in `workspaces` silently disables `restore-workspace-deps.mjs`; a stale lockfile fails `npm ci` | D16 |
| F7 | d2m was building a component in the main checkout during the audit | D17 |
| F8 | History across the rename: `git log -- iphone/…` and `git diff -- server/…` windows in the release and progress commands stop at the move | §server, and the same note in the repointed iPhone commands: pass both paths for the first run after the move |
| F9 | The SMS compliance submission (`twilio/`) depends on pages served by the frozen site | Accepted under D3; stated in §client |
| F10 | Other docs areas name old paths and were in neither list | D10 widened |
| F11 | `.claude/builder.md` describes four apps and a `capture` app, and names `.project/ARCHITECTURE_SPEC.md`, which doesn't exist | Rewritten under D10 and D12 |
| F12 | Stray folders `makeready.fleet/ui2-groups-edit` and `video-naming`, and a `makeready-s3mock` container bound to a deleted folder | Left alone; reported to the owner in the hand-off |
| F13 | `ci.yml` filters on `iphone/**` but has no iPhone job | Filter repointed as is; adding a job is out of scope |

## Plan

The plan, task by task: `docs/features/repo-reorg/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · Layout guard, preconditions and the October worktrees
- Phase 1 · Task 2 · Copy the web app out and remove it
- Phase 2 · Task 3 · Move the API to packages/server
- Phase 3 · Task 4 · Move the iPhone app to packages/iphone
- Phase 3 · Task 5 · Repoint commands, skills, guides and live specs
- Phase 3 · Task 6 · Repoint d2m and the verifier's remembered failures
