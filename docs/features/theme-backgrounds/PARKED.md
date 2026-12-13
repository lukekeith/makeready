# theme-backgrounds — parked
parked: 2026-12-13 f90cc21b · by build phase 3 (Task 5)
kind: human-step
blocked: "the new tabbed header and the Backgrounds grid are built but the owner hasn't approved their renders, which the spec requires before the app uses them [D18, D23] — next: approve the PageHeader tabs and media-home collection previews, then /builder:agent"

## What is stuck
The iPhone half needs two d2m-built views: a tabs-style page header (Photos · Media · Backgrounds) and
a "collection" presentation of the Media screen (grid from the top, no month pills, curated order).
d2m has built both. SPEC D18 says the header is "approved by the owner before the iPhone phase wires it",
and D23 says the same of the collection grid ("approved by the owner before the container wires them").
The owner's standing rule is that d2m screens get approval before any wiring starts. Nobody has
approved these renders yet, so Tasks 6–9 (the AppState store, the rules, wiring the Choose image page and
the cover menus) have not started.

The earlier park (waiting on cover-designs, text-themes and bible-themes to land) no longer applies:
all three merged into main at 06ecf6e1.

## What was tried
- Unpark check: the earlier cause no longer holds, because main (06ecf6e1) is an ancestor of the branch (d135f4cb).
- Phases 1–2 (server) were built, reviewed and verified GREEN. The contract froze at phase 2 (0b8bb81e).
- Task 5 sent d2m two requests. `cmxm2d8kb0005v0t5qwdhaugn` (C-040 PageHeader) is done and landed `PageHeader.Style.tabs`, with props `tabs`, `selectedTabID` and `onTabSelect` and previews `tabs` and `tabs-overflow`. `cmxm2m2r80012v0t5uq9y0z0r` (media-home) is done and landed `MediaHomeScreen` presentation `.dated | .collection`, C-129 `MediaBrowser` `anchor: .top | .bottom`, and previews `collection` and `collection-empty`. Neither request was held in d2m, and `approve_project_change` was never called. (3f8c526d request doc)
- d2m wrote its edits into the main checkout's working tree (`/Users/lukekeith/www/makeready`, branch main), not this worktree. The five files were copied onto this branch and committed (f90cc21b). Swiftlint is clean on them. **The same edits are still uncommitted in the main checkout**, together with unrelated pbxproj and Info.plist changes. They were left untouched.

- 2026-12-13 walk-lane unpark check: the cause no longer holds — SPEC D18/D23 now record "renders approved by the owner 2026-12-13" (aee0d77e, authored by the owner), and Tasks 6–9 were built and reviewed on that basis (00976b75…57731c9d). Walk readiness ran against the walk env: migration 20261213120000_media_collection applied (status OK, 0 pending), smoke green.

## Evidence
- `docs/features/theme-backgrounds/d2m-request.md`: the intent sent to d2m.
- SPEC §Decisions D18: "It is a new `PageHeader` style built by d2m … approved by the owner before the iPhone phase wires it."
- SPEC §Decisions D23: "one `request_project_change` on screen `media-home` … approved by the owner before the container wires them."
- PLAN Task 5 Behaviour: "a held item awaiting the owner's render approval → `approve_project_change` only if the SPEC or the owner's instructions in this run already approve it; otherwise stop and report it as a `human-step` park — never wire an unapproved render."
- 2026-12-13 fleet retry: cause re-checked — D18/D23 still carry the owner's approval (aee0d77e, authored by the owner), so the render-approval park does not hold. Worked the walk's open fix E3 (tile hit area) instead.

## Where to dig
- `iphone/MakeReadyUI/PageHeader.swift`: the `.tabs` style. Check the selected tab's collapsed NavTabButton and the scroll-into-view behaviour.
- `iphone/MakeReadyUI/Screens/Media/MediaHomeScreen.swift` and `iphone/MakeReadyUI/MediaBrowser.swift`: the `.collection` presentation and its top anchor.
- Not yet done in Task 5: the §Landed section of `d2m-request.md` (record the names above), and `npm run ios:build-check`.

## Recommended next step
Look at the PageHeader `tabs` / `tabs-overflow` previews and the media-home `collection` / `collection-empty` previews, approve them or send changes back through d2m, then run `/builder:agent`. The resumed run finishes Task 5 (§Landed and the build check) and builds Tasks 6–9. Once the branch carries the d2m edits, also discard them from the main checkout's working tree. Alternative: amend D18 and D23 to waive render approval via `/builder:revise`. That breaks the standing "approve screens first" rule, so it is not recommended.

## History
- 2026-12-13 parked: waits on cover-designs, text-themes and bible-themes to land first.
- 2026-12-13 unparked by the fleet. Those three landed on main.
- 2026-12-13 parked: owner render approval for the d2m tabs header and Backgrounds grid (D18, D23).
- 2026-12-13 unparked by a person — named to /builder:agent or /builder:fleet
- 2026-12-13 walk lane: park cause confirmed cleared (owner approval in D18/D23); on to the agent walk.
- 2026-12-13 fleet retry: park cause confirmed cleared again; worked agent-walk fix E3, re-walk next.
- 2026-12-13 walk lane (unpark retry): park cause re-checked — D18/D23 still record the owner's render approval; E3 fix landed (d61f2cdc); readiness green; on to the re-walk.
