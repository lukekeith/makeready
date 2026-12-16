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
const TEXT_THEME_BASE = 2_100_040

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

const SHORT_LINE = 'Are you walking with God, or just walking near Him?'
/** The proof's `TEXT.long` (design-proof.html), verbatim. */
const LONG_NOTE =
  "God's promise to Abram came with three things:\n- Land: a real place he had to walk towards.\n- Seed: a family that would become a nation.\n- Blessing: through him, every family on earth.\n\nNotice what God asks first. Before any of it arrives, Abram has to leave what he knows. Faith starts with a step, not a feeling.\n\nWhere is God asking you to take a step this week, before you can see how it ends?"

/** One text object as a page stores it (D9): every resolved style written into the object. */
function rawTextObject(text: string, o: Record<string, unknown> = {}) {
  return {
    id: 'o1',
    role: 'body',
    text,
    font: 'sans',
    weight: 700,
    size: 30,
    lineHeight: 1.3,
    color: '#FFFFFF',
    alignment: 'center',
    transform: { x: 220, y: 478, width: 392, scale: 1, rotation: 0 },
    ...o,
  }
}

/** text-themes D10: a text page written raw, as an app build saved it; `theme` is stored only when given. */
function rawTextPage(
  n: number,
  title: string,
  text: string,
  e: { theme?: { id: string }; object?: Record<string, unknown>; background?: Record<string, unknown>; anchor?: 'center' | 'top' } = {}
): ActivitySeed {
  const document = {
    schemaVersion: 1,
    kind: 'text',
    background: e.background ?? { color: '#0E4A4D' },
    ...(e.theme ? { theme: e.theme } : {}),
    actions: [],
    chrome: { topAction: 'none' },
    fallback: { title, body: 'Update the app to see this.' },
    content: { type: 'canvas', verticalAnchor: e.anchor ?? 'center', objects: [rawTextObject(text, e.object)] },
  }
  // Pages 1, 2, 5 and 6 are the walk's unthemed pages; 3 and 4 carry a theme key already (D8).
  const unthemed = [1, 2, 5, 6].includes(n) ? 'text-themes walk: the page the walk themes by hand' : undefined
  return {
    id: fixtureId('contentActivity', TEXT_THEME_BASE + n),
    activityKey: `fixture-editor-theme-${n}`,
    kind: 'text',
    title,
    document,
    ...(unthemed ? { unthemed } : {}),
  }
}

/** The walk's six pages, in order (text-themes walk steps 1–7). */
export const textThemeActivities = (): ActivitySeed[] => [
  rawTextPage(1, 'Short line', SHORT_LINE),
  rawTextPage(2, 'Rotated', 'Turn this one straight.', { object: { transform: { x: 260, y: 420, width: 300, scale: 1.2, rotation: 14 } } }),
  rawTextPage(3, 'Paper', SHORT_LINE, {
    theme: { id: 'paper' },
    background: { color: '#F4EFE3' },
    object: { font: 'serif', weight: 700, size: 35.8, color: '#2A2620', alignment: 'center', transform: { x: 220, y: 493.7, width: 377.3, scale: 1, rotation: 0 } },
  }),
  rawTextPage(4, 'Unknown theme', 'A theme this build has never heard of.', { theme: { id: 'harvest-moon' }, background: { color: '#3B2A1A' } }),
  rawTextPage(5, 'Long note', LONG_NOTE, { anchor: 'top', object: { weight: 400, size: 20, alignment: 'left', transform: { x: 220, y: 300, width: 392, scale: 1, rotation: 0 } } }),
  rawTextPage(6, 'Ten short lines', ['one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten'].map((w) => `Line ${w}`).join('\n')),
]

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
  await prisma.lesson.create({ data: { id: IDS.textThemeLessonId, programId: IDS.programId, position: 5 } })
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
      {
        id: IDS.textThemeLessonVersionId,
        lessonId: IDS.textThemeLessonId,
        number: 1,
        status: 'DRAFT',
        title: 'Text Theme Samples',
        estimatedSeconds: 60,
        activities: textThemeActivities(),
      },
    ],
    ctx.daysAgo(1)
  )
}
