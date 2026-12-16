import { readFileSync } from 'node:fs'
import type { Page } from '@playwright/test'

const fixture = (name: string) => readFileSync(new URL(`./fixtures/${name}`, import.meta.url), 'utf8')

/** Serves C3 and C5 from the committed fixtures (D40) and records every request that is not a GET. */
export async function serveFixtures(page: Page, previewStatus = 200): Promise<string[]> {
  const nonGet: string[] = []
  page.on('request', (r) => { if (r.method() !== 'GET') nonGet.push(`${r.method()} ${r.url()}`) })
  await page.route('**/api/preview/*', (route) =>
    previewStatus === 200
      ? route.fulfill({ status: 200, contentType: 'application/json', body: fixture('preview-payload.json') })
      : route.fulfill({ status: previewStatus, contentType: 'application/json', body: JSON.stringify({ success: false, code: 'PREVIEW_EXPIRED' }) }),
  )
  await page.route('**/api/design-catalogue', (route) =>
    route.fulfill({ status: 200, contentType: 'application/json', body: fixture('design-catalogue.json') }),
  )
  return nonGet
}

/** The fixture pages `gotoPage` opens: the fixture payload cut down to one page of a kind, in a theme that draws what the test checks. */
const variants = {
  // Sunday: a tab decoration, and upper case on the short tier.
  'themed-text': { kind: 'text', theme: 'sunday' },
  // Editorial: a drop cap, the reference above a run-on passage.
  'themed-bible': { kind: 'bible', theme: 'editorial' },
} as const

/** Opens `/preview/t` with C3 serving only the named page (so it is the active one) and C5 the fixture catalogue. */
export async function gotoPage(page: Page, variant: keyof typeof variants): Promise<void> {
  const { kind, theme } = variants[variant]
  const payload = JSON.parse(fixture('preview-payload.json'))
  const target = payload.activities.find((a: { kind: string }) => a.kind === kind)
  target.document.theme = { id: theme }
  payload.activities = [target]
  await serveFixtures(page)
  await page.route('**/api/preview/*', (route) => route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(payload) }))
  await page.goto('/preview/t')
  await page.locator('[data-status="ready"]').waitFor()
}
