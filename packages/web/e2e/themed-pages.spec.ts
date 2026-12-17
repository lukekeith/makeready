import { expect, test } from '@playwright/test'
import { gotoPage } from './routes'

test('a themed text page draws its decoration and case', async ({ page }) => {
  await gotoPage(page, 'themed-text')
  await expect(page.getByTestId('decoration')).toBeVisible()
  await expect(page.getByTestId('text-block').first()).toHaveCSS('text-transform', 'uppercase')
})

test('a themed Bible page draws verse styles and a drop cap', async ({ page }) => {
  await gotoPage(page, 'themed-bible')
  await expect(page.getByTestId('drop-cap')).toBeVisible()
  await expect(page.getByTestId('bible-reference')).toBeVisible()
})

test('a canvas text page that fits the reference band but not the browser scales whole, its top object at T (02 §4)', async ({ page }) => {
  await page.setViewportSize({ width: 440, height: 420 }) // browser height 260: the safe band (260 - 107 - 85) is shorter than the text
  await gotoPage(page, 'themed-text')
  await page.getByRole('button', { name: 'In browser' }).click() // the preview opens full screen (D7, owner 2026-12-16)
  const pageBox = await page.getByTestId('text-page').boundingBox()
  const tops = await page.getByTestId('text-object').evaluateAll((els) => els.map((el) => el.getBoundingClientRect().top))
  expect(pageBox!.height).toBeCloseTo(260, 0) // pageHeight = viewportHeight
  expect(Math.min(...tops) - pageBox!.y).toBeCloseTo(107, 0) // the top object sits at T
})
