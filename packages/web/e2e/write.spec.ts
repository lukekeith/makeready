import { expect, test, type Page } from '@playwright/test'
import { gotoPage } from './routes'

/**
 * Owner 2026-12-16: the write page edits in place. The keyboard covers the bottom and nothing moves when it comes up
 * (WKWebView shrinks the page's height to the space above the keyboard, and the page used to scroll 404 points up); the
 * page moves up only as the text reaches the keyboard; a tap anywhere on the page puts the caret in the field.
 *
 * Playwright has no keyboard to raise, so the keyboard is the page's height shrinking while the field has focus, as
 * WKWebView reports it (innerHeight and the visual viewport both drop to the space above it).
 */
const field = (page: Page) => page.getByRole('textbox')
const top = async (page: Page, testId: string) => (await page.getByTestId(testId).boundingBox())!.y

async function raiseKeyboard(page: Page) {
  const size = page.viewportSize()!
  await page.setViewportSize({ width: size.width, height: Math.round(size.height * 0.6) })
  return size
}

test('a tap anywhere on the write page puts the caret at the end of the field', async ({ page }) => {
  await gotoPage(page, 'write')
  await page.getByText('Think about one moment this week.').click()
  await expect(field(page)).toBeFocused()
  await field(page).pressSequentially('Near')
  const box = (await page.getByTestId('write-page').boundingBox())!
  await page.mouse.click(box.x + box.width / 2, box.y + box.height * 0.8)
  await expect(field(page)).toBeFocused()
  expect(await field(page).evaluate((el: HTMLTextAreaElement) => [el.selectionStart, el.value.length])).toEqual([4, 4])
})

test('the keyboard covers the bottom and nothing moves: no scroll, the same stage, the title where it was', async ({ page }) => {
  await gotoPage(page, 'write')
  const stageBefore = (await page.getByTestId('stage').boundingBox())!
  const titleBefore = await top(page, 'write-title')
  await field(page).click()
  await raiseKeyboard(page)
  // WebKit reveals a focused field by scrolling the document; the page gives it nothing to scroll.
  await page.evaluate(() => window.scrollTo(0, 404))
  expect(await page.evaluate(() => window.scrollY)).toBe(0)
  expect((await page.getByTestId('stage').boundingBox())!.height).toBe(stageBefore.height)
  expect(await top(page, 'write-title')).toBe(titleBefore)
})

test('no element inside the viewer keeps a native scroll offset', async ({ page }) => {
  await gotoPage(page, 'write')
  await field(page).click()
  await page.evaluate(() => { document.querySelector<HTMLElement>('[data-testid="stage"]')!.scrollTop = 120 })
  await expect.poll(() => page.evaluate(() => document.querySelector<HTMLElement>('[data-testid="stage"]')!.scrollTop)).toBe(0)
})

test('typing past the keyboard pushes the page up just enough to keep the text above it, and closing it brings the page back', async ({ page }) => {
  await gotoPage(page, 'write')
  const titleBefore = await top(page, 'write-title')
  await field(page).click()
  await raiseKeyboard(page)
  await field(page).pressSequentially('A short line.')
  expect(await top(page, 'write-title')).toBe(titleBefore)
  for (let i = 0; i < 14; i++) await field(page).press('Enter')
  await field(page).pressSequentially('Still visible above the keyboard.')
  await expect.poll(async () => {
    const bottom = (await field(page).boundingBox())!
    const visible = await page.evaluate(() => window.visualViewport!.height)
    return bottom.y + bottom.height <= visible - 15
  }).toBe(true)
  expect(await top(page, 'write-title')).toBeLessThan(titleBefore)

  await field(page).blur()
  await expect.poll(() => top(page, 'write-title')).toBe(titleBefore)
})

test('starting a swipe on the write page closes the keyboard', async ({ page }) => {
  await gotoPage(page, 'write')
  await field(page).click()
  await expect(field(page)).toBeFocused()
  const box = (await page.getByTestId('stage').boundingBox())!
  await page.mouse.move(box.x + box.width / 2, box.y + box.height * 0.7)
  await page.mouse.down()
  await page.mouse.move(box.x + box.width / 2, box.y + box.height * 0.5, { steps: 4 })
  await page.mouse.up()
  await expect(field(page)).not.toBeFocused()
})
