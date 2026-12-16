<!-- repo-reorg audit, 2026-12-12. Read-only survey at commit f7d9a62b. Line numbers are as of that commit: re-grep before editing. -->

I checked all six areas without changing anything. Three things matter most before the move:

- **d2m's paths live in its database, not its code.** It also stores 160 path-keyed build records and has a component build running in the MakeReady checkout right now.
- **A builder fleet run (lesson-cover) is in progress.** It uses a worktree and four verifier checkouts.
- **The disk is 98% full**, with 23 GiB free.

## 1. d2m

**How d2m finds the target directory.** It reads one database row: `ProjectSettings` for project `makeready`, in the `d2m-postgres` container (local Postgres on `:5436`, database `d2m`). The schema is at `/Users/lukekeith/www/d2m/packages/db/prisma/schema.prisma:324-391`. `repoPath` is absolute. Every other path is relative to `repoPath`. `.d2m.json` only names the project, era and API; it holds no paths (`packages/mcp/src/scope.ts:6-22`).

- `/Users/lukekeith/www/d2m/.env:17` has `D2M_SEED_PROJECTS="makeready|MakeReady|/Users/lukekeith/www/makeready"`. It is only used when `repoPath` is empty (`apps/server/src/seed.ts:54-59`, `if (!settings?.repoPath && declared.repoPath)`), so changing it does nothing now.
- The MCP channel builds its instruction text ("every file under `<previewDir>/`") from `previewDir` (`packages/mcp/src/index.ts:28`, `packages/mcp/src/server.ts:27-28`).
- The skills read `project.previewDir`, `project.lintCmd` and so on rather than literals (`packages/skills/REWRITE-RULES.md:80-85`).
- `BuildState.previewPath` is stored relative to `previewDir`, so it follows the setting.

**The stored `ProjectSettings` row** (one row, change it in one place):

| column | stored value |
|---|---|
| repoPath | `/Users/lukekeith/www/makeready` |
| previewDir | `iphone/MakeReadyUI` |
| tokensOutPath | `iphone/MakeReadyUI/Tokens.swift` |
| registryCasePath | `iphone/MakeReadyCaptureTests/ViewRegistry.swift` |
| renderJobDir | `iphone/capture/fixtures/ztmp-ui2` |
| renderCmd | `bash iphone/capture/capture.sh {workflow} {key}` |
| recordCmd | `bash iphone/capture/record.sh` |
| targetSyncCmd | `ruby iphone/scripts/makereadyui-sync.rb` |
| lintCmd | `swiftlint lint --quiet --baseline .swiftlint-baseline.json` |
| captureAdapter / devices | `ios_sim` / `{iphone-16-pro-max}` |
| glyph*/color*/tokensDoc* | all null, so they derive from `previewDir` |
| featureSources | include: `iphone/MakeReady/**/*.swift`, `client/resources/js/**`, `client/resources/views/**`, `client/routes/web.php`, `server/src/routes/**`; exclude: `iphone/MakeReady/UI2Preview/**`, `iphone/MakeReady/Fixtures/**`, `iphone/MakeReady/Preview Content/**`, `iphone/MakeReadyTests/**`, `iphone/MakeReadyUITests/**`, `client/resources/js/preview/**`, `client/resources/js/preview-entry.ts`, `capture/**`, … |

`featureSources` names `client/` paths, which go away with the deletion.

**About `lintCmd`.** The skills say to run it from `project.repoPath` (`packages/skills/skills/component-build/SKILL.md:660`, `screen-build/SKILL.md:700`). The baseline file only exists at `iphone/.swiftlint-baseline.json`; the repo root has no `.swiftlint.yml` or baseline. Your memory note `project_d2m_build_gotchas.md:12` says it fails from the root and must be run from `iphone/`. So the "run from iphone/" rule is an unwritten convention, not a stored setting.

**Stored state that carries `iphone/` paths** (scattered, not derived):
- **`BuildState.lastBuildHashes`**: 160 of 215 rows are keyed by repo-relative paths, for example `"iphone/MakeReadyUI/Tokens.swift"` and `"iphone/MakeReady.xcodeproj/project.pbxproj"`. `laneFiles()` returns these keys as the files a fast change may edit (`apps/server/src/services/projectChanges.ts:104-117`). `check_project_change` would hand out the old paths until each component or screen is rebuilt or the rows are rewritten.
- **`BuildState.lastBuildLog`**: 209 rows contain `iphone/` (for example `tokens: iphone/MakeReadyUI/Tokens.swift`).
- **`ProjectChange.files`**: by status, checked 61/61, failed 3/3, escalated 55/55, recorded 50/50, requested 50 of 307. Recent open ones include `cmxj54wci…` (escalated, `iphone/MakeReadyUI/Screens/Programs/ActivitySortScreen.swift`) and several `requested` rows on `builder/lesson-cover` and `builder/lesson-polish`.
- History tables (counts of matches for `MakeReadyUI` or the repo path): WorkItem 3847, BuildState 130, SubjectChatTurn 94, Version 77, MarkdownRef 73, RunReport 72, ChatAction 72, SpecSection 39 and others.

