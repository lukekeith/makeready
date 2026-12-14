import { afterAll, afterEach, beforeEach, describe, expect, it } from 'vitest'
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import path, { resolve } from 'node:path'
import pg from 'pg'
import { prisma } from '../src/lib/prisma.js'
import { LINE_ART_LOCK_KEY, LineArtFileError, listLineArt, runLineArtSyncOnBoot, syncLineArt } from '../src/services/line-art.js'

const write = (body: unknown) => { const p = path.join(mkdtempSync(path.join(tmpdir(), 'la-')), 'line-art.json'); writeFileSync(p, JSON.stringify(body)); return p }
const d = (id: string, over: Record<string, unknown> = {}) => ({ id, name: id, kind: 'object', w: 212, h: 100, tags: ['t'], strokes: [{ d: 'M0,0 L1,1' }], ...over })

describe('line art library sync', () => {
  beforeEach(async () => { await prisma.lineArt.deleteMany() })   // other suites (fixtures:reset) fill the library
  afterEach(async () => { await prisma.lineArt.deleteMany() })
  afterAll(async () => { await prisma.$disconnect() })

  it('sync inserts, updates and deletes by key; a second sync, or a bad file, changes nothing', async () => {
    expect(await syncLineArt({ prisma, file: write({ version: 1, art: [d('a'), d('b'), d('c')] }) })).toEqual({ added: 3, updated: 0, removed: 0 })
    const next = write({ version: 1, art: [d('c'), d('a', { name: 'Renamed' }), d('z')] })
    expect(await syncLineArt({ prisma, file: next })).toEqual({ added: 1, updated: 1, removed: 1 })
    expect((await prisma.lineArt.findMany({ orderBy: { position: 'asc' } })).map((r) => [r.key, r.name, r.position])).toEqual([['c', 'c', 0], ['a', 'Renamed', 1], ['z', 'z', 2]])
    const stamp = () => prisma.$queryRaw`SELECT count(*)::int AS n, max("updatedAt") AS m FROM content_activities`
    const before = await stamp()
    expect(await syncLineArt({ prisma, file: next })).toEqual({ added: 0, updated: 0, removed: 0 })
    expect(await stamp()).toEqual(before)   // D17
    await expect(syncLineArt({ prisma, file: write({ version: 1, art: [] }) })).rejects.toBeInstanceOf(LineArtFileError)
    expect(await prisma.lineArt.count()).toBe(3)   // F12
  })

  it('an instance that loses the lock skips', async () => {
    const pool = new pg.Pool({ connectionString: process.env.DIRECT_URL || process.env.DATABASE_URL, max: 1 })
    const client = await pool.connect()
    try {
      await client.query('BEGIN'); await client.query('SELECT pg_advisory_xact_lock($1)', [LINE_ART_LOCK_KEY])
      expect(await syncLineArt({ prisma, file: write({ version: 1, art: [d('a')] }) })).toBeNull()
      expect(await prisma.lineArt.count()).toBe(0)
    } finally { await client.query('ROLLBACK'); client.release(); await pool.end() }
  })

  it('listLineArt returns the file order, the contract fields and an ETag that follows the content', async () => {
    const stroke = { d: 'M0,0', tone: 2, opacity: 0.5, dash: [4, 6], fill: true }
    await syncLineArt({ prisma, file: write({ version: 1, art: [d('b'), d('a', { kind: 'edge', strokes: [stroke] })] }) })
    const first = await listLineArt()
    expect(first.art[1]).toEqual({ key: 'a', name: 'a', kind: 'edge', w: 212, h: 100, tags: ['t'], strokes: [stroke] })
    expect(first.art.map((a) => a.key)).toEqual(['b', 'a'])
    await syncLineArt({ prisma, file: write({ version: 1, art: [d('b', { name: 'B' }), d('a')] }) })
    expect((await listLineArt()).etag).not.toBe(first.etag)
  })

  it('the boot sync never throws and the script exists', async () => {
    expect(JSON.parse(readFileSync(resolve(__dirname, '../package.json'), 'utf8')).scripts['data:line-art']).toBe('tsx src/scripts/line-art-sync.ts')
    expect(readFileSync(resolve(__dirname, '../src/index.ts'), 'utf8')).toMatch(/runLineArtSyncOnBoot\(\)/)
    await expect(runLineArtSyncOnBoot()).resolves.toBeUndefined()
    expect(await prisma.lineArt.count()).toBe(141)
  })
})
