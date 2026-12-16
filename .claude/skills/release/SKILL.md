---
name: release
description: Ship a MakeReady release end to end — pick and apply the right iPhone version, push main, confirm staging is green, promote the API to production with every migration applied, archive the iPhone app and upload it to App Store Connect, then copy the TestFlight "What to Test" notes to the clipboard. Use when the owner says /release, "release", "ship a build", "archive and upload", or "push to production and TestFlight".
---

# /release — server to production, iPhone to App Store Connect

Invocation: **`/release [major|minor|patch|X.Y.Z]`**. Run from the repo root
(`/Users/lukekeith/www/makeready`).

🔑 **The owner typing `/release` is the explicit yes** for everything this skill does: committing
(the version bump and the notes), pushing `main`, running the Promote to Production workflow, the
iPhone `xcodebuild archive`, and the upload to App Store Connect (named carve-out in
`packages/iphone/.claude/CLAUDE.md`). It is **not** a yes for anything else — no simulator, no `railway up`,
no `railway redeploy`, no other workflow.

Work the steps in order. **Stop and report at the first failure** — never archive on top of a red
server step, never upload an archive whose version or build is wrong. Give the owner one short
progress line between steps.

## 1. Preflight

```bash
git rev-parse --abbrev-ref HEAD          # must be main
git status --short                        # build-device/ is build output — ignore it
git fetch -q origin && git log --oneline origin/main..main | wc -l
```

- Not on `main` → stop and say so.
- Uncommitted changes → list them and ask (one question): commit them into this release, or stop.
  iPhone files in that list are committed only on the owner's answer.
- A fleet running (`.builder/fleet/lock` with a live pid) → warn: a landing mid-release changes
  `main` under you. Ask whether to wait or go on.

## 2. The version — decide it BEFORE anything is built

```bash
CUR=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" packages/iphone/MakeReady/Info.plist)
LAST=$(find ~/Library/Developer/Xcode/Archives -maxdepth 2 -name "*.xcarchive" -print0 | xargs -0 stat -f "%m %N" | sort -n | while read -r _ a; do
  [ "$(/usr/libexec/PlistBuddy -c 'Print :Name' "$a/Info.plist" 2>/dev/null)" = MakeReady ] && echo "$a"; done | tail -1)
LASTV=$(/usr/libexec/PlistBuddy -c "Print :ApplicationProperties:CFBundleShortVersionString" "$LAST/Info.plist")
LASTB=$(/usr/libexec/PlistBuddy -c "Print :ApplicationProperties:CFBundleVersion" "$LAST/Info.plist")
```

