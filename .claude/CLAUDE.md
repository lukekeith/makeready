# Claude Code Instructions for MakeReady

## 🏗️ Architecture Overview

This is a **monorepo**: every app lives under **`packages/`**, and no app folder sits in the repo
root. Before making ANY changes, you MUST:

1. **Understand the multi-app structure**: the apps under `packages/` share one git repository
2. **Read the app's own instructions**: `packages/<app>/.claude/CLAUDE.md`
3. **Use the appropriate skill or command** for the task
4. **Never violate separation of concerns** — the server owns all business logic

## 🗂️ Project Structure

- **`packages/server`** - Backend API (Express + Prisma + PostgreSQL)
- **`packages/iphone`** - iOS app (Swift/SwiftUI)
- **`packages/web`** - reserved for the new web app (React), starting with the member lesson
  experience (`docs/features/member-experience/PROGRAM.md`). It does not exist yet; shared code
  (the viewer engine, the document schema) will be further folders under `packages/`.

Each app has its own `.claude/CLAUDE.md` with app-specific instructions. This root file covers
cross-app concerns only.

**The legacy web app has left the repo.** The Laravel + Vue app that served `app.makeready.org`
(member and admin) was moved out on 2026-12-15 (`docs/features/repo-reorg/`). A reference copy is
at `~/www/makeready-legacy/`; the deployed site stays up on its last image, frozen. Nothing in it
survives into the new web app: no links, hand-offs or sign-in bridges to it.

## 🔗 App Responsibilities & How They Connect

### Data Flow

```
iPhone App ──→ Server (Express :3010) → PostgreSQL / Cloudflare / Twilio / etc.
(new web app, later) ─┘
app.makeready.org (legacy, frozen, outside this repo) ──→ the same Server API
```

### Server (`packages/server`) — Single Source of Truth

All business logic, data, and external integrations live here. The apps are consumers only.

- **Stack:** Express + Prisma + PostgreSQL
- **Auth:** Google OAuth (admins/leaders), phone SMS verification (members via Twilio)
- **External integrations:** Twilio (SMS/verify), Cloudflare R2 (media storage) + Stream (video), API.Bible, Claude AI (tagging/alt text), APNs (push notifications)
- **RBAC:** Org-scoped roles and permissions (Super Admin, Owner, Admin, Group Leader, Member)
- **Key domains:** Groups, study programs, lessons, activities, enrollments, members, events, posts, Bible content, media library, notes
- **Deploys:** GitHub Actions builds the API image from `packages/server` on every push to `main`
  that touches it, deploys it to staging, and `promote.yml` promotes the same image to production

### iPhone (`packages/iphone`) — Native iOS App

The primary app for admins and leaders; connects directly to the server API.

- **Stack:** Swift 5 + SwiftUI (iOS 17.0+), @Observable + Actions pattern
- **State:** Centralized `AppState.shared` singleton with normalized entity stores, disk-cached for offline support
- **Auth:** Google OAuth via ASWebAuthenticationSession → exchanges code with server directly
- **Unique features:** Custom video recorder with teleprompter, full Bible reader with search/highlighting, push notifications (APNs) with deep linking
- **UI 2.0:** views under `packages/iphone/MakeReadyUI/` are built by d2m; previews are captured
  through its render lane at `packages/iphone/capture/`

### Cross-App Impact Guide

| Change type | Apps affected | What to check |
|---|---|---|
| Database schema change | server → iphone | The iPhone app reads the same API responses; a released build can't be hot-fixed |
| New API endpoint | server + whichever consumer uses it | |
| Auth flow change | server + iphone | iPhone uses direct OAuth; the frozen web app still signs in against the same API |
| Study/lesson content model | server → iphone (lesson views), later packages/web (the member viewer) | Both render the same content differently |
| Push notifications | server + iphone | Server sends via APNs; iPhone handles deep links |
| Media/video upload | server (R2/Stream) → iphone | Consumes Cloudflare URLs |
| UI 2.0 component or screen | iphone (`MakeReadyUI/`, through d2m) | `docs/ui2/` contracts; d2m owns the views |

---

## 🎯 Decision Flow

```
Task: Create something

1. Is it an API endpoint?       → Use `/api` (server)
2. Is it a complete feature?    → Use `/builder:brainstorm` (see below)
3. Need Postman collection?     → Use `/postman`
4. A UI 2.0 component or screen → Use `/ui2-component` / `/ui2-screen`
```

### Building anything — the `/builder:*` pipeline

**One command builds anything.** `/builder:brainstorm` sizes the request first and takes the
matching path — most work never reaches a doc at all:

```
/builder:brainstorm <what you want>   ← THE ENTRY. Recons, announces a size with its evidence:
                                         xs/sm  → designed and built in chat, nothing under docs/
                                         md/lg  → docs/features/<feature>/SPEC.md + MANIFEST.md
                                         xl     → PROGRAM.md, each child running the pipeline
/builder:resume                       ← no argument: every feature in flight; pick one and it continues
/builder:resume --path docs/features/<feature>   ← THE RESUME POINT after any /clear
/builder:signoff --path <folder> <your words>    ← 🔒 only you can type it
/builder:help                         ← the full card
```

