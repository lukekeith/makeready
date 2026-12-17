import { readFileSync } from 'node:fs'
import { expect, test, type Page } from '@playwright/test'
import { serveFixtures } from './routes'

const payload = JSON.parse(readFileSync(new URL('./fixtures/preview-payload.json', import.meta.url), 'utf8'))
const kinds = new Set<string>(payload.activities.map((a: { kind: string }) => a.kind))

/** Drags the stage up by 70% of its height with a mouse pointer, then lets the settle finish. */
async function swipeUp(page: Page) {
  const box = (await page.getByTestId('stage').boundingBox())!
  const x = box.x + box.width / 2
  const y0 = box.y + box.height * 0.85
  await page.mouse.move(x, y0)
  await page.mouse.down()
  for (let i = 1; i <= 10; i++) await page.mouse.move(x, y0 - (box.height * 0.7 * i) / 10)
  await page.mouse.up()
  await page.waitForFunction(() => document.querySelector('[data-testid="stage"]')?.getAttribute('data-settled') === 'true')
}

/** Swipes up until the rail's active page moves on: a page taller than the stage first scrolls inside itself. */
async function nextPage(page: Page) {
  const rail = page.getByTestId('rail')
  const before = Number(await rail.getAttribute('data-active'))
  for (let i = 0; i < 6 && Number(await rail.getAttribute('data-active')) === before; i++) await swipeUp(page)
  await expect(rail).toHaveAttribute('data-active', String(before + 1))
}

test('the whole preview renders every page kind and sends nothing', async ({ page }) => {
  expect([...kinds].sort()).toEqual(['bible', 'cover', 'poll', 'text', 'video', 'write', 'youtube'])
  const nonGet = await serveFixtures(page)
  await page.goto('/preview/t')
  await expect(page.locator('[data-status="ready"]')).toBeVisible()
  for (const id of ['cover-page', 'text-page', 'bible-page', 'video-page', 'youtube-page', 'poll-page', 'write-page']) {
    await expect(page.getByTestId(id)).toBeVisible()
    if (id === 'poll-page') {
      // C-163 as the iPhone draws it (owner 2026-12-16): no Preview label; choosing works.
      await expect(page.getByTestId(id).getByText('Preview', { exact: true })).toHaveCount(0)
      await page.getByTestId('poll-option').first().click()
      await expect(page.getByTestId('poll-option').first()).toHaveAttribute('aria-checked', 'true')
    }
    if (id === 'write-page') {
      // C-166 as the iPhone draws it (owner 2026-12-16): no Preview label, the fixed placeholder, typing in place.
      await expect(page.getByTestId(id).getByText('Preview', { exact: true })).toHaveCount(0)
      await expect(page.getByRole('textbox')).toHaveAttribute('placeholder', 'Enter your thoughts')
      await page.getByRole('textbox').fill('Love my neighbour')
      await expect(page.getByRole('textbox')).toHaveValue('Love my neighbour')
    }
    await nextPage(page)
  }
  await expect(page.getByText('End of lesson')).toBeVisible()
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
