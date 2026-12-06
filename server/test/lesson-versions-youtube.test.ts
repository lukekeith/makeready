/**
 * youtube-activity D11 / D12 / D13 / D23 / D25 / F9: the `youtube` summary on every serialized youtube
 * activity — create, replace, draft GET, reorder and the program read — and fill on load running after the
 * draft lock, never inside it. The Data API is mocked; the app, auth and database are real.
 */
import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest'
import request from 'supertest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { copyCover, lookupVideos, type YouTubeApiItem } from '../src/services/youtube.js'
import { resetFillState } from '../src/services/youtube-video.service.js'
import { bearer } from './helpers/api-auth.js'
import { createContentWorld, destroyContentWorld, type ContentWorld } from './helpers/content-world.js'

vi.mock('../src/services/youtube.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../src/services/youtube.js')>()),
  lookupVideos: vi.fn(),
  copyCover: vi.fn(),
}))
vi.mock('../src/services/storage.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../src/services/storage.js')>()),
  deleteFromR2: vi.fn(async () => undefined),
}))

const YT = (id: string, startSeconds?: number) => ({
  schemaVersion: 1,
  kind: 'youtube',
  background: { color: '#000000' },
  content: { type: 'youtube', youtubeVideoId: id, ...(startSeconds !== undefined ? { startSeconds } : {}) },
  chrome: { topAction: 'none' },
  fallback: { title: 'YouTube', body: '' },
})

const TEXT_DOC = {
  schemaVersion: 1,
  kind: 'text',
  background: { color: '#0E4A4D' },
  content: { type: 'canvas', verticalAnchor: 'center', objects: [] },
  actions: [],
  chrome: { topAction: 'none' },
  fallback: { title: 'x', body: 'y' },
}

const apiItem = (id: string): YouTubeApiItem => ({
  id,
  snippet: { title: 'Filled', channelTitle: 'A channel', thumbnails: { high: { url: 'https://i.ytimg.com/vi/x/hq.jpg' } } },
  contentDetails: { duration: 'PT7M43S' },
  status: { privacyStatus: 'public', embeddable: true },
})

type Actor = Pick<ContentWorld, 'leader'>
const auth = (a: Actor) => bearer(a.leader.token)
const post = (a: Actor, versionId: string, body: unknown) =>
  request(app).post(`/api/lesson-versions/${versionId}/activities`).set('Authorization', auth(a)).send(body as object)
const put = (a: Actor, id: string, body: unknown) =>
  request(app).put(`/api/content-activities/${id}`).set('Authorization', auth(a)).send(body as object)
const order = (a: Actor, versionId: string, activityIds: string[]) =>
  request(app).patch(`/api/lesson-versions/${versionId}/activities/order`).set('Authorization', auth(a)).send({ activityIds })
const rows = (versionId: string) =>
  prisma.contentActivity.findMany({ where: { lessonVersionId: versionId }, orderBy: { position: 'asc' } })

const VIDEO_IDS = ['GQI72THyO5I', 'G-2e9mMf7E8', 'Fill_Lock01']
const savedKey = process.env.YOUTUBE_API_KEY

describe('youtube summary on activity payloads', () => {
  let w: ContentWorld
  beforeAll(async () => { w = await createContentWorld() })
  afterAll(async () => { await destroyContentWorld(w) })

  beforeEach(async () => {
    vi.clearAllMocks()
    resetFillState()
    await prisma.contentActivity.deleteMany({ where: { lessonVersionId: w.draftVersionId } })
    delete process.env.YOUTUBE_API_KEY
    vi.mocked(copyCover).mockResolvedValue(null)
    // The shared test DB may already hold the fixtures' GQI72THyO5I row; clear before seeding.
    await prisma.youTubeVideo.deleteMany({ where: { videoId: { in: VIDEO_IDS } } })
    await prisma.youTubeVideo.create({
      data: { videoId: 'GQI72THyO5I', title: 'Genesis', channelTitle: 'BibleProject', durationSeconds: 463, embeddable: true, privacyStatus: 'public', data: {}, fetchedAt: new Date() },
    })
  })
  afterEach(async () => {
    if (savedKey === undefined) delete process.env.YOUTUBE_API_KEY
    else process.env.YOUTUBE_API_KEY = savedKey
    await prisma.youTubeVideo.deleteMany({ where: { videoId: { in: VIDEO_IDS } } })
  })

  it('create an empty youtube: 201 with youtube null', async () => {
    const res = await post(w, w.draftVersionId, { kind: 'youtube', title: 'YouTube', document: YT('') })
    expect(res.status).toBe(201)
    expect(res.body.activity.youtube).toBeNull()
    expect(res.body.activity.estimatedSeconds).toBeNull()
  })

  it('replace with a cached ID carries its summary; the draft GET does too', async () => {
    const created = await post(w, w.draftVersionId, { kind: 'youtube', title: 'YouTube', document: YT('') })
    const res = await put(w, created.body.activity.id, { title: 'Genesis', document: YT('GQI72THyO5I', 90) })
    expect(res.body.activity.youtube).toMatchObject({ videoId: 'GQI72THyO5I', title: 'Genesis', channelTitle: 'BibleProject' })
    const draft = await request(app).get(`/api/lessons/${w.lessonId}/draft`).set('Authorization', bearer(w.leader.token))
    expect(draft.body.activities.find((a: any) => a.kind === 'youtube').youtube.title).toBe('Genesis')
  })

  it('an uncached ID answers null without a key; text activities carry no youtube key', async () => {
    await post(w, w.draftVersionId, { kind: 'text', title: 'Text', document: TEXT_DOC })
    await post(w, w.draftVersionId, { kind: 'youtube', title: 'YouTube', document: YT('G-2e9mMf7E8') })
    const draft = await request(app).get(`/api/lessons/${w.lessonId}/draft`).set('Authorization', bearer(w.leader.token))
    expect(draft.body.activities.find((a: any) => a.document.content.youtubeVideoId === 'G-2e9mMf7E8').youtube).toBeNull()
    const texts = draft.body.activities.filter((a: any) => a.kind === 'text')
    expect(texts).toHaveLength(1)
    expect(texts.every((a: any) => !('youtube' in a))).toBe(true)
  })

  it('reorder and the program read carry the summary', async () => {
    const a = await post(w, w.draftVersionId, { kind: 'youtube', title: 'Genesis', document: YT('GQI72THyO5I') })
    const ids = (await rows(w.draftVersionId)).map((r) => r.id).reverse()
    const res = await order(w, w.draftVersionId, ids)
    expect(res.body.activities.find((x: any) => x.id === a.body.activity.id).youtube.title).toBe('Genesis')
    const program = await request(app).get(`/api/programs/${w.programId}`).set('Authorization', bearer(w.leader.token))
    const summary = program.body.lessons.flatMap((l: any) => l.activities).find((x: any) => x.id === a.body.activity.id)
    expect(summary.youtube.title).toBe('Genesis')
  })

  it('fill runs after the draft lock, not inside it', async () => {
    process.env.YOUTUBE_API_KEY = 'test-key'
    let committed = false
    vi.mocked(lookupVideos).mockImplementation(async () => {
      committed = (await prisma.contentActivity.count({ where: { lessonVersionId: w.draftVersionId, kind: 'youtube' } })) > 0
      return [apiItem('Fill_Lock01')]
    })
    await post(w, w.draftVersionId, { kind: 'youtube', title: 'YouTube', document: YT('Fill_Lock01') })
    expect(committed).toBe(true)
  })
})
