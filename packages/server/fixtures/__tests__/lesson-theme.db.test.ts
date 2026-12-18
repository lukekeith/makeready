/**
 * The themed fixtures (lesson-theme-picker D30, D50) against a throwaway database: the nine stock Backgrounds, the
 * lesson-theme-sheet program, the themed lessons of study-program-home and the styled poll and write pages.
 * Gated on FIXTURES_TEST_DATABASE_URL (db-harness.ts); absent, it prints the skip line.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { type FixturesDb, TEST_DB_URL, openFixturesDb } from './db-harness.js'

describe.skipIf(!TEST_DB_URL)('themed fixtures (lesson-theme-picker Task 8)', () => {
  let db: FixturesDb

  beforeAll(async () => {
    db = await openFixturesDb()
    await db.run('reset', 'full')
  }, 180_000)

  afterAll(async () => {
    if (db) await db.close()
  })

  it("the themed fixtures: stock photos, the sheet's program, the styled pages", async () => {
    // The services read the global Prisma client, so they load after the harness points DATABASE_URL at the test database.
    const { listStock, findStockBackground, STOCK_IDS } = await import('../../src/services/stock-photos.js')
    const { coverDocumentForLessonTheme } = await import('../../src/services/lesson-cover-document.js')
    const { getLessonTheme } = await import('../../src/services/design-catalogue.service.js')
    const { LESSON_THEME_SHEET_PROGRAM_ID } = await import('../screens/lesson-theme-sheet.js')
    const prisma = db.prisma

    expect((await listStock()).map((s) => s.id)).toEqual(STOCK_IDS)
    const sheet = await prisma.lesson.findMany({ where: { programId: LESSON_THEME_SHEET_PROGRAM_ID }, orderBy: { position: 'asc' } })
    expect(sheet.map((l) => l.theme)).toEqual([null, null, 'evergreen'])
    const cover = await prisma.contentActivity.findFirstOrThrow({ where: { lessonVersion: { lessonId: sheet[2].id }, kind: 'cover' } })
    const river = await findStockBackground('river')
    expect(cover.document).toEqual(coverDocumentForLessonTheme({ theme: getLessonTheme('evergreen')!, mediaId: river!.id, title: (cover.document as any).fallback.title }))
    // Agent walk round 1 (E5/E8): a titled YouTube page in the themed lesson, on Evergreen's ground, backed by the cached row.
    const { YOUTUBE_ACCEPTED_VIDEO_ID } = await import('../ids.js')
    const youtube = await prisma.contentActivity.findFirstOrThrow({ where: { lessonVersion: { lessonId: sheet[2].id }, kind: 'youtube' } })
    expect(youtube.title).toBe('Genesis')
    expect(youtube.document).toMatchObject({
      lessonTheme: 'evergreen',
      background: { color: getLessonTheme('evergreen')!.youtube.ground },
      content: { youtubeVideoId: YOUTUBE_ACCEPTED_VIDEO_ID },
    })
    expect((youtube.document as any).style).toBeUndefined()
    expect(await prisma.youTubeVideo.findUniqueOrThrow({ where: { videoId: YOUTUBE_ACCEPTED_VIDEO_ID } })).toMatchObject({ title: 'Genesis', embeddable: true })
    for (const [kind, ground] of [['poll', '#2D5A50'], ['write', '#1A2E25']] as const) {
      const page = await prisma.contentActivity.findFirstOrThrow({ where: { kind, document: { path: ['lessonTheme'], equals: 'evergreen' } } })
      expect(page.document).toMatchObject({ background: { color: ground }, style: { ink: '#F3EAD6', accent: '#C9A96A', font: 'classic' } })
    }
  }, 180_000)

  it('study-program-home: two lessons carry a theme and their covers carry its marker; one stays null', async () => {
    const { FIXTURE_PROGRAM_IDS } = await import('../ids.js')
    const lessons = await db.prisma.lesson.findMany({ where: { programId: FIXTURE_PROGRAM_IDS.days21 }, orderBy: { position: 'asc' } })
    const themed = lessons.filter((l) => l.theme !== null)
    expect(themed.map((l) => l.theme)).toEqual(['evergreen', 'morning-prayer'])
    expect(lessons.filter((l) => l.theme === null).length).toBe(lessons.length - 2)
    for (const l of themed) {
      const cover = await db.prisma.contentActivity.findFirstOrThrow({ where: { lessonVersion: { lessonId: l.id }, kind: 'cover' } })
      expect((cover.document as any).lessonTheme).toBe(l.theme)
    }
  }, 180_000)
})
