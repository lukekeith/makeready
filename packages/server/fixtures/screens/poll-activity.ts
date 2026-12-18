/**
 * poll-activity layer (poll-activity Task 6, D16): "Poll Samples" (program 213, published) has one lesson. Its draft
 * (version 2) holds four polls — a filled one, an empty one (D13 empty document, D9 defaults), a styled one and one answered by
 * 14 members, which is why the editor opens it locked. The answered poll is also in published version 1 with
 * identical content, and the third base group's enrollment uses that version as a ScheduledLesson's `currentVersion`,
 * so publish is not blocked by a changed poll (D1). The 14 responders are layer-owned members (wipe.ts deletes them)
 * in that group. The draft's fourth poll is styled (lesson-theme-picker D30: Evergreen's ink, accent and font, marked
 * `lessonTheme`). The `poll-editor` screen reads this same world (screens/poll-editor.ts).
 * Reads only base ids, never touches ctx.rand, creates no org, user or group.
 */
import { pollDocument } from '../activity-documents.js'
import { FIXTURE_GROUP_IDS, FIXTURE_ORG_ID, FIXTURE_USER_ID, POLL_ACTIVITY_IDS as IDS, POLL_MEMBER_IDS, fixtureId } from '../ids.js'
import { FIXTURE_TZ } from '../context.js'
import type { FixtureContext } from '../context.js'
import { type ActivitySeed, publishProgramVersion, scheduleLessons, writeVersions } from '../lesson-content.js'

const PUBLISHED_ACTIVITY_BASE = 2_130_000
const DRAFT_ACTIVITY_BASE = 2_130_100
const ANSWERED_KEY = 'fixture-poll-answered'
const OPTIONS = [
  { id: 'fixture-poll-opt-1', label: 'Every morning' },
  { id: 'fixture-poll-opt-2', label: 'A few times a week' },
  { id: 'fixture-poll-opt-3', label: 'Not yet' },
]

const filledDocument = () =>
  pollDocument({
    prompt: 'How often do you read Scripture?',
    description: 'Pick the answer closest to your week so far.',
    options: [
      { id: 'fixture-poll-filled-1', label: 'Daily' },
      { id: 'fixture-poll-filled-2', label: 'Weekly' },
      { id: 'fixture-poll-filled-3', label: 'Rarely' },
    ],
  })
const emptyDocument = () => pollDocument({ prompt: '', options: [] })
// lesson-theme-picker D30: a poll made in the Evergreen lesson theme, as the iPhone's themed creation leaves it.
const styledDocument = () =>
  pollDocument(
    { prompt: 'What does steady faith look like for you?', options: [{ id: 'fixture-poll-styled-1', label: 'Rooted' }, { id: 'fixture-poll-styled-2', label: 'Growing' }] },
    { color: '#2D5A50', style: { ink: '#F3EAD6', accent: '#C9A96A', font: 'classic' }, lessonTheme: 'evergreen' },
  )
const answeredDocument = () => pollDocument({ prompt: 'When do you pray?', description: 'Choose one.', options: OPTIONS })

const answeredSeed = (base: number): ActivitySeed => ({
  id: fixtureId('contentActivity', base + 3),
  activityKey: ANSWERED_KEY,
  kind: 'poll',
  title: 'Poll',
  document: answeredDocument(),
})

