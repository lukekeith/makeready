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
