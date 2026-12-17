import { readFileSync } from 'node:fs'
import { expect, test, type Page } from '@playwright/test'
import { serveFixtures } from './routes'

const payload = JSON.parse(readFileSync(new URL('./fixtures/preview-payload.json', import.meta.url), 'utf8'))
const pageCount: number = payload.activities.length

async function openFixturePreview(page: Page) {
  await page.addInitScript(() => {
    ;(window as any).__posted = []
    ;(window as any).webkit = { messageHandlers: { lessonPreview: { postMessage: (m: unknown) => (window as any).__posted.push(m) } } }
  })
  await serveFixtures(page)
  await page.goto('/preview/t')
  await expect(page.locator('[data-status="ready"]')).toBeVisible()
}

const hostMessages = (page: Page) => page.evaluate(() => (window as any).__posted as unknown[])

async function stageHeight(page: Page) {
  const box = await page.getByTestId('stage').boundingBox()
  return box!.height
}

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

test('swiping through to the end page and closing', async ({ page }) => {
  await openFixturePreview(page)
  for (let i = 0; i < pageCount; i++) await swipeUp(page)
  await expect(page.getByText('End of lesson')).toBeVisible()
  await page.getByRole('button', { name: 'Close' }).click()
  expect(await hostMessages(page)).toContainEqual({ type: 'close' })
})

test('the end page has no streak and no up-next', async ({ page }) => {
  await openFixturePreview(page)
  for (let i = 0; i < pageCount; i++) await swipeUp(page)
  await expect(page.getByText('End of lesson')).toBeVisible()
  await expect(page.getByText('Walking in the light', { exact: true }).last()).toBeVisible()
  await expect(page.getByText(/streak|up next/i)).toHaveCount(0)
})

test('the preview opens full screen and the toggle switches to browser height and back (D7, owner 2026-12-16)', async ({ page }) => {
  await openFixturePreview(page)
  const full = await stageHeight(page)
  await page.getByRole('button', { name: 'In browser' }).click()
  expect(await stageHeight(page)).toBeLessThan(full)
  await page.getByRole('button', { name: 'Full screen' }).click()
  expect(await stageHeight(page)).toBe(full)
})

// Owner 2026-12-16: the end page's checkmark draws in when the page arrives, not before.
test('the end page draws its checkmark when it arrives', async ({ page }) => {
  await openFixturePreview(page)
  const circle = page.locator('.end-check-circle')
  const offset = () => circle.evaluate((el) => parseFloat(getComputedStyle(el).strokeDashoffset))
  expect(await offset()).toBeGreaterThan(400)
  for (let i = 0; i < pageCount; i++) await swipeUp(page)
  await expect(page.getByText('End of lesson')).toBeVisible()
  await expect.poll(offset).toBe(0)
  await expect.poll(() => page.locator('.end-check-mark').evaluate((el) => parseFloat(getComputedStyle(el).strokeDashoffset))).toBe(0)
  const button = (await page.getByRole('button', { name: 'Close' }).boundingBox())!
  const stage = (await page.getByTestId('stage').boundingBox())!
  expect(button.height).toBe(44)
  expect(button.width).toBe(stage.width - 32)
  expect(Math.round(stage.y + stage.height - (button.y + button.height))).toBe(30)
})

test('the rail follows the active page', async ({ page }) => {
  await openFixturePreview(page)
  await expect(page.getByTestId('rail')).toHaveAttribute('data-active', '0')
  await swipeUp(page)
  await expect(page.getByTestId('rail')).toHaveAttribute('data-active', '1')
})
