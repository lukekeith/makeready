# cover-designs — parked
parked: 2026-12-12 5408cd24 · by the fleet (the run that parked it wrote no record)
kind: human-step
blocked: "revising: its spec changed on main — next: /builder:revise --path docs/features/cover-designs"

## What is stuck
revising: its spec changed on main

## What was tried
- 1 fleet run(s) in all — `git log --oneline -- docs/features/cover-designs` lists what each changed
- 2026-12-12 retry (plan run): the cause does not hold — main's only commit on this folder (`33592c9f`) added `tests:`/`target:` to MANIFEST.md; SPEC.md never changed on main, and main is merged into the branch (`388f2dbc`). No revise needed; planned as audited.

## Evidence
- the run that parked it: /Users/lukekeith/www/makeready/.builder/fleet/logs/cover-designs-01.log — its last lines:

```
· Now the SPEC edit. I'll rewrite it in one write with the corrections in place.
· The audit is committed (`4c3e0f9e`, `state: audited`). Nothing is open: every new decision was settled on its recommended answer (marked `auto (recommended)`) and nothing is blocking. Because this is the fleet's build lane, the run stops here so the plan starts in a fresh context.

**Counts:** two decisions superseded, one partly superseded, seven new rulings, three build-time risks. The `client` "not affected" claim was re-checked and holds. The obligations check passes.

**What changed in the design:**
- **Old iPhone builds (D10 superseded).** The spec had the server rewrite `top`/`bottom` and drop the small typed line on save. That would have made a released build's own saves show the fallback page the day the server deploys. Now the server stores covers exactly as sent, and only the one-time migration (D9) rewrites them, after the iPhone release.
- **Starter photos (D11 superseded).** The per-org copy (`POST …/stock/:id/use` plus a new `Media.stockId` column) is dropped. It named no organisation, would have refused group leaders with no role in the program's org, and could race. MakeReady's existing media library already lets any leader use its photos, so the five photos become rows there, listed by `GET /api/media/stock`. There is no database schema change now.
- **Migration (D9).** It now copies the existing Bible-flow conversion script: dry run by default, backups, the stored version hash recomputed, a restore option. It lives in `server/src/scripts/`, because `server/scripts/` isn't compiled into the image.
- **Bar layout (D6a).** D6's single bar of six can't work, because Font and Colour need a text to act on. The bar keeps today's two states: Design · Background · Elements · Reset when no text is being edited, and Font · Colour while one is.
- **iPhone gaps filled (D14–D20):**
  - D14: measurements are scaled from the proof's 393-wide page to the app's 440-wide layout.
  - D15: a new cover starts on Middle.
  - D16: the Edit lesson screen also used the old picker; it loses its theme picker.
  - D17: each design's recipe is made public to the app, and the theme type moves out of the picker's file before that file is deleted.
  - D18: only the calendar knows a scheduled date, so it passes that date along.
  - D19: the design sheet opens through the newer UI's overlay system.
  - D20: rules for the photo-in-a-shape designs, for Numeral and Split when the date isn't a day number, and for the thumbnail cache.

**Build-time risks:**
- The five Unsplash photos have to be downloaded by the build agent. If it can't, it commits same-size placeholders and leaves the swap to you.
- The agent walk environment may skip images, which would leave it with no starter photos.
- 18 live previews in the sheet may stutter while scrolling.

📍 cover-designs: audited — next: /builder:resume --path docs/features/cover-designs
```

## Where to dig
- start from the run's last lines above and the evidence it names; nothing has been ruled out yet

## Your choices
1. Revise it — `/builder:revise --path docs/features/cover-designs`
2. Leave it for now

## Recommended next step
/builder:revise --path docs/features/cover-designs

## History
- 2026-12-12 parked — revising: its spec changed on main
- 2026-12-12 unparked by a person — named to /builder:agent or /builder:fleet
- 2026-12-12 cause ruled out on retry — the spec had not changed on main; planned
