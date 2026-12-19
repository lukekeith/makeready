import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { describe, expect, it } from 'vitest'

const webRoot = join(fileURLToPath(new URL('.', import.meta.url)), '..')

describe('the Web image', () => {
  it('the Dockerfile installs from the workspace manifests and runs the built server (D19, F11)', () => {
    const df = readFileSync(join(webRoot, 'Dockerfile'), 'utf8')
    expect(df).toMatch(/^FROM node:20-slim/m)
    for (const m of ['package.json package-lock.json', 'scripts/restore-workspace-deps.mjs', 'packages/server/package.json',
      'packages/document/package.json', 'packages/web/package.json', 'packages/viewer-core/package.json']) expect(df).toContain(m)
    for (const s of ['npm run build -w packages/document', 'npm run build -w packages/web', 'npm run build:site -w packages/web', 'npm run build:server -w packages/web']) expect(df).toContain(s)
    expect(df).toContain('CMD ["node", "server-dist/index.js"]')
    expect(df.indexOf('npm ci')).toBeLessThan(df.indexOf('COPY packages/web ./packages/web'))
  })

  it('the build context excludes the references and build outputs (D19)', () => {
    const ignore = readFileSync(join(webRoot, '../../.dockerignore'), 'utf8').split('\n')
    for (const p of ['packages/web/site/reference', 'packages/web/dist-site', 'packages/web/server-dist']) expect(ignore).toContain(p)
  })
})
