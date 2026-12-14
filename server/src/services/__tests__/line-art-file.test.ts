import { describe, it, expect } from 'vitest'
import { mkdtempSync, writeFileSync, readFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import path, { resolve } from 'node:path'
import { readLibraryFile, hashDrawing, LineArtFileError } from '../line-art.js'

const write = (body: unknown) => { const p = path.join(mkdtempSync(path.join(tmpdir(), 'la-')), 'line-art.json'); writeFileSync(p, JSON.stringify(body)); return p }
const d = (id: string, over: Record<string, unknown> = {}) => ({ id, name: id, kind: 'object', w: 212, h: 100, tags: ['t'], strokes: [{ d: 'M0,0 L1,1' }], ...over })

describe('line art library file', () => {
  it('the real library file parses: 141 drawings inside the document limits', () => {
    const art = readLibraryFile()
    expect(art).toHaveLength(141)
    expect(Math.max(...art.map((a) => a.strokes.length))).toBeLessThanOrEqual(64)
    expect(art[0]).toMatchObject({ key: 'mountain', name: 'Mountain', kind: 'object', w: 212, h: 116.3 })
    for (const key of ['waves', 'trail', 'doorway', 'vine', 'star']) expect(art.some((a) => a.key === key)).toBe(true)
    expect(hashDrawing({ ...art[0], key: 'x' })).toBe(hashDrawing(art[0]))
    expect(hashDrawing({ ...art[0], name: 'M' })).not.toBe(hashDrawing(art[0]))
  })

  it('a bad file is refused whole', () => {
    const bad = [{ version: 1, art: [d('a'), d('a')] }, { version: 1, art: [] }, { version: 2, art: [d('a')] },
      { version: 1, art: [d('a', { strokes: Array(65).fill({ d: 'M0,0' }) })] }, { version: 1, art: [d('a', { kind: 'photo' })] }]
    for (const body of bad) expect(() => readLibraryFile(write(body))).toThrow(LineArtFileError)
  })

  it('the production image and the dev container carry data/', () => {
    expect(readFileSync(resolve(__dirname, '../../../Dockerfile'), 'utf8')).toMatch(/COPY --from=builder \/app\/data \.\/data/)
    expect(readFileSync(resolve(__dirname, '../../../../docker-compose.yml'), 'utf8')).toMatch(/\.\/server\/data:\/app\/data/)
  })
})
