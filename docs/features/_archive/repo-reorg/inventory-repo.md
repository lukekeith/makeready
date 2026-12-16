<!-- repo-reorg audit, 2026-12-12. Read-only survey at commit f7d9a62b. Line numbers are as of that commit: re-grep before editing. -->

# Repo-reorg inventory: removing `client/`, moving `server/` and `iphone/` under `packages/`

This was read-only: nothing was edited, built or run. Every path is relative to `/Users/lukekeith/www/makeready` unless it starts with `/`. "PS" means `packages/server` and "PI" means `packages/iphone`.

## Things the spec does not yet cover

1. **Untracked files stay behind.** `git mv` moves tracked files only. These would remain in `server/` and `iphone/` and must be moved by hand:
   - **server:** `.env` (the 1Password mount, whose target path must also be changed in 1Password), `.env.development`, `.env.production`, `.env.staging`, `.env.test`, `bin/atlas`, `certs/` (holds `localhost+2*.pem`), `node_modules/`, `dist/`, `.agents/`, `.mcp.json`, `.claude/settings.local.json`, `.gsd/`, `.bg-shell/`.
   - **iphone:** `Staging.local.xcconfig`, `build/`, `build-device/`, `capture/fixtures/ztmp-ui2`, `.mcp.json`, `.claude/settings.local.json`, `MakeReady.xcodeproj/xcuserdata`, `.agents/`, `.gsd/`.
2. **13 tracked symlinks break.** Each `server/.claude/skills/*` points to `../../.agents/skills/*`, and `server/.agents/` is untracked. They dangle unless `server/.agents/` moves too.
3. **Builder paths that step out of the app folder need one more `../`.** Builder runs the verify lease with the working directory set to the suite's `cwd` (checked in `builder/6.4.0/scripts/verify/envpool.mjs:99-124` and `run.mjs:352-355`). So in `.claude/builder.md`:
   - lines 61, 62 and 76: `node ../scripts/builder-verify.mjs` → `node ../../scripts/builder-verify.mjs`
   - line 44: `../.builder/walk-*.log` → `../../.builder/...`
4. **Server code that reaches the repo root** with a fixed number of `../`:
   - `fixtures/__tests__/reset-workflow.test.ts:8` fails the `server-vitest` suite.
   - `test/helpers/invitations-migration-db.ts:43-47` fails a verifier gate.
   - Three more fail silently and fall back to a default.
5. **`.claude/scripts/list-ui2-refs.mjs:238`.** `'iphone/MakeReadyUI'` is guarded by `existsSync`. After the move it silently reports no UI 2.0 component as built.
6. **Workspaces glob.** If `workspaces` becomes the glob `"packages/*"`, `scripts/restore-workspace-deps.mjs:22-23` does `join(root, ws, 'package.json')` on the literal glob and silently checks nothing. Use the explicit `"packages/server"`, or make the script expand globs.
7. **`package-lock.json` must be regenerated in the same commit.** `npm ci` at the repo root (`reset-staging-fixtures.yml:97`, `builder-verify.mjs:38`, builder setup) fails if the lockfile still lists `client` and `server`.
8. **Railway CLI links are stored per folder.** `~/.railway/config.json` links `/Users/lukekeith/www/makeready/{server,client,iphone,capture}` and the repo root. `packages/server` will be unlinked, so `railway variables` in `.claude/commands/dev-sync.md:33` falls back to asking.
9. **History across the rename.** `.claude/skills/release/SKILL.md:73-75` runs `git diff --name-only <promoted sha> HEAD -- server/...`. Across the move, pointing it at `packages/server/atlas/migrations` reports every migration as new. Point the first post-move run at both old and new paths, or use `-M`. The `git log -- iphone/MakeReady/` windows in the progress/release-notes commands (A2) have the same problem.
10. **d2m-built views hold absolute paths.** Three views under `iphone/MakeReadyUI/Screens/` contain `file:///Users/lukekeith/www/makeready/iphone/capture/fixtures/preview-images/...`. They are d2m-owned, so they must be changed through `check_project_change` (see C).

---

## A. Tracked files outside `client/`, `server/`, `iphone/`, `docs/`

### A1. Build, CI and runtime config

**`.github/workflows/build-api-image.yml`**
- :26 `'server/**'` → `'packages/server/**'`
- :61 `context: server` → `context: packages/server`
- :62 `file: server/Dockerfile` → `file: packages/server/Dockerfile`
- :3 comment "mirrors build-web-image.yml" → reword

**`.github/workflows/build-web-image.yml`** — delete the whole file (D3).

**`.github/workflows/ci.yml`**
- :8 and :14 `'client/**'` → delete
- :7 and :13 `'server/**'` → `'packages/server/**'`
- :9 and :15 `'iphone/**'` → `'packages/iphone/**'`. Note that ci.yml has no iPhone job, so this filter only re-runs the server jobs.
- :25-132 (`client-test`, `client-docker`, including `working-directory: client` at :32/:84, `client/vendor` :52, `client/composer.lock` :53, `client/node_modules` :59, `client/package-lock.json` :60, :96 and `context: client` :102) → delete
- :141, :166, :250, :298 `working-directory: server` → `packages/server`
- :321 `path: server/dist/` → `packages/server/dist/`

**`.github/workflows/backfill-bible-search.yml`**
- :31 `working-directory: server` → `packages/server`
- :42 comment "(server)" → update

**`.github/workflows/reset-staging-fixtures.yml`**
- :62 `working-directory: server` → `packages/server`
- :66 and :96 `working-directory: .` stay. :97 `npm ci` at the root needs the regenerated lockfile.

**`.github/workflows/promote.yml`** has no folder paths. The web image is covered in E/F.

**`docker-compose.yml`**
- :49 `context: ./server` → `./packages/server`
- :55-59 `./server/{src,prisma,atlas,fixtures,package.json}` → `./packages/server/...`
- :62 `./server/.env` → `./packages/server/.env`
- :71 comment "server/.env" → update
- :84-107 `client:` service (`./client` :86, mounts :93-96, `./client/.env` :98) → delete
- :68 `CLIENT_URL: http://localhost:8000` → leave (D9)

**`docker-compose.override.yml`**
- :1-2 comment about the client port → delete or reword
- :8-23 `client:` block (including `./client/vite.config.js` :15) → delete
- :4-7 `server: CLIENT_URL: http://localhost:8001` → leave (D9). It will point at nothing locally.

**`package.json`**
- :5-8 `"workspaces": ["client","server"]` → `["packages/server"]` (explicit; see point 6 above)
- :10 `dev` (runs `dev:client`) → delete, or make it `npm run dev:server`
- :12 `dev:client` → delete
- :13 `dev:server` `--workspace=server` → `--workspace=packages/server`
- :14 `storybook`, :15 `build-storybook`, :17 `build:client`, :19 `build:preview` → delete. :19 already calls a missing `scripts/copy-preview-bundle.sh`.
- :18 `build:server` `--workspace=server` → `--workspace=packages/server`
- :23 `clean` → `rm -rf node_modules packages/server/node_modules packages/server/dist`
- :22 `ios:build-check` stays.

