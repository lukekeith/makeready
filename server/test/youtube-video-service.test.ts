/**
 * youtube-activity D5 / D6 / D12 / D13 / D22 / D23: the YouTubeVideo cache — storing a Data API answer,
 * the summary shape and `summariesFor` with fill on load. The Data API and the cover copy are mocked;
 * the database is real.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { prisma } from '../src/lib/prisma.js'
import { copyCover, lookupVideos, type YouTubeApiItem } from '../src/services/youtube.js'
import { deleteFromR2 } from '../src/services/storage.js'
import { resetFillState, storeLookup, summariesFor } from '../src/services/youtube-video.service.js'

vi.mock('../src/services/youtube.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../src/services/youtube.js')>()),
  lookupVideos: vi.fn(),
  copyCover: vi.fn(),
}))
vi.mock('../src/services/storage.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../src/services/storage.js')>()),
  deleteFromR2: vi.fn(async () => undefined),
}))

const seeded: string[] = []
const seed = async (row: { videoId: string } & Record<string, unknown>) => {
  seeded.push(row.videoId)
  return prisma.youTubeVideo.create({ data: { data: {}, fetchedAt: new Date(), ...row } })
}

const apiItem = (id: string, over: { title?: string } = {}): YouTubeApiItem => ({
  id,
  snippet: { title: over.title ?? 'A video', channelTitle: 'A channel', thumbnails: { high: { url: 'https://i.ytimg.com/vi/x/hq.jpg' } } },
  contentDetails: { duration: 'PT7M43S' },
  status: { privacyStatus: 'public', embeddable: true },
})

const savedEnv = { key: process.env.YOUTUBE_API_KEY, pub: process.env.R2_PUBLIC_URL }

beforeEach(() => {
  vi.clearAllMocks()
  resetFillState()
  process.env.YOUTUBE_API_KEY = 'test-key'
  process.env.R2_PUBLIC_URL = 'https://cdn.example.test'
})

afterEach(async () => {
  for (const [k, v] of [['YOUTUBE_API_KEY', savedEnv.key], ['R2_PUBLIC_URL', savedEnv.pub]] as const) {
    if (v === undefined) delete process.env[k]
    else process.env[k] = v
  }
  const ids = ['Fill_Ok_001', 'Fill_Gone01', 'Fill_Fail01', 'Fill_Same01', 'Fill_Off001', ...seeded.splice(0)]
  await prisma.youTubeVideo.deleteMany({ where: { videoId: { in: ids } } })
})

describe('youtube-video service', () => {
  it('cached rows answer without a request; refused rows answer null', async () => {
    await seed({ videoId: 'SvcCache001', title: 'Genesis', channelTitle: 'BibleProject', durationSeconds: 463, embeddable: true, privacyStatus: 'public', coverKey: 'youtube-covers/SvcCache001-1.jpg' })
    await seed({ videoId: 'Private0001', unavailableReason: 'private' })
    const map = await summariesFor(prisma, ['SvcCache001', 'Private0001', '', 'bad'], { fill: true })
    expect(map.get('SvcCache001')).toEqual({ videoId: 'SvcCache001', title: 'Genesis', channelTitle: 'BibleProject', durationSeconds: 463, coverUrl: expect.stringContaining('youtube-covers/SvcCache001-1.jpg'), embeddable: true, privacyStatus: 'public' })
    expect(map.get('Private0001')).toBeNull()
    expect(map.has('bad')).toBe(false)
    expect(lookupVideos).not.toHaveBeenCalled()
  })

  it('fill batches missing IDs in one call and stores accepted and refused rows', async () => {
    vi.mocked(lookupVideos).mockResolvedValue([apiItem('Fill_Ok_001')])
    vi.mocked(copyCover).mockResolvedValue('youtube-covers/Fill_Ok_001-5.jpg')
    const map = await summariesFor(prisma, ['Fill_Ok_001', 'Fill_Gone01'], { fill: true })
    expect(lookupVideos).toHaveBeenCalledTimes(1)
    expect(map.get('Fill_Ok_001')?.coverUrl).toContain('Fill_Ok_001-5.jpg')
    expect(map.get('Fill_Gone01')).toBeNull()
    expect((await prisma.youTubeVideo.findUnique({ where: { videoId: 'Fill_Gone01' } }))?.unavailableReason).toBe('not_found')
  })

  it('fill copies a chunk\'s covers concurrently, so slow covers do not serialize', async () => {
    const ids = ['Slow_Cov_01', 'Slow_Cov_02', 'Slow_Cov_03', 'Slow_Cov_04']
    vi.mocked(lookupVideos).mockResolvedValue(ids.map((id) => apiItem(id)))
    vi.mocked(copyCover).mockImplementation(async (id) => {
      await new Promise((r) => setTimeout(r, 300))
      return `youtube-covers/${id}-7.jpg`
    })
    const started = Date.now()
    const map = await summariesFor(prisma, ids, { fill: true })
    expect(Date.now() - started).toBeLessThan(800) // serial would take 1200+
    for (const id of ids) expect(map.get(id)?.coverUrl).toContain(`${id}-7.jpg`)
  })

  it('a failed fill stores nothing, answers null and backs off for 10 minutes', async () => {
    vi.mocked(lookupVideos).mockRejectedValue(new Error('timeout'))
    expect((await summariesFor(prisma, ['Fill_Fail01'], { fill: true })).get('Fill_Fail01')).toBeNull()
    expect(await prisma.youTubeVideo.findUnique({ where: { videoId: 'Fill_Fail01' } })).toBeNull()
    await summariesFor(prisma, ['Fill_Fail01'], { fill: true })
    expect(lookupVideos).toHaveBeenCalledTimes(1)
  })

  it('concurrent fills of one ID share one call', async () => {
    vi.mocked(lookupVideos).mockResolvedValue([apiItem('Fill_Same01')])
    await Promise.all([summariesFor(prisma, ['Fill_Same01'], { fill: true }), summariesFor(prisma, ['Fill_Same01'], { fill: true })])
    expect(lookupVideos).toHaveBeenCalledTimes(1)
  })

  it('fill: false and a missing key read the cache only', async () => {
    await summariesFor(prisma, ['Fill_Off001'], { fill: false })
    delete process.env.YOUTUBE_API_KEY
    await summariesFor(prisma, ['Fill_Off001'], { fill: true })
    expect(lookupVideos).not.toHaveBeenCalled()
  })

  it('storeLookup refreshes the row and replaces the cover key', async () => {
    await seed({ videoId: 'Refresh0001', title: 'Old', coverKey: 'youtube-covers/Refresh0001-1.jpg' })
    vi.mocked(copyCover).mockResolvedValue('youtube-covers/Refresh0001-2.jpg')
    const row = await storeLookup('Refresh0001', apiItem('Refresh0001', { title: 'New' }))
    expect(row.title).toBe('New')
    expect(row.coverKey).toBe('youtube-covers/Refresh0001-2.jpg')
    expect(deleteFromR2).toHaveBeenCalledWith('youtube-covers/Refresh0001-1.jpg')
  })
})
