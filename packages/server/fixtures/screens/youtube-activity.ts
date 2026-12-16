/**
 * youtube-activity layer (youtube-activity Task 8, D21, D23): "YouTube Samples" (program 215, unpublished) has one lesson. Its
 * draft holds four YouTube activities in order — a filled one (BibleProject "Genesis", cached with its cover in R2), an
 * empty one (`youtubeVideoId: ""`), a legacy ID-only one (`G-2e9mMf7E8`, deliberately uncached) and the Genesis video
 * again with `startSeconds: 90`. Two cached rows back them: `GQI72THyO5I` (accepted) and `FixPrivate1` (`private`, for
 * the can't-use walk item). The `youtube-editor` screen reads the cached rows from here (screens/youtube-editor.ts).
 * No network: the rows are written directly and the cover is the bundled JPEG (images.ts placeYoutubeCover).
 * Reads only base ids, never touches ctx.rand, creates no org, user or group.
 */
import { youtubeDocument } from '../activity-documents.js'
import { type FixtureContext } from '../context.js'
import { placeYoutubeCover } from '../images.js'
import {
  FIXTURE_ORG_ID,
  FIXTURE_USER_ID,
  YOUTUBE_ACCEPTED_VIDEO_ID,
  YOUTUBE_ACTIVITY_IDS as IDS,
  YOUTUBE_LEGACY_VIDEO_ID,
  YOUTUBE_PRIVATE_VIDEO_ID,
  fixtureId,
} from '../ids.js'
import { writeVersions } from '../lesson-content.js'

const ACTIVITY_BASE = 2_150_000

export async function full(ctx: FixtureContext): Promise<void> {
  const { prisma } = ctx
  const fetchedAt = ctx.daysAgo(1)
  const coverKey = await placeYoutubeCover(YOUTUBE_ACCEPTED_VIDEO_ID)
  await prisma.youTubeVideo.createMany({
    data: [
      {
        videoId: YOUTUBE_ACCEPTED_VIDEO_ID,
        title: 'Genesis',
        channelTitle: 'BibleProject',
        durationSeconds: 463,
        embeddable: true,
        privacyStatus: 'public',
        unavailableReason: null,
        coverKey,
        data: {},
        fetchedAt,
      },
      {
        videoId: YOUTUBE_PRIVATE_VIDEO_ID,
        title: '',
        channelTitle: '',
        durationSeconds: null,
        embeddable: false,
        privacyStatus: 'private',
        unavailableReason: 'private',
        coverKey: null,
        data: {},
        fetchedAt,
      },
    ],
  })

  await prisma.studyProgram.create({
    data: {
      id: IDS.programId,
      name: 'YouTube Samples',
      days: 1,
      creatorId: FIXTURE_USER_ID,
      leaderId: FIXTURE_USER_ID,
      organizationId: FIXTURE_ORG_ID,
      isPublished: false,
      createdAt: ctx.daysAgo(4),
    },
  })
  await prisma.lesson.create({ data: { id: IDS.lessonId, programId: IDS.programId, position: 1 } })
  const seed = (n: number, key: string, document: unknown) => ({
    id: fixtureId('contentActivity', ACTIVITY_BASE + n),
    activityKey: `fixture-youtube-${key}`,
    kind: 'youtube',
    title: 'YouTube',
    document,
  })
  await writeVersions(
    ctx,
    [
      {
        id: IDS.draftVersionId,
        lessonId: IDS.lessonId,
        number: 1,
        status: 'DRAFT',
        title: 'Day 1',
        estimatedSeconds: 300,
        activities: [
          { ...seed(1, 'filled', youtubeDocument(YOUTUBE_ACCEPTED_VIDEO_ID)), title: 'Genesis' },
          seed(2, 'empty', youtubeDocument('')),
          seed(3, 'legacy', youtubeDocument(YOUTUBE_LEGACY_VIDEO_ID)),
          { ...seed(4, 'start', youtubeDocument(YOUTUBE_ACCEPTED_VIDEO_ID, { startSeconds: 90 })), title: 'Genesis' },
        ],
      },
    ],
    ctx.daysAgo(1)
  )
}
