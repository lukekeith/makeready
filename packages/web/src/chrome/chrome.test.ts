import { readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { describe, expect, it } from 'vitest'

const css = readFileSync(join(dirname(fileURLToPath(import.meta.url)), 'chrome.css'), 'utf8')

function rule(selector: string): string {
  const match = css.match(new RegExp(`(^|\\n)\\${selector}\\s*\\{([^}]*)\\}`))
  if (!match) throw new Error(`no ${selector} rule in chrome.css`)
  return match[2]
}

describe('the height toggle (D7)', () => {
  // agent walk round 1, E1: the iPhone host draws the page edge to edge (viewport-fit=cover), so a toggle placed only
  // by the page margin sits under the status bar, where it is covered and taps never reach it.
  it('sits below the top safe area, so a full-screen web view never puts it under the status bar', () => {
    const top = rule('.height-toggle').match(/(^|\n)\s*top:\s*([^;]+);/)?.[2] ?? ''
    expect(top).toContain('env(safe-area-inset-top')
    expect(top).toContain('var(--space-page-margin)')
  })
})
