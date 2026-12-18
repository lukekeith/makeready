/** lesson-covers-everywhere Task 1: the cover document module and the design catalogue (D1, D6, D12). */
import { describe, expect, it } from 'vitest'
import { getLessonTheme } from '../src/services/design-catalogue.service.js'
import { parseActivityDocument } from '../src/services/activity-document.js'
import {
  COVER_ACTIVITY_TITLE, getCoverDesigns, coverDocumentForDesign, coverDocumentForLessonTheme, designNeedsPhoto, newCoverDocument,
} from '../src/services/lesson-cover-document.js'

describe('lesson cover document', () => {
  it("the new cover is the iPhone's new cover with a server fallback", () => {
    expect(newCoverDocument('Walking in Light')).toEqual({
      schemaVersion: 1, kind: 'cover', background: { color: '#1C1C1E' }, actions: [], chrome: { topAction: 'none' },
      fallback: { title: 'Walking in Light', body: 'Update the app to see this.' },
      content: { type: 'cover', theme: 'middle', eyebrow: { visible: true, format: 'day' }, title: {}, subtitle: { text: '', visible: true } },
    })
    expect(newCoverDocument(null).fallback).toEqual({ title: 'Cover', body: 'Update the app to see this.' })
    expect(COVER_ACTIVITY_TITLE).toBe('Cover sheet')
  })

  it('the catalogue is the 24 iPhone designs and the ten lesson-theme line-art covers in order with their recipes', () => {
    const w = (color: string, opacity: number) => ({ color, opacity })
    expect(getCoverDesigns().map((d) => [d.id, d.family, d.solidColor, d.wash])).toEqual([
      ['middle', 'fullPhoto', null, null], ['center', 'fullPhoto', null, null], ['poster', 'fullPhoto', null, null],
      ['viewfinder', 'fullPhoto', null, null], ['whisper', 'fullPhoto', null, null],
      ['band', 'photoShape', null, null], ['split', 'photoShape', null, null], ['arch', 'photoShape', null, null],
      ['polaroid', 'photoShape', null, null], ['porthole', 'photoShape', null, null],
      ['tint', 'colourised', null, w('#34228C', 0.8)], ['horizon', 'colourised', null, w('#0A4654', 0.8)],
      ['halo', 'colourised', null, w('#5C162C', 0.82)], ['evergreen', 'colourised', null, w('#16402C', 0.8)],
      ['frame', 'solid', '#1F3B2F', null], ['numeral', 'solid', '#221D4F', null],
      ['stack', 'solid', '#E9B949', null], ['notebook', 'solid', '#F4EFE3', null],
      ['summit', 'lineArt', null, w('#1C2A4A', 0.82)], ['stillwaters', 'lineArt', null, w('#0C424A', 0.82)],
      ['pathway', 'lineArt', '#EFE4D0', null], ['doorway', 'lineArt', null, w('#3A163E', 0.84)],
      ['vine', 'lineArt', '#16302A', null], ['northstar', 'lineArt', null, w('#0E122C', 0.86)],
      ['lighthouse', 'lineArt', null, w('#221442', 0.84)], ['cairn', 'lineArt', null, w('#5C2616', 0.82)],
      ['shepherd', 'lineArt', null, w('#1E3028', 0.82)], ['livingwater', 'lineArt', null, w('#08383A', 0.84)],
      ['covenant', 'lineArt', null, w('#282260', 0.82)], ['dove', 'lineArt', '#E6EDF3', null],
      ['lamp', 'lineArt', '#1B1830', null], ['harvest', 'lineArt', '#F1E6CC', null],
      ['cup', 'lineArt', '#3A1220', null], ['anchor', 'lineArt', '#0F2A3A', null],
    ])
  })

  it('a solid design takes its colour and no picture; a washed photo design takes the picture and its wash', () => {
    const solid = coverDocumentForDesign({ designId: 'vine', mediaId: 'm1', title: 'Rooted' })
    expect(solid.content.theme).toBe('vine')
    expect(solid.background).toEqual({ color: '#16302A' })
    const washed = coverDocumentForDesign({ designId: 'halo', mediaId: 'm1', title: 'Rooted' })
    expect(washed.background).toEqual({ color: '#1C1C1E', image: { mediaId: 'm1', focal: { x: 0.5, y: 0.5 } }, wash: { color: '#5C162C', opacity: 0.82 } })
    const plain = coverDocumentForDesign({ designId: 'band', mediaId: 'm2', title: 'Rooted' })
    expect(plain.background).toEqual({ color: '#1C1C1E', image: { mediaId: 'm2', focal: { x: 0.5, y: 0.5 } } })
    expect(designNeedsPhoto('band')).toBe(true)
    expect(designNeedsPhoto('notebook')).toBe(false)
    expect(() => coverDocumentForDesign({ designId: 'top', mediaId: null, title: null })).toThrow('unknown cover design top')
  })

  it("every design's document passes the cover schema", () => {
    for (const d of getCoverDesigns()) {
      const doc = coverDocumentForDesign({ designId: d.id, mediaId: d.solidColor ? null : '00000000-0000-4000-8000-000000000001', title: 'T' })
      expect(parseActivityDocument(doc, 'cover').ok).toBe(true)
    }
  })

  it("the themed cover follows the proof's rules", () => {
    const make = (id: string, mediaId: string | null) => coverDocumentForLessonTheme({ theme: getLessonTheme(id)!, mediaId, title: 'Psalm 1' })
    const image = (mediaId: string) => ({ mediaId, focal: { x: 0.5, y: 0.5 } })
    expect([make('garden', null).content.theme, make('garden', null).background]).toEqual(['vine', { color: '#1A3A2C' }])   // solid, toned
    expect(make('communion', 'm8').background).toEqual({ color: '#3A1220' })                                              // solid, no tone → base
    expect(make('campfire', 'm5').background).toEqual({ color: '#1C1C1E', image: image('m5'), wash: { color: '#3A2414', opacity: 0.78 } })
    const evergreen = make('evergreen', 'm2')
    expect(evergreen.background).toEqual({ color: '#1C1C1E', image: image('m2'), wash: { color: '#16402C', opacity: 0.8 } })
    expect(make('evergreen', null).background).toEqual({ color: '#1F3B2F' })                                              // photo missing
    expect([(evergreen as any).lessonTheme, evergreen.fallback.title, parseActivityDocument(evergreen, 'cover').ok]).toEqual(['evergreen', 'Psalm 1', true])
  })
})
