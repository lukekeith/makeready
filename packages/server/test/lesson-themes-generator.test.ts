/**
 * lesson-theme-picker Task 4: the catalogue generator and the ten line-art covers (D17, D21, D32, D33, D39, D50, F3, F7).
 * Task 5: the hundred lesson themes and their text and Bible entries (D8, D17, D18, D26, D31, D34, D35, D39).
 */
import { readFileSync } from 'node:fs'
import { describe, expect, it } from 'vitest'
import { buildCatalogue, grounds, lessonThemeLists, proofCover, readInputs } from '../scripts/lesson-themes/generate.mjs'

const inputs = readInputs()
const committed = JSON.parse(readFileSync('data/design-catalogue.json', 'utf8'))
const built = buildCatalogue(inputs)
const cover = (id: string) => built.coverDesigns.find((d: any) => d.id === id)
const theme = (id: string) => built.lessonThemes.find((t: any) => t.id === id)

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

  it("a hundred themes in the proof's order, Evergreen exactly, grounds the proof's", () => {
    expect([built.lessonThemes.length, built.lessonThemes[0].id, built.lessonThemes[1].id, built.lessonThemes.at(-1).id]).toEqual([100, 'morning-prayer', 'evergreen', 'garden'])
    expect(theme('evergreen')).toEqual({
      id: 'evergreen', name: 'Evergreen', group: 'Church year', look: 'dark', for: 'Advent, steady faith, Psalm 1',
      tags: { topic: ['faithfulness', 'hope', 'growth'], season: ['advent', 'winter'], use: ['bible study', 'small group'] },
      palette: { base: '#1F3B2F', ink: '#F3EAD6', accent: '#C9A96A', font: 'classic' },
      cover: { design: 'evergreen', stockId: 'river', tone: null }, text: 'lt-evergreen', bible: 'lt-evergreen',
      poll: { ground: '#2D5A50' }, write: { ground: '#1A2E25' }, youtube: { ground: '#1F3B2F' },
    })
    expect(grounds({ base: '#1F3B2F', ink: '#F3EAD6', look: 'dark' })).toEqual({ cover: '#1F3B2F', text: '#284C3C', bible: '#1F432C', poll: '#2D5A50', write: '#1A2E25' })
  })

  it('every reference resolves and entries draw only what the renderers have', async () => {
    const { STOCK_IDS } = await import('../src/services/stock-photos.js')
    const TEXT = ['rule', 'side', 'frame', 'quote', 'ring', 'dots', 'ruled', 'corners', 'cross', 'tab', 'arch', 'panel', 'split']
    const BIBLE = ['cross', 'dots', 'frame', 'numeral', 'quote', 'ring', 'rule', 'ruled', 'side']
    const by = (list: any[]) => new Map(list.map((e) => [e.id, e]))
    const [covers, texts, bibles, art] = [by(built.coverDesigns), by(built.lessonTextThemes), by(built.lessonBibleThemes), by(inputs.lineArt.art)]
    const photo = (e: any) => ['photo', 'tint', 'window'].includes(e.background.kind)
    expect([texts.size, bibles.size]).toEqual([100, 100])
    for (const t of built.lessonThemes) {
      const [text, bible] = [texts.get(`lt-${t.id}`), bibles.get(`lt-${t.id}`)]
      expect([t.text, t.bible, !!text, !!bible, covers.has(t.cover.design)], t.id).toEqual([`lt-${t.id}`, `lt-${t.id}`, true, true, true])
      if (t.cover.stockId) expect(STOCK_IDS, t.id).toContain(t.cover.stockId)
      if (covers.get(t.cover.design).solidColor === null) expect(t.cover.stockId, `${t.id}: a photo cover needs a photo`).not.toBeNull()
      expect(photo(text) && photo(bible), `${t.id}: one photo page at most`).toBe(false)
      expect(text.decorations.every((d: any) => TEXT.includes(d.kind)) && bible.decorations.every((d: string) => BIBLE.includes(d)), t.id).toBe(true)
      expect(['lines', 'margin', 'superscript', 'pill', 'plain', 'none'], t.id).toContain(bible.verse)
    }
  })

  it('library themes are recoloured, generated ones follow the table', () => {
    const text = (id: string) => built.lessonTextThemes.find((t: any) => t.id === `lt-${id}`)
    const bible = (id: string) => built.lessonBibleThemes.find((t: any) => t.id === `lt-${id}`)
    const forest = committed.textThemes.find((t: any) => t.id === 'forest')      // Evergreen's text: a tint, so only its photo is set
    expect(text('evergreen')).toEqual({ ...forest, id: 'lt-evergreen', name: 'Evergreen', background: { ...forest.background, stockId: 'river' } })
    const chapel = committed.bibleThemes.find((t: any) => t.id === 'chapel')     // its Bible: solid, on the Bible ground
    expect(bible('evergreen')).toEqual({ ...chapel, id: 'lt-evergreen', name: 'Evergreen', background: { kind: 'solid', color: '#1F432C' } })
    expect([text('high-places').lineArt.artKey, text('high-places').lineArt.color]).toEqual(['ring', '#356592'])   // s:ring, in the accent
    const window = committed.textThemes.find((t: any) => t.id === 'window')     // Window's arch keeps its solid ground: recoloured, and the photo set
    expect(text('window-light').background).toEqual({ ...window.background, color: '#E8DDCA', stockId: 'ridge' })
  })

  it('weights and verse names map to the catalogue, and Bible falls back when both pages use the photo', () => {
    const lists = [built.lessonTextThemes, built.lessonBibleThemes]
    expect(lists.flat().every((e: any) => [400, 500, 700].includes(e.weight))).toBe(true)
    expect(built.lessonBibleThemes.some((e: any) => e.verse === 'super')).toBe(false)
    const mustard = [built.lessonTextThemes, built.lessonBibleThemes].map((l: any[]) => l.find((e) => e.id === 'lt-mustard-seed'))
    expect([mustard[0].weight, mustard[1].verse]).toEqual([700, 'superscript'])   // s:dots at 800, s:super
    const chapel = committed.bibleThemes.find((t: any) => t.id === 'chapel')
    const photoChapel = { ...chapel, background: { kind: 'photo', stockId: 'lake' } }
    const catalogue = { ...committed, bibleThemes: committed.bibleThemes.map((t: any) => (t.id === 'chapel' ? photoChapel : t)) }
    const evergreen = lessonThemeLists({ ...inputs, catalogue }).lessonBibleThemes.find((e: any) => e.id === 'lt-evergreen')
    expect([evergreen.verse, evergreen.dropCap, evergreen.background]).toEqual(['superscript', false, { kind: 'solid', color: '#1F432C' }])   // D34 d
  })

  it('a decoration or verse the renderers lack stops the generator, per kind', () => {
    const swap = (key: 'textThemes' | 'bibleThemes', id: string, change: object) =>
      ({ ...inputs, catalogue: { ...committed, [key]: committed[key].map((t: any) => (t.id === id ? { ...t, ...change } : t)) } })
    expect(() => lessonThemeLists(swap('textThemes', 'window', { decorations: [{ kind: 'numeral' }] }))).toThrow(/D18/)   // a Bible-only decoration
    expect(() => lessonThemeLists(swap('bibleThemes', 'stone', { decorations: ['corners'] }))).toThrow(/D18/)              // a text-only decoration
    expect(() => lessonThemeLists(swap('bibleThemes', 'stone', { verse: 'super' }))).toThrow(/D18/)
  })

  it('a committed lesson id is never dropped', () => {
    const retire = (list: any[]) => [...list, { ...list[0], id: `${list[0].id}-retired` }]
    const kept = buildCatalogue({ ...inputs, catalogue: { ...committed, lessonThemes: retire(committed.lessonThemes), lessonTextThemes: retire(committed.lessonTextThemes), lessonBibleThemes: retire(committed.lessonBibleThemes) } })
    expect([kept.lessonThemes, kept.lessonTextThemes, kept.lessonBibleThemes].map((l: any[]) => [l.length, l[100].id])).toEqual([
      [101, 'morning-prayer-retired'], [101, 'lt-morning-prayer-retired'], [101, 'lt-morning-prayer-retired'],
    ])
  })
})
