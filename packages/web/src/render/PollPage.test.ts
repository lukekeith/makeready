import { readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { createElement } from 'react'
import { renderToStaticMarkup } from 'react-dom/server'
import { describe, expect, it } from 'vitest'
import { PollPage, type PollDocument } from './PollPage'
import { WritePage, type WriteDocument } from './WritePage'

const css = readFileSync(join(dirname(fileURLToPath(import.meta.url)), '../viewer/viewer.css'), 'utf8')

function rule(selector: string): string {
  const match = css.match(new RegExp(`(^|\\n)${selector.replace(/[.[\]'=()]/g, '\\$&')}\\s*\\{([^}]*)\\}`))
  if (!match) throw new Error(`no ${selector} rule in viewer.css`)
  return match[2]
}

function draw(content: Partial<PollDocument['content']>): string {
  const full = { prompt: { text: 'Which picture of the shepherd speaks to you most?' }, options: [{ id: 'a', label: 'Searching' }, { id: 'b', label: 'Carrying' }], ...content }
  return renderToStaticMarkup(createElement(PollPage, { document: { background: { color: '#123456' }, content: full } }))
}

// Owner 2026-12-16: the poll page is C-163 as the iPhone draws it (PollActivityScreen) — choosing works, nothing is sent.
describe('the poll page (C-163)', () => {
  it('draws the question and description, and no Preview label', () => {
    const out = draw({ description: { text: 'Pick the one that stays with you.' } })
    expect(out).toContain('class="poll-question"')
    expect(out).toContain('Which picture of the shepherd speaks to you most?')
    expect(out).toContain('class="poll-description"')
    expect(out).not.toContain('>Preview<')
  })

  it('omits a blank description', () => {
    expect(draw({ description: { text: '  ' } })).not.toContain('poll-description')
  })

  it('hints how many to choose: one, or all that apply', () => {
    expect(draw({})).toContain('>Choose one answer<')
    expect(draw({ multiple: true })).toContain('>Choose all that apply<')
  })

  it('draws a row per answer, its title then the radio ring', () => {
    const out = draw({})
    expect(out.match(/class="poll-option"/g)).toHaveLength(2)
    expect(out).toMatch(/<span class="poll-option-title">Searching<\/span><span class="poll-option-glyph"/)
  })

  it('is laid out as the app lays it: top-aligned below the close button, the question 26/32 bold, the rows 16 apart', () => {
    const page = rule('.poll-page')
    expect(page).toContain('justify-content: flex-start')
    expect(page).toContain('env(safe-area-inset-top')
    expect(page).toContain('var(--space-section-gap)')
    expect(rule('.poll-body')).toContain('gap: var(--space-row-gap)')
    expect(rule('.poll-prompt')).toContain('gap: var(--space-element-gap)')
    expect(rule('.poll-question')).toContain('700 26px/32px')
    expect(rule('.poll-description')).toContain('400 16px/22px')
    expect(rule('.poll-hint')).toContain('font: var(--type-page-title)')
    expect(rule('.poll-hint')).toContain('color: var(--color-white-50)')
    expect(rule('.poll-option')).toContain('padding: 16px 0')
    expect(rule('.poll-option')).toContain('gap: 16px')
    expect(rule('.poll-option-title')).toContain('400 16px/20px')
  })

  it('rings each answer at 22 with a 2 px stroke, filled with a dot when chosen', () => {
    const glyph = rule('.poll-option-glyph')
    expect(glyph).toContain('width: 22px')
    expect(glyph).toContain('border: 2px solid var(--color-text-secondary)')
    expect(rule(".poll-option[aria-checked='true'] .poll-option-glyph")).toContain('border-color: var(--color-text-primary)')
    expect(rule(".poll-option[aria-checked='true'] .poll-option-glyph::after")).toContain('background: var(--color-text-primary)')
  })
})

// D43: a poll or write page with a `style` draws in the theme's ink, accent and font; without it, exactly as today.
describe('a styled page (D43)', () => {
  const style = { ink: '#F3EAD6', accent: '#C9A96A', font: 'classic' }
  const poll = (s?: object) => renderToStaticMarkup(createElement(PollPage, { document: { background: { color: '#2D5A50' }, style: s,
    content: { prompt: { text: 'Where did you notice God this week?' }, options: [{ id: 'a', label: 'At work' }] } } as PollDocument }))
  const write = (s?: object) => renderToStaticMarkup(createElement(WritePage, { document: { background: { color: '#1A2E25' }, style: s,
    content: { prompt: { text: 'What is one step you can take this week?' } } } as WriteDocument }))

  it("a styled poll and a styled write page set their variables and the rules read them; unstyled is today's", () => {
    expect(poll(style)).toContain('class="poll-page is-styled"')
    for (const part of ['--page-ink:#F3EAD6', '--page-accent:#C9A96A', '--page-font:', 'background:#2D5A50']) expect(poll(style)).toContain(part)
    expect(poll()).toContain('class="poll-page"'); expect(poll()).not.toContain('--page-ink')
    expect(write(style)).toContain('is-styled'); expect(write(style)).toContain('--page-accent:#C9A96A'); expect(write()).not.toContain('is-styled')
    const p = (selector: string) => rule(`.poll-page.is-styled ${selector}`), w = (selector: string) => rule(`.write-page.is-styled ${selector}`)
    expect(p('.poll-question')).toMatch(/color:\s*var\(--page-ink\)/); expect(p('.poll-question')).toMatch(/font-family:\s*var\(--page-font\)/)
    expect(p('.poll-option')).toMatch(/border-bottom:\s*1px solid color-mix\(in srgb, var\(--page-ink\) 14%, transparent\)/)
    expect(p(".poll-option[aria-checked='true'] .poll-option-glyph::after")).toMatch(/background:\s*var\(--page-accent\);?\s*width:\s*12px|width:\s*12px[^}]*background:\s*var\(--page-accent\)/)
    expect(w('.write-caret')).toMatch(/background:\s*var\(--page-accent\)/)
    expect(w('.write-field::placeholder')).toMatch(/var\(--page-ink\) 50%/)
  })
})

