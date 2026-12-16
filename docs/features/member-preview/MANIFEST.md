size: lg
state: building
next: /builder:resume --path docs/features/member-preview
head: 51e71542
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
blocked: "the web preview app can't start: its design tokens file (packages/web/src/styles/tokens.css) isn't on the target branch, and d2m doesn't produce it yet (D13, D14, F12) — next: have d2m write and commit tokens.css on feature/member-experience, then /builder:agent"
agent-walk: on 2026-12-16
