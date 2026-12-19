import { readFileSync, mkdtempSync } from 'node:fs'
import type { Request } from 'express'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import request from 'supertest'
import { parse } from 'yaml'
import { afterAll, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest'
// @ts-expect-error build-site.mjs is plain JS
import { buildSite } from '../scripts/build-site.mjs'
import { createApp } from './app.js'
import { webRoot } from './paths.js'
import { createRenderer, PAGES } from './render.js'
import { PAGE_PATHS, pagePath } from './routes.js'

const escapeHtml = (s: string) =>
  s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;').replace(/'/g, '&#39;')

type FaqResponse = { status: number; json: unknown } | 'throw'

describe('marketing pages', () => {
  const siteDir = join(webRoot, 'site')
  let outDir: string
  let manifest: Record<string, string>
  let faqResponse: FaqResponse
  let clock = 0
  let day = 0
  let fetchCalls: { url: string; init: { headers: Record<string, string>; signal: AbortSignal } }[]
  let renderPage: ReturnType<typeof createRenderer>['renderPage']
  let site: ReturnType<ReturnType<typeof createApp>['listen']>

  const fakeFetch = (async (url: string, init: { headers: Record<string, string>; signal: AbortSignal }) => {
    fetchCalls.push({ url, init })
    if (faqResponse === 'throw') throw new Error('network down')
    return { status: faqResponse.status, json: async () => faqResponse === 'throw' ? {} : faqResponse.json }
  }) as unknown as typeof fetch

  async function render(path: string, host = 'app.makeready.org', query = ''): Promise<string> {
    const req = { path, originalUrl: path + query, headers: { host } } as unknown as Request
    return renderPage(pagePath(path)!, req)
  }

  beforeAll(async () => {
    outDir = mkdtempSync(join(tmpdir(), 'web-site-'))
    await buildSite({ siteDir, outDir })
    manifest = JSON.parse(readFileSync(join(outDir, 'manifest.json'), 'utf8'))
    ;({ renderPage } = createRenderer({ siteDir, cssManifest: manifest, apiUpstream: 'http://api.test', fetch: fakeFetch, now: () => clock }))
    site = createApp({
      apiUpstream: 'http://127.0.0.1:1', legacyUpstream: 'http://127.0.0.1:1', viewerDir: join(webRoot, 'dist'),
      renderPage, siteDirs: { public: join(siteDir, 'public'), css: outDir },
    }).listen(0, '127.0.0.1')
  }, 60_000)

  afterAll(() => { site.close() })

  beforeEach(() => {
    vi.spyOn(console, 'log').mockImplementation(() => {})
    faqResponse = { status: 200, json: { success: true, faqs: [] } }
    fetchCalls = []
    // Each test starts with an expired FAQ cache: the clock moves on a day.
    clock = (day += 86_400_000)
  })

  it('PAGES covers the 12 page paths, each /pages alias on its twin (D14)', () => {
    expect(Object.keys(PAGES).sort()).toEqual([...PAGE_PATHS].sort())
    expect(PAGES['/pages/privacy']).toBe(PAGES['/privacy'])
    expect(PAGES['/pages/terms']).toBe(PAGES['/terms'])
    expect(PAGES['/pages/sms-opt-in']).toBe(PAGES['/sms-terms'])
    expect(PAGES['/pages/contact']).toBe(PAGES['/contact'])
  })

  it.each(['/', '/for-leaders', '/for-members', '/about'])('%s renders with its YAML copy (D10)', async (path) => {
    const html = await render(path)
    const yaml = parse(readFileSync(join(webRoot, `site/content/${PAGES[path].content}.yaml`), 'utf8'))
    const firstString = JSON.stringify(yaml).match(/"[^"]{12,}"/)![0].slice(1, -1)
    expect(html).toContain(escapeHtml(firstString))
    expect(html).toMatch(/^<!DOCTYPE html>\s*<html lang="en">/)
  })

  it.each(['/privacy', '/terms', '/sms-terms', '/contact'])('%s renders (D14)', async (path) => {
    const html = await render(path)
    expect(html).toContain('class="MarketingBody"')
    expect(html).not.toContain('<form')
  })

  it('the FAQ is shown on success and omitted on any failure (D15)', async () => {
    faqResponse = { status: 200, json: { success: true, faqs: [{ id: '1', question: 'Is it free?', answer: 'Yes.' }] } }
    expect(await render('/about')).toContain('Is it free?')
    for (const bad of [{ status: 500, json: {} }, { status: 200, json: { success: false, faqs: [{ question: 'Hidden?' }] } }, 'throw'] as FaqResponse[]) {
      faqResponse = bad; clock += 300_001
      const html = await render('/about')
      expect(html).not.toContain('MarketingFaq')
      expect(html).not.toContain('Hidden?')
    }
  })

  it('the FAQ call carries the timeout and a browser-like User-Agent, and is cached for 5 minutes (D15)', async () => {
    await render('/'); await render('/')
    expect(fetchCalls).toHaveLength(1)
    expect(fetchCalls[0].url).toBe('http://api.test/public/faqs/home')
    expect(fetchCalls[0].init.headers['User-Agent']).toBe('Mozilla/5.0 (compatible; MakeReady-Web/1.0)')
    expect(fetchCalls[0].init.headers.Accept).toBe('application/json')
    expect(fetchCalls[0].init.signal).toBeInstanceOf(AbortSignal)
    clock += 300_001
    await render('/')
    expect(fetchCalls).toHaveLength(2)
  })

  it('og:url is origin and path, without query or trailing slash (D15)', async () => {
    expect(await render('/about/', 'app.makeready.org', '?utm=x')).toContain('<meta property="og:url" content="https://app.makeready.org/about">')
    expect(await render('/', 'staging.app.makeready.org')).toContain('<meta property="og:image" content="https://staging.app.makeready.org/social-share.png">')
    expect(await render('/', 'staging.app.makeready.org')).toContain('<meta property="og:url" content="https://staging.app.makeready.org/">')
  })

  it('is-active marks only the current nav link (D10)', async () => {
    const html = await render('/for-leaders')
    expect(html).toMatch(/<a href="\/for-leaders" class="is-active">/)
    expect(html.match(/class="is-active"/g)).toHaveLength(1)
  })

  it('the dropped legacy pieces are absent and the hashed stylesheet is linked (D10)', async () => {
    const html = await render('/')
    expect(html).not.toContain('csrf-token')
    expect(html).not.toContain('data-vue')
    expect(html).not.toContain('/build/')
    expect(html).toContain(`<link rel="stylesheet" href="/site/${manifest['site.css']}">`)
    expect(html).toContain('https://fonts.googleapis.com/css2?family=Inter')
  })

  it('a /pages alias renders its page, differing only in og:url (D14)', async () => {
    for (const [alias, page] of [['/pages/privacy', '/privacy'], ['/pages/terms', '/terms'], ['/pages/sms-opt-in', '/sms-terms'], ['/pages/contact', '/contact']]) {
      const strip = (h: string) => h.replace(/<meta property="og:url"[^>]*>/, '')
      expect(strip(await render(alias))).toBe(strip(await render(page)))
    }
  })

  it('the wired app serves a page, its stylesheet and an asset (D14)', async () => {
    expect((await request(site).get('/about').set('Host', 'app.makeready.org')).status).toBe(200)
    const css = await request(site).get(`/site/${manifest['site.css']}`)
    expect(css.status).toBe(200)
    expect(css.headers['cache-control']).toBe('public, max-age=31536000, immutable')
    expect((await request(site).get('/logo-mark.svg')).status).toBe(200)
  })
})