**Code literals.** These are already stale, since they point at the pre-`MakeReadyUI` layout and the removed `capture/`. They are not used at runtime for makeready:
- `packages/importer/src/run.ts:86-93`: importer defaults such as `previewDir: 'iphone/MakeReady/UI2Preview'` and `renderCmd: 'bash capture/runners/iphone/capture.sh …'`.
- `apps/web/src/components/settings/fields.ts:84,90,96,244,252,261,281`: settings-form placeholders only.
- `packages/worker/scripts/record-walk.mjs:24,27-28`: `const REPO = arg('repo', '/Users/lukekeith/www/makeready')` and `capture/fixtures/iphone/ztmp-ui2`.
- `packages/importer/src/legacy/fs-index.mjs:49-50` and `ui2-tokens.mjs:27`: legacy importer paths.
- `scripts/gate-css.mjs:38`: `'/Users/lukekeith/www/makeready/capture/src/styles.css'`.
- `.env:25` `D2M_IMPORT_SOURCE_ROOT` and `.env:26` `D2M_CAPTURE_DATABASE_URL` (importer only).

**Commits into MakeReady and the worker.**
- d2m's server checks a reported sha with `git cat-file` and reads files with `git show <sha>:<file>` in `repoPath` (`projectChanges.ts:418-421, 793`). The fast-lane commit itself is made by the MakeReady session, not by d2m.
- The daemon (`packages/worker/src/daemon.ts:207-217`) runs every executor with `cwd: opts.repo`. `--repo` defaults to the current directory (`packages/worker/bin/agent.ts:24`). `targetSyncCmd` runs with cwd set to the repo root (`screenRelocateExecutor.ts:179`). The capture adapter runs with cwd `settings.repoPath` (`adapters/ios-sim.ts:122,178`).

**Repo-side scripts that d2m calls** (these move with `iphone/` but contain paths):
- `iphone/scripts/makereadyui-sync.rb:25-27`: `repo_root = Pathname.new(__dir__).parent.parent`, then `repo_root.join('iphone/MakeReady.xcodeproj')` and `repo_root.join('iphone/MakeReadyUI')`. Two levels up and `iphone/` are both hard-coded, so this breaks at `packages/iphone/`.
- `iphone/scripts/capture-targets.rb:27-29,165`: the same pattern.
- `iphone/capture/capture.sh:14-15` and `record.sh:24-25` find their root from the script's own directory (`IPHONE_ROOT=$SCRIPT_DIR/..`), so they work wherever they sit.

**Running right now.** pid 15299 is `claude -p /d2m:component:build C-173 --project makeready …` with cwd `/Users/lukekeith/www/makeready`. d2m's `dev-all.mjs` is also up.

## 2. Builder verifier and fleet state

**Regenerated from `.claude/builder.md`:**
- The verifier reads its whole config from builder.md each time (`~/.claude/plugins/cache/claude-builder/builder/6.4.0/scripts/verify/config.mjs:249`).
- Checkout locations come from the repo root: `${root}-verify/co` (`checkouts.mjs:15`).
- The `co/*.setup` files each hold one sha256 of `git ls-files -s -- <setup_inputs>` plus the setup command (`checkouts.mjs:85-89`). Changing `setup_inputs` or `setup` changes the hash, so setup re-runs by itself.
- The `co/{0,1,t0,t1,carry}` checkouts are detached worktrees of the main `.git`, with 1, 0, 0, 0 and 0 uncommitted entries. They follow whatever commit they check out.

