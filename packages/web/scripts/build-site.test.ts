import { existsSync, mkdtempSync, readdirSync, readFileSync, statSync } from 'node:fs'
import { homedir, tmpdir } from 'node:os'
import { dirname, join, relative } from 'node:path'
import { fileURLToPath } from 'node:url'
import { describe, expect, it } from 'vitest'
import { buildSite } from './build-site.mjs'

const webRoot = join(dirname(fileURLToPath(import.meta.url)), '..')
const legacy = join(homedir(), 'www/makeready-legacy')

function listFiles(dir: string): string[] {
  const out: string[] = []
  const walk = (d: string) => {
    for (const name of readdirSync(d)) {
      const p = join(d, name)
      if (statSync(p).isDirectory()) walk(p)
      else out.push(relative(dir, p))
    }
  }
  walk(dir)
  return out.sort()
}

describe('build-site', () => {
  it('the site CSS compiles from the copied SCSS and carries the marketing rules (D10)', async () => {
    const out = mkdtempSync(join(tmpdir(), 'site-css-'))
    const { file, hash } = await buildSite({ siteDir: join(webRoot, 'site'), outDir: out })
    expect(file).toBe(`site-${hash}.css`)
    expect(hash).toMatch(/^[0-9a-f]{10}$/)
    const css = readFileSync(join(out, file), 'utf8')
    for (const cls of ['.MarketingBody', '.MarketingNav', '.MarketingFaq', '.MarketingNav__links']) expect(css).toContain(cls)
    expect(JSON.parse(readFileSync(join(out, 'manifest.json'), 'utf8'))).toEqual({ 'site.css': file })
  }, 60_000)

  it.skipIf(!existsSync(legacy))('the copied assets and copy match legacy byte for byte (D10, D14)', () => {
    const pairs: [string, string][] = [
      ['site/content/home.yaml', 'resources/content/marketing/home.yaml'],
      ['site/scss/app.scss', 'resources/css/app.scss'],
      ['site/public/logo-mark.svg', 'public/logo-mark.svg'],
      ['site/public/favicon.ico', 'public/favicon.ico'],
      ['site/public/robots.txt', 'public/robots.txt'],
    ]
    for (const [ours, theirs] of pairs) expect(readFileSync(join(webRoot, ours)).equals(readFileSync(join(legacy, theirs)))).toBe(true)
    expect(listFiles(join(webRoot, 'site/scss'))).toEqual(listFiles(join(legacy, 'resources/css')))
    expect(listFiles(join(webRoot, 'site/public/screenshots'))).toEqual(listFiles(join(legacy, 'public/screenshots')))
  })
})
