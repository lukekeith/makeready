# Start Local Development Environment

Start the local MakeReady stack via Docker Compose: PostgreSQL, the API server and the two local
image stores. (The legacy web app left the repo on 2026-12-15, and the old capture tool was
removed on 2026-10-30; d2m captures UI 2.0 previews itself.)

## Instructions

Execute these steps in order:

### 1. Check Docker is Running

```bash
docker info > /dev/null 2>&1 && echo "Docker is running" || echo "ERROR: Docker is not running"
```

**If Docker is not running:** Tell the user to start Docker Desktop first.

### 2. Start the Stack

```bash
cd /Users/lukekeith/www/makeready && docker compose up -d --build
```

### 3. Wait for Services

Wait for postgres to be healthy, then verify all containers are running:

```bash
cd /Users/lukekeith/www/makeready && docker compose ps
```

These should show as running:
- `makeready-postgres` (port 5434)
- `makeready-server` (port 3010, built from `packages/server`)
- `makeready-dev-images` (port 9011) — the local server's image store
- `makeready-s3mock` (port 9010) — the agent walk's image store

### 4. Start the Member Web App

The member preview web app (`packages/web`) runs on the host, not in Docker (local only, D4). Run it in
its own terminal, or in the background:

```bash
cd /Users/lukekeith/www/makeready && npm run dev -w packages/web
```

It listens on all interfaces on `MEMBER_APP_PORT` (default 5180) and proxies `/api` to
`MEMBER_API_TARGET` (default `http://localhost:3010`).

### 5. Verify the API

```bash
sleep 5 && curl -s -A 'Mozilla/5.0' http://localhost:3010/health
```

### 6. Report Status

Show the user the running services:

| Service | URL | Purpose |
|---------|-----|---------|
| API Server | http://localhost:3010 | Express backend |
| Member web app | http://localhost:5180 | Preview viewer (`npm run dev -w packages/web`) |
| PostgreSQL | localhost:5434 | Database |
| Dev images | http://localhost:9011 | Local image bucket (`makeready-dev`) |

**Notes:**
- If the database is empty, tell the user to run `/dev-sync` to pull production data.
- The server container does not hot-reload host edits: `docker restart makeready-server` after
  editing `packages/server/src`.

## Troubleshooting

### Port Already in Use

```bash
lsof -ti:3010 | xargs kill -9 2>/dev/null
```

### View Logs

```bash
cd /Users/lukekeith/www/makeready && docker compose logs -f --tail=50
```
