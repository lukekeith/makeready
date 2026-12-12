/**
 * activities-editor layer (text-activity Task 17): the lesson the iPhone editor opens. "Activity Editor Samples"
 * (program 210, unpublished) has one lesson holding a draft version with the sample activities — every kind, a
 * long page, a background image, an inline and a pinned action (activity-samples.ts). `ids.activitiesEditor` names it.
 * cover-editor-polish D16: a second lesson, "Cover Samples", opens on a styled cover (typed subtitle, title font,
 * colour and size, an image with a wash) followed by one text page, so the cover's swipe, size and Reset can be walked.
 * Reads only base ids, never touches ctx.rand, creates no org, user or group.
 */
import { lessonId } from '../base.js'
import type { FixtureContext } from '../context.js'
import { SAMPLE_POSTER_URL, SAMPLE_VIDEO_PLAYBACK_URL, sampleActivities, seedSampleMedia } from '../activity-samples.js'
import { ACTIVITIES_EDITOR_IDS as IDS, FIXTURE_ORG_ID, FIXTURE_USER_ID, fixtureId } from '../ids.js'
import { videoDocument } from '../activity-documents.js'
import { type ActivitySeed, writeVersions } from '../lesson-content.js'

const MEDIA_BASE = 2_100_000
const ACTIVITY_BASE = 2_100_000
const VIDEO_2_BASE = 2_100_010
const VIDEO_2_KEY = 'fixture-editor-8'
const COVER_BASE = 2_100_020
const PLAIN_COVER_ACTIVITY = 2_100_030
const LEGACY_COVER_ACTIVITY = 2_100_031

/**
 * A second video in the draft with no poster: its page shows the video's still (D8), and the draft is its only use,
 * so both counts are 1 and Delete video everywhere is enabled (D11). The `ACTIVITY` usage row is keyed by the
 * activity key, as the app writes it.
 */
/** D16: the Cover Samples draft — a cover (first, as every cover is), then the first text sample. */
export function coverSampleActivities(media: { backgroundId: string }, text: ActivitySeed): ActivitySeed[] {
  const cover = {
    schemaVersion: 1,
    kind: 'cover',
    background: { color: '#1C1C1E', image: { mediaId: media.backgroundId, focal: { x: 0.5, y: 0.4 } }, wash: { color: '#000000', opacity: 0.4 } },
    actions: [],
    chrome: { topAction: 'none' },
    fallback: { title: 'The Good Shepherd', body: 'Update the app to see this.' },
    content: {
      type: 'cover',
      theme: 'middle',
      eyebrow: { text: null },
      title: { font: 'serif', color: '#F6CB61', size: 52 },
      subtitle: { text: 'John 10:1-18' },
    },
  }
  return [
    { id: fixtureId('contentActivity', COVER_BASE + 1), activityKey: 'fixture-editor-cover-1', kind: 'cover', title: 'Cover sheet', document: cover },
    { ...text, id: fixtureId('contentActivity', COVER_BASE + 2), activityKey: 'fixture-editor-cover-2' },
  ]
}

/**
 * cover-designs D10, D15: a cover as stored — written raw, never migrated. `content` is the design-specific part;
 * the background is a solid colour only, as a new cover starts.
 */
function rawCover(title: string, content: Record<string, unknown>, activityId: number, activityKey: string): ActivitySeed {
  const document = {
    schemaVersion: 1,
    kind: 'cover',
    background: { color: '#1C1C1E' },
    actions: [],
    chrome: { topAction: 'none' },
    fallback: { title, body: 'Update the app to see this.' },
    content: { type: 'cover', title: {}, ...content },
  }
  return { id: fixtureId('contentActivity', activityId), activityKey, kind: 'cover', title: 'Cover sheet', document }
}

/** D15: the plain cover — theme middle, no image, the eyebrow showing the day, the subtitle visible. */
export const plainCoverActivity = (): ActivitySeed =>
  rawCover(
    'Cover Samples — Plain',
    { theme: 'middle', eyebrow: { visible: true, format: 'day' }, subtitle: { text: 'John 10:1-18', visible: true } },
    PLAIN_COVER_ACTIVITY,
    'fixture-editor-cover-plain'
  )

