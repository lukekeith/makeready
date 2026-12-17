import { readFileSync } from 'node:fs'
import { expect, test, type Page } from '@playwright/test'
import { serveFixtures } from './routes'

/**
 * The rail has no pill behind it (owner 2026-12-16): each page's marks are white or black by the ground behind them — a
 * colour, or a photo's stored dominant colour — and mid-swipe the rail splits along the page edge.
 */
async function openThreePages(page: Page) {
  await serveFixtures(page)
  const payload = JSON.parse(readFileSync(new URL('./fixtures/preview-payload.json', import.meta.url), 'utf8'))
  const write = payload.activities.find((a: { kind: string }) => a.kind === 'write')
  const text = payload.activities.find((a: { kind: string }) => a.kind === 'text')
  const withGround = (activity: any, key: string, background: unknown) => ({ ...activity, activityKey: key, document: { ...activity.document, background } })
  payload.activities = [
    withGround(write, 'dark', { color: '#0E4A4D' }),
    withGround(write, 'light', { color: '#F4EFE3' }),
    // A text page draws its photo; the photo never loads here, so only its stored colour can make the marks white.
    withGround(text, 'photo', { color: '#F4EFE3', image: { mediaId: 'photo-1' } }),
  ]
  payload.media['photo-1'] = { url: 'http://localhost/no-such-photo.jpg', kind: 'image', ready: true, dominantColor: '#1d2433' }
  await page.route('**/api/preview/*', (route) => route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(payload) }))
  await page.goto('/preview/t')
  await expect(page.locator('[data-status="ready"]')).toBeVisible()
}

const layers = (page: Page) => page.getByTestId('rail-layer')

async function stage(page: Page) {
  return (await page.getByTestId('stage').boundingBox())!
}

async function swipeUp(page: Page) {
  const box = await stage(page)
  const x = box.x + box.width / 2
  await page.mouse.move(x, box.y + box.height * 0.85)
  await page.mouse.down()
  await page.mouse.move(x, box.y + box.height * 0.1, { steps: 6 })
  await page.mouse.up()
  await page.waitForFunction(() => document.querySelector('[data-testid="stage"]')?.getAttribute('data-settled') === 'true')
}

test('the marks are white on a dark page, black on a light one, and follow a photo\'s stored colour', async ({ page }) => {
  await openThreePages(page)
  await expect(layers(page).first()).toHaveAttribute('data-tone', 'light')
  await swipeUp(page)
  await expect(layers(page).first()).toHaveAttribute('data-tone', 'dark')
  await swipeUp(page)
  await expect(layers(page).first()).toHaveAttribute('data-tone', 'light')
})

test('mid-swipe the rail splits along the page edge, each part in its own page\'s colour', async ({ page }) => {
  await openThreePages(page)
  const box = await stage(page)
  const x = box.x + box.width / 2
  const y0 = box.y + box.height * 0.95
  await page.mouse.move(x, y0)
  await page.mouse.down()
  // The next page's top edge reaches the rail's centre (81 % of the stage) after a drag of 19 % of the stage.
  await page.mouse.move(x, y0 - box.height * 0.19, { steps: 5 })
  await expect(layers(page).nth(0)).toHaveAttribute('data-tone', 'light')
  await expect(layers(page).nth(1)).toHaveAttribute('data-tone', 'dark')
  await expect(layers(page).nth(1)).toHaveAttribute('data-shown', 'true')
  await page.mouse.up()
})

// Owner 2026-12-16: the rail fades out when nothing has moved for two seconds, and back in the moment a finger lands.
test('the rail fades out after two still seconds and back in at the next touch, staying while the finger is down', async ({ page }) => {
  await page.clock.install()
  await openThreePages(page)
  const rail = page.getByTestId('rail')
  await expect(rail).toHaveAttribute('data-idle', 'false')
  await page.clock.runFor(1500)
  await expect(rail).toHaveAttribute('data-idle', 'false')
  await page.clock.runFor(700)
  await expect(rail).toHaveAttribute('data-idle', 'true')
  await expect(layers(page).first()).toHaveCSS('opacity', '0')

  const box = await stage(page)
  await page.mouse.move(box.x + box.width / 2, box.y + box.height / 2)
  await page.mouse.down()
  await expect(rail).toHaveAttribute('data-idle', 'false')
  await page.clock.runFor(5000)
  await expect(rail).toHaveAttribute('data-idle', 'false')
  await page.mouse.up()
  await page.clock.runFor(1500)
  await expect(rail).toHaveAttribute('data-idle', 'false')
  await page.clock.runFor(1000)
  await expect(rail).toHaveAttribute('data-idle', 'true')
})

test('a touch on a control wakes the rail too', async ({ page }) => {
  await page.clock.install()
  await openThreePages(page)
  await page.clock.runFor(2500)
  await expect(page.getByTestId('rail')).toHaveAttribute('data-idle', 'true')
  const button = (await page.getByRole('button', { name: 'In browser' }).boundingBox())!
  await page.mouse.move(button.x + button.width / 2, button.y + button.height / 2)
  await page.mouse.down()
  await expect(page.getByTestId('rail')).toHaveAttribute('data-idle', 'false')
  await page.mouse.up()
})

test('there is no pill behind the marks, and every mark is 4 wide with 2 px corners', async ({ page }) => {
  await openThreePages(page)
  await expect(page.getByTestId('rail')).toHaveCSS('background-color', 'rgba(0, 0, 0, 0)')
  const capsule = page.getByTestId('rail-layer').first().locator('.rail-slot').first()
  await expect(capsule).toHaveCSS('width', '4px')
  await expect(capsule).toHaveCSS('border-top-left-radius', '2px')
})
