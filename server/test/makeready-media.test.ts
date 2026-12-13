/** media-library D2/D15/D18: the super-admin MakeReady media API. R2 writes are stubbed. */
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest'
import request from 'supertest'
import sharp from 'sharp'

// extractKeyFromUrl (the repair's key) only knows URLs under R2_PUBLIC_URL.
process.env.R2_PUBLIC_URL = 'https://images.test'

const objectExistsMock = vi.hoisted(() => vi.fn(async (_key: string) => true))
vi.mock('../src/services/storage.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../src/services/storage.js')>()),
  objectExists: objectExistsMock,
  uploadImageVariants: vi.fn(async (prefix: string, baseName: string) => ({ url: `https://images.test/${prefix}/${baseName}.jpeg` })),
}))

const enrich = vi.hoisted(() => vi.fn())
vi.mock('../src/services/media-library.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../src/services/media-library.js')>()),
  enrichMediaWithAI: enrich,
}))

const { app } = await import('../src/index.js')
const { createMakeReadyMedia, importBackgrounds } = await import('../src/services/makeready-media.js')
const { prisma } = await import('../src/lib/prisma.js')
const { createUserWithApiKey, bearer } = await import('./helpers/api-auth.js')
const { MAKEREADY_ORG_ID, MAKEREADY_SYSTEM_USER_ID } = await import('../src/services/makeready-library.js')

describe('/api/makeready/media (media-library D15)', () => {
  const stamp = Date.now()
  const slug = `test-slug-${stamp}`
  let admin: { userId: string; token: string }
  let leader: { userId: string; token: string }
  let id: string
  const image = () => sharp({ create: { width: 16, height: 9, channels: 3, background: '#335577' } }).jpeg().toBuffer().then((b) => b.toString('base64'))

  beforeAll(async () => {
    admin = await createUserWithApiKey({ email: `mrm-s-${stamp}@cl.test`, name: 'Super', isSuperAdmin: true })
    leader = await createUserWithApiKey({ email: `mrm-l-${stamp}@cl.test`, name: 'Leader' })
  })
  afterAll(async () => {
    await prisma.media.deleteMany({ where: { organizationId: MAKEREADY_ORG_ID, title: { startsWith: `MRM ${stamp}` } } })
    await prisma.apiKey.deleteMany({ where: { userId: { in: [admin.userId, leader.userId] } } })
    await prisma.user.deleteMany({ where: { id: { in: [admin.userId, leader.userId] } } })
  })

  it('a super admin adds an image to the MakeReady org as the system user', async () => {
    const res = await request(app).post('/api/makeready/media').set('Authorization', bearer(admin.token))
      .send({ imageData: await image(), title: `MRM ${stamp} cover`, description: 'Alt words', altText: 'Alt words', tags: ['Lesson', ' John '], d2mSlug: slug })
    expect(res.status).toBe(201)
    id = res.body.data.id
    const row = await prisma.media.findUniqueOrThrow({ where: { id }, include: { tags: true } })
    expect(row).toMatchObject({ organizationId: MAKEREADY_ORG_ID, uploadedBy: MAKEREADY_SYSTEM_USER_ID, source: 'import', description: 'Alt words' })
    expect(row.url).toContain('/makeready/')
    expect(row.tags.map((t) => t.tag).sort()).toEqual(['john', 'lesson'])
  })

  it('refuses the same d2m slug twice', async () => {
    const res = await request(app).post('/api/makeready/media').set('Authorization', bearer(admin.token))
      .send({ imageData: await image(), title: `MRM ${stamp} again`, d2mSlug: slug })
    expect(res.status).toBe(409)
  })

  it('refuses a leader', async () => {
    const res = await request(app).post('/api/makeready/media').set('Authorization', bearer(leader.token))
      .send({ imageData: await image(), title: `MRM ${stamp} nope` })
    expect(res.status).toBe(403)
    expect((await request(app).patch(`/api/makeready/media/${id}`).set('Authorization', bearer(leader.token)).send({ title: 'x' })).status).toBe(403)
  })

  it('PATCH replaces tags; DELETE hides the row', async () => {
    const patched = await request(app).patch(`/api/makeready/media/${id}`).set('Authorization', bearer(admin.token)).send({ tags: ['Psalms'] })
    expect(patched.status).toBe(200)
    expect(patched.body.data.tags).toEqual(['psalms'])
    expect((await request(app).delete(`/api/makeready/media/${id}`).set('Authorization', bearer(admin.token))).status).toBe(200)
    expect((await prisma.media.findUniqueOrThrow({ where: { id } })).isActive).toBe(false)
  })

  it('404s a row outside the MakeReady org', async () => {
    const res = await request(app).patch('/api/makeready/media/00000000-0000-4000-8000-000000000000').set('Authorization', bearer(admin.token)).send({ title: 'x' })
    expect(res.status).toBe(404)
  })
})

