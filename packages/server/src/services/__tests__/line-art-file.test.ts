import { describe, it, expect } from 'vitest'
import { mkdtempSync, writeFileSync, readFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import path, { resolve } from 'node:path'
import { readLibraryFile, hashDrawing, LineArtFileError } from '../line-art.js'

const write = (body: unknown) => { const p = path.join(mkdtempSync(path.join(tmpdir(), 'la-')), 'line-art.json'); writeFileSync(p, JSON.stringify(body)); return p }
const d = (id: string, over: Record<string, unknown> = {}) => ({ id, name: id, kind: 'object', w: 212, h: 100, tags: ['t'], strokes: [{ d: 'M0,0 L1,1' }], ...over })

describe('line art library file', () => {
  it('the real library file parses: 146 drawings inside the document limits', () => {
    const art = readLibraryFile()
    expect(art).toHaveLength(146)
    expect(Math.max(...art.map((a) => a.strokes.length))).toBeLessThanOrEqual(64)
    expect(art[0]).toMatchObject({ key: 'mountain', name: 'Mountain', kind: 'object', w: 212, h: 116.3 })
    expect(art[140].key).toBe('lantern')
    for (const key of ['waves', 'trail', 'doorway', 'vine', 'star']) expect(art.some((a) => a.key === key)).toBe(true)
    expect(hashDrawing({ ...art[0], key: 'x' })).toBe(hashDrawing(art[0]))
    expect(hashDrawing({ ...art[0], name: 'M' })).not.toBe(hashDrawing(art[0]))
  })

  // theme-artwork D6, D7: the shapes the themes used to paint, as plain library drawings.
  it('the five theme shapes close the library as D6 draws them', () => {
    const art = readLibraryFile()
    const by = Object.fromEntries(art.map((a) => [a.key, a]))
    expect(art.slice(-5).map((a) => a.key)).toEqual(['ring', 'rings', 'horizon', 'quote', 'plaincross'])
    expect(by.ring).toMatchObject({ name: 'Ring', kind: 'object', w: 212, h: 212 })
    expect(by.ring.strokes).toEqual([{ d: 'M206,106 A100,100 0 1 0 6,106 A100,100 0 1 0 206,106 Z' }])
    expect(by.rings.strokes.map((s) => s.opacity)).toEqual([undefined, 0.5])
    expect(by.rings.strokes[1].d).toBe('M191.5,106 A85.5,85.5 0 1 0 20.5,106 A85.5,85.5 0 1 0 191.5,106 Z')
    expect(by.horizon).toMatchObject({ name: 'Horizon', w: 212, h: 144.2 })
    expect(by.horizon.strokes[1]).toEqual({ d: 'M6,88.5 L206,88.5' })
    // F22: a square box, so the cross's default on Forest is wider than the 40-wu minimum.
    expect(by.plaincross).toMatchObject({ name: 'Plain cross', w: 212, h: 212 })
    expect(by.plaincross.strokes).toEqual([{ d: 'M106,6 L106,206' }, { d: 'M41,69 L171,69' }])
    expect(by.quote.name).toBe('Quote mark')
    expect(by.quote.strokes).toHaveLength(2)
    expect(by.quote.strokes.every((s) => s.fill === true && s.opacity === undefined)).toBe(true)
    expect(by.cross.strokes).toHaveLength(3)
    for (const key of ['ring', 'rings', 'horizon', 'quote', 'plaincross']) expect(by[key].tags.length).toBeGreaterThanOrEqual(4)
  })

  it('the design proof carries the same 146', () => {
    const html = readFileSync(resolve(__dirname, '../../../../../docs/features/lesson-themes/design-proof.html'), 'utf8')
    expect(html).toContain('Line art (146)')
    expect(html).toContain('All (146)')
    for (const key of ['ring', 'rings', 'horizon', 'quote', 'plaincross']) expect(html).toContain(`"id":"${key}"`)
  })

  it('a bad file is refused whole', () => {
    const bad = [{ version: 1, art: [d('a'), d('a')] }, { version: 1, art: [] }, { version: 2, art: [d('a')] },
      { version: 1, art: [d('a', { strokes: Array(65).fill({ d: 'M0,0' }) })] }, { version: 1, art: [d('a', { kind: 'photo' })] }]
    for (const body of bad) expect(() => readLibraryFile(write(body))).toThrow(LineArtFileError)
  })

  it('the production image and the dev container carry data/', () => {
    expect(readFileSync(resolve(__dirname, '../../../Dockerfile'), 'utf8')).toMatch(/COPY --from=builder \/app\/packages\/server\/data \.\/data/)
    expect(readFileSync(resolve(__dirname, '../../../../../docker-compose.yml'), 'utf8')).toMatch(/\.\/packages\/server\/data:\/app\/packages\/server\/data/)
  })
})
