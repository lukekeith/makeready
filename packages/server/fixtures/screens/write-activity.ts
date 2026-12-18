/**
 * write-activity layer (write-activity Task 6, D17): "Write Samples" (program 214, published) has one lesson. Its draft
 * (version 2) holds five writes — a filled one, an empty one (D8 empty document), a legacy-shaped one (a canvas
 * `textObject` prompt, as scripts/content-convert.ts writes them, D9), a styled one and one answered by 14 members, which is why the
 * editor opens it locked. The answered write is also in published version 1 with identical content, and the Prayer Team's
 * enrollment uses that version as a ScheduledLesson's `currentVersion`, so publish is not blocked by a changed
 * write (D2). A fifth write is styled (lesson-theme-picker D30: Evergreen's ink, accent and font, marked `lessonTheme`).
 * The 14 responders are layer-owned members (wipe.ts deletes them) in that group. The `write-editor`
 * screen reads this same world (screens/write-editor.ts).
 * Reads only base ids, never touches ctx.rand, creates no org, user or group.
 */
import { writeDocument } from '../activity-documents.js'
import { FIXTURE_LEADER_GROUP_ID, FIXTURE_ORG_ID, FIXTURE_USER_ID, WRITE_ACTIVITY_IDS as IDS, WRITE_MEMBER_IDS, fixtureId } from '../ids.js'
import { FIXTURE_TZ } from '../context.js'
import type { FixtureContext } from '../context.js'
import { type ActivitySeed, publishProgramVersion, scheduleLessons, writeVersions } from '../lesson-content.js'

const PUBLISHED_ACTIVITY_BASE = 2_140_000
const DRAFT_ACTIVITY_BASE = 2_140_100
const ANSWERED_KEY = 'fixture-write-answered'

const filledDocument = () =>
  writeDocument({
    title: 'How has God been at work in your life this week?',
    description: 'Write a few sentences about what you noticed.',
    responseRequired: true,
  })
const emptyDocument = () => writeDocument({ title: '' })
// The shape scripts/content-convert.ts writes: a canvas textObject prompt (carries `font`), white page, no description.
const legacyDocument = () =>
  writeDocument('Prayer journal\nWrite one thing you are thankful for.', {
    color: '#FFFFFF',
    fallbackTitle: 'Prayer journal',
    fallbackBody: 'Prayer journal\nWrite one thing you are thankful for.',
  })
// lesson-theme-picker D30: a write page made in the Evergreen lesson theme, as the iPhone's themed creation leaves it.
const styledDocument = () =>
  writeDocument(
    { title: 'Where has steady faith held you this season?' },
    { color: '#1A2E25', style: { ink: '#F3EAD6', accent: '#C9A96A', font: 'classic' }, lessonTheme: 'evergreen' },
  )
const answeredDocument = () => writeDocument({ title: 'What is one thing you will do this week?', description: 'Be specific.' })

const answeredSeed = (base: number): ActivitySeed => ({
  id: fixtureId('contentActivity', base + 3),
  activityKey: ANSWERED_KEY,
  kind: 'write',
  title: 'Write',
  document: answeredDocument(),
})

export async function full(ctx: FixtureContext): Promise<void> {
  const { prisma } = ctx
  const groupId = FIXTURE_LEADER_GROUP_ID
  // The Prayer Team's enrollment: a dashboard group's zero-progress members would pull home-dashboard's weekday rates under
  // its weekend ones (that layer's history check). The group never meets on a weekend (home-dashboard D21): the latest weekday on or before three days ago.
  let lessonOffset = -3
  while ([0, 6].includes(new Date(`${ctx.dateOf(lessonOffset)}T12:00:00Z`).getUTCDay())) lessonOffset -= 1
  const lessonDate = ctx.at(lessonOffset, 12)
  await prisma.studyProgram.create({
    data: {
      id: IDS.programId,
      name: 'Write Samples',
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
    programVersionId: fixtureId('programVersion', 214),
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
          { id: fixtureId('contentActivity', DRAFT_ACTIVITY_BASE + 1), activityKey: 'fixture-write-filled', kind: 'write', title: 'Write', document: filledDocument() },
          { id: fixtureId('contentActivity', DRAFT_ACTIVITY_BASE + 2), activityKey: 'fixture-write-empty', kind: 'write', title: 'Write', document: emptyDocument() },
          { id: fixtureId('contentActivity', DRAFT_ACTIVITY_BASE + 4), activityKey: 'fixture-write-legacy', kind: 'write', title: 'Prayer journal', document: legacyDocument() },
          answeredSeed(DRAFT_ACTIVITY_BASE),
          { id: fixtureId('contentActivity', DRAFT_ACTIVITY_BASE + 5), activityKey: 'fixture-write-styled', kind: 'write', title: 'Write', document: styledDocument() },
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
      programVersionId: fixtureId('programVersion', 214),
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
    data: WRITE_MEMBER_IDS.map((id, i) => ({
      id,
      phoneNumber: `+1555022${String(i + 1).padStart(4, '0')}`,
      phoneVerified: true,
      firstName: `Responder${i + 1}`,
      lastName: 'Write',
      createdAt: ctx.daysAgo(10),
    })),
  })
  await prisma.groupMember.createMany({
    data: WRITE_MEMBER_IDS.map((memberId, i) => ({ id: fixtureId('groupMember', 214_001 + i), groupId, memberId, joinedAt: ctx.daysAgo(10) })),
  })
  // Everyone writes a short answer.
  await prisma.writeResponse.createMany({
    data: WRITE_MEMBER_IDS.map((memberId, i) => ({
      id: fixtureId('writeResponse', 214_001 + i),
      memberId,
      scheduledLessonId: IDS.scheduledLessonId,
      activityKey: ANSWERED_KEY,
      body: `Responder ${i + 1}: I will set aside ten minutes each morning to pray.`,
      createdAt: ctx.at(lessonOffset, 8 + (i % 10)),
      updatedAt: ctx.at(lessonOffset, 8 + (i % 10)),
    })),
  })
}
