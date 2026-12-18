import { readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { createElement } from 'react'
import { renderToStaticMarkup } from 'react-dom/server'
import { describe, expect, it } from 'vitest'
import { keyboardShift, WritePage, type WriteDocument } from './WritePage'

const here = dirname(fileURLToPath(import.meta.url))
const css = readFileSync(join(here, '../viewer/viewer.css'), 'utf8')
const html = readFileSync(join(here, '../../index.html'), 'utf8')

function rule(selector: string): string {
  const match = css.match(new RegExp(`(^|\\n)${selector.replace(/[.[\]'=]/g, '\\$&')}\\s*\\{([^}]*)\\}`))
  if (!match) throw new Error(`no ${selector} rule in viewer.css`)
  return match[2]
}

function draw(content: WriteDocument['content']): string {
  return renderToStaticMarkup(createElement(WritePage, { document: { background: { color: '#123456' }, content } }))
}

// The write page is C-166 as the iPhone draws it (WriteActivityScreen): the title, the description, then the caret and
// "Enter your thoughts" — owner 2026-12-16, typing works in place and nothing is saved.
describe('the write page (C-166)', () => {
  it('draws the title and description, and no Preview label', () => {
    const out = draw({ prompt: { text: 'What does it mean to you?' }, description: { text: 'Take a minute.' } })
    expect(out).toContain('class="write-title"')
    expect(out).toContain('What does it mean to you?')
    expect(out).toContain('class="write-description"')
    expect(out).toContain('Take a minute.')
    expect(out).not.toContain('>Preview<')
  })

  it('omits a blank description, as the app does after trimming', () => {
    expect(draw({ prompt: { text: 'Q' }, description: { text: '   ' } })).not.toContain('write-description')
  })

  it('shows the fixed "Enter your thoughts" placeholder, whatever the document says, with the static caret', () => {
    const out = draw({ prompt: { text: 'Q' }, placeholder: 'Type here' })
    expect(out).toContain('placeholder="Enter your thoughts"')
    expect(out).not.toContain('Type here')
    expect(out).toContain('class="write-caret"')
  })

  it('takes typing in a chrome-less field', () => {
    expect(draw({ prompt: { text: 'Q' } })).toContain('<textarea')
    const field = rule('.write-field')
    expect(field).toMatch(/border:\s*0/)
    expect(field).toMatch(/background:\s*transparent/)
    expect(field).toContain('var(--type-title-card)')
  })

  it('is top-aligned below the close button, in the app\'s type and spacing', () => {
    const page = rule('.write-page')
    expect(page).toContain('justify-content: flex-start')
    expect(page).toContain('env(safe-area-inset-top')
    expect(page).toContain('var(--space-section-gap)')
    expect(page).toContain('gap: var(--space-row-gap)')
    expect(rule('.write-title')).toContain('700 26px/32px')
    expect(rule('.write-title')).toContain('text-align: left')
    expect(rule('.write-description')).toContain('400 16px/22px')
    expect(rule('.write-field::placeholder')).toContain('var(--color-white-20)')
    expect(rule('.write-caret')).toContain('var(--color-white-50)')
  })
})

// lesson-theme-picker D43 (agent walk round 1, E8): on a themed page the description is in the theme's font, as the
// proof and the iPhone draw it — not only the title and the typed text.
describe('a themed write page', () => {
  it("draws the description in the theme's font at ink 80%", () => {
    const themed = rule('.write-page.is-styled .write-description')
    expect(themed).toMatch(/font-family:\s*var\(--page-font\)/)
    expect(themed).toMatch(/var\(--page-ink\) 80%/)
  })
})

// iOS zooms the page in when a field under 16px takes focus (the write field is 14px), shifting the page sideways.
describe('the page viewport', () => {
  it('never zooms in on a focused field', () => {
    expect(html).toMatch(/name="viewport"[^>]*maximum-scale=1/)
  })
})

// Owner 2026-12-16: the page moves up only as the text reaches the keyboard, by just enough to keep it above.
describe('keyboardShift', () => {
  it('is 0 while the field ends above the visible bottom, less the margin', () => {
    expect(keyboardShift({ fieldBottom: 250, visibleBottom: 568, margin: 16 })).toBe(0)
    expect(keyboardShift({ fieldBottom: 552, visibleBottom: 568, margin: 16 })).toBe(0)
  })
  it('is how far the field has grown past it', () => {
    expect(keyboardShift({ fieldBottom: 600, visibleBottom: 568, margin: 16 })).toBe(48)
  })
})
