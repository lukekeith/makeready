/** cover-designs D11: five stock photos live in the MakeReady library behind GET /api/media/stock. R2 writes are stubbed. */
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest'
import request from 'supertest'

vi.mock('../src/services/storage.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../src/services/storage.js')>()),
  uploadImageVariants: vi.fn(async (prefix: string, baseName: string) => ({ url: `https://images.test/${prefix}/${baseName}.jpeg` })),
  objectExists: vi.fn(async () => true),
}))

const { app } = await import('../src/index.js')
const { prisma } = await import('../src/lib/prisma.js')
const { bearer } = await import('./helpers/api-auth.js')
const { createContentWorld, destroyContentWorld } = await import('./helpers/content-world.js')
const { MAKEREADY_ORG_ID } = await import('../src/services/makeready-library.js')
const { importStockPhotos, findByStockId, STOCK_PHOTOS } = await import('../src/services/stock-photos.js')

const cover = (content: Record<string, unknown> = {}, extra: Record<string, unknown> = {}) => ({
  schemaVersion: 1, kind: 'cover', background: { color: '#1C1C1E' }, actions: [], chrome: { topAction: 'none' },
  fallback: { title: 'Day 1', body: 'Update the app to see this.' },
  content: { type: 'cover', theme: 'middle', eyebrow: { text: null }, title: {}, subtitle: { text: '' }, ...content },
  ...extra,
})

describe('stock photos (cover-designs D11)', () => {
  let w: Awaited<ReturnType<typeof createContentWorld>>
  const leader = () => w.leader
  beforeAll(async () => { w = await createContentWorld(); await importStockPhotos() }) // idempotent: seeds only what is missing, never replaces a row
  afterAll(async () => { await destroyContentWorld(w) })

  it('the stock import is idempotent: five rows, none replaced', async () => {
    const before = await prisma.media.findMany({ where: { organizationId: MAKEREADY_ORG_ID, tags: { some: { tag: 'stock' } } }, orderBy: { id: 'asc' } })
    expect(await importStockPhotos()).toMatchObject({ created: 0, skipped: 5 })
    const rows = await prisma.media.findMany({ where: { organizationId: MAKEREADY_ORG_ID, tags: { some: { tag: 'stock' } } }, orderBy: { id: 'asc' } })
    expect(rows.map((r) => r.id)).toEqual(before.map((r) => r.id))
    expect(rows.map((r) => (r.exifData as any).stockId).sort()).toEqual(['lake', 'lake-wide', 'milkyway', 'ridge', 'river'])
  })

  it('a stock photo whose committed file changed is replaced under the same media id; unchanged is skipped', async () => {
    const sharp = (await import('sharp')).default
    const fresh = await sharp({ create: { width: 64, height: 48, channels: 3, background: '#2255aa' } }).jpeg().toBuffer()
    const before = (await findByStockId('ridge'))!
    const readFile = async (file: string) => (file === 'ridge.jpg' ? fresh : (await import('node:fs/promises')).readFile(new URL(`../fixtures/images/stock/${file}`, import.meta.url)))
    expect(await importStockPhotos(readFile)).toMatchObject({ created: 0, skipped: 4, replaced: 1 })
    const after = (await findByStockId('ridge'))!
    expect(after.id).toBe(before.id)
    expect(after.width).toBe(64)
    expect((after.exifData as any).stockHash).not.toBe((before.exifData as any).stockHash)
    expect(STOCK_PHOTOS.length).toBe(5)
    expect(await importStockPhotos(readFile)).toMatchObject({ created: 0, skipped: 5, replaced: 0 })
    expect(await importStockPhotos()).toMatchObject({ skipped: 4, replaced: 1 }) // the committed file comes back
  })

  it('a row with no stored hash is replaced once, then skipped', async () => {
    const row = (await findByStockId('river'))!
    const { stockHash: _drop, ...rest } = row.exifData as Record<string, unknown>
    await prisma.media.update({ where: { id: row.id }, data: { exifData: rest as any } })
    expect(await importStockPhotos()).toMatchObject({ skipped: 4, replaced: 1 })
    expect(await importStockPhotos()).toMatchObject({ skipped: 5, replaced: 0 })
  })

  it('GET /api/media/stock returns the five rows with media ids', async () => {
    const res = await request(app).get('/api/media/stock').set('Authorization', bearer(leader().token))
    expect(res.status).toBe(200)
    expect(res.body.stock.map((s: any) => s.id)).toEqual(['ridge', 'river', 'lake', 'lake-wide', 'milkyway'])
    for (const s of res.body.stock) expect(s).toMatchObject({ mediaId: expect.any(String), url: expect.any(String), width: expect.any(Number), height: expect.any(Number) })
  })

  it('a leader of another org saves a cover whose image is a stock media id', async () => {
    const mediaId = (await findByStockId('river'))!.id
    const res = await request(app).post(`/api/lesson-versions/${w.draftVersionId}/activities`).set('Authorization', bearer(w.leader.token))
      .send({ kind: 'cover', title: 'Cover', document: cover({ theme: 'band' }, { background: { color: '#1C1C1E', image: { mediaId, focal: { x: 0.5, y: 0.5 } } } }) })
    expect(res.status).toBe(201)
  })

  it('a missing stock row is omitted; unauthenticated is 401', async () => {
    // Hide the row by renaming its stockId (keeps its media id), restore in finally.
    const row = (await findByStockId('lake'))!
    const original = row.exifData as Record<string, unknown>
    await prisma.media.update({ where: { id: row.id }, data: { exifData: { ...original, stockId: 'lake-hidden' } } })
    try {
      const res = await request(app).get('/api/media/stock').set('Authorization', bearer(leader().token))
      expect(res.body.stock.map((s: any) => s.id)).not.toContain('lake')
      expect((await request(app).get('/api/media/stock')).status).toBe(401)
    } finally {
      await prisma.media.update({ where: { id: row.id }, data: { exifData: original as any } })
    }
  })
})
