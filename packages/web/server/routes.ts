export type Upstream = 'web' | 'api' | 'legacy'

/** D14's owned page paths, in its order. */
export const PAGE_PATHS: readonly string[] = Object.freeze([
  '/', '/for-leaders', '/for-members', '/about', '/privacy', '/terms', '/sms-terms', '/contact',
  '/pages/privacy', '/pages/terms', '/pages/sms-opt-in', '/pages/contact',
])

/** D14's lists as data. */
export const ROUTES = Object.freeze({
  pages: PAGE_PATHS,
  assets: Object.freeze(['/logo-mark.svg', '/social-share.png', '/favicon.ico', '/robots.txt', '/iphone-17-pro-max.png', '/_web/health']),
  assetPrefixes: Object.freeze(['/screenshots/', '/images/', '/site/', '/viewer/']),
  legacyPreview: /^\/preview\/(lesson|study|activity)(\/|$)/,
  apiToLegacy: Object.freeze([/^\/api\/bible\/[^/]+\/[^/]+\/[^/]+$/, /^\/api\/member-session$/]),
})

const WEB_PREVIEW = [/^\/preview\/(lessons|scheduled-lessons)\/[^/]+$/, /^\/preview\/[^/]+$/]

/** The owned page a pathname names (one trailing slash trimmed), or null. */
export function pagePath(pathname: string): string | null {
  const p = pathname.length > 1 && pathname.endsWith('/') ? pathname.slice(0, -1) : pathname
  return PAGE_PATHS.includes(p) ? p : null
}

/** Which upstream serves a pathname. The order of the checks is the rule (D14). */
export function routeFor(pathname: string): Upstream {
  if (ROUTES.legacyPreview.test(pathname)) return 'legacy'
  if (pagePath(pathname) !== null) return 'web'
  if (ROUTES.assets.includes(pathname)) return 'web'
  if (ROUTES.assetPrefixes.some((prefix) => pathname.startsWith(prefix))) return 'web'
  if (WEB_PREVIEW.some((re) => re.test(pathname))) return 'web'
  if (ROUTES.apiToLegacy.some((re) => re.test(pathname))) return 'legacy'
  if (pathname === '/api' || pathname === '/auth' || pathname.startsWith('/api/') || pathname.startsWith('/auth/')) return 'api'
  return 'legacy'
}