export async function full(ctx: FixtureContext): Promise<void> {
  const { prisma } = ctx
  const groupId = FIXTURE_GROUP_IDS[2]
  // The group never meets on a weekend (home-dashboard D21): the latest weekday on or before three days ago.
  let lessonOffset = -3
  while ([0, 6].includes(new Date(`${ctx.dateOf(lessonOffset)}T12:00:00Z`).getUTCDay())) lessonOffset -= 1
  const lessonDate = ctx.at(lessonOffset, 12)
  await prisma.studyProgram.create({
    data: {
      id: IDS.programId,
      name: 'Poll Samples',
      days: 1,
      creatorId: FIXTURE_USER_ID,
      leaderId: FIXTURE_USER_ID,
      organizationId: FIXTURE_ORG_ID,
      isPublished: true,
      publishedAt: ctx.daysAgo(4),
      createdAt: ctx.daysAgo(4),
    },
  })
  await prisma.lesson.create({ data: { id: IDS.lessonId, programId: IDS.programId, position: 1 } })
  await publishProgramVersion(ctx, {
    programId: IDS.programId,
    programVersionId: fixtureId('programVersion', 213),
    publishedAt: ctx.daysAgo(4),
    versions: [
      { id: IDS.lessonVersionId, lessonId: IDS.lessonId, number: 1, title: 'Day 1', estimatedSeconds: 300, activities: [answeredSeed(PUBLISHED_ACTIVITY_BASE)] },
    ],
  })
  await writeVersions(
    ctx,
    [
      {
        id: IDS.draftVersionId,
        lessonId: IDS.lessonId,
        number: 2,
        status: 'DRAFT',
        title: 'Day 1',
        estimatedSeconds: 300,
        basedOnVersionId: IDS.lessonVersionId,
        activities: [
          { id: fixtureId('contentActivity', DRAFT_ACTIVITY_BASE + 1), activityKey: 'fixture-poll-filled', kind: 'poll', title: 'Poll', document: filledDocument() },
          { id: fixtureId('contentActivity', DRAFT_ACTIVITY_BASE + 2), activityKey: 'fixture-poll-empty', kind: 'poll', title: 'Poll', document: emptyDocument() },
          answeredSeed(DRAFT_ACTIVITY_BASE),
          { id: fixtureId('contentActivity', DRAFT_ACTIVITY_BASE + 5), activityKey: 'fixture-poll-styled', kind: 'poll', title: 'Poll', document: styledDocument() },
        ],
      },
    ],
    ctx.daysAgo(1)
  )

  // The enrollment: one weekday lesson in the third base group; the 14 responders join that group.
  await prisma.enrollment.create({
    data: {
      id: IDS.enrollmentId,
      groupId,
      studyProgramId: IDS.programId,
      programVersionId: fixtureId('programVersion', 213),
      startDate: lessonDate,
      endDate: lessonDate,
      enabledDays: JSON.stringify(['Mon', 'Tue', 'Wed', 'Thu', 'Fri']),
      smsTime: '08:00',
      timezone: FIXTURE_TZ,
      createdById: FIXTURE_USER_ID,
      createdAt: ctx.daysAgo(4),
    },
  })
  await scheduleLessons(ctx, {
    enrollmentId: IDS.enrollmentId,
    schedules: [{ id: IDS.scheduledLessonId, lessonId: IDS.lessonId, currentVersionId: IDS.lessonVersionId, scheduledDate: lessonDate }],
  })
  await prisma.member.createMany({
    data: POLL_MEMBER_IDS.map((id, i) => ({
      id,
      phoneNumber: `+1555021${String(i + 1).padStart(4, '0')}`,
      phoneVerified: true,
      firstName: `Responder${i + 1}`,
      lastName: 'Poll',
      createdAt: ctx.daysAgo(10),
    })),
  })
  await prisma.groupMember.createMany({
    data: POLL_MEMBER_IDS.map((memberId, i) => ({ id: fixtureId('groupMember', 213_001 + i), groupId, memberId, joinedAt: ctx.daysAgo(10) })),
  })
  // Everyone picks one answer, spread evenly over the three.
  await prisma.pollResponse.createMany({
    data: POLL_MEMBER_IDS.map((memberId, i) => ({
      id: fixtureId('pollResponse', 213_001 + i),
      memberId,
      scheduledLessonId: IDS.scheduledLessonId,
      activityKey: ANSWERED_KEY,
      optionId: OPTIONS[i % 3].id,
      createdAt: ctx.at(lessonOffset, 8 + (i % 10)),
    })),
  })
}
