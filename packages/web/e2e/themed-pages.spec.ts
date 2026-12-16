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