The order for md and lg: **design → (align) → audit → [decisions] → plan → [go-ahead] → build →
🔒 your walk + sign-off → verify → ship**, driven end to end by `/builder:resume` off a ~12-line
`MANIFEST.md` that commits at every transition.

**It exists because a single feature here usually spans more than one app** (server + iphone today,
and the new web app as it arrives). The four rules it enforces, and that nothing else in this repo
does:

1. **SPEC §Apps gives EVERY app a row**, including the ones it doesn't touch — a ⬜ row states why
   not in one line, and the audit checks that claim. An omission you can read is a decision; a
   missing row is an oversight.
2. **SPEC §Contract is the one endpoint table every consumer codes against**, every row naming its
   consumers, and it **FREEZES when the server phase verifies**. Re-opening it is a deliberate
   `/builder:revise` call that names every consumer to re-check.
3. **One app per phase, server before its consumers** — each app's gates are different commands, so
   a two-app phase cannot be gated, and consumers parallelize because they never import each other.
4. **The walk comes before the deep verify pass**, and the iPhone half of the PR lock is stricter:
   committing iPhone code, launching the simulator and archiving are explicit user calls at every
   size and under every flag. **One carve-out:** an agent walk (`/builder:agent-walk`, run by
   `/builder:agent` and `/builder:fleet`) builds, installs and drives the app on a headless
   `builder-walk-*` simulator it creates and deletes itself, exactly as `.claude/builder.md`'s
   `agent_walk.driver` says — never the user's simulator, never Simulator.app, never a commit.

**It is self-contained and project-agnostic.** The plugin names no app, language or command: it
reads every fact about this repo from **`.claude/builder.md`** — the apps and their roles, the
literal gate commands, the global constraints pasted into every implementer brief, the house rules
the audit enforces, the environment landmines, the recipe skills, and the UI 2.0 design hook. Edit
that file when the project changes; the plugin stays as it is. What the pipeline *does* (sizes,
flags, the SPEC/PLAN/MANIFEST shapes, the condense, the legacy conversion) is
`plugins/builder/skills/resume/REFERENCE.md`. It depends on no other plugin — the execution engine
and plan format are vendored (`plugins/builder/LICENSE-THIRD-PARTY.md`) and its scripts ship in
`plugins/builder/scripts/`.

**A specced UI 2.0 design can BE the requirements** — `/builder:brainstorm --ui2 C-034` (or a whole
screen, `--ui2 home-dashboard`). That flag exists because `.claude/builder.md` declares a `design:`
block pointing at `docs/ui2/` and its resolver. The pipeline **reads** that design and routes any gap
back to the `/ui2-*` or `/d2m-*` command that owns it; it never writes a contract, registry row,
token or note.

**d2m-built views (`packages/iphone/MakeReadyUI`):** before editing a d2m-built view, call `check_project_change` (the `d2m-channel` MCP server); after committing a fast change, call `report_project_change`; never edit a handover change in place — call `request_project_change`.

**Replaces `/build-spec*` (2026-09-24).** A folder still in the old numbered-suite layout
(`01-architecture.md` … `09-gaps-and-decisions.md`) is converted, not rewritten:
`/builder:resume --path docs/features/<name>` offers the conversion and leaves every numbered doc
on disk.

---

## 📁 Folder Structure

```
makeready/                   # Monorepo root (.git here)
├── .claude/                 # Root-level Claude config (this file, builder.md, commands, skills)
├── packages/
│   ├── server/              # packages/server — Backend API
│   │   ├── .claude/         # Server-specific Claude instructions
│   │   ├── src/
│   │   │   ├── routes/      # Express routes
│   │   │   ├── services/    # Business logic
│   │   │   └── middleware/  # Auth, API key, bot guard, logging
│   │   ├── schema/          # YAML source of truth for the DB schema
│   │   ├── atlas/           # Migrations (generated from schema/)
│   │   └── prisma/          # Prisma schema (generated from schema/)
│   └── iphone/              # packages/iphone — iOS app
│       ├── .claude/         # iPhone-specific Claude instructions
│       ├── MakeReady/       # Swift app (State/, UI2/, …)
│       ├── MakeReadyUI/     # UI 2.0 views, built by d2m
│       └── capture/         # d2m's render lane
├── docs/
│   ├── features/            # builder specs (SPEC.md, PLAN.md, MANIFEST.md, PROGRAM.md)
│   ├── ui2/                 # UI 2.0 screen specs, component registry and contracts
│   └── monday/tickets/      # ticket dossiers
└── scripts/                 # Repo-level scripts (verifier hooks, iOS build check, layout guard)
```

`node scripts/check-repo-layout.mjs --all` fails if any config or live doc names an app by its old
root path; builder's verifier runs it as the `repo-layout` check.

---

## 📖 Documentation Files

- `packages/server/.claude/CLAUDE.md` - API conventions, schema workflow, Railway CLI
- `packages/iphone/.claude/CLAUDE.md` - iPhone architecture, state management, component library
- `.project/ACTIVITIES.md` - How lesson activities work across the server and the iPhone app
- `docs/features/activity-viewer/` - Reference design for the new member lesson viewer
