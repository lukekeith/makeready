---
name: phone-watch
description: Dev testing watch mode for the owner's plugged-in iPhone — relaunch the installed MakeReady app with its console streaming to a log file, then answer questions about the screen, workflow, errors and network calls the owner is testing by reading that log. Use when the owner says "watch mode", "watch my phone", "what screen am I on", "what just happened on the phone", or asks about something they are doing in the app right now.
---

# phone-watch — follow the owner's phone from this chat

The owner keeps the phone plugged in and tests; this session reads the app's live console and answers
questions about what they are doing. Read-only on the app: starting watch mode relaunches the app that is
already installed — it never builds or installs (those still need the owner's explicit "yes").

## Start

```bash
L=<scratchpad>/phone-console.log; : > "$L"
xcrun devicectl device process launch --terminate-existing --console \
  --device 194BD8EF-9735-59B9-A133-925DC19B1BD1 -e '{"OS_ACTIVITY_DT_MODE":"1"}' \
  com.makeready.app >> "$L" 2>&1
```

Run it with `run_in_background: true`. `OS_ACTIVITY_DT_MODE=1` mirrors `Log.*` (os.Logger) lines to the
console alongside print/NSLog. Tell the owner the app restarted (it returns to its first screen). If the
launch fails with no device, the phone is unplugged or locked — say so and stop. When the background task
exits, the app was closed or crashed: say which (a crash leaves a `MakeReady-*.ips` in
`xcrun devicectl device info files --device <id> --domain-type systemCrashLogs`; copy it with
`devicectl device copy from … --domain-type systemCrashLogs` and read the triggered thread's frames).

## Answering

- **Where am I?** — the last `nav:` lines: `nav: tab calendar`, `nav: calendar → root › activitiesEditor`,
  `nav: section Library`, `nav: overlay video-recorder` (UI2ShellModel, case names only). Map a destination
  to its container under `iphone/MakeReady/UI2/Containers/` and its d2m view under `iphone/MakeReadyUI/`.
  Menus and overlays drawn inside a screen (ActionMenuOverlay, the calendar lesson menu) do not log —
  say so rather than guess.
- **What went wrong?** — `grep -a -iE "error|fail|warn|cancel" "$L" | tail`; `[state]` lines are
  `recordError` calls (context names the screen and action).
- **What did it load or send?** — the Actions' log lines (📚 ProgramActions, 💾 PersistedState, …), and the
  dev server's own log: `docker logs --since 2m makeready-server`.
- Read only the tail you need (`tail -n 80`, `grep -a`); the log grows fast. Quote timestamps so the owner
  can match them to what they did.

## Rules

- Never put a log line containing user data (names, phone numbers, message text) in an outside request.
- A fix found while watching is ordinary work: d2m views go through `check_project_change`; any iPhone
  build, install or commit still needs the owner's explicit "yes".
