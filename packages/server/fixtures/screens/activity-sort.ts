/**
 * activity-sort layer (activity-sort Task 1, D17): "Sort Samples" (program 217, unpublished) has two draft lessons. Day 1
 * holds nine activities (text, Bible and video mixed) each with its own title and page, so the sort grid's previews are
 * told apart by eye; day 2 holds one, so its menu has no Sort activities. Reads only base ids, creates no org, user or group.
 */
import { bibleDocument, scriptureBlock, textBlock, textDocument, textObject, videoDocument } from '../activity-documents.js'
import { seedSampleMedia } from '../activity-samples.js'
import type { FixtureContext } from '../context.js'
import { ACTIVITY_SORT_IDS as IDS, FIXTURE_ORG_ID, FIXTURE_USER_ID, fixtureId } from '../ids.js'
import { type ActivitySeed, writeVersions } from '../lesson-content.js'

const MEDIA_BASE = 2_170_000

const verseReference = (chapter: number, verse: number) => ({
  start: { book: 43, chapter, verse },
  end: { book: 43, chapter, verse },
  translation: 'ENGKJV',
})

function textActivity(id: number, key: string, title: string, role: string, line: string, imageMediaId?: string): ActivitySeed {
  return {
    id: fixtureId('contentActivity', id),
    activityKey: key,
    kind: 'text',
    title,
    document: textDocument([textObject({ id: 'o1', role: role as 'body', text: line, size: 28, weight: 700, y: 470 })], { imageMediaId }),
  }
}

function bibleActivity(id: number, key: string, citation: string, chapter: number, verse: number, text: string): ActivitySeed {
  return {
    id: fixtureId('contentActivity', id),
    activityKey: key,
    kind: 'bible',
    title: citation,
    document: bibleDocument(
      [
        textBlock({ id: 'b1', role: 'citation', text: citation, size: 14, weight: 700 }),
        scriptureBlock({ id: 'b2', text, startNumber: verse, reference: verseReference(chapter, verse) }),
      ],
      [{ bookNumber: 43, chapterStart: chapter, verseStart: verse, chapterEnd: chapter, verseEnd: verse, translation: 'ENGKJV' }]
    ),
  }
}

export async function full(ctx: FixtureContext): Promise<void> {
  const { prisma } = ctx
  const media = await seedSampleMedia(ctx, MEDIA_BASE)
  await prisma.studyProgram.create({
    data: {
      id: IDS.programId,
      name: 'Sort Samples',
      days: 2,
      creatorId: FIXTURE_USER_ID,
      leaderId: FIXTURE_USER_ID,
      organizationId: FIXTURE_ORG_ID,
      isPublished: false,
      createdAt: ctx.daysAgo(4),
    },
  })
  for (const [i, lessonId] of IDS.lessonIds.entries()) {
    await prisma.lesson.create({ data: { id: lessonId, programId: IDS.programId, position: i + 1 } })
  }
  const day1: ActivitySeed[] = [
    textActivity(2_170_001, 'fixture-sort-1', 'Welcome', 'eyebrow', 'Welcome to the study.', media.backgroundId),
    textActivity(2_170_002, 'fixture-sort-2', 'Opening prayer', 'prayer', 'Lord, open our hearts to listen.'),
    bibleActivity(2_170_003, 'fixture-sort-3', 'John 3:16', 3, 16, 'For God so loved the world, that he gave his only Son.'),
    textActivity(2_170_004, 'fixture-sort-4', 'Big idea', 'heading', 'Grace meets us first.'),
    {
      id: fixtureId('contentActivity', 2_170_005),
      activityKey: 'fixture-sort-5',
      kind: 'video',
      title: 'Watch',
      document: videoDocument(media.videoId, { posterMediaId: media.posterId, presenterName: 'Fixture Leader' }),
      estimatedSeconds: 180,
    },
    textActivity(2_170_006, 'fixture-sort-6', 'Think it over', 'body', 'Where did you notice grace this week?'),
    bibleActivity(2_170_007, 'fixture-sort-7', 'John 1:3', 1, 3, 'All things were made by him.'),
    textActivity(2_170_008, 'fixture-sort-8', 'Try this week', 'body', 'Write one note of thanks.'),
    textActivity(2_170_009, 'fixture-sort-9', 'Closing prayer', 'prayer', 'Thank you for meeting us here.'),
  ]
  const day2: ActivitySeed[] = [textActivity(2_170_011, 'fixture-sort-single', 'Only activity', 'body', 'Nothing to sort here.')]
  await writeVersions(
    ctx,
    [day1, day2].map((activities, i) => ({
      id: IDS.draftVersionIds[i],
      lessonId: IDS.lessonIds[i],
      number: 1,
      status: 'DRAFT' as const,
      title: `Day ${i + 1}`,
      estimatedSeconds: 300,
      activities,
    })),
    ctx.daysAgo(1)
  )
}
