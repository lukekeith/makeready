import { readFileSync } from 'node:fs'
import type { Page } from '@playwright/test'
import { serveFixtures } from './routes'

const catalogue = JSON.parse(readFileSync(new URL('../../server/data/design-catalogue.json', import.meta.url), 'utf8')) as {
  textThemes: ({ id: string } & import('../src/render/text-metrics').CatalogueTextTheme)[]
}

/**
 * Lays a canvas text document out with the app's own `textBlockStyle` (D12) at the page's viewport width and
 * measures it the way the native viewer's `contentExtent` does: the rotated, scaled boxes of every text
 * object, from the topmost edge to the bottommost. `lines` counts the lines of all the objects.
 */
export async function measureRendered(page: Page, document: any): Promise<{ height: number; lines: number }> {
  await serveFixtures(page)
  await page.goto('/preview/t')
  const entry = document.theme ? catalogue.textThemes.find((t) => t.id === document.theme.id) : undefined
  return page.evaluate(
    async ({ document, entry }) => {
      // Served by Vite's dev server, so the page runs the app's own module, not a copy.
      const metrics = '/src/render/text-metrics.ts'
      const { textBlockStyle, resolveTextTheme } = (await import(/* @vite-ignore */ metrics)) as typeof import('../src/render/text-metrics')
      const unit = window.innerWidth / 440
      const { objects, verticalAnchor } = document.content
      const theme = entry ? resolveTextTheme(entry, objects, verticalAnchor) : undefined
      const stage = window.document.createElement('div')
      stage.style.cssText = 'position:absolute;left:0;top:0'
      window.document.body.append(stage)
      const blocks = objects.map((o: any) => {
        const el = window.document.createElement('div')
        Object.assign(el.style, textBlockStyle(o, theme, unit))
        el.style.width = `${o.transform.width * unit}px`
        el.textContent = o.text
        stage.append(el)
        return { el, o }
      })
      // A face loads when first used: wait for the ones just drawn, then for any still in flight.
      await Promise.all(
        blocks.map(({ el }: any) => {
          const s = getComputedStyle(el)
          return window.document.fonts.load(`${s.fontStyle} ${s.fontWeight} ${s.fontSize} ${s.fontFamily}`, el.textContent)
        }),
      )
      await window.document.fonts.ready
      let top = Infinity
      let bottom = -Infinity
      let lines = 0
      for (const { el, o } of blocks) {
        const range = window.document.createRange()
        range.selectNodeContents(el)
        lines += new Set([...range.getClientRects()].map((r) => Math.round(r.top))).size
        const w = o.transform.width * unit * o.transform.scale
        // The block's extent is its box less the half-gap its negative margins pull back at each edge.
        const margins = parseFloat(getComputedStyle(el).marginTop) + parseFloat(getComputedStyle(el).marginBottom)
        const h = (el.getBoundingClientRect().height + margins) * o.transform.scale
        const r = (o.transform.rotation * Math.PI) / 180
        const half = (Math.abs(w * Math.sin(r)) + Math.abs(h * Math.cos(r))) / 2
        top = Math.min(top, o.transform.y * unit - half)
        bottom = Math.max(bottom, o.transform.y * unit + half)
      }
      return { height: top <= bottom ? bottom - top : 0, lines }
    },
    { document, entry },
  )
}