**`package-lock.json`** has workspace entries that must be regenerated with `npm install`:
- :11-14 `"workspaces": ["client","server"]`
- :22 `"client": {`
- :8798-8800 `"node_modules/client"` with `"resolved": "client"`
- :12725-12726 `"node_modules/makeready-server"` with `"resolved": "server"`
- :17481 `"server": {`
- 39 nested `client/node_modules/` and `server/node_modules/` keys

The local `node_modules/client -> ../client` and `node_modules/makeready-server -> ../server` symlinks will break until reinstall.

**`tsconfig.json`**
- :29 `"include": ["client/src","server/src","ui","util","shared"]`
- :31-32 references `./client` and `./server`

Recommend deleting the file: `ui/`, `util/` and `shared/` don't exist and no script uses it. Otherwise → `["packages/server/src"]` and `{ "path": "./packages/server" }`.

**`.mcp.json`** (git-ignored, so it is not part of the commit and must be edited on disk)
- :3-9 `makeready-client` → delete (D11)
- :27 `/Users/lukekeith/www/makeready/server/mcp/api-docs.ts` → `.../packages/server/mcp/api-docs.ts`
- :37 `D2M_CONFIG .../makeready/.d2m.json` → unchanged

**`.railwayignore`**
- :2 `iphone/` → `packages/iphone/`
- :3 `client/` → delete
- :6 `server/.hf-cache/` → `packages/server/.hf-cache/`

**`.gitignore`**
- :26-35 Client block (`client/.histoire/`, `client/public/*`, `client/storage/*`, `client/vendor/`) → delete
- :41-47 `server/...` → `packages/server/...`
- :52-80 `iphone/...` (all 29 lines, including the `!iphone/default.*` lines) → `packages/iphone/...`
- :106 `iphone/capture/fixtures/ztmp-*/` → `packages/iphone/...`
- :109 `iphone/Staging.local.xcconfig` → `packages/iphone/...`
- :82-84 empty "Capture" header → delete
- Consider adding `build-device/`. It shows as untracked today.

**`.d2m.json`** — no path (`"api": "http://localhost:5961"`). Unchanged.

**`Dockerfile.storybook`** — delete (D11). It copies a root `histoire.config.ts` and `resources/` that are client files.

**`run-iphone.sh`**
- :6 `cd iphone && ./run-simulator.sh "$@"` → `cd packages/iphone && ...`

### A2. `scripts/` and `.claude/` executables and gates

**`scripts/builder-verify.mjs`**
- :10 comment "client Vite" → update
- :19 `join(root, 'server', name)` → `'packages/server'`
- :20 message `server/${name}` → `packages/server/${name}`
- :39 `join(root, 'server')` → `'packages/server'`
- :40 `composer install` in `join(root,'client')` → delete
- :46 `server/scripts/atlas.sh`, `server/atlas/migrations`, `server/atlas` → `packages/server/...` (3 places)
- :47 and :49 `join(root, 'server')` → `'packages/server'`
- :79 and :94 `join(root, 'iphone')` → `'packages/iphone'`
- :90 watched list `iphone/Debug.xcconfig`, `iphone/Release.xcconfig`, `iphone/Staging.xcconfig`, `iphone/MakeReady.xcodeproj`, `iphone/MakeReady/Info.plist` → `packages/iphone/...`
- :119 `'iphone/MakeReady/Info.plist'` → `'packages/iphone/MakeReady/Info.plist'`

**`scripts/ios-build-check.sh`**
- :43 `IPHONE_DIR="$REPO_ROOT/iphone"` → `"$REPO_ROOT/packages/iphone"`

**`scripts/restore-workspace-deps.mjs`**
- :4-6 comments ("`cd client && npm ci`", "server-only package", "`cd server`") → reword
- :22-23 the glob problem (point 6 above)

**`scripts/dev-all.sh`**
- :2-3 comment "website + /admin client :8001"
- :10 `docker compose up -d` stays
- :12-20 start `npm run dev --prefix capture`, but `capture/` no longer exists

→ delete the file and the root `dev:all` script (package.json :11), or cut it to `docker compose up -d`.

**`scripts/sync-production.sh`** — no paths. Unchanged.

**`.claude/scripts/list-ui2-refs.mjs`**
- :238 `const previewDir = 'iphone/MakeReadyUI'` → `'packages/iphone/MakeReadyUI'`

**`.claude/builder.md`**
- :11-14 the `server` app, :12 `path: server/` → `packages/server/`
- :15-18 `client` app → delete
- :20 `path: iphone/` → `packages/iphone/`
- :36 `agent_walk.driver`:
  - "WEB items — … playwright already installed in client/ … :8102" → delete the WEB clause
  - `iphone/.claude/CLAUDE.md` → PI
  - `-project iphone/MakeReady.xcodeproj` (×2) → PI
  - `git checkout -- iphone/MakeReady/Info.plist` → PI
  - `iphone/MakeReadyCaptureUITests/AgentWalk.swift` (×2) → PI
  - `ruby iphone/scripts/capture-targets.rb` → PI
  - `git checkout -- iphone/MakeReady.xcodeproj` → PI
