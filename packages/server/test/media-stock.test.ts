/** starters-from-backgrounds D1/D2/D8: the five stock ids answer from MakeReady Backgrounds behind GET /api/media/stock. */
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import request from 'supertest'

const { app } = await import('../src/index.js')
const { prisma } = await import('../src/lib/prisma.js')
const { bearer } = await import('./helpers/api-auth.js')
const { createContentWorld, destroyContentWorld } = await import('./helpers/content-world.js')
const { STOCK_IDS } = await import('../src/services/stock-photos.js')
const { seedMappedBackgrounds, hideBackground, seedStarter, removeStarters } = await import('./helpers/stock-backgrounds.js')

describe('stock ids resolve to Backgrounds (starters-from-backgrounds)', () => {
  let w: Awaited<ReturnType<typeof createContentWorld>>
  let backgrounds: Awaited<ReturnType<typeof seedMappedBackgrounds>>
  beforeAll(async () => { w = await createContentWorld(); backgrounds = await seedMappedBackgrounds() })
  afterAll(async () => { await destroyContentWorld(w) })

  it('the nine ids come from their Backgrounds, in order', async () => {
    expect(STOCK_IDS).toEqual(['ridge', 'river', 'lake', 'lake-wide', 'milkyway', 'meadow', 'beam', 'redrock', 'falls'])
    expect(backgrounds.milkyway.collectionKey).toBe('41-star-trails')
    await seedStarter('ridge')
    try {
      const res = await request(app).get('/api/media/stock').set('Authorization', bearer(w.leader.token))
      expect(res.body.success).toBe(true)
      expect(res.body.stock).toEqual(STOCK_IDS.map((id) => {
        const b = backgrounds[id]
        return { id, mediaId: b.id, url: b.url, thumbnailUrl: b.thumbnailUrl, width: b.width, height: b.height }
      }))
    } finally { await removeStarters() }
  })

  it('an unusable row is omitted; no auth is 401', async () => {
    await hideBackground('lake')
    await prisma.media.update({ where: { id: backgrounds.river.id }, data: { collection: null } })
    try {
      const res = await request(app).get('/api/media/stock').set('Authorization', bearer(w.leader.token))
      expect(res.body.stock.map((s: any) => s.id)).toEqual(['ridge', 'lake-wide', 'milkyway', 'meadow', 'beam', 'redrock', 'falls'])
      expect((await request(app).get('/api/media/stock')).status).toBe(401)
    } finally { await seedMappedBackgrounds() }
  })
})
