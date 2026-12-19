/**
 * D17: shared by the capture script (against the live site) and the Playwright spec (against the built Web server),
 * so both sides prepare and read a page the same way.
 */

export const SITE_PAGES = ['/', '/for-leaders', '/for-members', '/about', '/privacy', '/terms', '/sms-terms', '/contact']
export const WIDTHS = [1440, 900, 390]

/** `home` for `/`, else the path without its leading slash. */
export function slug(path) {
  return path === '/' ? 'home' : path.replace(/^\//, '')
}

export function referenceName(path, width) {
  return `${slug(path)}-${width}.png`
}

/** Resolves when `page` is ready to capture: no FAQ, lazy images loaded, fonts ready, back at the top, painted. */
export async function preparePage(page) {
  await page.evaluate(() => document.querySelectorAll('.MarketingFaq').forEach((el) => el.remove()))
  await page.evaluate(async () => {
    const step = 400
    for (let y = 0; y < document.documentElement.scrollHeight; y += step) {
      window.scrollTo(0, y)
      await new Promise((resolve) => setTimeout(resolve, 50))
    }
    window.scrollTo(0, document.documentElement.scrollHeight)
  })
  await page.evaluate(() =>
    Promise.all(
      [...document.images].map((img) =>
        img.complete ? undefined : new Promise((resolve) => { img.addEventListener('load', resolve); img.addEventListener('error', resolve) }),
      ),
    ),
  )
  await page.evaluate(() => document.fonts.ready)
  await page.evaluate(() => window.scrollTo(0, 0))
  await page.evaluate(() => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))))
}

/** `outerHTML` of each child of the `<head>` of `html`, parsed with DOMParser in `page` so no script ever alters it. */
export async function headElements(page, html) {
  return page.evaluate((source) => [...new DOMParser().parseFromString(source, 'text/html').head.children].map((el) => el.outerHTML), html)
}

const BUILD_OR_SITE = /\/(?:build|site)\//
const ORIGIN_META = /^<meta\b[^>]*\b(?:property|name)="(?:og:url|og:image|twitter:image)"/

/** Blade escapes an apostrophe as `&#039;`, Nunjucks as `&#39;`; they render the same, so compare the decoded character. */
function decodeEntities(html) {
  return html.replace(/&#(x[0-9a-f]+|\d+);/gi, (_, code) =>
    String.fromCodePoint(code[0] === 'x' || code[0] === 'X' ? parseInt(code.slice(1), 16) : Number(code)),
  )
}

/** The head list without D17's allowed differences; everything else is compared as is. */
export function normalizeHead(elements) {
  return elements
    .filter((html) => {
      if (/^<link\b/.test(html)) return !BUILD_OR_SITE.test(attr(html, 'href') ?? '')
      if (/^<script\b/.test(html)) return !BUILD_OR_SITE.test(attr(html, 'src') ?? '')
      return !/^<meta\b[^>]*\bname="csrf-token"/.test(html)
    })
    .map(decodeEntities)
    .map((html) => (ORIGIN_META.test(html) ? html.replace(/(\bcontent=")https?:\/\/[^/"]+/, '$1ORIGIN') : html))
}

function attr(html, name) {
  return new RegExp(`\\b${name}="([^"]*)"`).exec(html.slice(0, html.indexOf('>') + 1))?.[1]
}
