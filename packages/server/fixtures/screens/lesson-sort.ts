/**
 * lesson-sort layer (lesson-sort Task 1, D4, D14): "Lesson Sort Samples" (program 218, unpublished) has eight draft lessons
 * in day order, the sixth with no activities. Every lesson and activity has its own title and page, so the sort grid's
 * cards and the preview's pages are told apart by eye; one title is long enough to truncate. Supported kinds only (text,
 * Bible, poll, write). Reads only base ids, creates no media, org, user or group.
 */
import { bibleDocument, pollDocument, scriptureBlock, textBlock, textDocument, textObject, writeDocument } from '../activity-documents.js'
import type { FixtureContext } from '../context.js'
import { FIXTURE_ORG_ID, FIXTURE_USER_ID, LESSON_SORT_IDS as IDS, fixtureId } from '../ids.js'
import { type ActivitySeed, writeVersions } from '../lesson-content.js'

const ACTIVITY_BASE = 2_180_000

export async function full(ctx: FixtureContext): Promise<void> {
  const { prisma } = ctx
  let next = 0
  const seed = (kind: string, title: string, document: unknown): ActivitySeed => {
    next += 1
    return { id: fixtureId('contentActivity', ACTIVITY_BASE + next), activityKey: `fixture-lesson-sort-${next}`, kind, title, document }
  }

  const text = (title: string, role: string, line: string) =>
    seed('text', title, textDocument([textObject({ id: 'o1', role: role as 'body', text: line, size: 28, weight: 700, y: 470 })]))

  const bible = (citation: string, book: number, chapter: number, verse: number, line: string) =>
    seed(
      'bible',
      citation,
      bibleDocument(
        [
          textBlock({ id: 'b1', role: 'citation', text: citation, size: 14, weight: 700 }),
          scriptureBlock({
            id: 'b2',
            text: line,
            startNumber: verse,
            reference: { start: { book, chapter, verse }, end: { book, chapter, verse }, translation: 'ENGKJV' },
          }),
        ],
        [{ bookNumber: book, chapterStart: chapter, verseStart: verse, chapterEnd: chapter, verseEnd: verse, translation: 'ENGKJV' }]
      )
    )

  const poll = (title: string, prompt: string, labels: string[]) =>
    seed(
      'poll',
      title,
      pollDocument({ prompt, options: labels.map((label, i) => ({ id: `fixture-lesson-sort-poll-${next + 1}-${i + 1}`, label })) })
    )

  const write = (title: string, prompt: string, description: string) => seed('write', title, writeDocument({ title: prompt, description }))
  await prisma.studyProgram.create({
    data: {
      id: IDS.programId,
      name: 'Lesson Sort Samples',
      days: 8,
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
  const lessons: Array<{ title: string; activities: ActivitySeed[] }> = [
    {
      title: 'Start here',
      activities: [text('Welcome', 'eyebrow', 'Welcome to the study.'), bible('John 1:1', 43, 1, 1, 'In the beginning was the Word.')],
    },
    {
      title: 'Grace meets us first',
      activities: [
        bible('John 3:16', 43, 3, 16, 'For God so loved the world, that he gave his only Son.'),
        text('Big idea', 'heading', 'Grace meets us first.'),
        poll('Where grace showed up', 'Where did you notice grace this week?', ['At home', 'At work', 'Not yet']),
      ],
    },
    {
      title: 'Who is your neighbour?',
      activities: [
        poll('Your neighbour', 'Who lives next door to you?', ['I know them well', 'We wave', 'I have not met them']),
        text('Think it over', 'body', 'Who could you greet today?'),
      ],
    },
    {
      title: 'Learning to forgive the people who have hurt us the most',
      activities: [
        text('Forgiveness', 'heading', 'Forgiveness is a path, not a switch.'),
        write('Name it', 'Who do you need to forgive?', 'Write a name and one sentence.'),
        bible('Ephesians 4:32', 49, 4, 32, 'Be kind to one another, tenderhearted, forgiving one another.'),
        poll('How ready are you', 'How ready are you to forgive?', ['Ready', 'Getting there', 'Not ready']),
      ],
    },
    { title: 'Write it down', activities: [write('Journal', 'What are you thankful for?', 'List three things.')] },
    { title: 'Rest day', activities: [] },
    {
      title: 'Light in the dark',
      activities: [
        bible('John 8:12', 43, 8, 12, 'I am the light of the world.'),
        text('Closing prayer', 'prayer', 'Lord, be our light.'),
        write('One step', 'What is one step you will take this week?', 'Be specific.'),
      ],
    },
    {
      title: 'Looking back',
      activities: [
        text('Review', 'body', 'What stayed with you from these seven days?'),
        poll('Looking ahead', 'What do you want more of?', ['Prayer', 'Scripture', 'Community']),
      ],
    },
  ]
  await writeVersions(
    ctx,
    lessons.map(({ title, activities }, i) => ({
      id: IDS.draftVersionIds[i],
      lessonId: IDS.lessonIds[i],
      number: 1,
      status: 'DRAFT' as const,
      title,
      estimatedSeconds: 300,
      activities,
    })),
    ctx.daysAgo(1)
  )
}
