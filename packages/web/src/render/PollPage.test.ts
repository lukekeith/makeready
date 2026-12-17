import { readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { createElement } from 'react'
import { renderToStaticMarkup } from 'react-dom/server'
import { describe, expect, it } from 'vitest'
import { PollPage, type PollDocument } from './PollPage'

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
