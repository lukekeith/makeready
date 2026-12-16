/**
 * The youtube-activity and youtube-editor layers against a throwaway database (youtube-activity Task 8, D21).
 * Gated on FIXTURES_TEST_DATABASE_URL (db-harness.ts); absent, it prints the skip line.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { type FixturesDb, TEST_DB_URL, openFixturesDb } from './db-harness.js'
import { wipeFixtures } from '../wipe.js'

const FIXTURE_PROGRAM_NAME = 'YouTube Samples'

describe.skipIf(!TEST_DB_URL)('youtube screens (youtube-activity Task 8)', () => {
  let db: FixturesDb
  // A scenario runs every layer; the screen name says which one the test is about.
  const runScenario = async (_screen: string, scenario: 'full') => db.run('reset', scenario)

  beforeAll(async () => {
    db = await openFixturesDb()
  }, 180_000)

  afterAll(async () => {
    if (db) await db.close()
  })

  it('youtube-activity full seeds the four YouTube activities and the cached rows', async () => {
    await runScenario('youtube-activity', 'full')
    const acts = await db.prisma.contentActivity.findMany({
      where: { kind: 'youtube', lessonVersion: { lesson: { program: { name: FIXTURE_PROGRAM_NAME } } } },
      orderBy: { position: 'asc' },
    })
    expect(acts.map((a: any) => [a.document.content.youtubeVideoId, a.document.content.startSeconds ?? null])).toEqual([
      ['GQI72THyO5I', null],
      ['', null],
      ['G-2e9mMf7E8', null],
      ['GQI72THyO5I', 90],
    ])
    const row = await db.prisma.youTubeVideo.findUnique({ where: { videoId: 'GQI72THyO5I' } })
    expect(row).toMatchObject({ title: 'Genesis', channelTitle: 'BibleProject', durationSeconds: 463, unavailableReason: null })
    expect(row!.coverKey).toMatch(/^youtube-covers\/GQI72THyO5I-\d+\.jpg$/)
    expect((await db.prisma.youTubeVideo.findUnique({ where: { videoId: 'FixPrivate1' } }))!.unavailableReason).toBe('private')
    expect(await db.prisma.youTubeVideo.findUnique({ where: { videoId: 'G-2e9mMf7E8' } })).toBeNull()
  }, 180_000)

  it('youtube-editor full seeds a lesson with one empty YouTube to open', async () => {
    await runScenario('youtube-editor', 'full')
    const acts = await db.prisma.contentActivity.findMany({
      where: { kind: 'youtube', lessonVersion: { lesson: { program: { name: 'YouTube Editor Samples' } } } },
    })
    expect(acts.map((a: any) => a.document.content.youtubeVideoId)).toEqual([''])
  }, 180_000)

  it('wipe removes the fixture YouTube rows', async () => {
    await runScenario('youtube-editor', 'full')
    await wipeFixtures(db.prisma)
    expect(await db.prisma.youTubeVideo.count({ where: { videoId: { in: ['GQI72THyO5I', 'FixPrivate1'] } } })).toBe(0)
  }, 180_000)
})
