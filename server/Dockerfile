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

# Install dependencies first (for better caching)
COPY package*.json ./
RUN npm install

# Copy prisma schema and generate client
COPY prisma ./prisma/
RUN npx prisma generate

# Copy source code and build
COPY . .
RUN npm run build:only

# Bake the embedding model into the image (Railway filesystem is ephemeral —
# downloading from HuggingFace at runtime would repeat on every restart).
# Also smoke-tests that onnxruntime inference works on this image.
ENV HF_CACHE_DIR=/app/.hf-cache
RUN node dist/scripts/prefetch-model.js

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

# Copy package files
COPY --from=builder /app/package*.json ./

# Install only production dependencies
RUN npm install --omit=dev

# Copy built application and prisma client
COPY --from=builder /app/dist ./dist
COPY --from=builder /app/prisma ./prisma
COPY --from=builder /app/node_modules/.prisma ./node_modules/.prisma
COPY --from=builder /app/node_modules/@prisma ./node_modules/@prisma
COPY --from=builder /app/src/generated ./dist/generated

# Copy public folder if it exists
COPY --from=builder /app/public ./public

# Copy theme files for the loader and static serving
COPY --from=builder /app/themes ./themes

# Copy the line-art library file (read at runtime, never bundled)
COPY --from=builder /app/data ./data

# Copy pre-downloaded embedding model weights
COPY --from=builder /app/.hf-cache ./.hf-cache
ENV HF_CACHE_DIR=/app/.hf-cache

# Copy Atlas migration files + binary so deploys can apply pending migrations
COPY --from=builder /app/atlas ./atlas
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