describe('Backgrounds (theme-backgrounds)', () => {
  const stamp = Date.now()
  let admin: { userId: string; token: string }
  let leader: { userId: string; token: string }
  let smallBuffer: Buffer
  let smallImage: string

  beforeAll(async () => {
    admin = await createUserWithApiKey({ email: `mrb-s-${stamp}@cl.test`, name: 'Super', isSuperAdmin: true })
    leader = await createUserWithApiKey({ email: `mrb-l-${stamp}@cl.test`, name: 'Leader' })
    smallBuffer = await sharp({ create: { width: 16, height: 9, channels: 3, background: '#335577' } }).jpeg().toBuffer()
    smallImage = smallBuffer.toString('base64')
  })
  afterAll(async () => {
    await prisma.media.deleteMany({ where: { organizationId: MAKEREADY_ORG_ID, title: { startsWith: `MRM ${stamp}` } } })
    await prisma.apiKey.deleteMany({ where: { userId: { in: [admin.userId, leader.userId] } } })
    await prisma.user.deleteMany({ where: { id: { in: [admin.userId, leader.userId] } } })
  })

  it('stores a Background full screen with its key', async () => {
    const tall = (await sharp({ create: { width: 1200, height: 3000, channels: 3, background: '#224466' } }).jpeg().toBuffer()).toString('base64')
    const res = await request(app).post('/api/makeready/media').set('Authorization', bearer(admin.token))
      .send({ imageData: tall, title: `MRM ${stamp} bg`, altText: 'a', collection: 'backgrounds', collectionKey: `bg-${stamp}` })
    expect(res.status).toBe(201)
    expect(res.body.data.collection).toBe('backgrounds')
    const row = await prisma.media.findUniqueOrThrow({ where: { id: res.body.data.id } })
    expect(row.collectionKey).toBe(`bg-${stamp}`)
    expect(row.height).toBe(2868)
    expect(row.width).toBeLessThanOrEqual(1320)
    expect(row.url).toContain(`/makeready/bg-${stamp}-`)
  })

  it('a non-Background keeps the 1200 cap and records the stored size', async () => {
    const big = (await sharp({ create: { width: 2400, height: 1200, channels: 3, background: '#112233' } }).jpeg().toBuffer()).toString('base64')
    const res = await request(app).post('/api/makeready/media').set('Authorization', bearer(admin.token)).send({ imageData: big, title: `MRM ${stamp} wide` })
    const row = await prisma.media.findUniqueOrThrow({ where: { id: res.body.data.id } })
    expect([row.width, row.height]).toEqual([1200, 600])
    expect(row.collection).toBeNull()
  })

  it('refuses a repeat key — active, hidden, or removed from the collection', async () => {
    const send = () => request(app).post('/api/makeready/media').set('Authorization', bearer(admin.token))
      .send({ imageData: smallImage, title: `MRM ${stamp} dup`, altText: 'a', collection: 'backgrounds', collectionKey: `dup-${stamp}` })
    const first = await send()
    expect(first.status).toBe(201)
    expect((await send()).status).toBe(409)
    await prisma.media.update({ where: { id: first.body.data.id }, data: { isActive: false } })
    expect((await send()).status).toBe(409)
    await request(app).patch(`/api/makeready/media/${first.body.data.id}`).set('Authorization', bearer(admin.token)).send({ collection: null })
    expect((await send()).status).toBe(409)
  })

  it('the pairing rule is a 400 either way', async () => {
    const post = (extra: object) => request(app).post('/api/makeready/media').set('Authorization', bearer(admin.token)).send({ imageData: smallImage, title: `MRM ${stamp} p`, ...extra })
    expect((await post({ collection: 'backgrounds' })).status).toBe(400)
    expect((await post({ collectionKey: `k-${stamp}` })).status).toBe(400)
    expect((await post({ collection: 'other', collectionKey: `k2-${stamp}` })).status).toBe(400)
  })

  it('a leader cannot create a Background', async () => {
    const res = await request(app).post('/api/makeready/media').set('Authorization', bearer(leader.token))
      .send({ imageData: smallImage, title: `MRM ${stamp} l`, collection: 'backgrounds', collectionKey: `l-${stamp}` })
    expect(res.status).toBe(403)
  })

  it('AI enrichment runs only when neither alt text nor tags came', async () => {
    enrich.mockClear()
    const bare = await createMakeReadyMedia({ image: smallBuffer, title: `MRM ${stamp} ai`, collection: 'backgrounds', collectionKey: `ai-${stamp}` })
    expect(enrich).toHaveBeenCalledWith(bare.id, bare.url, expect.objectContaining({ title: `MRM ${stamp} ai` }))
    enrich.mockClear()
    await createMakeReadyMedia({ image: smallBuffer, title: `MRM ${stamp} ai2`, tags: ['sky'], collection: 'backgrounds', collectionKey: `ai2-${stamp}` })
    expect(enrich).not.toHaveBeenCalled()
  })

  it('PATCH unhides, removes from and refuses re-adding a keyless row', async () => {
    const bg = await createMakeReadyMedia({ image: smallBuffer, title: `MRM ${stamp} h`, altText: 'a', collection: 'backgrounds', collectionKey: `h-${stamp}` })
    await prisma.media.update({ where: { id: bg.id }, data: { isActive: false } })
    const patch = (body: object, id = bg.id) => request(app).patch(`/api/makeready/media/${id}`).set('Authorization', bearer(admin.token)).send(body)
    expect((await patch({ isActive: true })).status).toBe(200)
    expect((await prisma.media.findUniqueOrThrow({ where: { id: bg.id } })).isActive).toBe(true)
    await patch({ collection: null })
    const row = await prisma.media.findUniqueOrThrow({ where: { id: bg.id } })
    expect([row.collection, row.collectionKey]).toEqual([null, `h-${stamp}`])
    const plain = await createMakeReadyMedia({ image: smallBuffer, title: `MRM ${stamp} plain` })
    expect((await patch({ collection: 'backgrounds' }, plain.id)).status).toBe(400)
  })

  it('importBackgrounds creates, then skips, then repairs a missing object', async () => {
    const item = { key: `fx-${stamp}`, title: `MRM ${stamp} fx`, altText: 'a ridge at dawn', tags: ['dawn'], file: smallBuffer }
    expect(await importBackgrounds([item])).toEqual({ created: 1, skipped: 0, repaired: 0 })
    expect(await importBackgrounds([item])).toEqual({ created: 0, skipped: 1, repaired: 0 })
    objectExistsMock.mockResolvedValueOnce(false)
    expect(await importBackgrounds([item])).toEqual({ created: 0, skipped: 0, repaired: 1 })
    const row = await prisma.media.findFirstOrThrow({ where: { collectionKey: `fx-${stamp}` }, include: { tags: true } })
    expect(row).toMatchObject({ collection: 'BACKGROUNDS', altText: 'a ridge at dawn' })
    expect(enrich).not.toHaveBeenCalledWith(row.id, expect.anything(), expect.anything())
  })
})
