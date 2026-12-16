# MakeReady

A monorepo for the MakeReady API and iPhone app.

## Project structure

```
makeready/
├── packages/
│   ├── server/  # packages/server — API: Express + Prisma + PostgreSQL (the single source of truth)
│   └── iphone/  # packages/iphone — iPhone app: Swift / SwiftUI, talks to the API directly
├── docs/        # Feature specs (docs/features), UI 2.0 design specs (docs/ui2), tickets
└── scripts/     # Repo-level scripts (verifier hooks, iOS build check, layout guard)
```

The legacy Laravel + Vue web app (`app.makeready.org`) has left this repo. It stays deployed on
its last image, and a reference copy lives at `~/www/makeready-legacy/`. The new web app will be
built as `packages/web`, beside the other two.

## Getting started

```bash
npm install                 # installs the API workspace
docker compose up -d        # postgres :5434, API :3010, local image stores
```

See `packages/server/.claude/CLAUDE.md` for the API's local setup (its `.env` lives in
`packages/server/`) and `packages/iphone/.claude/CLAUDE.md` for building the app.

## Scripts

| Command | Description |
|---------|-------------|
| `npm run dev:server` | Start the API outside Docker |
| `npm run build:server` | Build the API |
| `npm test` | Run the API tests |
| `npm run ios:build-check` | Check the iPhone app builds |
| `npm run clean` | Remove `node_modules` and build output |
