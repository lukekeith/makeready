import { readFileSync } from 'node:fs'
import { expect, test, type Page } from '@playwright/test'
import { serveFixtures } from './routes'

const payload = JSON.parse(readFileSync(new URL('./fixtures/preview-payload.json', import.meta.url), 'utf8'))
const pageCount: number = payload.activities.length

async function openFixturePreview(page: Page) {
  await serveFixtures(page)
  await page.goto('/preview/t')
  await expect(page.locator('[data-status="ready"]')).toBeVisible()
}

/** The index of the page the stage is on. */
const active = (page: Page) =>
  page.evaluate(() => Array.from(document.querySelectorAll('.pager-page')).findIndex((el) => (el as HTMLElement).dataset.active === 'true'))

/** Waits for the stage to stop moving. */
const settled = (page: Page) =>
  page.waitForFunction(() => document.querySelector('[data-testid="stage"]')?.getAttribute('data-settled') === 'true')

test('one mouse notch turns a page and a small trackpad nudge springs back', async ({ page }) => {
  await openFixturePreview(page)
  const box = (await page.getByTestId('stage').boundingBox())!
  await page.mouse.move(box.x + box.width / 2, box.y + box.height / 2)
  await page.mouse.wheel(0, 100)
  await settled(page)
  expect(await active(page)).toBe(1)
  for (let i = 0; i < 4; i++) await page.mouse.wheel(0, 10)
  await settled(page)
  expect(await active(page)).toBe(1)
})

test('arrow keys, Space and Shift+Space page', async ({ page }) => {
  await openFixturePreview(page)
  await page.keyboard.press('ArrowDown'); await settled(page)
  await page.keyboard.press('Space'); await settled(page)
  expect(await active(page)).toBe(2)
  await page.keyboard.press('Shift+Space'); await settled(page)
  await page.keyboard.press('ArrowUp'); await settled(page)
  expect(await active(page)).toBe(0)
})
