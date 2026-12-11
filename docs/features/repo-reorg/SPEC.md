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

**The concept.** One move, made when nothing else is in flight: copy `client/` out, delete it here,
`git mv` the two remaining apps under `packages/`, and repoint everything that names the old paths in
the same commit, so no commit on main is ever half-moved.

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
| server | ✅ | Moves to `packages/server`. No source change; every path that names it is repointed | §server |
| client | ✅ | Copied to `~/www/makeready-legacy/`, then removed from the repo with its workflow, CI jobs, Compose service, MCP server and config row | §client |
| iphone | ✅ | Moves to `packages/iphone`. No source change; scripts, builder config and d2m are repointed | §iphone |

**Sequencing:** preconditions met (D6) → legacy copy made and checked → one commit: remove `client/`,
move `server/` and `iphone/`, repoint config → local stack and iPhone build verified → d2m repointed →
push → CI and the API image build verified.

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
| D7 | One commit | The removal, both moves and every repoint inside this repo land as one commit on a branch, so no commit has a half-moved tree. The build does not use parallel phases or a fleet for the move itself | (assumed at spec) 2026-12-12 |
| D8 | d2m | Claude edits `~/www/d2m` so its config and rules write to and name `packages/iphone/MakeReadyUI/`, after confirming once more with the owner at that step because it is another project. `.d2m.json` in this repo is updated if it carries a path. Rejected: the owner updating d2m by hand (the move and the repoint would land at different times, leaving d2m writing to a folder that no longer exists) | Luke 2026-12-12 |
| D9 | Server references to the web app | The server's `CLIENT_URL` uses are left as they are; they keep pointing at the frozen site. No redirect, link or CORS entry changes. Rejected: removing them now (web sign-in on the frozen site would break) | (assumed at spec) 2026-12-12 |
| D10 | What gets repointed in docs | Updated: `.claude/CLAUDE.md`, the per-app `.claude/CLAUDE.md` files that move with their apps, `.claude/builder.md`, `README.md`, `GETTING_STARTED.md`, `.project/` guides, and every live feature folder's SPEC, PLAN and PROGRAM. Left as written: everything under `docs/features/_archive/`, `docs/progress`, `docs/qa`, `docs/audit`, `docs/monday`, since they record what was true when written. The root instructions stop describing a `capture` app, which no longer exists | (assumed at spec) 2026-12-12 |
| D11 | Root leftovers that belonged to the web app | Removed with `client/`: `Dockerfile.storybook`, the root `storybook`, `build-storybook`, `build:preview`, `dev:client` and `build:client` scripts, and the `makeready-client` entry in `.mcp.json`. `server/.claude/CLAUDE.md`'s instruction to consult that MCP server is removed | (assumed at spec) 2026-12-12 |
| D12 | builder's app list | `.claude/builder.md` `apps:` becomes `server` (`packages/server/`) and `iphone` (`packages/iphone/`); the `client` row and its gates (`client-vitest`, `client-phpunit`) are removed; the walk driver's paths and ports are repointed. Features in flight keep their existing `client` rows as history | (assumed at spec) 2026-12-12 |

## Contract

No interface changes: no endpoint, payload, schema or URL is added, changed or removed. Nothing is
frozen by this feature.

## Schema & API changes

No schema change (established 2026-12-12).

## server

- `git mv server packages/server`. No file inside it changes except paths that refer to itself from
  outside (`mcp/api-docs.ts` if it resolves the repo root, `.claude/CLAUDE.md`).
- `.github/workflows/build-api-image.yml`: path filter, build context and Dockerfile path.
- `.github/workflows/ci.yml`: path filters and every `working-directory: server`.
- `docker-compose.yml` and `docker-compose.override.yml`: build context, the five source mounts and
  the env file. The local containers are rebuilt on the new paths.
- Root `package.json`: `workspaces` becomes `packages/*` members that exist; `dev:server`,
  `build:server`, `clean`, and `scripts/restore-workspace-deps.mjs`.
- `.mcp.json`: `makeready-api` path. `.railwayignore`: entries.
- Local test database and fixture commands in `.claude/builder.md` (`cwd: server` → `packages/server`).

## client

- Copy, verify, then `git rm -r client` (D2).
- Delete `.github/workflows/build-web-image.yml`; remove the client jobs and path filters from
  `ci.yml`; check `promote.yml` no longer promotes a web image.
- Remove the client service from Docker Compose and the override file.
- Remove D11's leftovers and D12's config row and gates.
- `scripts/` entries that only serve the web app (`copy-preview-bundle.sh`, the client half of
  `dev-all.sh`) are removed or trimmed.

## iphone

- `git mv iphone packages/iphone`. The Xcode project uses paths relative to itself, so it is not edited.
- `run-iphone.sh`, `scripts/ios-build-check.sh`, `packages/iphone/scripts/*.rb` where they assume the
  repo root, and the root `ios:build-check` script.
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
path. d2m resolves a view at the new path.

**The cross-app walk.** With the local stack up from the new paths, the iPhone app on Local signs in
with the fixture identity and loads the program home, then opens a lesson in the editor: the same
screens as before the move. After the push, CI is green and the API image workflow completes.

**Human verification.** The owner builds to their phone from `packages/iphone`, confirms the app runs
against Local, opens d2m and sees it writing to the new path, and loads `app.makeready.org` to
confirm it is still up.

## Out of scope

- Creating anything in `packages/web`, or any shared package.
- Stopping, redeploying or reconfiguring anything on Railway.
- Changing the server's `CLIENT_URL` behaviour.
- Rewriting git history, or giving the legacy copy a repository.
- Updating archived specs and historical docs.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
