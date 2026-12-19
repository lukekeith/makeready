import type { Request } from 'express'
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import nunjucks from 'nunjucks'
import { parse } from 'yaml'

export interface PageDef {
  template: string
  /** The `site/content/<content>.yaml` file the page reads, if any. */
  content?: string
  /** The API's FAQ scope (`GET /public/faqs/<scope>`), if the page shows FAQs. */
  faqScope?: string
}

const copyPage = (name: string): PageDef => ({ template: `pages/${name}`, content: name, faqScope: name })
const PRIVACY: PageDef = { template: 'pages/privacy' }
const TERMS: PageDef = { template: 'pages/terms' }
const SMS_OPT_IN: PageDef = { template: 'pages/sms-opt-in' }
const CONTACT: PageDef = { template: 'pages/contact' }

/** D14's 12 page paths, each with its template, copy and FAQ scope (legacy MarketingController.php:17-56, web.php:209-218). */
export const PAGES: Readonly<Record<string, PageDef>> = Object.freeze({
  '/': copyPage('home'),
  '/for-leaders': copyPage('for-leaders'),
  '/for-members': copyPage('for-members'),
  '/about': copyPage('about'),
  '/privacy': PRIVACY,
  '/terms': TERMS,
  '/sms-terms': SMS_OPT_IN,
  '/contact': CONTACT,
  '/pages/privacy': PRIVACY,
  '/pages/terms': TERMS,
  '/pages/sms-opt-in': SMS_OPT_IN,
  '/pages/contact': CONTACT,
})

interface PageMeta { title: string; description: string; og_title: string; og_description: string }

// The layout's @yield fallbacks (legacy layouts/marketing.blade.php:5-17).
const DEFAULT_TITLE = 'MakeReady'
const DEFAULT_DESCRIPTION = 'MakeReady is an invite-only experience for personal growth through human connection, accountability, and study.'
const DEFAULT_OG_DESCRIPTION = 'Personal growth through human connection, accountability, and study.'

// The pages whose copy is not in YAML set their own title and Open Graph text (legacy @section lines).
const STATIC_META: Record<string, { title: string; og_title?: string; og_description: string }> = {
  'pages/privacy': { title: 'Privacy Policy — MakeReady', og_title: 'Privacy Policy — MakeReady', og_description: 'Learn how MakeReady collects, uses, and protects your personal information.' },
  'pages/terms': { title: 'Terms of Service — MakeReady', og_title: 'Terms of Service — MakeReady', og_description: 'Terms and conditions for using the MakeReady platform, including SMS messaging terms.' },
  'pages/sms-opt-in': { title: 'SMS Opt-In — MakeReady', og_title: 'SMS Opt-In — MakeReady', og_description: 'How MakeReady obtains SMS consent from group members.' },
  'pages/contact': { title: 'Contact — MakeReady', og_title: 'Contact MakeReady', og_description: 'Get in touch with the MakeReady team.' },
}

function metaFor(def: PageDef, content: { meta?: { title: string; description: string } } | undefined): PageMeta {
  const fixed = STATIC_META[def.template]
  const title = content?.meta?.title ?? fixed?.title ?? DEFAULT_TITLE
  const description = content?.meta?.description ?? DEFAULT_DESCRIPTION
  return {
    title,
    description,
    og_title: fixed?.og_title ?? title,
    og_description: fixed?.og_description ?? (content?.meta?.description ?? DEFAULT_OG_DESCRIPTION),
  }
}

export const FAQ_TTL_MS = 300_000
const FAQ_TIMEOUT_MS = 3000
const FAQ_USER_AGENT = 'Mozilla/5.0 (compatible; MakeReady-Web/1.0)'

export interface RendererOptions {
  /** `packages/web/site` */
  siteDir: string
  /** `dist-site/manifest.json`, parsed: `{ 'site.css': '<hashed file>' }` */
  cssManifest: Record<string, string>
  apiUpstream: string
  fetch?: typeof fetch
  now?: () => number
}

export interface Renderer {
  renderPage: (page: string, req: Request) => Promise<string>
  fetchFaqs: (scope: string) => Promise<unknown[]>
}

export function createRenderer(options: RendererOptions): Renderer {
  const { siteDir, cssManifest, apiUpstream } = options
  const doFetch = options.fetch ?? fetch
  const now = options.now ?? Date.now
  const env = nunjucks.configure(join(siteDir, 'templates'), { autoescape: true, noCache: false })
  const cache = new Map<string, { faqs: unknown[]; at: number }>()
  const contentCache = new Map<string, unknown>()

  const loadContent = (name: string) => {
    if (!contentCache.has(name)) contentCache.set(name, parse(readFileSync(join(siteDir, 'content', `${name}.yaml`), 'utf8')))
    return contentCache.get(name) as { meta?: { title: string; description: string } }
  }

  async function requestFaqs(scope: string): Promise<unknown[]> {
    try {
      const res = await doFetch(`${apiUpstream}/public/faqs/${encodeURIComponent(scope)}`, {
        headers: { Accept: 'application/json', 'User-Agent': FAQ_USER_AGENT },
        signal: AbortSignal.timeout(FAQ_TIMEOUT_MS),
      })
      if (res.status !== 200) return []
      const body = (await res.json()) as { success?: unknown; faqs?: unknown }
      return body.success === true && Array.isArray(body.faqs) ? body.faqs : []
    } catch {
      return []
    }
  }

  async function fetchFaqs(scope: string): Promise<unknown[]> {
    const hit = cache.get(scope)
    if (hit && now() - hit.at < FAQ_TTL_MS) return hit.faqs
    const faqs = await requestFaqs(scope)
    cache.set(scope, { faqs, at: now() })
    return faqs
  }

  async function renderPage(page: string, req: Request): Promise<string> {
    const def = PAGES[page]
    const content = def.content ? loadContent(def.content) : undefined
    const faqs = def.faqScope ? await fetchFaqs(def.faqScope) : []
    const origin = `https://${req.headers.host ?? ''}`
    return env.render(`${def.template}.njk`, {
      content,
      faqs,
      current: page,
      origin,
      url: page === '/' ? origin : origin + page, // legacy's url()->current() has no trailing slash, home included (D15)
      css: `/site/${cssManifest['site.css']}`,
      ...metaFor(def, content),
    })
  }

  return { renderPage, fetchFaqs }
}
