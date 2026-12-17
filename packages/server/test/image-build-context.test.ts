import { readFileSync } from 'node:fs'
import { describe, expect, it } from 'vitest'

const root = (p: string) => readFileSync(new URL(`../../../${p}`, import.meta.url), 'utf8')

describe('the API image builds from the repo root (D21)', () => {
  it('build-api-image.yml builds from the root with the viewer folders in paths (D7)', () => {
    const wf = root('.github/workflows/build-api-image.yml')
    expect(wf).toMatch(/context:\s*\.\s*$/m)
    expect(wf).toContain('file: packages/server/Dockerfile')
    for (const p of ['packages/document/**', 'packages/web/**', 'packages/viewer-core/**', 'package-lock.json', '.dockerignore'])
      expect(wf).toContain(p)
  })

  it("the root .dockerignore excludes iphone and docs, and only the viewer folders' leftovers (D10)", () => {
    const lines = root('.dockerignore').split('\n').map((l) => l.trim())
    for (const p of ['packages/iphone', 'docs']) expect(lines).toContain(p)
    for (const p of ['packages/web', 'packages/viewer-core']) expect(lines).not.toContain(p)
    for (const p of ['packages/web/node_modules', 'packages/web/dist', 'packages/web/e2e', 'packages/viewer-core/node_modules'])
      expect(lines).toContain(p)
  })

  it('the API Dockerfile builds the viewer and ships it as ./viewer (D10)', () => {
    const df = root('packages/server/Dockerfile')
    expect(df).toContain('npm run build -w packages/web')
    expect(df).toMatch(/COPY --from=builder \/app\/packages\/web\/dist \.\/viewer/)
  })

  it('ci.yml runs the web job on the viewer folders (D7)', () => {
    const ci = root('.github/workflows/ci.yml')
    expect(ci.match(/packages\/web\/\*\*/g)?.length).toBeGreaterThanOrEqual(2)
    expect(ci.match(/packages\/viewer-core\/\*\*/g)?.length).toBeGreaterThanOrEqual(2)
    expect(ci).toContain('Web — Build and Unit Tests')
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