**Stored state that carries old paths:**
- **`.builder/verify/known-failures.json`** and **`flakes.json`** use test IDs with the app path built in, for example `"server-vitest::server/src/routes/__tests__/member-lessons.test.ts::…"` and `"iphone-xctest::iphone/EnvironmentIdentitySwitchTests.swift::…"`. known-failures has 67 `server/` IDs and 3 `iphone/` IDs, keyed by target (`main` has 16; `feature/invites`, `master-search`, `program-lesson-add-activity`, `text-activity` and `memo` have the rest). flakes.json has 7 `server/` and 1 `iphone/`.
- **`results.jsonl`** (312 MB) has the same ID format.
- **`.builder/verify/lines-v2/<sha>/{client-tokenization,iphone-swiftlint}.txt`** (45 shas) hold paths relative to each check's working directory (for example `resources/css/...`), so they don't carry an `iphone/` or `client/` prefix.
- **`.builder/fleet/fleet.json:7`** has `"worktree": "/Users/lukekeith/www/makeready.fleet/lesson-cover"`; `:110` and `:121` are history notes with `cd server/atlas && ../scripts/atlas.sh …`. `rulings.md:1-4` names `server/src/services/enrollment-sync.ts`, `iphone/MakeReadyCaptureTests/…`, `iphone/MakeReadyUI/Screens/Activities/ActivitiesPlayerScreen.swift` and `server/fixtures/__tests__/…`.
- **`.builder/gates/fast-iphone.json`** is old (2026-10-25) and contains `cd iphone && swiftlint`.
- `serve.log` names `/Users/lukekeith/www/makeready-verify/co/0/iphone`.
- `fleet/archive.jsonl`, `fleet.out` and `fleet/logs/` are history.

**Tracked file the verifier calls:** `scripts/builder-verify.mjs` (root is `dirname(dirname(this file))`). Lines 19-20 (`server/.env`), 39 (`join(root,'server')`), 40 (`join(root,'client')`), 46-49 (`server/scripts/atlas.sh`, `server/atlas/migrations`, `server/atlas`, `server`), 79 (`join(root,'iphone')`), 90 (`'iphone/Debug.xcconfig' … 'iphone/MakeReady/Info.plist'`), 94 and 119.

**Every line in `.claude/builder.md` that names an app path, a cwd, a client port or a command with a path:**
- 11-12 `name: server` / `path: server/`; 15-16 `name: client` / `path: client/`; 19-20 `name: iphone` / `path: iphone/`
- 36 `agent_walk.driver`:
  - "playwright already installed in client/", "walk env on :8102"
  - `xcodebuild -project iphone/MakeReady.xcodeproj …`, `git checkout -- iphone/MakeReady/Info.plist`
  - `iphone/MakeReadyCaptureUITests/AgentWalk.swift`, `ruby iphone/scripts/capture-targets.rb`
  - `xcodebuild test -project iphone/MakeReady.xcodeproj …`
  - `rm iphone/MakeReadyCaptureUITests/AgentWalk.swift && git checkout -- iphone/MakeReady.xcodeproj`
- 39 `copy: client/.env, server/bin/atlas, .mcp.json, scripts/builder-verify.mjs`
- 40 and 41 `setup:` / `sync:` contain `(cd server && npx prisma generate) && (cd client && composer install --no-interaction)`
- 42 `env:` contains `CLIENT_URL="http://localhost:8102"`
- 43 `reset:` contains `(cd server && npm run migrate:apply && npm run db:seed) && if [ -f server/fixtures/index.ts ]; then (cd server && … npm run fixtures:reset); fi`
- 44 `start:` contains `(cd client && npm run build) && (cd client && php artisan serve --port=8102 > ../.builder/walk-client.log 2>&1 &) && cd server && exec npx tsx src/index.ts > ../.builder/walk-server.log`. The `../.builder` parts assume a cwd one level deep.
- 45 `smoke:` has `localhost:8102`; 46 `stop:` has `lsof -ti tcp:8102`
- 52 `setup_inputs: [package-lock.json, client/composer.lock, server/prisma/schema.prisma, scripts/builder-verify.mjs]`
- 57 `inputs: [server/atlas/migrations/**, server/scripts/atlas.sh, server/scripts/ensure-session-table.ts, server/prisma/seed.ts, …]`
- 61-62 `lease: node ../scripts/builder-verify.mjs lease` / `release: node ../scripts/builder-verify.mjs release`. These run with the caller's cwd (`envpool.mjs:126,135`); `../` assumes one level deep.
- 65 `server-vitest … cwd: server`; 66 `client-vitest … cwd: client`; 67 `client-phpunit … cwd: client`; 68 `iphone-xctest … cwd: iphone … args: '-project MakeReady.xcodeproj …'`
- 70-72 `server-types` / `server-fixture-types` / `server-schema`, all `cwd: server`
- 73-75 `client-build` / `client-stories` / `client-tokenization`, all `cwd: client`
- 76 `iphone-swiftlint: { cwd: iphone, run: node ../scripts/builder-verify.mjs swiftlint …}`
- 87 `iphone/capture/`; 109-110 `server/.env`
- 132 `migrations: server/atlas/migrations`; 133-134 `cd server/atlas && ../scripts/atlas.sh migrate …`
- 136 `docker exec makeready-server npx prisma generate`; 137 `docker compose up -d --build`; 139 `docker exec makeready-server npm run fixtures:reset`
- 140 `fixtures_agent_walk: cd server && env … npm run fixtures:reset`
- 143 `server/src`; 144 `cd client && npm run build`
- 152 `server/schema/`, `server/src`; 154 "`swiftlint` runs from `iphone/`"
- 162-163 `client/.claude/`, `server/.claude/`, `iphone/.claude/`, `client/DESIGN_SYSTEM.md`
- 167 `server/schema/`; 190 `server/fixtures/screens/<screen-id>.ts`; 193 `server/fixtures/README.md`
- 202 `server/src`; 204 "client docker `:8001`, server `:3010`, postgres `:5434`, d2m API `:5961`"; 205 "`swiftlint` must run from `iphone/`"
- 207 `server/.env` (named pipe); 208 `:3110`/`:8102`
- 233 `iphone/MakeReadyUI/`, `iphone/capture/`; 254 `iphone/MakeReady/Components/`, `client/ui/`
- 278 `test/setup.ts`, `test/helpers/loopback-listen.ts` (server-relative); 280 `iphone/MakeReadyCaptureTests/ViewRegistry.swift`

