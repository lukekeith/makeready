import { readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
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

  it("lookupTheme finds an lt- id in its own kind's lesson list; the fixture is the server's file", () => {
    const [text, bible] = [lookupTheme(cat, 'text', 'lt-evergreen'), lookupTheme(cat, 'bible', 'lt-evergreen')]
    expect(text).toBe(cat.lessonTextThemes!.find((t) => t.id === 'lt-evergreen'))
    expect(bible).toBe(cat.lessonBibleThemes!.find((t) => t.id === 'lt-evergreen'))
    expect([bible!.verse, text!.verse]).toEqual(['margin', undefined])
    const { lessonTextThemes, lessonBibleThemes, lessonThemes, ...old } = cat
    expect(lookupTheme(old as DesignCatalogue, 'text', 'lt-evergreen')).toBeNull()
    const here = dirname(fileURLToPath(import.meta.url))
    expect(readFileSync(join(here, '../../e2e/fixtures/design-catalogue.json')).equals(readFileSync(join(here, '../../../server/data/design-catalogue.json')))).toBe(true)
  })
})
