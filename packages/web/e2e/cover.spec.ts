import { readFileSync } from 'node:fs'
import { expect, test, type Page } from '@playwright/test'
import { serveFixtures } from './routes'

const payload = JSON.parse(readFileSync(new URL('./fixtures/preview-payload.json', import.meta.url), 'utf8'))
const cover = payload.activities.find((a: { kind: string }) => a.kind === 'cover')
const fixtureCoverId: string = cover.document.content.theme

async function openFixturePreview(page: Page) {
  await serveFixtures(page)
  await page.goto('/preview/t')
  await expect(page.locator('[data-status="ready"]')).toBeVisible()
}

test('the cover renders its design, title and default drawing', async ({ page }) => {
  await openFixturePreview(page)
  await expect(page.getByTestId('cover-page')).toHaveAttribute('data-design', fixtureCoverId)
  await expect(page.getByTestId('line-art')).toBeVisible()
})

test('the cover draws the lesson title and its date line', async ({ page }) => {
  await openFixturePreview(page)
  await expect(page.getByTestId('cover-title')).toHaveText(payload.lesson.title)
  await expect(page.getByTestId('cover-date-line')).toHaveText('Day 1')
})

test('the page draws no drawing when it carries an empty drawing list', async ({ page }) => {
  const changed = structuredClone(payload)
  changed.activities.find((a: { kind: string }) => a.kind === 'cover').document.content.lineArt = []
  await serveFixtures(page)
  await page.route('**/api/preview/*', (route) => route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(changed) }))
  await page.goto('/preview/t')
  await expect(page.getByTestId('cover-page')).toBeVisible()
  await expect(page.getByTestId('line-art')).toHaveCount(0)
})

test('an unknown cover id draws as middle', async ({ page }) => {
  const changed = structuredClone(payload)
  changed.activities.find((a: { kind: string }) => a.kind === 'cover').document.content.theme = 'nope'
  await serveFixtures(page)
  await page.route('**/api/preview/*', (route) => route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(changed) }))
  await page.goto('/preview/t')
  await expect(page.getByTestId('cover-page')).toHaveAttribute('data-design', 'middle')
})
