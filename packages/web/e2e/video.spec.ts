import { expect, test } from '@playwright/test'
import { gotoPage } from './routes'

// Owner 2026-12-17: the video page is C-135 VideoPage — no browser controls; the remaining time, scrubber, play button
// and presenter row are the page's own.
test('the video page draws C-135: no browser controls, the presenter row and the control row', async ({ page }) => {
  await gotoPage(page, 'video-with-captions')
  await expect(page.locator('video')).not.toHaveAttribute('controls', /.*/)
  await expect(page.locator('.video-presenter')).toHaveAttribute('aria-label', 'Pastor Sam')
  await expect(page.locator('.video-presenter-initials')).toHaveText('PS')
  await expect(page.locator('.video-time')).toHaveText('0:30')
  await expect(page.getByRole('slider', { name: 'Playback position' })).toHaveAttribute('aria-valuetext', '0:30 remaining')
  await expect(page.getByRole('button', { name: /^(Play|Pause)$/ })).toBeVisible()
})

test('a scrub on the video never moves the pager', async ({ page }) => {
  await gotoPage(page, 'video-with-captions')
  const slider = page.getByRole('slider', { name: 'Playback position' })
  const box = (await slider.boundingBox())!
  const before = await page.locator('[data-testid="video-page"]').boundingBox()
  await page.mouse.move(box.x + 4, box.y + box.height / 2)
  await page.mouse.down()
  await page.mouse.move(box.x + box.width / 2, box.y - 200, { steps: 8 })
  await page.mouse.up()
  expect(await page.locator('[data-testid="video-page"]').boundingBox()).toEqual(before)
})

test('captions turn on from the ⋯ menu, drawn by the page, and the choice is kept on the device', async ({ page }) => {
  await gotoPage(page, 'video-with-captions')
  await page.getByRole('button', { name: 'More' }).click()
  await page.getByRole('menuitem', { name: 'Captions On' }).click()
  await expect(page.locator('video track')).toHaveJSProperty('track.mode', 'hidden')
  expect(await page.evaluate(() => localStorage.getItem('makeready.viewer.captions'))).toBe('on')
  await page.getByRole('button', { name: 'More' }).click()
  await expect(page.getByRole('menuitem', { name: 'Captions Off' })).toBeVisible()
})

test('a video with no transcript has no ⋯ menu', async ({ page }) => {
  await gotoPage(page, 'video-no-captions')
  await expect(page.getByRole('button', { name: 'More' })).toHaveCount(0)
})

// Owner walk 2026-12-17: a stream that won't load (staging's fixture videos 404) said nothing — the play button just
// did nothing. The page now says so, and the play button tries again.
test('a video whose stream fails says it can\'t be played', async ({ page }) => {
  await page.route('**/fixtures/video-1.m3u8', (route) => route.fulfill({ status: 404, contentType: 'text/plain', body: '404 not found' }))
  await gotoPage(page, 'video-with-captions', '?muted=1')
  await expect(page.getByRole('status').filter({ hasText: 'This video can’t be played right now.' })).toBeVisible({ timeout: 15_000 })
  await expect(page.getByRole('status', { name: 'Buffering' })).toHaveCount(0)
  await expect(page.getByRole('button', { name: 'Play' })).toBeVisible()
})

test('a processing video shows its card', async ({ page }) => { await gotoPage(page, 'video-processing'); await expect(page.getByText('Processing')).toBeVisible() })

test('a YouTube page embeds its video', async ({ page }) => {
  await gotoPage(page, 'youtube')
  await expect(page.locator('iframe')).toHaveAttribute('src', /youtube-nocookie\.com\/embed\/dQw4w9WgXcQ/)
})

test('muted=1 starts the video and the YouTube embed muted (P14)', async ({ page }) => {
  await gotoPage(page, 'video-with-captions', '?muted=1')
  await expect.poll(() => page.locator('video').evaluate((v: HTMLVideoElement) => v.muted)).toBe(true)
  await gotoPage(page, 'youtube', '?muted=1')
  await expect(page.locator('iframe')).toHaveAttribute('src', /mute=1/)
})

test('without muted the YouTube embed is not muted', async ({ page }) => {
  await gotoPage(page, 'youtube')
  await expect(page.locator('iframe')).not.toHaveAttribute('src', /mute=1/)
})
