/**
 * youtube-activity D2 / D7 / D16 / D23: POST /api/youtube/lookup — the Data API and the cover copy are
 * mocked; the app, auth and database are real.
 */
import { randomUUID } from 'node:crypto'
import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest'
import request from 'supertest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { lookupVideos, copyCover, type YouTubeApiItem } from '../src/services/youtube.js'
import { bearer } from './helpers/api-auth.js'
import { createContentWorld, destroyContentWorld, type ContentUser, type ContentWorld } from './helpers/content-world.js'

vi.mock('../src/services/youtube.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../src/services/youtube.js')>()),
  lookupVideos: vi.fn(),
  copyCover: vi.fn(),
}))
vi.mock('../src/services/storage.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../src/services/storage.js')>()),
  deleteFromR2: vi.fn(async () => undefined),
}))

const emptyDoc = { schemaVersion: 1, kind: 'youtube', content: { type: 'youtube', youtubeVideoId: '' } }

const apiItem = (id: string, over: { privacyStatus?: string; embeddable?: boolean; ytRating?: string } = {}): YouTubeApiItem => ({
  id,
  snippet: { title: 'Genesis', channelTitle: 'BibleProject', thumbnails: { high: { url: 'https://i.ytimg.com/vi/x/hq.jpg' } } },
  contentDetails: { duration: 'PT7M43S', ...(over.ytRating ? { contentRating: { ytRating: over.ytRating } } : {}) },
  status: { privacyStatus: over.privacyStatus ?? 'public', embeddable: over.embeddable ?? true },
})

const VIDEO_IDS = ['GQI72THyO5I', 'Private0001', 'Uncached001']
const savedKey = process.env.YOUTUBE_API_KEY

describe('POST /api/youtube/lookup', () => {
  let w: ContentWorld
  let activityId: string
  let textActivityId: string

  const lookup = (who: Pick<ContentUser, 'token'>, body: unknown) =>
    request(app).post('/api/youtube/lookup').set('Authorization', bearer(who.token)).send(body as object)

  beforeAll(async () => {
    w = await createContentWorld()
    activityId = (await prisma.contentActivity.create({
      data: { lessonVersionId: w.draftVersionId, activityKey: `yt-${randomUUID()}`, position: 50, kind: 'youtube', title: 'Video', document: emptyDoc },
    })).id
    textActivityId = (await prisma.contentActivity.create({
      data: { lessonVersionId: w.draftVersionId, activityKey: `tx-${randomUUID()}`, position: 51, kind: 'text', title: 'Text', document: { schemaVersion: 1, kind: 'text' } },
    })).id
  })
  afterAll(async () => { await destroyContentWorld(w) })

  beforeEach(() => {
    vi.clearAllMocks()
    vi.mocked(copyCover).mockResolvedValue(null)
    process.env.YOUTUBE_API_KEY = 'test-key'
  })
  afterEach(async () => {
    if (savedKey === undefined) delete process.env.YOUTUBE_API_KEY
    else process.env.YOUTUBE_API_KEY = savedKey
    await prisma.youTubeVideo.deleteMany({ where: { videoId: { in: VIDEO_IDS } } })
  })

  it('200 with the summary and start time; the row is stored', async () => {
    vi.mocked(lookupVideos).mockResolvedValue([apiItem('GQI72THyO5I')])
    const res = await lookup(w.leader, { url: 'https://youtu.be/GQI72THyO5I?t=90', activityId })
    expect(res.status).toBe(200)
    expect(res.body).toMatchObject({ videoId: 'GQI72THyO5I', startSeconds: 90, youtube: { videoId: 'GQI72THyO5I', title: 'Genesis', channelTitle: 'BibleProject', durationSeconds: 463, embeddable: true, privacyStatus: 'public' } })
    expect(await prisma.youTubeVideo.findUnique({ where: { videoId: 'GQI72THyO5I' } })).not.toBeNull()
    expect((await prisma.contentActivity.findUnique({ where: { id: activityId } }))!.document).toEqual(emptyDoc)
  })

  it('400 INVALID_URL for a link with no ID', async () => {
    const res = await lookup(w.leader, { url: 'https://vimeo.com/1', activityId })
    expect(res.status).toBe(400)
    expect(res.body.code).toBe('INVALID_URL')
  })

  it('400 VALIDATION for a body without an activityId', async () => {
    const res = await lookup(w.leader, { url: 'https://youtu.be/GQI72THyO5I' })
    expect(res.status).toBe(400)
    expect(res.body.code).toBe('VALIDATION')
  })

  it('404 for another org\'s leader, a missing activity and a non-youtube activity', async () => {
    expect((await lookup(w.outsider, { url: 'https://youtu.be/GQI72THyO5I', activityId })).status).toBe(404)
    expect((await lookup(w.leader, { url: 'https://youtu.be/GQI72THyO5I', activityId: randomUUID() })).status).toBe(404)
    expect((await lookup(w.leader, { url: 'https://youtu.be/GQI72THyO5I', activityId: textActivityId })).status).toBe(404)
  })

  it.each([
    ['not_found', []],
    ['private', [apiItem('GQI72THyO5I', { privacyStatus: 'private' })]],
    ['not_embeddable', [apiItem('GQI72THyO5I', { embeddable: false })]],
    ['age_restricted', [apiItem('GQI72THyO5I', { ytRating: 'ytAgeRestricted' })]],
  ])('422 YOUTUBE_UNAVAILABLE %s', async (reason, items) => {
    vi.mocked(lookupVideos).mockResolvedValue(items as any)
    const res = await lookup(w.leader, { url: 'https://youtu.be/GQI72THyO5I', activityId })
    expect(res.status).toBe(422)
    expect(res.body).toMatchObject({ success: false, code: 'YOUTUBE_UNAVAILABLE', reason })
  })

  it('503 when the Data API fails', async () => {
    vi.mocked(lookupVideos).mockRejectedValue(new Error('quota'))
    const res = await lookup(w.leader, { url: 'https://youtu.be/GQI72THyO5I', activityId })
    expect(res.status).toBe(503)
    expect(res.body.code).toBe('YOUTUBE_LOOKUP_FAILED')
  })

  it('keyless outside production answers from the cache, else 503', async () => {
    delete process.env.YOUTUBE_API_KEY
    // The shared test DB may already hold the fixtures' GQI72THyO5I row; clear before seeding.
    await prisma.youTubeVideo.deleteMany({ where: { videoId: { in: VIDEO_IDS } } })
    await prisma.youTubeVideo.create({ data: { videoId: 'GQI72THyO5I', title: 'Genesis', channelTitle: 'BibleProject', embeddable: true, privacyStatus: 'public', data: {}, fetchedAt: new Date() } })
    await prisma.youTubeVideo.create({ data: { videoId: 'Private0001', unavailableReason: 'private', data: {}, fetchedAt: new Date() } })
    expect((await lookup(w.leader, { url: 'https://youtu.be/GQI72THyO5I', activityId })).status).toBe(200)
    expect((await lookup(w.leader, { url: 'https://youtu.be/Private0001', activityId })).body.reason).toBe('private')
    expect((await lookup(w.leader, { url: 'https://youtu.be/Uncached001', activityId })).status).toBe(503)
    expect(lookupVideos).not.toHaveBeenCalled()
  })

  it('/api/youtube/metadata still answers', async () => {
    const res = await request(app).post('/api/youtube/metadata').set('Authorization', bearer(w.leader.token)).send({})
    expect(res.status).toBe(400)
  })
})
