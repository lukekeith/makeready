size: lg
state: building
next: /builder:resume --path docs/features/member-preview
head: 50558713
ticket: none
branch: builder/member-preview
pr: none
apps: server+web+iphone
contract: frozen 2026-12-16
hold: none
go-ahead: auto (recommended) 2026-12-16
tests: walk=risk review=slice
target: feature/member-experience
walk: none
verify: none
ui2: none
auto: off
blocked: "the new web app has no test suites or checks in the builder config, so its phases can't be gated; adding them is the owner's job (F10, D25) — next: add F10's config lines to .claude/builder.md on feature/member-experience, then /builder:agent"
agent-walk: on 2026-12-16
