import { existsSync, readFileSync } from 'node:fs'
import path from 'node:path'
import { describe, expect, it } from 'vitest'
import { parseActivityDocument } from '../../src/services/activity-document.js'
import { bibleDocument, scriptureBlock, textBlock, textDocument, textObject } from '../activity-documents.js'
import {
  applyBibleTheme,
  applyTextTheme,
  BIBLE_THEMES,
  eligibleBibleThemes,
  eligibleTextThemes,
  TEXT_THEMES,
} from '../themes.js'

const SHORT = 'Are you walking with God, or just walking near Him?'
const theme = (id: string) => TEXT_THEMES.find((t) => t.id === id)!
const bible = (id: string) => BIBLE_THEMES.find((t) => t.id === id)!
const one = (text: string, e = {}) => textDocument([textObject({ id: 'o1', text })], e)

const flow = (verseEnd: number, citeFirst: boolean, e = {}) => {
  const reference = { start: { book: 43, chapter: 3, verse: 16 }, end: { book: 43, chapter: 3, verse: verseEnd }, translation: 'ENGKJV' }
  const cite = textBlock({ id: 'c1', role: 'citation', text: 'John 3:16-18' })
  const verse = scriptureBlock({ id: 's1', text: 'a\nb\nc', startNumber: 16, reference })
  return bibleDocument(citeFirst ? [cite, verse] : [verse, cite],
    [{ bookNumber: 43, chapterStart: 3, verseStart: 16, chapterEnd: 3, verseEnd, translation: 'ENGKJV' }], e)
}

