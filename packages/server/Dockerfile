# Build stage
# Debian slim (not alpine): onnxruntime-node (embeddings) ships glibc-only binaries
FROM node:20-slim AS builder

WORKDIR /app

# OpenSSL before `prisma generate`: with none installed Prisma falls back to the openssl-1.1 engine,
# but the production stage has OpenSSL 3 (ffmpeg pulls in libssl3), so the server would crash at
# boot looking for the openssl-3.0 engine (staging, 2026-11-21).
RUN apt-get update \
 && apt-get install -y --no-install-recommends openssl \
 && rm -rf /var/lib/apt/lists/*

# Build context is the REPO ROOT (`docker build -f packages/server/Dockerfile .`): the server
# depends on the workspace package @makeready/document, installed from the root lockfile.
# Install dependencies first (for better caching): only the manifests, the lockfile and the
# root postinstall hook it runs.
COPY package.json package-lock.json ./
COPY scripts/restore-workspace-deps.mjs ./scripts/
COPY packages/server/package.json ./packages/server/
COPY packages/document/package.json ./packages/document/
COPY packages/web/package.json ./packages/web/
COPY packages/viewer-core/package.json ./packages/viewer-core/
# Dev dependencies stay in: the viewer build needs vite, @vitejs/plugin-react and zod (through
# packages/document's source).
RUN npm ci -w packages/server -w packages/document -w packages/web -w packages/viewer-core

# Copy prisma schema and generate client
COPY packages/server/prisma ./packages/server/prisma/
RUN cd packages/server && npx prisma generate

# Build the shared package first: the server's tsc and its runtime resolve it from dist
COPY packages/document ./packages/document
RUN npm run build -w packages/document

# Build the member viewer: it reads packages/document and packages/viewer-core from source
COPY packages/viewer-core ./packages/viewer-core
COPY packages/web ./packages/web
RUN npm run build -w packages/web

# Copy server source code and build
COPY packages/server ./packages/server
RUN npm run build:only -w packages/server

# Bake the embedding model into the image (Railway filesystem is ephemeral —
# downloading from HuggingFace at runtime would repeat on every restart).
# Also smoke-tests that onnxruntime inference works on this image.
ENV HF_CACHE_DIR=/app/.hf-cache
RUN cd packages/server && node dist/scripts/prefetch-model.js

# Download Atlas CLI (linux-amd64) for runtime migrations
RUN apt-get update \
 && apt-get install -y --no-install-recommends curl ca-certificates \
 && rm -rf /var/lib/apt/lists/* \
 && mkdir -p /app/bin \
 && curl -sSL -o /app/bin/atlas "https://release.ariga.io/atlas/atlas-community-linux-amd64-latest" \
 && chmod +x /app/bin/atlas

# Production stage
FROM node:20-slim

WORKDIR /app

# ffmpeg splits over-cap voice memos for the Groq fallback (transcription.service.ts)
RUN apt-get update \
 && apt-get install -y --no-install-recommends ffmpeg openssl \
 && rm -rf /var/lib/apt/lists/*

# Copy package files (the same manifests the builder installed from)
COPY --from=builder /app/package.json /app/package-lock.json ./
COPY --from=builder /app/scripts/restore-workspace-deps.mjs ./scripts/
COPY --from=builder /app/packages/server/package.json ./packages/server/
COPY --from=builder /app/packages/document/package.json ./packages/document/

# Install only production dependencies
RUN npm ci --omit=dev -w packages/server -w packages/document

# The shared package, built: node resolves @makeready/document through the workspace symlink
COPY --from=builder /app/packages/document/dist ./packages/document/dist

# Prisma's generated client lives in the (hoisted) root node_modules
COPY --from=builder /app/node_modules/.prisma ./node_modules/.prisma
COPY --from=builder /app/node_modules/@prisma ./node_modules/@prisma

# The server runs from its own folder
WORKDIR /app/packages/server

# Copy built application and prisma schema
COPY --from=builder /app/packages/server/dist ./dist
COPY --from=builder /app/packages/server/prisma ./prisma
COPY --from=builder /app/packages/server/src/generated ./dist/generated

# The built member viewer, served at /preview/* and /viewer/* (src/lib/member-viewer.ts)
COPY --from=builder /app/packages/web/dist ./viewer

# Copy public folder if it exists
COPY --from=builder /app/packages/server/public ./public

# Copy theme files for the loader and static serving
COPY --from=builder /app/packages/server/themes ./themes

# Copy the line-art library file (read at runtime, never bundled)
COPY --from=builder /app/packages/server/data ./data

# Copy pre-downloaded embedding model weights
COPY --from=builder /app/.hf-cache /app/.hf-cache
ENV HF_CACHE_DIR=/app/.hf-cache

# Copy Atlas migration files + binary so deploys can apply pending migrations
COPY --from=builder /app/packages/server/atlas ./atlas
COPY --from=builder /app/bin/atlas ./bin/atlas

# Set environment variables
ENV NODE_ENV=production

# Expose port
EXPOSE 3001

# Apply pending Atlas migrations, then start the server (text-activity D30:
# nothing else runs at boot).
# Strip Prisma-specific query params (connection_limit, pool_timeout) from
# DATABASE_URL before passing to Atlas, which sends them to PostgreSQL raw.
CMD ["sh", "-c", "ATLAS_DB_URL=$(echo \"$DATABASE_URL\" | sed 's/[&?]connection_limit=[^&]*//g; s/[&?]pool_timeout=[^&]*//g') && cd atlas && ../bin/atlas migrate apply --env production --url \"$ATLAS_DB_URL\" && cd .. && node dist/index.js"]