- :39 `copy: client/.env, server/bin/atlas, ...` → `copy: packages/server/bin/atlas, .mcp.json, scripts/builder-verify.mjs`
- :40-41 `setup` and `sync`: `(cd server && ...)` → `(cd packages/server && ...)`; drop `(cd client && composer install ...)`
- :42 `CLIENT_URL="http://localhost:8102"` → leave (D9) or drop
- :43 `reset`: `(cd server && ...)` (×2) and `[ -f server/fixtures/index.ts ]` → `packages/server`
- :44 `start` → `mkdir -p .builder && cd packages/server && exec npx tsx src/index.ts > ../../.builder/walk-server.log 2>&1`, dropping both client parts
- :45 `smoke`: `curl ... localhost:8102` → delete that clause
- :46 `stop`: `lsof ... tcp:8102 ...` → delete that clause
- :52 `setup_inputs: [package-lock.json, client/composer.lock, server/prisma/schema.prisma, ...]` → drop composer.lock; `packages/server/prisma/schema.prisma`
- :57 `inputs: [server/atlas/migrations/**, server/scripts/atlas.sh, server/scripts/ensure-session-table.ts, server/prisma/seed.ts, ...]` → `packages/server/...`
- :61-62 `node ../scripts/builder-verify.mjs lease|release` → `node ../../scripts/...`
- :65 `cwd: server` → `cwd: packages/server`
- :66-67 `client-vitest`, `client-phpunit` → delete (D12)
- :68 `cwd: iphone` → `cwd: packages/iphone`
- :70-72 `cwd: server` (×3) → `packages/server`
- :73-75 `client-build`, `client-stories`, `client-tokenization` → delete
- :76 `cwd: iphone, run: node ../scripts/...` → `cwd: packages/iphone, run: node ../../scripts/builder-verify.mjs swiftlint`
- :81-87 prose ("four apps", `client` consumer, `iphone/capture/`) → rewrite; `packages/iphone/capture/`
- :102 "client tokenization" → drop
- :109-110 `server/.env` → `packages/server/.env`
- :113 "PHPUnit uses …" and :120 "PHP/Composer" → drop
- :132 `server/atlas/migrations`, `server/schema/*.yaml` → PS
- :133-134 `cd server/atlas && ../scripts/atlas.sh` → `cd packages/server/atlas && ../scripts/atlas.sh` (the `../scripts` stays: it is inside the app)
- :136 comment `server/.env` → PS
- :140 `fixtures_agent_walk: cd server` → `cd packages/server`
- :143 `server/src` → PS
- :144 "Rebuild the client (`cd client && npm run build`)" → delete
- :152 `server/schema/` → PS
- :153 Client constraint line → delete
- :154 "`swiftlint` runs from `iphone/`" → PI
- :162-163 `client/.claude/`, `server/.claude/`, `iphone/.claude/`, `client/DESIGN_SYSTEM.md` → PS and PI only; drop the client entries. `.project/ARCHITECTURE_SPEC.md` doesn't exist.
- :167 `server/schema/` → PS
- :174-179 `**client**` house rules → delete
- :190 and :193 `server/fixtures/...` → PS
- :202 `server/src` → PS
- :204 "client docker `:8001`" → drop
- :205 "from `iphone/`" → PI
- :207 `server/.env` (×2) → PS
- :208 `:8102` → drop
- :220 "Web component / page / store" row → delete
- :232-233 `iphone/MakeReadyUI/`, `iphone/capture/` → PI
- :254 `iphone/MakeReady/Components/` or `client/ui/` → PI; drop client
- :280 `iphone/MakeReadyCaptureTests/ViewRegistry.swift` → PI

**`.claude/CLAUDE.md`** (D10)
- :7 "Four apps (client, server, iphone, capture)" → "two apps (server, iphone) under packages/"
- :17-20 the `/client`, `/server`, `/iphone`, `/capture` list → `packages/server`, `packages/iphone`
- :25-30 data-flow diagram (Browser → Client, Capture Tool) → rewrite
- :34 `(/server)` → PS
- :44-54 Client section → delete
- :56 `(/iphone)` → PI
- :58 "Mirrors admin/leader functionality from client" → reword
- :66-72 Capture section → delete
- :78-88 impact table (client and capture rows/columns) → rewrite
- :97-99 `/component`, `/page`, `/store` (client) → delete
- :126, :135-136 "server + client + iphone", "client ∥ iphone" → reword
- :161 `iphone/MakeReadyUI` → `packages/iphone/MakeReadyUI`
- :172-206 folder tree (client/, server/, iphone/, capture/) → rewrite with `packages/`
- :212 `.project/ARCHITECTURE_SPEC.md` (missing file); :215-216 `client/DESIGN_SYSTEM.md`, `client/ICONS.md` → delete

**`.claude/settings.json`** — no paths. Unchanged.

**`.claude/settings.local.json`** (untracked, globally ignored) — 97 lines with stale allowlist paths, for example :43 `Bash(./run-iphone.sh:*)`, :106-111, :127, :200-482. They are only allowlist rules and harmless; 5 lines name `makeready-client`.

**`.claude/commands/`**
- **`api.md`**: :25, :46, :126, :135, :146, :165, :276, :287-288, :304, :335-337 `server/...` → PS. :161, :222, :348 `cd server` → `cd packages/server`.
- **`architect.md`**: :19, :36, :45, :94, :141, :225-226, :259 (all `client/src/...`) → web-only; delete the command or mark it legacy.
- **`boot.md`**: :8, :77, :330 → web-only. Delete or leave as a generic template.
- **`component.md`**: :3, :19-20, :30, :92, :97, :130, :135, :139, :152, :158-161, :170-172 → web-only; delete.
- **`page.md`**: :3, :24, :26, :79, :96, :101, :105, :118 → web-only; delete.
- **`store.md`**: :22, :76, :134, :261-263, :271, :287, :401-403 → web-only; delete.
- **`phone-verification.md`**:
  - :26, :31, :38 `server/.env*`; :49, :147, :454, :456-457 `server/src/...` → PS
  - :156 `cd server` → `cd packages/server`
  - :222, :316, :424 `client/src/...` → delete the client half
- **`postman.md`**: :14 `server/src/routes/` → PS.
- **`iphone.md`**:
  - :16 `/Users/lukekeith/www/makeready/iphone/`, :24 `/iphone/MakeReady/`, :65 `iphone/MakeReady.xcodeproj/...`, :99, :120, :138, :157 (absolute `.../iphone`), :273 → PI
  - :251, :298, :421 `server/...` → PS
  - :418 `npm run dev --prefix server` → `--prefix packages/server`
  - :478-481 absolute server and iphone paths → `/Users/lukekeith/www/makeready/packages/{server,iphone}/...`
- **`rebuild-iphone.md`**: :15 `/Users/lukekeith/www/makeready/iphone` → `.../packages/iphone`.
- **`dev-sync.md`**: :33 `cd /Users/lukekeith/www/makeready/server && railway variables ...` → `.../packages/server` (and re-link Railway there); :38 prose.
- **`dev-start.md`**:
  - :3 "web client" → drop
  - :35 `makeready-client` (port 8000) → delete
  - :45-48 web client check → delete
  - :51-56 Capture Comparison System / `/capture-start` (no longer exists) → delete
  - :64 Web Client row → delete; :66 "+ `makeready_capture`" → drop
  - :68-70 Compare UI, Capture API, `/_capture` rows → delete
  - :74 `makeready-capture` MCP → delete
  - :82 `lsof -ti:8000` → delete
- **`dev-stop.md`**, **`deploy.md`**, **`monitor-ci.md`** — repo-root `cd` only. Unchanged.
- **`iphone-release-notes.md`**: :33 `git log ... -- iphone/MakeReady/` → `packages/iphone/MakeReady/` (pass both paths for the first post-move window); :41 "client/Laravel/Vue" → drop.
- **`progress-archive.md`**: :27 and :32 `iphone/MakeReady/...` → PI; :34 drop client wording.
- **`progress-archive-summary.md`**: :28 → PI; :44 → drop.
- **`ui2-component-build.md`**:
  - :2, :118-119, :122-124, :130, :154, :176, :247, :284, :305, :356, :361, :363, :405, :451, :481 `iphone/...` → PI
  - :512 `ruby iphone/scripts/makereadyui-sync.rb` → `ruby packages/iphone/scripts/...`
  - :529 `cd iphone && swiftlint` → `cd packages/iphone && swiftlint`
  - :553 → PI
  - :538, :579, :591 `capture/...`, `runners/iphone/capture.sh` are already stale (the `capture/` tool was removed).
