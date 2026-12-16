import { expect, test } from '@playwright/test'
import { serveFixtures } from './routes'

test('a preview of the fixture payload loads and sends no non-GET request', async ({ page }) => {
  const nonGet = await serveFixtures(page)
  await page.goto('/preview/t')
  await expect(page.locator('[data-status="ready"]')).toBeVisible()
  expect(nonGet).toEqual([])
})

test('a 410 posts expired and shows Retry', async ({ page }) => {
  await page.addInitScript(() => {
    ;(window as any).__posted = []
    ;(window as any).webkit = { messageHandlers: { lessonPreview: { postMessage: (m: unknown) => (window as any).__posted.push(m) } } }
  })
  await serveFixtures(page, 410)
  await page.goto('/preview/t')
  await expect(page.getByRole('button', { name: 'Retry' })).toBeVisible()
  expect(await page.evaluate(() => (window as any).__posted)).toEqual([{ type: 'expired' }])
})
