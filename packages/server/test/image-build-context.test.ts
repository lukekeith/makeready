import { readFileSync } from 'node:fs'
import { describe, expect, it } from 'vitest'

const root = (p: string) => readFileSync(new URL(`../../../${p}`, import.meta.url), 'utf8')

describe('the API image builds from the repo root (D21)', () => {
  it('build-api-image.yml builds from the root with the shared package in paths', () => {
    const wf = root('.github/workflows/build-api-image.yml')
    expect(wf).toMatch(/context:\s*\.\s*$/m)
    expect(wf).toContain('file: packages/server/Dockerfile')
    for (const p of ['packages/document/**', 'package-lock.json', '.dockerignore']) expect(wf).toContain(p)
  })

  it('the root .dockerignore excludes the other apps', () => {
    const di = root('.dockerignore')
    for (const p of ['packages/iphone', 'packages/web', 'packages/viewer-core', 'docs']) expect(di).toContain(p)
  })

  it('both Dockerfiles install from the root lockfile', () => {
    for (const f of ['packages/server/Dockerfile', 'packages/server/Dockerfile.dev'])
      expect(root(f)).toContain('npm ci -w packages/server -w packages/document')
  })

  it('compose builds the server from the root with the shared package mounted', () => {
    // the server service's block: from `  server:` up to the next top-level key
    const dc = root('docker-compose.yml').match(/^ {2}server:\n[\s\S]*?(?=^\S)/m)?.[0] ?? ''
    expect(dc).not.toBe('')
    expect(dc).toMatch(/context:\s*\.\s*$/m)
    expect(dc).toContain('dockerfile: packages/server/Dockerfile.dev')
    expect(dc).toContain('./packages/document:/app/packages/document')
  })
})