- **`ui2-component-delete.md`**: :60, :119-120, :183, :209 → PI; :185 `cd iphone` → `cd packages/iphone`; :210 "Never `client/`" → drop.
- **`ui2-component-merge.md`**: :133, :175, :177, :248, :287 → PI; :289 "Never `client/`" → drop.
- **`ui2-component-update.md`**: :45, :61, :122 → PI.
- **`ui2-component.md`**: :38 → PI.
- **`ui2-resolve.md`**: :14, :182, :186, :218 → PI; :150 `cd iphone` → `cd packages/iphone`; :223 "Never touch `client/`" → drop.
- **`ui2-screen.md`**: :25-26 "No edits to `client/`, `server/`, `iphone/`, `capture/`" → `packages/server/`, `packages/iphone/`; :33 → PI.
- **`version-increment.md`**: :12, :19-24 (six `iphone/...` version files) → PI.

**`.claude/skills/`**
- **`release/SKILL.md`**:
  - :38, :55, :57-59 `iphone/...` → PI
  - :73-75 `git diff ... -- server/atlas/migrations`, `-- server`, `-- client` → PS, plus the rename caveat (point 9); drop the client line
  - :80-81, :88-89 Web promotion logic → API only
  - :66 "`Build Web Image` run" → drop
  - :119 `cd iphone` → `cd packages/iphone`
  - :131 `-exportOptionsPlist ../.claude/skills/release/ExportOptions.plist` → `../../.claude/...`
  - :142-144 `git add iphone/...` (6 paths) → PI
  - :150 "no server or client code" and :158 "API / Web" → reword
  - :3 description "(and Web when it changed)" → drop
- **`phone-watch/SKILL.md`**:
  - :23 `cd iphone` → `cd packages/iphone`
  - :24 `-derivedDataPath ../build-device` → `../../build-device` (or move `build-device/`)
  - :25 `cd .. && git checkout iphone/MakeReady/Info.plist` → `cd ../.. && git checkout packages/iphone/MakeReady/Info.plist`
  - :60 and :64 → PI
- **`audit-iphone-score/SKILL.md`**: :8 `/iphone/MakeReady` → PI; :35 `cd iphone && swiftlint` → `cd packages/iphone && ...`.
- **`animation-debug/SKILL.md`**: :8, :36, :114, :120 → PI.
- **`ios-error-surface/SKILL.md`**: :8 → PI.
- **`nav-route/SKILL.md`**: :8 → PI.
- **`present-overlay/SKILL.md`**: :9 → PI.
- **`push-page/SKILL.md`**: :8 → PI.
- **`transition-review/SKILL.md`**: :8 and :12 → PI.
- **`monday-ticket/SKILL.md`**: :8 (monorepo description listing `client/`), :62 (`client/` or `iphone/`), :64 (`iphone/MakeReady/Pages/...`), :65-66 (`client/resources/js/...`) → PI; drop or redirect the client paths to the legacy copy.
- **`monday-review/SKILL.md`**: :38 "check `client/` ... and `iphone/`" → PI; client → legacy copy or drop.
- **`monday-resolve/SKILL.md`**: :36 "server/schema change" is prose and can stay; :49 "client: its build" → drop.
- **`monday-list/SKILL.md`** — no hits.
- **`release/ExportOptions.plist`** — no paths.

**`.claude/README.md`** — only `../SUB_AGENT_STRATEGY.md`-style links. Unchanged.

### A3. Root docs and the rest of the root

**`README.md`**
- :9 `client/` and :18 `server/` in the tree → rewrite
- :154, :157 `server/src/routes/` → PS
- :181 `client/src/components/ui/` → delete
- :198 "Create `client/.env`" → delete
- :204 `server/.env` → PS

**`GETTING_STARTED.md`**
- :75, :79-80, :85, :90, :111, :115, :149, :213, :249, :251, :275 `client/...` → delete
- :185, :188, :203, :250 `server/src/...` → PS
- :228 and :237 tree → rewrite
- :264 "Create `iphone/` directory" → PI

**`ARCHITECTURE_COMPLIANCE.md`** — :13, :46, :113, :178, :227, :302 (`client/`) and :53, :179 (`server/`). This is a historical React-era doc and is web-centric; delete it, or leave it as is.

**`SUB_AGENT_STRATEGY.md`** — :37, :47, :220, :224 `client/src/...`. Web-only; delete or leave.

**`GOOGLE_OAUTH_SETUP.md`** — no folder paths. Unchanged.

**`.project/`** (D10 names it as updated)
- **`ACTIVITIES.md`** has real paths:
  - :24, :185-191, :222 `server/...` → PS
  - :25, :138, :152, :197-203 `client/...` → drop
  - :26, :163, :171, :209-213 `iphone/...` → PI
- **`MONOREPO_GUIDE.md`**: :9, :20, :54, :73-74, :109-110, :129-132, :223-225 (workspaces list `"client","server","iphone"`), :389, :392, :407, :410, :440, :443, :504-505, :531.
- **`SUMMARY.md`**: :45, :58-60, :141 (`"workspaces": ["client","server"]`), :160, :217, :220, :230, :233, :243, :246.
- **`QUICKSTART.md`**: :149, :164, :166-167, :198.
- **`README.md`**: :110, :117.
- **`GIT_MULTI_REPO.md`**: :7-9, :29-31, :42-54, :142, :151-152, :373-379. It describes an obsolete multi-repo setup.
- **`TAILWIND_SHADCN_SETUP.md`**: :99, :116, :211, :253, :351-352, :365.
- **`PACKAGE_LIST.md`** :52-81, **`setup-architecture.sh`** and **`.project/.claude/commands/{page,store}.md`** use the generic template path `app/client/...`, not this repo's `client/`. No change needed.
- `.project/ARCHITECTURE_SPEC.md` is referenced by CLAUDE.md and builder.md but does not exist.

**No hits:** `postman/`, `twilio/`, `resources/`, `assets/`, `library/` (git-ignored), `_md/`, `screenshots/`, `ss` (a pngpaste script, no paths).

**Untracked tool folders:**
- `.agents/skills/ios-build-check/SKILL.md`: :62 "Working directory: `iphone/`", :72 and :87 `cd iphone` → PI.
- `.gsd/CODEBASE.md`: a generated index with 461 references (regenerate or ignore). `.gsd/exec/*.stdout` are logs.
- `.superpowers/`, `.bg-shell/` (`[]`) and `.artifacts/` (empty) have no hits.

---

## B. Inside `server/`

