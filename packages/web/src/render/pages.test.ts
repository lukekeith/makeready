import { describe, expect, it } from 'vitest'
import { bibleTier, citationIndexes, themeZone } from './BiblePage'
import { normalizeDecorations, wu } from './decorations'
import { placeCanvas } from './TextPage'

describe('placeCanvas (02 §4)', () => {
  it('centres a short composition on a viewport taller than the reference', () => {
    expect(placeCanvas({ extent: { top: 400, bottom: 500 }, viewport: 1056, anchor: 'center' })).toEqual({ offset: 50, pageHeight: 1056, fits: true })
  })
  it('nudges a composition that sits under the top inset down to it', () => {
    expect(placeCanvas({ extent: { top: 40, bottom: 140 }, viewport: 956, anchor: 'top' }).offset).toBe(107 - 40)
  })
  it('starts a composition too tall for the viewport at the top inset and grows the page by the end space', () => {
    const p = placeCanvas({ extent: { top: 200, bottom: 1400 }, viewport: 956, anchor: 'center' })
    expect(p).toEqual({ offset: 107 - 200, pageHeight: 1400 + (107 - 200) + 85, fits: false })
  })
})

describe('Bible flow helpers', () => {
  it('counts verses into D3 tiers', () => {
    const block = (a: number, b: number) => ({ id: 'x', kind: 'scripture', reference: { start: { verse: a }, end: { verse: b } } })
    expect(bibleTier([block(3, 3)])).toBe('short')
    expect(bibleTier([block(3, 5)])).toBe('medium')
    expect(bibleTier([block(1, 8)])).toBe('long')
    expect(bibleTier([block(1, 9)])).toBe('passage')
  })
  it('pairs each scripture block with the citation before it, else after it', () => {
    expect(citationIndexes([{ kind: 'text', role: 'citation' }, { kind: 'scripture' }, { kind: 'scripture' }, { kind: 'text', role: 'citation' }])).toEqual([0, 3])
    expect(citationIndexes([{ kind: 'text', role: 'body' }, { kind: 'scripture' }])).toEqual([])
  })
  it('insets a framed theme and starts a banded one below its band', () => {
    expect(themeZone({ decorations: ['frame'], padding: 28 })).toEqual({ top: wu(126), bottom: wu(126), left: wu(40), right: wu(40) })
    expect(themeZone({ decorations: [], band: '#6B2D1F', padding: 28 }).top).toBe(wu(212))
  })
  it('reads a decoration given as a name or as an object, and drops anything else', () => {
    expect(normalizeDecorations(['rule', { kind: 'panel', color: '#fff' }, 3, null])).toEqual([{ kind: 'rule' }, { kind: 'panel', color: '#fff' }])
  })
})
