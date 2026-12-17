// @vitest-environment happy-dom
import { readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { createElement } from 'react'
import { renderToStaticMarkup } from 'react-dom/server'
import { describe, expect, it } from 'vitest'
import { EndPage } from './EndPage'

const css = readFileSync(join(dirname(fileURLToPath(import.meta.url)), 'viewer.css'), 'utf8')

function rule(selector: string): string {
  const match = css.match(new RegExp(`(^|\\n)${selector.replace(/[.[\]'=()]/g, '\\$&')}\\s*\\{([^}]*)\\}`))
  if (!match) throw new Error(`no ${selector} rule in viewer.css`)
  return match[2]
}

const host = { messageHandlers: { lessonPreview: { postMessage() {} } } }

// D14: Close shows only inside the app, so the C-048 button tests render the page with a host stubbed.
;(window as any).webkit = host
const page = renderToStaticMarkup(createElement(EndPage, { lessonTitle: 'The Word Became Flesh' }))

// Owner 2026-12-16: the end page draws a checkmark in a circle, and its Close is the page action button every page uses.
describe('the end page', () => {
  it('draws a 160 × 160 circle with a 2 px stroke, and a checkmark inside it', () => {
    expect(page).toMatch(/<svg[^>]*class="end-check"[^>]*width="160"[^>]*height="160"/)
    expect(page).toMatch(/<circle[^>]*class="end-check-circle"[^>]*cx="80"[^>]*cy="80"[^>]*r="79"/)
    expect(page).toMatch(/class="end-check-mark"/)
    expect(page.match(/stroke-width="2"/g)).toHaveLength(2)
  })

  it('draws both in the green of the app\'s confirmation mark (C-109, color-success)', () => {
    expect(rule('.end-check-circle')).toContain('stroke: var(--color-success)')
    expect(rule('.end-check-mark')).toContain('stroke: var(--color-success)')
  })

  it('draws them in when the page arrives: the circle first, then the check', () => {
    expect(rule('.end-check-circle')).toContain('stroke-dashoffset')
    expect(rule('.end-check-mark')).toContain('stroke-dashoffset')
    const circle = rule(".pager-page[data-active='true'] .end-check-circle")
    const mark = rule(".pager-page[data-active='true'] .end-check-mark")
    expect(circle).toContain('animation: end-check-draw')
    expect(mark).toContain('animation: end-check-draw')
    expect(css).toMatch(/@keyframes end-check-draw\s*\{\s*to\s*\{\s*stroke-dashoffset:\s*0/)
  })

  it('keeps the title and "End of lesson"', () => {
    expect(page).toContain('The Word Became Flesh')
    expect(page).toContain('End of lesson')
  })

  it("closes with the page action button (C-048, prominent): full width, 44 tall, white with a black bold label", () => {
    expect(page).toMatch(/<button[^>]*class="page-action-button"[^>]*>Close<\/button>/)
    const button = rule('.page-action-button')
    expect(button).toContain('width: 100%')
    expect(button).toContain('height: 44px')
    expect(button).toContain('background: var(--color-text-primary)')
    expect(button).toContain('border: 1px solid var(--color-text-primary)')
    expect(button).toContain('border-radius: calc(var(--radius-card) + 1px)')
    expect(button).toContain('color: var(--color-black)')
    expect(button).toContain('font: var(--type-page-action-label-lg)')
    expect(rule('.page-action-button:active')).toContain('opacity: 0.6')
  })

  it('sits the button 30 above the bottom safe area, inside the page margins', () => {
    const end = rule('.end-page')
    expect(end).toContain('env(safe-area-inset-bottom')
    expect(end).toContain('30px')
    expect(end).toContain('var(--space-page-margin)')
  })

  it('without a host there is no Close', () => {
    delete (globalThis as any).window?.webkit
    const markup = renderToStaticMarkup(createElement(EndPage, { lessonTitle: 'T' }))
    expect(markup).not.toContain('>Close</button>')
    expect(markup).toContain('End of lesson')
  })

  it('with a host Close stays', () => {
    ;(globalThis as any).window = Object.assign((globalThis as any).window ?? {}, { webkit: host })
    expect(renderToStaticMarkup(createElement(EndPage, { lessonTitle: 'T' }))).toMatch(/<button[^>]*class="page-action-button"[^>]*>Close<\/button>/)
  })
})