**Survive the move unchanged** (all paths are relative to the app):
- `package.json` scripts, including `cd atlas && ../scripts/atlas.sh`
- `Dockerfile` and `Dockerfile.dev` (they use the build context only) and `.dockerignore`
- `railway.toml`; there is no `nixpacks.toml`
- `.railway/deploy.sh`, `docker-compose.local.yml`
- `atlas/atlas.hcl` (`file://migrations`, `file://.schema.hcl`) and `scripts/atlas.sh` (`$(dirname)/..`)
- `prisma.config.ts`, `tsconfig.json`, `fixtures/tsconfig.json`, `vitest.config.ts`
- `mcp/api-docs.ts` (`__dirname/../src`)
- `scripts/schema/*` (`../../schema`, `../../seeds`, `../../atlas`, `../../prisma`)
- `src/scripts/embed-bible.ts` and `src/scripts/generate-pericopes.ts` (`../../data`)
- `src/services/push-notification.ts:55` (`../../` resolves to the server folder)
- `test/helpers/master-search-db.ts:43,55`
- All `bible-flow-conversion-cases.json` readers, which use `./fixtures/` or `../../../test/fixtures/`, all inside the app

**Must change:**
- `fixtures/__tests__/reset-workflow.test.ts:8` — `join(FIXTURES_DIR, '../../.github/workflows/reset-staging-fixtures.yml')` → `'../../../.github/...'`. `FIXTURES_DIR` is `server/fixtures` (`fixtures/runner.ts:30`). This is a hard test failure in `server-vitest`.
- `test/helpers/invitations-migration-db.ts:43-47` — `const repoPath = 'server/atlas/migrations'`, then `git ls-tree ... { cwd: \`${server}..\` }` and `git show HEAD:${path}`. `HEAD:` paths are read from the repo root, so after the move use cwd `${server}../..` and repoPath `'packages/server/atlas/migrations'`, or derive the repo root with `git rev-parse --show-toplevel`. Hard failure in the invitations verifier gate.
- `fixtures/refresh-images.ts:15` — `path.resolve(IMAGE_DIR, '../../../.d2m.json')` → `'../../../../.d2m.json'`. Fails silently: it falls back to `http://localhost:5961`, which is the same value today.
- `scripts/media-makeready-import.ts:23` — `path.resolve(import.meta.dirname, '../../.d2m.json')` → `'../../../.d2m.json'`. Fails silently the same way.
- `src/routes/public.ts:593` — `path.join(__dirname, '../../../assets/makeready-logo-qr.png')` (root `assets/`) → `'../../../../assets/...'`. Fails silently: the QR code is made without its logo. It already misses in the Docker image.
- `.claude/CLAUDE.md`:
  - :22-45 "MakeReady Client MCP Server" section (`../client`, `mcp__makeready-client__*` table) → delete (D11)
  - :63 `server/` in the tree → reword
  - :8 `railway link ...` → keep, but run it from `packages/server`
- `.claude/commands/dev.md`:
  - :18, :24, :36, :237 `cd /Users/lukekeith/www/makeready/server` → `.../packages/server`
  - :114 `cd /Users/lukekeith/www/makeready/client && npm run dev` → delete
- `.claude/commands/api.md`: :161 and :338 `cd server` → `cd packages/server`.
- `.claude/docs/groups-client.md:10,12` and `groups-iphone.md:10,12` — stale "copy this to …" notes with absolute and relative app paths → delete or update.
- `.claude/skills/*` — 13 symlinks to `../../.agents/skills/*`; move the untracked `server/.agents/` with them.
- `.claude/settings.local.json` (untracked): 26 lines with stale paths, including `makeready-client` permissions.

**Prose only, optional:**
- `MEMBERSHIP_IMPLEMENTATION_SUMMARY.md:5,384` (`/Users/.../makeready/_md/...` still resolves)
- `RAILWAY_DEPLOYMENT.md:95` ("Choose your `makeready/server` repository")
- `fixtures/README.md:21,260-261,287`, `fixtures/images.ts:20`, `scripts/atlas.sh:2,7` (message text `server/bin/atlas`), `src/services/fixture-access.ts:5`
- `server/.github/workflows/ci.yml` is a nested workflow that GitHub never runs

**Leave:** `atlas/migrations/20260730040000.sql:9`, `20261025120000.sql:4`, `20261104000602_*.sql:2`, `20261107221726_*.sql:3`, `20261209210000_*.sql:2`. These are comments naming `server/...`, inside committed migrations, which must never be hand-edited.

---

## C. Inside `iphone/`

**The Xcode project uses only project-relative paths.**
- `project.pbxproj` has 1078 `sourceTree = "<group>"`, 5 `BUILT_PRODUCTS_DIR`, 1 `DEVELOPER_DIR`, and 1 `SOURCE_ROOT` (`MakeReadyCaptureTests` group at :3432-3433, relative to the project).
- It has no `../` paths and no `/Users`.
- Swift packages are remote URLs (:6921-6938).
- xcconfigs are group-relative (:1723, :2088-2089), and `INFOPLIST_FILE = MakeReady/Info.plist` (:6342).
- Both shell phases `cd "${SRCROOT}"` (:4673, :4689). The only text is the message "see iphone/.swiftlint.yml" at :4673, which is optional to change.
- `viewer-engine-vectors.json` sits at `MakeReady/UI2/Viewer/` and is group-relative.

