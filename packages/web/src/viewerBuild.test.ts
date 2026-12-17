import { existsSync, mkdtempSync, readdirSync, readFileSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { build } from 'vite'
import { afterAll, beforeAll, describe, expect, it } from 'vitest'

const webRoot = fileURLToPath(new URL('..', import.meta.url))
const outDir = mkdtempSync(join(tmpdir(), 'viewer-build-'))

describe('the production build', () => {
  beforeAll(async () => {
    await build({
      configFile: join(webRoot, 'vite.config.ts'),
      root: webRoot,
      logLevel: 'silent',
      build: { outDir, emptyOutDir: true },
    })
  }, 120_000)

  afterAll(() => {
    rmSync(outDir, { recursive: true, force: true })
  })

  it('the production build puts every script, stylesheet and font under /viewer/', () => {
    const html = readFileSync(join(outDir, 'index.html'), 'utf8')
    const refs = [...html.matchAll(/<(?:script[^>]*\ssrc|link[^>]*\shref)="([^"]+)"/g)].map((m) => m[1])
    expect(refs.length).toBeGreaterThan(0)
    for (const ref of refs) expect(ref.startsWith('/viewer/')).toBe(true)
    const css = readdirSync(join(outDir, 'assets')).filter((f) => f.endsWith('.css'))
      .map((f) => readFileSync(join(outDir, 'assets', f), 'utf8')).join('\n')
    const fonts = [...css.matchAll(/url\(\s*['"]?([^'")]*\/fonts\/[^'")]+)/g)].map((m) => m[1])
    expect(fonts.length).toBeGreaterThan(0)
    for (const url of fonts) expect(url.startsWith('/viewer/fonts/')).toBe(true)
    expect(existsSync(join(outDir, 'fonts'))).toBe(true)
  }, 120_000)
})
