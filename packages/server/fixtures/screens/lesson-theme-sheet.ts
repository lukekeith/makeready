/**
 * lesson-theme-sheet layer (lesson-theme-picker D30, D50): "Lesson Theme Samples" (program 219, unpublished, in the fixture
 * org, created and led by the fixture user) has three draft lessons in day order. The first two have no theme (so the sheet
 * opens on None for them); the last is in Evergreen, with the cover the server builds for it (D31) on the `river` stock
 * Background — the one the iPhone's Add lesson sheet opens with Evergreen checked — and a titled YouTube page on
 * Evergreen's YouTube ground (the Genesis video `youtube-activity` caches), so its title and channel can be read on a
 * themed ground with no YouTube key. Lessons and versions are 219001-219003.
 * Reads only base ids (the stock Backgrounds base seeds), creates no media, org, user or group.
 */
import { COVER_ACTIVITY_TITLE, coverDocumentForLessonTheme } from '../../src/services/lesson-cover-document.js'
import { getLessonTheme } from '../../src/services/design-catalogue.service.js'
import { findStockBackground } from '../../src/services/stock-photos.js'
import { textDocument, textObject, youtubeDocument } from '../activity-documents.js'
import { type FixtureContext, FixtureError } from '../context.js'
import { FIXTURE_ORG_ID, FIXTURE_USER_ID, YOUTUBE_ACCEPTED_VIDEO_ID, fixtureId } from '../ids.js'
import { type ActivitySeed, writeVersions } from '../lesson-content.js'

export const LESSON_THEME_SHEET_PROGRAM_ID = fixtureId('program', 219)
export const LESSON_THEME_SHEET_LESSON_IDS = [1, 2, 3].map((n) => fixtureId('lesson', 219_000 + n))
export const LESSON_THEME_SHEET_VERSION_IDS = [1, 2, 3].map((n) => fixtureId('lessonVersion', 219_000 + n))
const ACTIVITY_BASE = 2_190_000
const THEMED_LESSON_THEME = 'evergreen'

const LESSONS = [
  { title: 'Start here', line: 'Welcome to the study.' },
  { title: 'Grace meets us first', line: 'Grace meets us before we ask.' },
  { title: 'The tree by the water', line: 'Blessed is the one whose delight is in the law of the LORD.' },
]

export async function full(ctx: FixtureContext): Promise<void> {
  const { prisma } = ctx
  const theme = getLessonTheme(THEMED_LESSON_THEME)
  if (!theme) throw new FixtureError(`lesson theme ${THEMED_LESSON_THEME} is not in the catalogue`)
  const river = await findStockBackground('river')
  if (!river) throw new FixtureError('the river stock Background is missing — base seeds the stock Backgrounds')

  await prisma.studyProgram.create({
    data: {
      id: LESSON_THEME_SHEET_PROGRAM_ID,
      name: 'Lesson Theme Samples',
      days: LESSONS.length,
      creatorId: FIXTURE_USER_ID,
      leaderId: FIXTURE_USER_ID,
      organizationId: FIXTURE_ORG_ID,
      isPublished: false,
      createdAt: ctx.daysAgo(2),
    },
  })
  for (const [i, id] of LESSON_THEME_SHEET_LESSON_IDS.entries()) {
    const isLast = i === LESSONS.length - 1
    await prisma.lesson.create({ data: { id, programId: LESSON_THEME_SHEET_PROGRAM_ID, position: i + 1, theme: isLast ? THEMED_LESSON_THEME : null } })
  }
  await writeVersions(
    ctx,
    LESSONS.map(({ title, line }, i): import('../lesson-content.js').VersionSeed => {
      const page: ActivitySeed = {
        id: fixtureId('contentActivity', ACTIVITY_BASE + i + 1),
        activityKey: `fixture-lesson-theme-sheet-${i + 1}`,
        kind: 'text',
        title: 'Read',
        document: textDocument([textObject({ id: 'o1', role: 'body', text: line, size: 28, weight: 700, y: 470 })]),
      }
      const isThemed = i === LESSONS.length - 1
      // The themed lesson carries its cover; the dressing gives the others today's random one.
      const cover: ActivitySeed[] =
        isThemed
          ? [
              {
                id: fixtureId('contentActivity', ACTIVITY_BASE + 100 + i + 1),
                activityKey: `fixture-lesson-theme-sheet-cover-${i + 1}`,
                kind: 'cover',
                title: COVER_ACTIVITY_TITLE,
                document: coverDocumentForLessonTheme({ theme, mediaId: river.id, title }),
                estimatedSeconds: 3,
              },
            ]
          : []
      // The themed lesson's YouTube page, as the iPhone makes one in a themed lesson: the theme's ground, no `style`.
      const youtube: ActivitySeed[] = isThemed
        ? [
            {
              id: fixtureId('contentActivity', ACTIVITY_BASE + 200 + i + 1),
              activityKey: `fixture-lesson-theme-sheet-youtube-${i + 1}`,
              kind: 'youtube',
              title: 'Genesis',
              document: youtubeDocument(YOUTUBE_ACCEPTED_VIDEO_ID, { color: theme.youtube.ground, lessonTheme: THEMED_LESSON_THEME }),
            },
          ]
        : []
      return {
        id: LESSON_THEME_SHEET_VERSION_IDS[i],
        lessonId: LESSON_THEME_SHEET_LESSON_IDS[i],
        number: 1,
        status: 'DRAFT',
        title,
        estimatedSeconds: 300,
        activities: [...cover, page, ...youtube],
      }
    }),
    ctx.daysAgo(1)
  )
}
