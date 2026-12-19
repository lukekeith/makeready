# The Web image (app.makeready.org): the member viewer, the marketing site, and the proxies to the
# API and legacy. Build context is the REPO ROOT:
#   docker build -f packages/web/Dockerfile -t makeready-webapp .
FROM node:20-slim

WORKDIR /app

# Install first (for caching): the manifests, the lockfile and the root postinstall hook, exactly
# the set packages/server/Dockerfile copies. A workspace manifest left out makes `npm ci` refuse
# the lockfile (F11).
COPY package.json package-lock.json ./
COPY scripts/restore-workspace-deps.mjs ./scripts/
COPY packages/server/package.json ./packages/server/
COPY packages/document/package.json ./packages/document/
COPY packages/web/package.json ./packages/web/
COPY packages/viewer-core/package.json ./packages/viewer-core/
# Dev dependencies stay in: vite, sass and tsc build the viewer, the site and the server below.
RUN npm ci -w packages/web -w packages/document -w packages/viewer-core

# The shared package first: the viewer and the server resolve @makeready/document from dist
COPY packages/document ./packages/document
RUN npm run build -w packages/document

COPY packages/viewer-core ./packages/viewer-core
COPY packages/web ./packages/web
# The viewer (dist/), the site stylesheet (dist-site/) and the server (server-dist/)
RUN npm run build -w packages/web
RUN npm run build:site -w packages/web
RUN npm run build:server -w packages/web

WORKDIR /app/packages/web
ENV NODE_ENV=production

# Listens on $PORT; reads API_UPSTREAM and LEGACY_UPSTREAM; health at /_web/health
CMD ["node", "server-dist/index.js"]