**Active right now:**
- `fleet.json` shows `lesson-cover` with `"status": "building"`, run 3, 15% "planned", `pgid 30769`, `"target": "main"`.
- Processes 39037 (`fleet.mjs lesson-cover --into main`) and 30769 (`claude -p /builder:build --path docs/features/lesson-cover …`, cwd the lesson-cover worktree) are alive.
- That run's MCP children use `/Users/lukekeith/www/makeready/client/mcp/client-docs.ts` and `/Users/lukekeith/www/makeready/server/mcp/api-docs.ts`, which come from `.mcp.json:7,27`.

## 3. The three other worktrees

| branch | ahead of main | behind main | merged into main? | uncommitted entries | diff stat | top-level folders |
|---|---|---|---|---|---|---|
| builder/image-fixtures | 2 | 2021 | no | 0 | 4 files, +206/−1 | `iphone` (4) |
| builder/video-captures | 3 | 2023 | no | 0 | 9 files, +1786/−1 | `iphone` (8), `capture` (1) |
| builder/lesson-cover | 12 | 2 | no | 0 | 27 files, +1796/−51 | `server` (16), `iphone` (6), `docs` (5) |

- **image-fixtures** (last commit 2026-10-24): `git cherry` marks both commits `+` (not on main by patch). Its new file `iphone/MakeReadyCaptureTests/CaptureImagePreloadTests.swift` is not on main; `CaptureEnvironment.swift` is.
- **video-captures** (last commit 2026-10-13): all 3 commits are `+`. But `iphone/MakeReadyCapture/RecordingJob.swift`, `CaptureSession.swift`, `iphone/MakeReadyCaptureUITests/RecordingRunner.swift` and `iphone/capture/record.sh` exist on main, so most of this work seems to have landed through other commits. Its `capture/runners/iphone/record.sh` is not on main.
- **lesson-cover** is the live fleet feature described in section 2.
- In `fleet.json`, only lesson-cover has an entry; image-fixtures and video-captures are not found there.
- Stray directories that are not git worktrees: `/Users/lukekeith/www/makeready.fleet/ui2-groups-edit` (1.3M, holding `client`, `twilio`) and `.../video-naming` (164K, `client/storage`, `twilio`).

## 4. Docker containers

| container | state | bind mounts | compose working_dir / config_files |
|---|---|---|---|
| makeready-server | Up 2 hours | `/Users/lukekeith/www/makeready/server/{src,prisma,atlas,fixtures,package.json}` → `/app/...`; the generated Prisma client is an anonymous volume | `/Users/lukekeith/www/makeready` / `docker-compose.yml`, `docker-compose.override.yml` |
| makeready-client | Exited 3 months ago | `/Users/lukekeith/www/makeready/client/{resources,routes,vite.config.js,app,config}`, plus `/Users/lukekeith/www/makeready/capture/fixtures/client` → `/var/www/html/capture` | same as server |
| makeready-s3mock | Up 17 hours | none | `/Users/lukekeith/www/makeready.fleet/lesson-polish` (this directory no longer exists) / its `docker-compose.yml` and override |
| makeready-dev-images | Up 6 days | named volume `makeready_makeready_dev_images` | `/Users/lukekeith/www/makeready` |
| makeready-postgres | Up 6 days | named volume `makeready_makeready_postgres_data` | `/Users/lukekeith/www/makeready` / `docker-compose.yml` |
| makeready-test-db | Up 6 days | anonymous volume | no compose labels |