describe('fixture themes', () => {
  it("Paper on a one-line page stores the app's values", () => {
    const doc: any = applyTextTheme(one(SHORT), theme('paper'), null)
    expect(doc.theme).toEqual({ id: 'paper' })
    expect(doc.background).toEqual({ color: '#F4EFE3' })
    expect(doc.content.verticalAnchor).toBe('center')
    expect(doc.content.objects[0]).toMatchObject({
      font: 'serif', weight: 700, size: 35.8, color: '#2A2620', alignment: 'center', lineHeight: 1.3,
      transform: { x: 220, y: 493.7, width: 377.3, scale: 1, rotation: 0 },
    })
    // Slate: a panel theme loses twice its inset, and 600 is stored as 700
    const slate = (applyTextTheme(one(SHORT), theme('slate'), null) as any).content.objects[0]
    expect(slate).toMatchObject({ weight: 700, size: 33.6, alignment: 'left', transform: { x: 220, y: 481.4, width: 328 } })
  })

  it('long pages anchor to the top and several objects stack', () => {
    const long: any = applyTextTheme(one('a'.repeat(400)), theme('paper'), null)
    expect(long.content.verticalAnchor).toBe('top')
    expect(long.content.objects[0]).toMatchObject({ size: 19, alignment: 'left' })
    expect(long.content.objects[0].transform.y).toBe(298.1)
    const two: any = applyTextTheme(
      textDocument([textObject({ id: 'o1', text: 'PRAYER' }), textObject({ id: 'o2', text: 'b'.repeat(60) })]), theme('paper'), null)
    expect(two.content.objects.map((o: any) => o.transform.y)).toEqual([423.5, 521.5])
  })

  it('Parchment writes every stored field at two tiers', () => {
    const doc: any = applyBibleTheme(flow(18, false), bible('parchment'), null)
    expect(doc.theme).toEqual({ id: 'parchment' })
    expect(doc.background).toEqual({ color: '#F4EFE3' })
    expect(doc.content).toMatchObject({ padding: 28, verticalAlignment: 'center' })
    expect(doc.content.blocks.map((b: any) => b.id)).toEqual(['c1', 's1'])
    expect(doc.content.blocks[0]).toMatchObject({ font: 'sans', weight: 700, size: 13, color: '#B5442C', alignment: 'left' })
    expect(doc.content.blocks[1]).toMatchObject(
      { font: 'serif', weight: 400, size: 20, color: '#2A2620', alignment: 'left', lineHeight: 1.35, verseNumbers: 'inline' })
    const short: any = applyBibleTheme(flow(16, true), bible('parchment'), null)
    expect(short.content.blocks[1]).toMatchObject({ size: 30, alignment: 'center', lineHeight: 1.18, verseNumbers: 'hidden' })
    // Red letter, nine verses: the passage tier, the citation after its scripture
    const passage: any = applyBibleTheme(flow(24, true), bible('redletter'), null)
    expect(passage.content.blocks.map((b: any) => b.id)).toEqual(['s1', 'c1'])
    expect(passage.content).toMatchObject({ verticalAlignment: 'top', blocks: [{ size: 16, verseNumbers: 'inline' }, {}] })
  })

  it("gradients and tints are stored in the app's converted form", () => {
    expect((applyBibleTheme(flow(18, true), bible('morning'), null) as any).background).toEqual({
      color: '#FFF1D6',
      gradient: { style: 'blobs', base: '#FFF1D6', blobs: [
        { x: 0.4132, y: 0.0076, r: 0.9, color: '#FFF1D6' },
        { x: 0.5174, y: 0.5985, r: 0.9, color: '#FFD6C2' },
        { x: 0.5868, y: 0.9924, r: 0.9, color: '#F9B4C8' },
      ] },
    })
    expect((applyTextTheme(one(SHORT), theme('summit'), null) as any).background).toEqual({ color: '#000000', wash: { color: '#000000', opacity: 0.45 } })
    expect((applyBibleTheme(flow(18, true), bible('tintviolet'), 'm2') as any).background).toEqual(
      { color: '#000000', wash: { color: '#34228C', opacity: 0.8 }, image: { mediaId: 'm2', focal: { x: 0.5, y: 0.5 } } })
  })

  it('a page with its own image keeps its background', () => {
    const page: any = one(SHORT, { imageMediaId: 'own' })
    const doc: any = applyTextTheme(page, theme('paper'), null)
    expect(doc.background).toEqual(page.background)
    expect([doc.theme.id, doc.content.objects[0].size]).toEqual(['paper', 35.8])
    const verses: any = flow(18, true, { imageMediaId: 'own' })
    expect((applyBibleTheme(verses, bible('parchment'), null) as any).background).toEqual(verses.background)
  })

  it('every themed document parses, and the input is left alone', () => {
    const page = one(SHORT)
    const before = JSON.stringify(page)
    for (const t of TEXT_THEMES) expect(parseActivityDocument(applyTextTheme(page, t, 'm'), 'text').ok, t.id).toBe(true)
    for (const t of BIBLE_THEMES) expect(parseActivityDocument(applyBibleTheme(flow(18, true), t, 'm'), 'bible').ok, t.id).toBe(true)
    expect(JSON.stringify(page)).toBe(before)
    expect([TEXT_THEMES.length, BIBLE_THEMES.length, eligibleTextThemes(false).length, eligibleBibleThemes(false).length]).toEqual([24, 24, 14, 16])
  })

  const IPHONE = path.resolve(__dirname, '../../../iphone')
  it.skipIf(!existsSync(IPHONE))("the table's ids are the app's catalogue ids", () => {
    const read = (f: string) => readFileSync(path.join(IPHONE, f), 'utf8')
    const textIds = [...read('MakeReadyUI/TextTheme.swift').matchAll(/TextTheme\("([a-z]+)"/g)].map((m) => m[1])
    const bibleIds = [...read('MakeReady/UI2/Containers/Bible/BibleThemeCatalog.swift').matchAll(/^\s*id: "([a-z]+)",/gm)]
      .map((m) => m[1]).filter((id) => id !== 'blank')
    expect(TEXT_THEMES.map((t) => t.id).sort()).toEqual(textIds.sort())
    expect(BIBLE_THEMES.map((t) => t.id).sort()).toEqual(bibleIds.sort())
  })
})
