import { readFileSync } from 'node:fs'
import type { Page } from '@playwright/test'
import { serveFixtures } from './routes'

const payload = JSON.parse(readFileSync(new URL('./fixtures/preview-payload.json', import.meta.url), 'utf8'))

/**
 * Draws a canvas text document with the app's own `TextPage` (the preview of a one-page lesson) at the page's viewport width and
 * measures it the way the native viewer's `contentExtent` does: the rotated, scaled boxes of every text object, from the topmost
 * edge to the bottommost. `lines` counts the lines of all the objects. Transforms are taken off before measuring, so the lines and
 * boxes read are the layout's, not the paint's (a rotated block's client rects are its bounding box's).
 */
export async function measureRendered(page: Page, document: any): Promise<{ height: number; lines: number }> {
  const one = structuredClone(payload)
  one.activities = [{ ...one.activities.find((a: { kind: string }) => a.kind === 'text'), document }]
  await serveFixtures(page)
  await page.route('**/api/preview/*', (route) => route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(one) }))
  await page.goto('/preview/t')
  await page.getByTestId('text-page').waitFor()
  return page.evaluate(async (objects: any[]) => {
    const blocks = [...window.document.querySelectorAll<HTMLElement>('[data-testid="text-block"]')]
    // A face loads when first used: wait for the ones just drawn, then for any still in flight.
    await Promise.all(
      blocks.map((el) => {
        const s = getComputedStyle(el)
        return window.document.fonts.load(`${s.fontStyle} ${s.fontWeight} ${s.fontSize} ${s.fontFamily}`, el.textContent ?? '')
      }),
    )
    await window.document.fonts.ready
    await new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve)))
    for (const el of window.document.querySelectorAll<HTMLElement>('[data-testid="text-page"] *')) if (el.style.transform) el.style.transform = 'none'
    const unit = window.innerWidth / 440
    let top = Infinity
    let bottom = -Infinity
    let lines = 0
    window.document.querySelectorAll<HTMLElement>('[data-testid="text-object"]').forEach((box, i) => {
      const o = objects[i]
      const range = window.document.createRange()
      range.selectNodeContents(box.querySelector('[data-testid="text-block"]')!)
      lines += new Set([...range.getClientRects()].map((r) => Math.round(r.top))).size
      const w = o.transform.width * unit * o.transform.scale
      const h = box.getBoundingClientRect().height * o.transform.scale
      const r = (o.transform.rotation * Math.PI) / 180
      const half = (Math.abs(w * Math.sin(r)) + Math.abs(h * Math.cos(r))) / 2
      top = Math.min(top, o.transform.y * unit - half)
      bottom = Math.max(bottom, o.transform.y * unit + half)
    })
    return { height: top <= bottom ? bottom - top : 0, lines }
  }, document.content.objects)
}