So the containers bound to `./server` or `./client` are `makeready-server` (running) and `makeready-client` (stopped). The tracked compose files that set this up are `docker-compose.yml:49,55-59,62` (`./server`) and `:86,93-98` (`./client`), plus `docker-compose.override.yml:15` (`./client/vite.config.js`).

## 5. Other path-bound config

**Memory files** in `/Users/lukekeith/.claude/projects/-Users-lukekeith-www-makeready/memory/`:
- `MEMORY.md:15`: "lint from iphone/"
- `project_d2m_build_gotchas.md:3` ("only resolves from iphone/") and `:12` ("the baseline is `iphone/.swiftlint-baseline.json`. Run it from `iphone/`.")
- `project_local_server_topology.md:14` (`runners/client/capture.mjs`), `:15` (`server/src`, `server/prisma`), `:18` (`server/src/**`), `:21` (`server/.env`)
- `project_device_local_testing.md:16` (`server/.env`), `:18` (`git checkout iphone/MakeReady/Info.plist`)
- `project_member_rebuild_scope.md:3` ("legacy client/ is leaving the repo"), `:15` (`client/` to `~/www/makeready-legacy/`), `:20` ("`server/` vs `packages/server/`")
- `project_content_cutover.md:10` (`server/atlas/cutover/20261107233000_text_activity_cutover.sql`)
- `feedback_samples_supported_only.md:11` (`server/fixtures`)
- `project_local_test_db.md:16` ("`npm run lint` in server/")
- `project_semantic_bible_search.md:10` (`server/data/pericopes-web.json`), `:25` (`server/Dockerfile`), `:27` (`client/docker-compose.test.yml`)
- `project_study_sync.md:12` (`client/resources/js/islands/leader-app/`)
- `reference_figma_mobile_file.md:12` (`/client/resources/views/components`, `/iphone/MakeReady/Components`)
- `reference_phone_watch.md:13` (`iphone/.claude/CLAUDE.md`)

**`.claude/settings.json`** has no paths and no hooks; it only has `enabledPlugins` and `extraKnownMarketplaces`.

**`.claude/settings.local.json`** has no hooks. It has 475 `allow` rules, of which 104 lines mention server, client or iphone. They are all one-off Bash rules, for example:
- `:106` `"Bash(ls /Users/lukekeith/www/makeready/client/Dockerfile*)"`, `:107` `"Bash(ls /Users/lukekeith/www/makeready/server/Dockerfile*)"`
- `:117` `"Bash(wc -l /Users/lukekeith/www/makeready/server/src/routes/*.ts)"`
- `:203-208` `sed -n … /Users/lukekeith/www/makeready/iphone/MakeReady/...`
- `:409` `"Bash(CAPTURE_FIXTURES_PATH=\"$\\(pwd\\)/fixtures/client\" php ../client/artisan serve --port=8001)"`
- `:427` `"Bash(git -C /Users/lukekeith/www/makeready status --short -- client)"`
- `:469-470` `git … server/atlas/migrations`, `git … add server/schema/schema.yaml …`

It also has `enabledMcpjsonServers: ['shadcn']` and `enableAllProjectMcpServers: true`.

Also related: the git-ignored `.mcp.json:7` points at `/Users/lukekeith/www/makeready/client/mcp/client-docs.ts` and `:27` at `/Users/lukekeith/www/makeready/server/mcp/api-docs.ts`. `iphone/.mcp.json:7,14` names the same two files. Deleting `client/` removes the `makeready-client` MCP server's entry file. Each app's own `.claude/settings*.json` moves with its folder.

## 6. The legacy destination

- `/Users/lukekeith/www/makeready-legacy` does not exist.
- `df -h /Users/lukekeith/www`: `/dev/disk3s1` is 926Gi, with 854Gi used, **23Gi available (98% full)**.
- `/Users/lukekeith/www/makeready/client` is **261M** and **16,473** entries from `find`, including untracked and ignored content. Of those, 1,352 are tracked files; `git status` shows 0 untracked-but-not-ignored.
- `client/node_modules`: **102M**, 1,990 entries.
- `client/vendor`: **80M**, 10,265 entries.
- **`client/.env` exists**: a regular ASCII file, 693 bytes, dated Jun 29 (git-ignored). Other ignored items include `client/database/database.sqlite`, `client/public/build/`, `client/storage/framework/sessions/*`, `client/.mcp.json` and `client/.claude/settings.local.json`.