**Survive unchanged:**
- `MakeReadyCaptureTests/FlowContentTests.swift:44-45` resolves `<parent of iphone>/server/test/fixtures/bible-flow-conversion-cases.json`. It still works because PI and PS stay siblings, but only if `server` moves in the same commit.
- `ProfileStopgapTests.swift:37`, `BiblePassageEditingTests.swift:38-40`, `CaptureRunner.swift:310`, `ViewRegistryKeysTests.swift:16`, `CaptureFixture.swift:2566-2575` (`CAPTURE_ROOT`, else `<iphone>/capture/fixtures`)
- `capture/capture.sh:14-15` and `capture/record.sh:24-25` (computed from the script's own folder)
- `scripts/check-kept-models.sh:4`, `run-simulator.sh`, `.swiftlint.yml`, all xcconfigs, `Info.plist`

**Work unchanged by coincidence, but should change:**
- `scripts/capture-targets.rb:27-29,165`
- `scripts/makereadyui-sync.rb:25-27`
- `scripts/remove-legacy-ui.rb:8-11`

Each uses `repo_root = Pathname.new(__dir__).parent.parent` with `.join('iphone/...')`. After the move `parent.parent` is `packages/`, so `packages/` + `iphone/...` still resolves. Recommend `iphone_root = Pathname.new(__dir__).parent` and dropping the `iphone/` prefix. Messages to update: `capture-targets.rb:202` and `record.sh:56` ("run: ruby iphone/scripts/capture-targets.rb"), plus usage comments `capture.sh:6,9-10`, `record.sh:5` and `makereadyui-sync.rb:4,9,13,36` → `packages/iphone/...`.

**Must change:**
- **d2m-owned, through `check_project_change`:**
  - `MakeReadyUI/Screens/Enrollments/EnrollmentHomeScreen.swift:445,447,449,451`
  - `MakeReadyUI/Screens/Groups/GroupsDetailScreen.swift:737,739,741`
  - `MakeReadyUI/Screens/Programs/StudyProgramHomeScreen.swift:567,569,571,573`

  All are `file:///Users/lukekeith/www/makeready/iphone/capture/fixtures/preview-images/*.png` → `.../packages/iphone/capture/...`. Preview images go blank otherwise. Lines :458, :750 and :580 point into `~/www/d2m`, which is unchanged.
- **`.claude/CLAUDE.md`:**
  - :7 `/Users/lukekeith/www/makeready/iphone/` → `.../packages/iphone/`
  - :9 `iphone/.claude/commands/` → PI
  - :93-95 `iphone/capture/capture.sh`, `iphone/capture/record.sh`, `iphone/capture/fixtures/ztmp-ui2` → PI. These are d2m's `renderCmd`/`recordCmd`, which also live in d2m's project settings (D8).
  - :110 `ruby iphone/scripts/capture-targets.rb` → PI
  - :220 `iphone/.swiftlint-baseline.json` → PI
  - :530 and :545 tree → PI
  - :1042 `iphone/MakeReadyUI/` → PI
  - :1371 `iphone/*.xcconfig` → PI
  - :12 "root `.claude/commands/` (those are for web client)" → reword
- **`.claude/commands/`:** `deploy.md:24` and `rebuild-iphone.md:16` (absolute `.../makeready/iphone`) → `.../packages/iphone`. `qr-code.md:13,102,247,307-308` (`/server/...`) is already wrong; optional.
- **Other `.claude/` docs:** `SWIFTUI_PREVIEW_ERRORS.md:180` (`cd /Users/.../iphone`), `CARD_COMPONENT_REQUIREMENTS.md:858`, `ENVIRONMENT_SETUP_GUIDE.md:38` → PI.
- **`README.md`:** :288 `../client/README.md` → delete; :289 `../server/README.md` still resolves.
- **xcconfig comments:** `Staging.xcconfig:18`, `Debug.xcconfig:26` (`iphone/Staging.local.xcconfig`) → PI.
- **`docs/superpowers/plans/2025-05-13-exegesis-highlight-modal.md`:** :30, :443, :623, :809, :832 (`cd /Users/.../iphone`). Historical; leave.
- **Untracked:** `.mcp.json` (names `client/mcp` and `server/mcp` absolutely); `.claude/settings.local.json` (9 lines).

`project.pbxproj.backup` is tracked but inert.

---

## D. Live builder docs under `docs/features/`

Folder — state — references in SPEC/PLAN/PROGRAM:

- `analytics` — building — 0
- `bible-activity-defaults` — built — 46
- `component-browser` — built — 2
- `enroll-picker-hide-enrolled` — built — 6
- `home-dashboard-data` — verified — 14
- `image-framing-editor` — built — 172
- `invites` — signed-off — 14
- `lesson-cover` — spec — 5
- `media-home-remake` — tier: program (no `state:` line) — 1
- `media-library` — built — 67
- `member-experience` — tier: program (no `state:` line) — 1
- `repo-reorg` — spec — 39
- `state-management` — built — 1
- `tag-categories` — signed-off — 8
- `ui2-component-notes` — built — 2
- `ui2-programs` — built — 61
- `ui2-shell` — built — 141
- `video-activity` — tier: program (no `state:` line) — 0
- `video-polish` — built — 30

**Live folders without a MANIFEST** (reference counts across all their `.md`): activities 16, activity-viewer 24, highlighting 46, countdown-sound 0, memo-tweaks 0, navigation 0, swipe-actions 0.

**`docs/` areas D10 neither updates nor freezes** (files / references): `docs/ui2` 18/38 (live normative contracts, for example `design-system/registry.md`, `preview-build.md`, `screens/*.md`), `docs/capture` 59/68, `docs/ui` 2/11, `docs/calendar` 2/6, `docs/plans` 1/4, `docs/future` 1/2, `docs/parity` 1/1, `docs/superpowers` 1/34. D10 freezes `docs/monday` (53/375), `docs/audit` and `docs/progress`, but `/monday-resolve` treats the dossiers' affected-area paths as its contract.

**`.builder/`** (git-ignored, 3.3 GB, 86 folders): 257 `.md` files and 924 json/jsonl/yml/txt files under 2 MB contain app paths.

---

## E. Things that exist only for the web app

- **Root npm scripts:** `dev` (:10), `dev:client` (:12), `storybook` (:14), `build-storybook` (:15), `build:client` (:17), `build:preview` (:19, which calls a missing script), the client half of `clean` (:23), and `dev:all` (:11, which also calls the missing `capture/`).
- **Root devDependencies:** `shadcn`, `vite-plugin-svgr`. `concurrently` is only used by `dev`.
- **Root files:** `Dockerfile.storybook`, `tsconfig.json` (client/ui/util/shared), `ARCHITECTURE_COMPLIANCE.md`, `SUB_AGENT_STRATEGY.md`, most of `GETTING_STARTED.md`, `README.md` client sections, `.project/TAILWIND_SHADCN_SETUP.md`, `.project/GIT_MULTI_REPO.md`, and the client parts of `.project/*`.
- **`scripts/`:** `dev-all.sh` (whole file); `builder-verify.mjs:40` (composer) and :10 comment; `restore-workspace-deps.mjs` comments. `copy-preview-bundle.sh` doesn't exist.
- **Workflows:** `build-web-image.yml`; `ci.yml` `client-test` and `client-docker` (:25-132); the `promote.yml` Web option and step (:24, :26 "All", :38 `WEB_SERVICE_ID`, :48-91, comments :3-7).
- **Compose:** the `client` service (`docker-compose.yml:84-107`) and the override's `client` block (:8-23).
- **MCP:** `makeready-client` in `.mcp.json` and in the untracked `server/.mcp.json` and `iphone/.mcp.json`; the `server/.claude/CLAUDE.md:22-45` instructions.
- **`.claude` commands:** `component.md`, `page.md`, `store.md`, `architect.md`, `boot.md`, the client half of `phone-verification.md`, the web parts of `dev-start.md`.
- **`.claude` skills:** `release` (Web promote), `monday-*` (client paths).
- **`builder.md`:** the client app row, the five client gates, the WEB walk driver, `:8102` in start/smoke/stop, `client/.env` copy, composer setup, `client/composer.lock` input, Client constraints and house rules, "client docker :8001".
- **Ignore files:** the `.gitignore` client block; `.railwayignore` `client/`.
- **Not removable, external dependency:** `twilio/optin-proof.html:122-125` and `twilio/submission.md:12-15,21,27` cite `app.makeready.org/pages/sms-opt-in`, `/join/group/.../optin`, `/pages/privacy` and `/pages/terms`. These pages are served by the legacy web app, so the A2P/SMS compliance submission depends on the frozen site staying up (D3).

---

## F. How the images are built and promoted

**API image** (`build-api-image.yml`)
- Trigger: `push: branches: [main] paths: - 'server/**' - '.github/workflows/build-api-image.yml'`, plus `workflow_dispatch` (:22-28).
- Image: `IMAGE: ghcr.io/${{ github.repository_owner }}/makeready-api` (:35).
- Build: `docker/build-push-action@v6` with `context: server`, `file: server/Dockerfile`, tags `${{ env.IMAGE }}:${{ github.sha }}` and `:latest`, gha cache (:58-68).
- Staging deploy: through the Railway GraphQL API, `serviceInstanceUpdate(... input:{source:{image:$i}, registryCredentials:...})` then `serviceInstanceDeployV2`, with `STG_ENV_ID: "2175d60b-…"` and `API_SERVICE_ID: "f5dc2315-…"` (:36-37, :94-103).
- The comment at :70-72 reads: "source.image overrides any GitHub source, so staging stops building from the repo and runs the CI image."

**Web image** (`build-web-image.yml`)
- Same shape: `paths: - 'client/**'` (:24), `IMAGE: ghcr.io/${{ github.repository_owner }}/makeready-web` (:33), `context: client` / `file: client/Dockerfile` (:59-60), `WEB_SERVICE_ID: "6cb4987b-…"` (:35).

**`promote.yml`**
- Manual `workflow_dispatch`. `service` options: `Web (app.makeready.org)`, `API (api.makeready.org)`, `All` (:24-26). Requires `confirm == 'promote'` (:45).
- For each selected service it reads the **staging** instance's `source{image}` and points **production** (`PROD_ENV_ID: "47a94190-…"`) at the same image with pull credentials. Then it deploys: Web at :51-91, API at :98-138.
- It does reference the web image, indirectly: it uses `WEB_SERVICE_ID` (:38) and the error at :75 says "Run 'Build Web Image' first".
- It has no repo paths. After `build-web-image.yml` is deleted, the Web/All options would still re-promote whatever image staging Web runs. Remove them to honour D3.
- The comment at :7 reads: "Production has no GitHub source; it only ever runs a published GHCR image."

**Railway root directory and watch paths**
- Nothing in the repo sets a root directory or watch path.
- `server/railway.toml` has `builder = "nixpacks"` and only a commented-out `# [deploy.watchPaths]` / `# paths = [...]` (:24-27).
- `client/railway.toml` has `builder = "dockerfile"`, `startCommand = "/usr/local/bin/entrypoint.sh"`.
- Root `.railwayignore` implies `railway up` was sometimes run from the root.
- Because staging and production both run `source.image` from GHCR, any root-directory setting on the dashboard is overridden. That is inferred from the workflow comments; the dashboard was not checked.
- Railway CLI links exist for `/Users/lukekeith/www/makeready/{,server,client,iphone,capture}` in `~/.railway/config.json`. `packages/server` needs `railway link` again (the command is at `server/.claude/CLAUDE.md:8`).

---

## G. Other things that assume the current layout

- **No git hooks** (`.git/hooks` has only samples). No `.husky`, `Makefile`, `.vscode` or launch configs at the root. `client/.editorconfig` goes with client. `server/.node-version` moves with the app.
- **Worktrees on old paths (D6):**
  - `makeready.fleet/image-fixtures` [builder/image-fixtures]
  - `makeready.fleet/lesson-cover` [builder/lesson-cover]
  - `makeready.fleet/video-captures` [builder/video-captures]
  - `makeready-verify/co/{0,1,carry,t0,t1}` (detached)
  - Uncommitted changes in the main checkout: `iphone/MakeReady.xcodeproj/project.pbxproj`, `MakeReady/Info.plist`, `MakeReadyCaptureTests/{CaptureFixture,ViewRegistry}.swift`, and untracked `MakeReadyUI/CoverPage.swift`, `MakeReadyUI/CoverThemePicker.swift`, `MakeReadyUI/Screens/Fields/EditLessonScreen.swift`. These violate D6 until resolved.
- **d2m (`~/www/d2m`):** its render, record and lint commands (`bash iphone/capture/capture.sh`, lint run from `iphone/`) live in d2m's project settings, which were not readable from files. d2m docs that cite makeready `iphone/...` paths are historical. Its live `designer-live-picks/PLAN.md:4759-5161` uses absolute `/Users/lukekeith/www/makeready/iphone/...`.
- **Claude memory** (`~/.claude/projects/-Users-lukekeith-www-makeready/memory/`), 12 files name the old paths:
  - `MEMORY.md:15`
  - `project_d2m_build_gotchas.md:3,12` (lint from `iphone/`)
  - `project_local_server_topology.md:14-21`
  - `project_device_local_testing.md:16-18` (`server/.env`, `-derivedDataPath ./build-device`)
  - `project_content_cutover.md:10`, `project_local_test_db.md:16`, `feedback_samples_supported_only.md:11`, `project_semantic_bible_search.md:25,27`, `project_member_rebuild_scope.md:15,20`, `reference_phone_watch.md:13`, `project_study_sync.md:12`, `reference_figma_mobile_file.md:12`
- **Local machine state:**
  - Xcode DerivedData and the index are keyed by project path, so the first build is a full rebuild.
  - `build-device/` sits at the root and is untracked; `phone-watch` reaches it with `../build-device`.
  - Docker: the `makeready-server` image must be rebuilt (`docker compose up -d --build`); remove the `makeready-client` container.
- **CI gap:** ci.yml path-filters on `iphone/**` but has no iPhone job.

---

## Code map

### server (moves to `packages/server`)
- `server/fixtures/__tests__/reset-workflow.test.ts:8` — `'../../.github/...'` → `'../../../.github/...'`
- `server/test/helpers/invitations-migration-db.ts:40-47` — `cwd ${server}..` and `repoPath 'server/atlas/migrations'`
- `server/fixtures/refresh-images.ts:15` — `.d2m.json` depth
- `server/scripts/media-makeready-import.ts:23` — `.d2m.json` depth
- `server/src/routes/public.ts:593` — root `assets/` logo depth
- `server/.claude/CLAUDE.md:22-45, 63` — makeready-client MCP section; tree
- `server/.claude/commands/dev.md:18,24,36,114,237` — absolute app paths
- `server/.claude/commands/api.md:161,338` — `cd server`
- `server/.claude/docs/groups-client.md:10,12`, `groups-iphone.md:10,12` — stale copy notes
- `server/.claude/skills/*` (13 symlinks) — need the untracked `server/.agents/` moved
- Untracked to move by hand: `.env*`, `bin/atlas`, `certs/`, `.agents/`, `.mcp.json`, `.claude/settings.local.json`, `node_modules/`

### iphone (moves to `packages/iphone`)
- `iphone/MakeReadyUI/Screens/Enrollments/EnrollmentHomeScreen.swift:445,447,449,451` — absolute `file://` (through d2m)
- `iphone/MakeReadyUI/Screens/Groups/GroupsDetailScreen.swift:737,739,741` — absolute `file://` (through d2m)
- `iphone/MakeReadyUI/Screens/Programs/StudyProgramHomeScreen.swift:567,569,571,573` — absolute `file://` (through d2m)
- `iphone/scripts/capture-targets.rb:27-29,165,202` — `repo_root.join('iphone/...')` (works by coincidence) and message
- `iphone/scripts/makereadyui-sync.rb:4,9,13,25-27,36` — same
- `iphone/scripts/remove-legacy-ui.rb:8-11` — same
- `iphone/capture/capture.sh:6,9-10`, `iphone/capture/record.sh:5,56` — usage and messages
- `iphone/.claude/CLAUDE.md:7,9,12,93-95,110,220,530,545,1042,1371` — paths
- `iphone/.claude/commands/deploy.md:24`, `rebuild-iphone.md:16` — absolute path
- `iphone/.claude/SWIFTUI_PREVIEW_ERRORS.md:180`, `CARD_COMPONENT_REQUIREMENTS.md:858`, `ENVIRONMENT_SETUP_GUIDE.md:38` — paths
- `iphone/README.md:288` — `../client` link
- `iphone/Staging.xcconfig:18`, `iphone/Debug.xcconfig:26` — comments
- `iphone/MakeReady.xcodeproj/project.pbxproj:4673` — lint message text only (optional)
- Untracked to move by hand: `Staging.local.xcconfig`, `capture/fixtures/ztmp-ui2`, `.mcp.json`, `.claude/settings.local.json`, `build/`, `build-device/`

### client
- `client/**` — `git rm -r` after the legacy copy. Nothing outside it imports it. Its `.mcp.json` server, compose service, workflow and gates are listed under root.

### root
- `.github/workflows/build-api-image.yml:3,26,61,62` — paths and context
- `.github/workflows/build-web-image.yml` — delete
- `.github/workflows/ci.yml:7-9,13-15,25-132,141,166,250,298,321` — filters, client jobs, working-directory, artifact
- `.github/workflows/backfill-bible-search.yml:31,42` — working-directory
- `.github/workflows/reset-staging-fixtures.yml:62` — working-directory
- `.github/workflows/promote.yml:3-10,24,26,38,48-91` — Web promotion
- `docker-compose.yml:49,55-59,62,71,84-107` — server paths; client service
- `docker-compose.override.yml:1-2,8-23` — client block
- `package.json:5-8,10,12-15,17-19,23` (and devDeps :27-30) — workspaces and scripts
- `package-lock.json:11-14,22,8798-8800,12725-12726,17481` (+39 nested keys) — regenerate
- `tsconfig.json:29,31-32` — delete or repoint
- `.mcp.json:3-9,27` (git-ignored) — drop client; repoint api
- `.railwayignore:2,3,6`
- `.gitignore:26-35,41-47,52-80,82-84,106,109`
- `Dockerfile.storybook` — delete
- `run-iphone.sh:6` — `cd packages/iphone`
- `scripts/builder-verify.mjs:10,19,20,39,40,46,47,49,79,90,94,119`
- `scripts/ios-build-check.sh:43`
- `scripts/restore-workspace-deps.mjs:4-6,22-23` — comments; glob guard
- `scripts/dev-all.sh` — delete or trim
- `.claude/builder.md:11-20,36,39-46,52,57,61-62,65-76,81-87,102,109-110,113,120,132-136,140,143-144,152-154,162-163,167,174-179,190,193,202,204-205,207-208,220,232-233,254,280`
- `.claude/CLAUDE.md:7,17-20,25-30,34,44-72,78-88,97-99,126,135-136,161,172-206,212,215-216`
- `.claude/scripts/list-ui2-refs.mjs:238` — `previewDir`
- `.claude/skills/release/SKILL.md:3,38,55,57-59,66,73-75,80-81,88-89,119,131,142-144,150,158`
- `.claude/skills/phone-watch/SKILL.md:23-25,60,64`
- `.claude/skills/audit-iphone-score/SKILL.md:8,35`
- `.claude/skills/{animation-debug:8,36,114,120; ios-error-surface:8; nav-route:8; present-overlay:9; push-page:8; transition-review:8,12}/SKILL.md`
- `.claude/skills/monday-ticket/SKILL.md:8,62,64-66`, `monday-review/SKILL.md:38`, `monday-resolve/SKILL.md:49`
- `.claude/commands/iphone.md:16,24,65,99,120,138,157,251,273,298,418,421,478-481`
- `.claude/commands/rebuild-iphone.md:15`, `dev-sync.md:33,38`, `dev-start.md:3,35,45-56,64-74,82`
- `.claude/commands/api.md:25,46,126,135,146,161,165,222,276,287-288,304,335-337,348`
- `.claude/commands/phone-verification.md:26,31,38,49,147,156,222,316,424,454-457`
- `.claude/commands/postman.md:14`
- `.claude/commands/version-increment.md:12,19-24`
- `.claude/commands/iphone-release-notes.md:33,41`, `progress-archive.md:27,32,34`, `progress-archive-summary.md:28,44`
- `.claude/commands/ui2-component-build.md:2,118-130,154,176,247,284,305,356,361,363,405,451,481,512,529,553`
- `.claude/commands/ui2-component-delete.md:60,119-120,183,185,209-210`
- `.claude/commands/ui2-component-merge.md:133,175,177,248,287,289`
- `.claude/commands/ui2-component-update.md:45,61,122`, `ui2-component.md:38`, `ui2-resolve.md:14,150,182,186,218,223`, `ui2-screen.md:25-26,33`
- `.claude/commands/{component,page,store,architect,boot}.md` — web-only; delete
- `README.md:9,18,154,157,181,198,204`
- `GETTING_STARTED.md:75-90,111-115,149,185-203,213,228-251,264,275`
- `.project/ACTIVITIES.md:24-26,138,152,163,171,185-213,222`; `.project/{MONOREPO_GUIDE,SUMMARY,QUICKSTART,README,GIT_MULTI_REPO,TAILWIND_SHADCN_SETUP}.md` (lines in A3)
- `ARCHITECTURE_COMPLIANCE.md`, `SUB_AGENT_STRATEGY.md` — web-only; delete or leave
- `.agents/skills/ios-build-check/SKILL.md:62,72,87` (untracked)
- Outside the repo: `~/.railway/config.json` (re-link `packages/server`), the 1Password `.env` mount target, d2m project settings (D8), and Claude memory files (G)
