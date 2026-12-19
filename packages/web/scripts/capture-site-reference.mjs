#!/usr/bin/env node
/**
 * D17: run by hand, never in a gate. Loads each marketing page from the live https://app.makeready.org with chromium
 * and writes site/reference/<slug>-<width>.png and <slug>-head.json, the files e2e/site-identity.spec.ts compares to.
 */
import { mkdirSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { chromium } from '@playwright/test'
import { headElements, preparePage, referenceName, SITE_PAGES, slug, WIDTHS } from './site-identity.mjs'

const ORIGIN = 'https://app.makeready.org'
const out = join(dirname(fileURLToPath(import.meta.url)), '..', 'site/reference')
mkdirSync(out, { recursive: true })

const browser = await chromium.launch()
try {
  for (const path of SITE_PAGES) {
    for (const width of WIDTHS) {
      const context = await browser.newContext({ viewport: { width, height: 900 }, deviceScaleFactor: 1 })
      const page = await context.newPage()
      const res = await page.goto(ORIGIN + path, { waitUntil: 'load' })
      if (res?.status() !== 200) throw new Error(`${path} answered ${res?.status()}`)
      if (width === WIDTHS[0]) {
        const html = await (await context.request.get(ORIGIN + path)).text()
        const blank = await context.newPage()
        await blank.goto('about:blank')
        writeFileSync(join(out, `${slug(path)}-head.json`), JSON.stringify(await headElements(blank, html), null, 2) + '\n')
      }
      await preparePage(page)
      await page.screenshot({ path: join(out, referenceName(path, width)), fullPage: true })
      await context.close()
      console.log(`captured ${path} at ${width}`)
    }
  }
} finally {
  await browser.close()
}
