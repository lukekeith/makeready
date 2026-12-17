/** lesson-theme-picker Task 4: the catalogue generator and the ten line-art covers (D17, D21, D32, D33, D39, D50, F3, F7). */
import { readFileSync } from 'node:fs'
import { describe, expect, it } from 'vitest'
import { buildCatalogue, proofCover, readInputs } from '../scripts/lesson-themes/generate.mjs'

const inputs = readInputs()
const committed = JSON.parse(readFileSync('data/design-catalogue.json', 'utf8'))
const built = buildCatalogue(inputs)
const cover = (id: string) => built.coverDesigns.find((d: any) => d.id === id)

describe('lesson themes generator', () => {
  it('the proof reproduces committed covers, which fixes every unit', () => {
    for (const [id, top] of [['northstar', 440], ['summit', 470]] as const) {
      const made = proofCover(inputs.proof, id)
      const want = committed.coverDesigns.find((d: any) => d.id === id)
      for (const key of ['x', 'y', 'width'] as const) expect(made.lineArt[key]).toBeCloseTo(want.lineArt[key], 1)
      expect(made.block).toEqual({ top, align: 'center' })
    }
  })

  it('ten covers follow the 24; regenerating gives the committed file', async () => {
    expect(built.coverDesigns.slice(24).map((d: any) => [d.id, d.family, d.lineArt.artKey, d.block])).toEqual([
      ['lighthouse', 'lineArt', 'lighthouse', { top: 590, align: 'center' }], ['cairn', 'lineArt', 'cairn', { top: 566, align: 'center' }],
      ['shepherd', 'lineArt', 'crook', { top: 400, align: 'left', right: 120 }], ['livingwater', 'lineArt', 'spring', { top: 520, align: 'center' }],
      ['covenant', 'lineArt', 'rainbow', { top: 520, align: 'center' }], ['dove', 'lineArt', 'dove', { top: 480, align: 'center' }],
      ['lamp', 'lineArt', 'oillamp', { top: 500, align: 'center' }], ['harvest', 'lineArt', 'wheat', { top: 130, align: 'left' }],
      ['cup', 'lineArt', 'chalice', { top: 550, align: 'center' }], ['anchor', 'lineArt', 'anchor', { top: 580, align: 'center' }],
    ])
    expect(cover('shepherd').lineArtMore.map((d: any) => d.artKey)).toEqual(['hills'])
    expect([cover('dove').solidColor, cover('dove').starterStockId, cover('lighthouse').starterStockId, cover('lighthouse').wash.opacity]).toEqual(['#E6EDF3', null, 'beam', 0.84])
    expect(built).toEqual(committed)
    const kept = buildCatalogue({ ...inputs, catalogue: { ...committed, coverDesigns: [...committed.coverDesigns, { ...committed.coverDesigns[0], id: 'retired' }] } })
    expect(kept.coverDesigns.some((d: any) => d.id === 'retired')).toBe(true)
    expect((await import('../fixtures/dressing.js')).FIXTURE_COVER_IDS).toEqual(committed.coverDesigns.slice(0, 24).map((d: any) => d.id))
  })
})