// lesson-cleanup L10 (owner 2026-12-18): an unthemed poll or write page on a pale ground — every 1.0 page imported on
// white — drew its words in the dark UI's white, invisible. With no `style`, the page now takes a dark or light tone by
// contrast with its ground (as YouTube does), and a dark tone turns the text tokens black.
describe('an unthemed page on its ground (L10)', () => {
  const poll = (ground?: string, s?: object) => renderToStaticMarkup(createElement(PollPage, { document: { background: ground ? { color: ground } : undefined, style: s,
    content: { prompt: { text: 'Q' }, options: [{ id: 'a', label: 'A' }] } } as PollDocument }))
  const write = (ground?: string, s?: object) => renderToStaticMarkup(createElement(WritePage, { document: { background: ground ? { color: ground } : undefined, style: s,
    content: { prompt: { text: 'WRITE\nIs God like us?' } } } as WriteDocument }))

  it('is dark on a white or pale ground, light on a dark one, light with no ground', () => {
    expect(write('#FFFFFF')).toContain('data-tone="dark"')
    expect(poll('#FFFFFF')).toContain('data-tone="dark"')
    expect(write('#F4EFE3')).toContain('data-tone="dark"')
    expect(write('#1C1C1E')).toContain('data-tone="light"')
    expect(poll('#123456')).toContain('data-tone="light"')
    expect(write()).toContain('data-tone="light"')
  })

  it('leaves a themed page to its style', () => {
    const style = { ink: '#111111', accent: '#C9A96A', font: 'sans' }
    expect(write('#FFFFFF', style)).not.toContain('data-tone')
    expect(poll('#FFFFFF', style)).not.toContain('data-tone')
  })

  it('turns the text tokens black under a dark tone', () => {
    for (const page of ['write-page', 'poll-page']) {
      const dark = rule(`.${page}[data-tone='dark']`)
      expect(dark).toMatch(/--color-text-primary:\s*#000000/)
      expect(dark).toMatch(/--color-text-secondary:\s*rgba\(0, 0, 0, 0\.6\)/)
      expect(dark).toMatch(/--color-white-50:\s*rgba\(0, 0, 0, 0\.5\)/)
      expect(dark).toMatch(/--color-white-20:\s*rgba\(0, 0, 0, 0\.2\)/)
    }
  })
})
