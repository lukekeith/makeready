/**
 * youtube-activity SC1 (D5, D6, D13): the youtube_videos table and its videoId primary key.
 */
import { describe, expect, it } from 'vitest'
import { prisma } from '../src/lib/prisma.js'

describe('youtube_videos', () => {
  it('youtube_videos has its columns and a videoId primary key', async () => {
    const cols = await prisma.$queryRaw<{ column_name: string }[]>`SELECT column_name FROM information_schema.columns WHERE table_name = 'youtube_videos'`
    expect(cols.map((c) => c.column_name).sort()).toEqual(['channelTitle', 'coverKey', 'createdAt', 'data', 'durationSeconds', 'embeddable', 'fetchedAt', 'privacyStatus', 'title', 'unavailableReason', 'updatedAt', 'videoId'].sort())
    const pk = await prisma.$queryRaw<{ indexdef: string }[]>`SELECT indexdef FROM pg_indexes WHERE tablename = 'youtube_videos'`
    expect(pk.some((i) => /UNIQUE/.test(i.indexdef) && /"videoId"/.test(i.indexdef))).toBe(true)
  })

  it('a second row for one video ID is refused', async () => {
    const row = { videoId: 'Mig_Test_01', data: {}, fetchedAt: new Date() }
    await prisma.youTubeVideo.create({ data: row })
    await expect(prisma.youTubeVideo.create({ data: row })).rejects.toThrow()
    await prisma.youTubeVideo.delete({ where: { videoId: row.videoId } })
  })
})