🔴 **The release version must be greater than `LASTV`** (the last archive is the last upload —
2026-12-06 the skill's predecessor nearly re-uploaded on the old version). Choose it:

- Argument `X.Y.Z` → use it; refuse if it isn't greater than `LASTV`.
- Argument `major|minor|patch` → apply it to `LASTV`.
- No argument → recommend from the commits since the last archive (step 4's window): a finished
  user-facing feature → **minor**; only fixes and polish → **patch**; a redesign or breaking
  change → **major**. Ask once (AskUserQuestion, the recommendation first), showing `LASTV` and
  what each choice gives.

Apply it to **every** file the `version-increment` command lists — `packages/iphone/MakeReady/Info.plist`
(`CFBundleShortVersionString`), every `MARKETING_VERSION` in
`packages/iphone/MakeReady.xcodeproj/project.pbxproj`, `packages/iphone/MakeReady/Configuration/{Debug,Release}.xcconfig`,
`packages/iphone/{Debug,Release}.xcconfig` — then grep that no old value is left among them
(`packages/iphone/Staging.xcconfig` is a separate scheme; leave it). Never touch `CFBundleVersion`: the build
bumps it.

## 3. Server — staging green, then production with every migration

**3a. Push and wait for staging.** Push `main` if it is ahead (step 1). Then wait for every
workflow run on the pushed sha to finish — `gh run list --branch main --limit 6` and
`gh run watch <id> --exit-status` for each `CI` and `Build API Image` run on that
sha. Any red → stop and report it with `gh run view <id> --log-failed | tail -40`.

**3b. What production is missing.** The last promotion:
`gh run list --workflow promote.yml --status success --limit 1 --json headSha,createdAt`. Then:

```bash
git diff --name-only -M --diff-filter=A <promoted sha> HEAD -- server/atlas/migrations packages/server/atlas/migrations   # migrations prod will apply
git diff -M --numstat <promoted sha> HEAD -- server packages/server | awk '$1+$2>0'                                          # API changed?
```

Both paths, because the API moved from `server/` to `packages/server/` on 2026-12-15 (repo-reorg):
a promotion made before the move names its files under the old path. `-M` pairs each moved file
with its old self, so the move alone lists no migration (`--diff-filter=A` keeps only new files)
and counts no API change (a pure move has no added or deleted lines).

For each new `.sql`, grep `DROP|TRUNCATE|DELETE|RENAME|ALTER .* TYPE|SET NOT NULL`. Constraint and
index adds on a table the same migration creates are additive. **Anything that drops or rewrites
data → stop, quote the statement, and ask** before promoting. Nothing changed in the API → skip to step 4 and say production is already current.

**3c. Staging serves the build.** `curl -s -A 'Mozilla/5.0' https://staging.api.makeready.org/health`
must be 200 with `"database":{"status":"healthy"}`. When this release adds an endpoint, probe it
on staging: 401/400 means it exists, 404 means staging hasn't picked up the image — wait and
re-probe (up to ~5 min), then stop.

**3d. Promote.** `promote.yml` promotes the API only; the legacy web app (`app.makeready.org`)
is frozen on its last image and is never promoted again:

```bash
gh workflow run promote.yml --ref main -f "service=API (api.makeready.org)" -f confirm=promote
gh run list --workflow promote.yml --limit 1      # take its id
gh run watch <id> --exit-status
```

**3e. Production verified.** Poll `https://api.makeready.org/health` (and the new endpoint, as in
3c) every 15s until it serves the new build. Then prove the migrations ran — the API applies them
on boot:

```bash
(railway logs --service API --environment production > "$TMPDIR/prodlogs.txt" 2>&1 &); sleep 15; pkill -f "railway logs"
grep -iE "Migrating to version|migrating version|No migration files|error" "$TMPDIR/prodlogs.txt"
```

The newest version named must equal the newest file in `packages/server/atlas/migrations/` (or the log says
nothing was pending and 3b listed none). Missing or an error → stop and report; do not archive.

## 4. TestFlight notes — written BEFORE the archive

The window is "since the last archive" (`LAST` from step 2), so write the notes before step 5
creates a newer one. Follow `.claude/commands/progress-archive-summary.md` exactly — its rules,
its iPhone-only scope, the **4000-character hard limit** (check `wc -m`, aim ≤ 3900) — and save to
`docs/progress/<today>-testflight.md`. Open the overview with the new version number.

## 5. Archive and upload

```bash
cd packages/iphone
A=~/Library/Developer/Xcode/Archives/$(date +%Y-%m-%d)/MakeReady-<version>.xcarchive
xcodebuild -project MakeReady.xcodeproj -scheme MakeReady -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$A" -allowProvisioningUpdates archive
```

🔴 **Check the archive before uploading:** its `ApplicationProperties:CFBundleShortVersionString`
must equal the version chosen in step 2, and its `CFBundleVersion` must be greater than `LASTB`.
Either wrong → delete that archive, fix, archive again. Never upload it.

```bash
xcodebuild -exportArchive -archivePath "$A" \
  -exportOptionsPlist ../../.claude/skills/release/ExportOptions.plist \
  -exportPath "$TMPDIR/release-export" -allowProvisioningUpdates
```

Success is `Upload succeeded` and `** EXPORT SUCCEEDED **`. Relay any App Store Connect warning
(e.g. the SDK deadline) in one line. A failed upload → quote the error and stop; the archive stays
for a retry.

## 6. Commit, push, clipboard

```bash
git add packages/iphone/MakeReady/Info.plist packages/iphone/MakeReady.xcodeproj/project.pbxproj \
  packages/iphone/MakeReady/Configuration/Debug.xcconfig packages/iphone/MakeReady/Configuration/Release.xcconfig \
  packages/iphone/Debug.xcconfig packages/iphone/Release.xcconfig docs/progress/<today>-testflight.md
git commit -m "chore(iphone): <version> (<build>) and TestFlight notes" -m "Co-Authored-By: …"
git push origin main
pbcopy < docs/progress/<today>-testflight.md
```

This push changes no server code, so it needs no second promotion.

## 7. Report

One short block:

- **Version:** `<old> → <new> (build <n>)`, uploaded. App Store Connect is processing it, which
  usually takes 5–30 min before it appears in TestFlight.
- **Production:** what was promoted (API / nothing needed), the migrations applied (by
  name), health.
- **Notes:** on the clipboard, and the file path. Paste them into TestFlight → the build → "What to
  Test".
- Any warning from the steps.
