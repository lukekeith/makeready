import { describe, expect, it } from 'vitest'
import catalogue from '../../e2e/fixtures/design-catalogue.json'
import type { DesignCatalogue } from '../stores/PreviewStore'
import { lookupCover, lookupTheme } from './catalogue'

const cat = { ...catalogue, version: String(catalogue.version) } as DesignCatalogue

describe('theme lookup (D37)', () => {
  it('lookupCover falls back to middle', () => {
    expect(lookupCover(cat, 'nope').id).toBe('middle')
  })

  it('lookupCover returns the design it finds', () => {
    expect(lookupCover(cat, 'summit').id).toBe('summit')
  })

  it('lookupCover draws a family this build cannot draw as middle (D11)', () => {
    const odd = { ...cat, coverDesigns: [...cat.coverDesigns, { ...cat.coverDesigns[0], id: 'odd', family: 'hologram' }] }
    expect(lookupCover(odd, 'odd').id).toBe('middle')
  })

  it('lookupTheme searches by page kind', () => {
    expect(lookupTheme(cat, 'text', cat.textThemes[0].id)).toBe(cat.textThemes[0])
    expect(lookupTheme(cat, 'bible', cat.textThemes[0].id)).toBeNull()
  })

  it('lookupTheme returns null for an unknown id, a missing id and a kind with no themes', () => {
    expect(lookupTheme(cat, 'text', 'nope')).toBeNull()
    expect(lookupTheme(cat, 'text', undefined)).toBeNull()
    expect(lookupTheme(cat, 'video', cat.textThemes[0].id)).toBeNull()
  })
})
