import { readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { expect, test } from '@playwright/test'
import { headElements, normalizeHead, preparePage, referenceName, SITE_PAGES, slug, WIDTHS } from '../scripts/site-identity.mjs'

const webRoot = join(dirname(fileURLToPath(import.meta.url)), '..')

// D17, D24: the references are macOS renders of today's app.makeready.org.
test.skip(process.platform !== 'darwin', 'references are macOS renders')

// The page links its carousel screenshots at `https://<Host>/…` as legacy does; this server answers plain http, so
// those requests are answered from it here. Nothing else on the page is rerouted.
test.beforeEach(async ({ page }) => {
  await page.route(/^https:\/\/127\.0\.0\.1:5191\//, (route) => route.fetch({ url: route.request().url().replace('https:', 'http:') }).then((res) => route.fulfill({ response: res })))
})

for (const path of SITE_PAGES) for (const width of WIDTHS) {
  test(`${path} at ${width} matches today's app.makeready.org (D3, D17)`, async ({ page }) => {
    await page.setViewportSize({ width, height: 900 })
    const res = await page.goto(path)
    expect(res!.status()).toBe(200)
    await preparePage(page)
    await expect(page).toHaveScreenshot(referenceName(path, width), { fullPage: true, maxDiffPixelRatio: 0.001 })
  })
}

for (const path of SITE_PAGES) {
  test(`${path} has today's <head> (D3, D17)`, async ({ page, request }) => {
    await page.goto('about:blank')
    const ours = normalizeHead(await headElements(page, await (await request.get(path)).text()))
    const theirs = normalizeHead(JSON.parse(readFileSync(join(webRoot, 'site/reference', `${slug(path)}-head.json`), 'utf8')))
    expect(ours).toEqual(theirs)
  })
}