/** D9, D10: the old-layout cover — `top` and a typed eyebrow, exactly as an old build saved them. */
export const legacyCoverActivity = (): ActivitySeed =>
  rawCover(
    'Cover Samples — Old layout',
    { theme: 'top', eyebrow: { text: 'WEEK ONE' }, subtitle: { text: 'Psalm 23' } },
    LEGACY_COVER_ACTIVITY,
    'fixture-editor-cover-legacy'
  )

async function seedPosterlessVideo(ctx: FixtureContext): Promise<ActivitySeed> {
  const videoId = fixtureId('video', VIDEO_2_BASE)
  const mediaId = fixtureId('media', VIDEO_2_BASE + 3)
  await ctx.prisma.video.create({
    data: {
      id: videoId,
      title: 'Video 2',
      cloudflareUid: `fixture-video-samples-${VIDEO_2_BASE}`,
      playbackUrl: SAMPLE_VIDEO_PLAYBACK_URL,
      thumbnailUrl: SAMPLE_POSTER_URL,
      duration: 90,
      status: 'ready',
      userId: FIXTURE_USER_ID,
      createdAt: ctx.daysAgo(30),
    },
  })
  await ctx.prisma.media.create({
    data: {
      id: mediaId,
      title: 'Video 2',
      url: SAMPLE_VIDEO_PLAYBACK_URL,
      thumbnailUrl: SAMPLE_POSTER_URL,
      type: 'video',
      mimeType: 'video/mp4',
      videoId,
      organizationId: FIXTURE_ORG_ID,
      uploadedBy: FIXTURE_USER_ID,
    },
  })
  await ctx.prisma.mediaUsage.create({
    data: { id: fixtureId('mediaUsage', VIDEO_2_BASE + 3), mediaId, usageType: 'ACTIVITY', resourceId: VIDEO_2_KEY, resourceName: 'Video 2' },
  })
  return {
    id: fixtureId('contentActivity', ACTIVITY_BASE + 8),
    activityKey: VIDEO_2_KEY,
    kind: 'video',
    title: 'Video 2',
    document: videoDocument(videoId),
    estimatedSeconds: 90,
  }
}

export async function full(ctx: FixtureContext): Promise<void> {
  const { prisma } = ctx
  await prisma.studyProgram.create({
    data: {
      id: IDS.programId,
      name: 'Activity Editor Samples',
      days: 2,
      creatorId: FIXTURE_USER_ID,
      leaderId: FIXTURE_USER_ID,
      organizationId: FIXTURE_ORG_ID,
      createdAt: ctx.daysAgo(1),
    },
  })
  await prisma.lesson.create({ data: { id: lessonId(210, 1), programId: IDS.programId, position: 1 } })
  await prisma.lesson.create({ data: { id: IDS.coverLessonId, programId: IDS.programId, position: 2 } })
  await prisma.lesson.create({ data: { id: IDS.coverPlainLessonId, programId: IDS.programId, position: 3 } })
  await prisma.lesson.create({ data: { id: IDS.coverLegacyLessonId, programId: IDS.programId, position: 4 } })
  const media = await seedSampleMedia(ctx, MEDIA_BASE)
  const video2 = await seedPosterlessVideo(ctx)
  await writeVersions(
    ctx,
    [
      {
        id: IDS.lessonVersionId,
        lessonId: IDS.lessonId,
        number: 1,
        status: 'DRAFT',
        title: 'Day 1',
        estimatedSeconds: 600,
        activities: [...sampleActivities(media, ACTIVITY_BASE, 'fixture-editor'), video2],
      },
      {
        id: IDS.coverLessonVersionId,
        lessonId: IDS.coverLessonId,
        number: 1,
        status: 'DRAFT',
        title: 'The Good Shepherd',
        estimatedSeconds: 60,
        activities: coverSampleActivities(media, sampleActivities(media, ACTIVITY_BASE, 'fixture-editor')[0]),
      },
      {
        id: IDS.coverPlainLessonVersionId,
        lessonId: IDS.coverPlainLessonId,
        number: 1,
        status: 'DRAFT',
        title: 'Cover Samples — Plain',
        estimatedSeconds: 60,
        activities: [plainCoverActivity()],
      },
      {
        id: IDS.coverLegacyLessonVersionId,
        lessonId: IDS.coverLegacyLessonId,
        number: 1,
        status: 'DRAFT',
        title: 'Cover Samples — Old layout',
        estimatedSeconds: 60,
        activities: [legacyCoverActivity()],
      },
    ],
    ctx.daysAgo(1)
  )
}
