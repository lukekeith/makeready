import { expect, test } from '@playwright/test'
import { gotoPage } from './routes'

test('captions toggle on a video with a transcript, none without', async ({ page }) => {
  await gotoPage(page, 'video-with-captions')
  await page.getByRole('button', { name: 'More' }).click()
  await page.getByRole('menuitem', { name: 'Captions On' }).click()
  await expect(page.locator('video track')).toHaveAttribute('mode', /showing/)
  await gotoPage(page, 'video-no-captions'); await page.getByRole('button', { name: 'More' }).click()
  await expect(page.getByRole('menuitem', { name: /Captions/ })).toHaveCount(0)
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
