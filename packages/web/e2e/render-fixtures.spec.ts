import { expect, test } from '@playwright/test'
import { readFileSync } from 'node:fs'
import { measureRendered } from './measure-rendered'

// C8: the fixtures are authored in packages/viewer-core from D12's definition; the iPhone passes the same file.
const fixtures = JSON.parse(readFileSync(new URL('../../viewer-core/render-fixtures.json', import.meta.url), 'utf8')) as {
  name: string
  document: unknown
  expect: Record<string, { lines: number; height: number }>
}[]

// D12, D40: line counts exact, heights within 1 canvas unit, in WebKit (iOS's engine).
for (const f of fixtures)
  for (const w of [375, 393, 440])
    test(`${f.name} @${w}`, async ({ page }) => {
      test.skip(test.info().project.name !== 'webkit')
      await page.setViewportSize({ width: w, height: 956 })
      const m = await measureRendered(page, f.document)
      expect(m.lines).toBe(f.expect[w].lines)
      expect(Math.abs(m.height - f.expect[w].height)).toBeLessThanOrEqual(1)
    })
