/**
 * study-program-home layer (ui2-programs D17): fills every section the program page wires.
 * "Foundations of Faith" (base program 1, two base enrollments plus its history) gets a description,
 * every D12 setting and a leader other than its creator (Nathan, the fixture Group Leader). Program 3
 * is private and created by Nathan — the org Owner still sees it (D13); a Group Leader who neither
 * created nor leads it would not. Program 4, "Empty Program", has no cover, lessons or enrollments
 * (the page's empty states). Base programs keep their covers from base's images; program 3 takes a
 * fixture library photo as its cover (owner 2026-10-28: program covers use fixture images), as a
 * leader picking one from the library would leave it — the photo's URL plus a PROGRAM_COVER usage.
 * No library (images skipped: no R2) → no cover.
 *
 * lesson-theme-picker D30: the first two lessons of "Foundations of Faith" take a lesson theme (Evergreen, Morning Prayer)
 * so the program page shows the theme label; their covers are rewritten as Add lesson builds them (D31) and the rest keep
 * no theme.
 */
import { getLessonTheme } from '../../src/services/design-catalogue.service.js'
import { coverDocumentForLessonTheme } from '../../src/services/lesson-cover-document.js'
import { hashLessonContent } from '../../src/services/activity-document.js'
import { findStockBackground } from '../../src/services/stock-photos.js'
import { type FixtureContext, FixtureError } from '../context.js'
import { FIXTURE_LEADER_USER_ID, FIXTURE_ORG_ID, FIXTURE_PROGRAM_IDS, FIXTURE_USER_ID, fixtureId } from '../ids.js'

export const RICH_PROGRAM_ID = FIXTURE_PROGRAM_IDS.days21
export const PRIVATE_PROGRAM_ID = fixtureId('program', 3)
export const EMPTY_PROGRAM_ID = fixtureId('program', 4)
export const EMPTY_PROGRAM_NAME = 'Empty Program'
export const PRIVATE_PROGRAM_NAME = "Nathan's Private Study"
/** The fixture library photo program 3 uses as its cover (manifest slug `2-john-truth-and-love`). */
export const PRIVATE_PROGRAM_COVER_TITLE_PREFIX = '2 John'
/** Clear of base's usage ids (one per base cover). */
export const PRIVATE_PROGRAM_COVER_USAGE_ID = fixtureId('mediaUsage', 101)

export const RICH_PROGRAM_FIELDS = {
  description: 'Three weeks through the core beliefs of the faith — one short reading and reflection a day.',
  isPrivate: false,
  ageRangeMin: 18,
  ageRangeMax: 35,
  maxMembers: 40,
  memberDirectoryAccess: 'NAMES_ONLY',
  leaderId: FIXTURE_LEADER_USER_ID,
} as const

/** Lesson position → the lesson theme it takes. */
const THEMED_LESSONS: Record<number, string> = { 1: 'evergreen', 2: 'morning-prayer' }

async function themeLessons(ctx: FixtureContext): Promise<void> {
  const { prisma } = ctx
  for (const [position, themeId] of Object.entries(THEMED_LESSONS)) {
    const theme = getLessonTheme(themeId)
    if (!theme) throw new FixtureError(`lesson theme ${themeId} is not in the catalogue`)
    const background = theme.cover.stockId ? await findStockBackground(theme.cover.stockId) : null
    const lesson = await prisma.lesson.findFirstOrThrow({ where: { programId: RICH_PROGRAM_ID, position: Number(position) } })
    await prisma.lesson.update({ where: { id: lesson.id }, data: { theme: themeId } })
    const versions = await prisma.lessonVersion.findMany({ where: { lessonId: lesson.id }, include: { activities: true } })
    for (const version of versions) {
      for (const cover of version.activities.filter((a) => a.kind === 'cover')) {
        const old = cover.document as { fallback: { title: string }; content: { subtitle: { text: string } } }
        const document = coverDocumentForLessonTheme({ theme, mediaId: background?.id ?? null, title: old.fallback.title })
        document.content.subtitle.text = old.content.subtitle.text
        await prisma.contentActivity.update({ where: { id: cover.id }, data: { document: document as object } })
        cover.document = document as object
      }
      const activities = [...version.activities].sort((a, b) => a.position - b.position)
      await prisma.lessonVersion.update({
        where: { id: version.id },
        data: {
          contentHash: hashLessonContent({
            title: version.title ?? '',
            activities: activities.map((a) => ({ activityKey: a.activityKey, position: a.position, kind: a.kind, title: a.title, document: a.document })),
          }),
        },
      })
    }
  }
}

export async function full(ctx: FixtureContext): Promise<void> {
  const { prisma } = ctx
  await prisma.studyProgram.update({ where: { id: RICH_PROGRAM_ID }, data: { ...RICH_PROGRAM_FIELDS } })
  // Base creates programs before the leaderId column existed in its rows; every program is led by
  // its creator unless a layer says otherwise (the migration's backfill, D12).
  await prisma.studyProgram.update({
    where: { id: FIXTURE_PROGRAM_IDS.days30 },
    data: { leaderId: FIXTURE_USER_ID },
  })
  await prisma.studyProgram.createMany({
    data: [
      {
        id: PRIVATE_PROGRAM_ID,
        name: PRIVATE_PROGRAM_NAME,
        description: 'A private study Nathan is drafting for his own group.',
        days: 0,
        isPrivate: true,
        creatorId: FIXTURE_LEADER_USER_ID,
        leaderId: FIXTURE_LEADER_USER_ID,
        organizationId: FIXTURE_ORG_ID,
        createdAt: ctx.daysAgo(3),
      },
      {
        id: EMPTY_PROGRAM_ID,
        name: EMPTY_PROGRAM_NAME,
        days: 0,
        creatorId: FIXTURE_USER_ID,
        leaderId: FIXTURE_USER_ID,
        organizationId: FIXTURE_ORG_ID,
        createdAt: ctx.daysAgo(1),
      },
    ],
  })
  const photo = await prisma.media.findFirst({
    where: { organizationId: FIXTURE_ORG_ID, source: 'direct', title: { startsWith: PRIVATE_PROGRAM_COVER_TITLE_PREFIX } },
  })
  if (photo) {
    await prisma.studyProgram.update({ where: { id: PRIVATE_PROGRAM_ID }, data: { coverImageUrl: photo.url } })
    await prisma.mediaUsage.create({
      data: {
        id: PRIVATE_PROGRAM_COVER_USAGE_ID,
        mediaId: photo.id,
        usageType: 'PROGRAM_COVER',
        resourceId: PRIVATE_PROGRAM_ID,
        resourceName: PRIVATE_PROGRAM_NAME,
      },
    })
  }
  await themeLessons(ctx)
}
