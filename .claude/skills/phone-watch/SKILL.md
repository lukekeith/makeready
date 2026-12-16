---
name: phone-watch
description: Dev testing watch mode for the owner's plugged-in iPhone — relaunch the installed MakeReady app with its console streaming to a log file, then answer questions about the screen, workflow, errors and network calls the owner is testing by reading that log. Use when the owner says "watch mode", "watch my phone", "what screen am I on", "what just happened on the phone", or asks about something they are doing in the app right now.
---

# phone-watch — follow the owner's phone from this chat

The owner keeps the phone plugged in and tests; this session reads the app's live console and answers
questions about what they are doing.

## Start

**Already watching?** A live `devicectl … --console` process from this session (`pgrep -f "devicectl
device process launch.*--console"`) means watch mode is on: don't relaunch — the owner would lose their
place. Say so and answer from the log.

**Is the app running?** `xcrun devicectl device info processes --device 194BD8EF-9735-59B9-A133-925DC19B1BD1
| grep -i MakeReady.app`. If it is not running (or not installed), **build, install and start it without
asking** — owner ruling 2026-12-09: "if I run that and my phone is plugged in but the app isn't running,
just build/start the app on my phone". Build from the current checkout:

```bash
cd packages/iphone && xcodebuild -project MakeReady.xcodeproj -scheme MakeReady \
  -destination 'id=00008150-000471E01440401C' -derivedDataPath ../../build-device -allowProvisioningUpdates build
cd ../.. && git checkout packages/iphone/MakeReady/Info.plist   # the build bumps CFBundleVersion
xcrun devicectl device install app --device 194BD8EF-9735-59B9-A133-925DC19B1BD1 \
  build-device/Build/Products/Debug-iphoneos/MakeReady.app
```

A failed build: report the errors and stop. "Unable to find a destination": the phone is unplugged or
locked — say so and stop. The carve-out covers only this build-and-start for watch mode; it never
commits, never archives, and never applies to a build outside `/phone-watch`.

If the app IS running but nothing is watching it, relaunching is the only way to attach the console —
it restarts the app (it returns to its first screen); say so.

**Then attach the console** (the launch starts the app if it isn't running):

```bash
L=<scratchpad>/phone-console.log; : > "$L"
xcrun devicectl device process launch --terminate-existing --console \
  --device 194BD8EF-9735-59B9-A133-925DC19B1BD1 -e '{"OS_ACTIVITY_DT_MODE":"1","MAKEREADY_WATCH":"1"}' \
  com.makeready.app >> "$L" 2>&1
```

Run it with `run_in_background: true`. `MAKEREADY_WATCH=1` turns on `WatchLog` (Utilities/Log.swift) —
the `👁` lines; without it, and in every Release build, they never print. `OS_ACTIVITY_DT_MODE=1` also
mirrors the app's existing `Log.*` (os.Logger) lines to the console. Tell the owner the app restarted (it returns to its first screen). If the
launch fails with no device, the phone is unplugged or locked — say so and stop. When the background task
exits, the app was closed or crashed: say which (a crash leaves a `MakeReady-*.ips` in
`xcrun devicectl device info files --device <id> --domain-type systemCrashLogs`; copy it with
`devicectl device copy from … --domain-type systemCrashLogs` and read the triggered thread's frames).

## Answering

- **Where am I?** — the last `👁` lines (`grep -a "👁" "$L" | tail`): `nav: tab calendar`,
  `nav: calendar → root › activitiesEditor`, `nav: section Library`, `nav: overlay video-recorder`
  (UI2ShellModel), `calendar: mode day`, `calendar: day Wednesday, December 9, 2026`, `menu: lesson menu
  open` / `→ Edit lesson` / `dismissed`, `calendar: event tap ignored (…)`. Map a destination to its
  container under `packages/iphone/MakeReady/UI2/Containers/` and its d2m view under `packages/iphone/MakeReadyUI/`. Other
  screens' in-screen menus and sheets don't report yet — say so rather than guess, and offer to add a
  `WatchLog.note` for the one the owner is testing.
- **Adding watch lines:** only through `WatchLog.note(...)` (never a bare `Log.*`/print for watch
  purposes), from app code under `packages/iphone/MakeReady/` — d2m views stay side-effect free; give them a
  report-only `on…Change` callback (fast lane, `input-added-with-default`) and log in the container.
- **What went wrong?** — `grep -a -iE "error|fail|warn|cancel" "$L" | tail`; `[state]` lines are
  `recordError` calls (context names the screen and action).
- **What did it load or send?** — the Actions' log lines (📚 ProgramActions, 💾 PersistedState, …), and the
  dev server's own log: `docker logs --since 2m makeready-server`.
- Read only the tail you need (`tail -n 80`, `grep -a`); the log grows fast. Quote timestamps so the owner
  can match them to what they did.

## Rules

- Never put a log line containing user data (names, phone numbers, message text) in an outside request.
- A fix found while watching is ordinary work: d2m views go through `check_project_change`; rebuilding
  to put a fix on the phone, and any commit, still need the owner's explicit "yes" — the carve-out above
  is only for starting watch mode when the app isn't running.
