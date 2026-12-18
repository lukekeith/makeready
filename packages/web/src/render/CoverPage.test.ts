import { describe, expect, it } from 'vitest'
import catalogue from '../../e2e/fixtures/design-catalogue.json'
import { coverBlock, coverDrawings, dateLine } from './CoverPage'

const design = (id: string) => catalogue.coverDesigns.find((d) => d.id === id)! as Record<string, any>

const now = new Date(2026, 11, 16, 10) // Wed 16 Dec 2026, device time

describe('the cover date line', () => {
  it('draws Day N for the day format', () => {
    expect(dateLine({ format: 'day' }, 3, null, now)).toEqual({ text: 'Day 3', isDay: true })
  })

  it('draws today in the device time zone when the scheduled date is null (D28)', () => {
    expect(dateLine({ format: 'monthDay' }, 1, null, now)?.text).toBe('Dec 16')
    expect(dateLine({ format: 'weekday' }, 1, null, now)?.text).toBe('Wednesday')
    expect(dateLine({ format: 'year' }, 1, null, now)?.text).toBe('2026')
    expect(dateLine({ format: 'monthYear' }, 1, null, now)?.text).toBe('Dec 2026')
  })

  it('draws the scheduled instant when there is one', () => {
    const noon = new Date(2027, 2, 5, 12).toISOString()
    expect(dateLine({ format: 'monthDay' }, 1, noon, now)?.text).toBe('Mar 5')
  })

  it('is hidden when invisible, and a day line with no day draws nothing', () => {
    expect(dateLine({ visible: false, format: 'day' }, 1, null, now)).toBeNull()
    expect(dateLine({ format: 'day' }, null, null, now)).toBeNull()
  })

  it('falls back to the stored text, else the day', () => {
    expect(dateLine({ text: 'Day 1' }, 1, null, now)).toEqual({ text: 'Day 1', isDay: true })
    expect(dateLine({ text: 'Kickoff' }, 1, null, now)).toEqual({ text: 'Kickoff', isDay: false })
    expect(dateLine({}, 4, null, now)).toEqual({ text: 'Day 4', isDay: true })
  })
})

it("a design's block places its title; lineArtMore follows the design's drawing", () => {
  expect(coverBlock(design('lighthouse'))).toEqual({ top: 590, right: 28, alignsLeft: false })
  expect(coverBlock(design('shepherd'))).toEqual({ top: 400, right: 120, alignsLeft: true })
  expect(coverBlock(design('northstar'))).toEqual({ top: 440 })
  expect(coverDrawings({}, design('shepherd')).map((d: any) => d.artKey)).toEqual(['crook', 'hills'])
  expect(coverDrawings({ lineArt: [] }, design('shepherd'))).toEqual([])
})

it('a cover whose lineArt holds the crook and the hills entries draws both, in order (D33)', () => {
  const entry = (artKey: string, d: Record<string, any>) => ({
    id: `a-${artKey}`, artKey, w: d.w, h: d.h, strokes: d.strokes, color: d.color, tones: d.tones,
    transform: { x: d.x, y: d.y, width: d.width, rotation: d.rotation }, fromTheme: 'shepherd',
  })
  const shepherd = design('shepherd')
  const stored = [entry('crook', shepherd.lineArt), entry('hills', shepherd.lineArtMore[0])]
  const drawn = coverDrawings({ lineArt: stored as any }, shepherd) as Record<string, any>[]
  expect(drawn.map((d) => d.artKey)).toEqual(['crook', 'hills'])
  expect(drawn.map((d) => [d.x, d.y, d.width])).toEqual([shepherd.lineArt, shepherd.lineArtMore[0]].map((d: any) => [d.x, d.y, d.width]))
})
