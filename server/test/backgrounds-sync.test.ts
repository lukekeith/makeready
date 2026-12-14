/** starters-from-backgrounds D5/D12/D13: the sync adds what local lacks, reports the rest, and never enriches. */
import { afterEach, beforeAll, describe, expect, it, vi } from 'vitest'
import sharp from 'sharp'

vi.mock('../src/services/storage.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../src/services/storage.js')>()),
  uploadImageVariants: vi.fn(async () => ({ url: 'https://images.test/makeready/x.jpeg' })),
  objectExists: vi.fn(async () => true),
}))
vi.mock('../src/services/media-library.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../src/services/media-library.js')>()),
  enrichMediaWithAI: vi.fn(async () => undefined),
}))

const { prisma } = await import('../src/lib/prisma.js')
const { syncBackgrounds } = await import('../scripts/media-backgrounds-sync.js')
const { importBackgrounds } = await import('../src/services/makeready-media.js')
const { enrichMediaWithAI } = await import('../src/services/media-library.js')
const { ensureMakeReadyOrg, MAKEREADY_ORG_ID, MAKEREADY_SYSTEM_USER_ID } = await import('../src/services/makeready-library.js')

const ENV = {
  NODE_ENV: 'test',
  DATABASE_URL: 'postgresql://p:p@localhost:5434/x',
  R2_ACCOUNT_ID: 'a',
  R2_ACCESS_KEY_ID: 'a',
  R2_SECRET_ACCESS_KEY: 'a',
  R2_BUCKET_NAME: 'makeready-dev',
  R2_PUBLIC_URL: 'http://localhost:9010/makeready-dev',
  MAKEREADY_API_KEY: 'mr_test',
}

const row = (key: string, extra: Record<string, unknown> = {}) => ({
  collectionKey: key, title: key, altText: null, tags: [] as string[],
  url: 'https://images.makeready.org/makeready/' + key + '.jpeg', ...extra,
})

/** Answers a browse url with the pages in turn, a `-bad.jpeg` with 404, any other url with `img:` + url. */
function prodFetch(...pages: Array<Array<ReturnType<typeof row>>>) {
  return vi.fn(async (url: string, _init?: unknown) => {
    if (url.includes('/api/media/browse')) {
      const second = url.includes('cursor=c2')
      const data = pages[second ? 1 : 0] ?? []
      const hasMore = !second && pages.length > 1
      return new Response(JSON.stringify({ success: true, data, hasMore, nextCursor: hasMore ? 'c2' : null }), { status: 200 })
    }
    if (url.endsWith('-bad.jpeg')) return new Response('nope', { status: 404 })
    return new Response('img:' + url, { status: 200 })
  })
}

async function localBackground(key: string, data: Record<string, unknown> = {}) {
  return prisma.media.create({
    data: {
      title: key, url: `https://images.test/makeready/${key}.jpeg`, type: 'photo', mimeType: 'image/jpeg', fileSize: 1,
      organizationId: MAKEREADY_ORG_ID, uploadedBy: MAKEREADY_SYSTEM_USER_ID, source: 'import', uploadStatus: 'ready',
      visibility: 'members', collection: 'BACKGROUNDS', collectionKey: key, ...data,
    } as any,
  })
}

const ok = vi.fn(async (_items: unknown[]) => ({ created: 1, skipped: 0, repaired: 0 }))

beforeAll(async () => { await ensureMakeReadyOrg() })
afterEach(async () => {
  ok.mockClear()
  vi.mocked(enrichMediaWithAI).mockClear()
  await prisma.media.deleteMany({ where: { collectionKey: { startsWith: 'sync-t-' } } })
})

describe('syncBackgrounds (D5, D12, D13)', () => {
  it('it adds what local lacks and reports the rest', async () => {
    await localBackground('sync-t-present', { title: 'Local title' })
    await localBackground('sync-t-inactive', { isActive: false })
    await localBackground('sync-t-local-only')
    const fetchImpl = prodFetch(
      [row('sync-t-new', { title: 'New', altText: 'A ridge', tags: ['ridge', 'blue'] }), row('sync-t-bad'), row('sync-t-present')],
      [row('sync-t-bare'), row('sync-t-inactive')],
    )
    const r = await syncBackgrounds({ env: ENV, fetchImpl, importer: ok, warn: vi.fn() })
    expect(r).toMatchObject({ status: 'synced', created: ['sync-t-new', 'sync-t-bare'], present: 1, failed: ['sync-t-bad'], unusable: ['sync-t-inactive'] })
    expect(r.localOnly).toContain('sync-t-local-only')
    const bytes = (key: string) => Buffer.from('img:https://images.makeready.org/makeready/' + key + '.jpeg')
    expect(ok.mock.calls.map((c) => c[0])).toEqual([
      [{ key: 'sync-t-new', title: 'New', altText: 'A ridge', tags: ['ridge', 'blue'], file: bytes('sync-t-new') }],
      [{ key: 'sync-t-bare', title: 'sync-t-bare', altText: '', tags: [], file: bytes('sync-t-bare') }],
    ])
    expect((await prisma.media.findUniqueOrThrow({ where: { collectionKey: 'sync-t-present' } })).title).toBe('Local title')
    expect(fetchImpl.mock.calls[0][0]).toBe('https://api.makeready.org/api/media/browse?collection=backgrounds&limit=200')
  })

  it('it skips with one warning and writes nothing', async () => {
    const cases: [any, any, string][] = [
      [{ ...ENV, MAKEREADY_API_KEY: undefined }, prodFetch([]), 'MAKEREADY_API_KEY is not set'],
      [{ NODE_ENV: 'test', DATABASE_URL: ENV.DATABASE_URL, MAKEREADY_API_KEY: 'mr_test' }, prodFetch([]), 'no R2 settings'],
      [{ ...ENV, FIXTURES_TARGET: 'staging' }, prodFetch([]), 'not for staging'],
      [ENV, vi.fn(async () => { throw new Error('offline') }), 'production fetch failed: offline'],
    ]
    for (const [env, fetchImpl, reason] of cases) {
      const warn = vi.fn()
      expect(await syncBackgrounds({ env, fetchImpl, importer: ok, warn })).toMatchObject({ status: 'skipped', reason, created: [] })
      expect(warn.mock.calls).toEqual([[`Backgrounds sync skipped — ${reason}`]])
    }
    expect(ok).not.toHaveBeenCalled()
  })

  it('it refuses a non-local database and the production bucket', async () => {
    const fetchImpl = prodFetch([row('sync-t-new')])
    const opts = { fetchImpl, importer: ok, warn: vi.fn() }
    await expect(syncBackgrounds({ env: { ...ENV, DATABASE_URL: 'postgresql://u:p@db.example.com:5432/prod' }, ...opts })).rejects.toThrow('is not local')
    await expect(syncBackgrounds({ env: { ...ENV, R2_BUCKET_NAME: 'makeready' }, ...opts })).rejects.toThrow('production bucket')
    expect(fetchImpl).not.toHaveBeenCalled()
  })

  it('importBackgrounds never starts AI enrichment', async () => {
    const file = await sharp({ create: { width: 4, height: 4, channels: 3, background: '#445566' } }).jpeg().toBuffer()
    expect(await importBackgrounds([{ key: 'sync-t-noai', title: 'No AI', altText: '', tags: [], file }])).toEqual({ created: 1, skipped: 0, repaired: 0 })
    expect(enrichMediaWithAI).not.toHaveBeenCalled()
  })
})
