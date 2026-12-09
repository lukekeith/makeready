/**
 * calendar-home layer (calendar-home D6, D16): one event of every kind the Calendar tab wires, on the
 * Fixtures user's org-1 groups and relative to ctx.now — a meeting with a location, an online call with a
 * link, an all-day deadline, a social crossing midnight, an untimed-end "other", a meeting at Sydney's
 * local midnight, a four-week recurring series, and three enrollment-style LESSON events (the base layer
 * writes ScheduledLesson rows, never Event rows). Today carries five LESSON events (calendar-lessons D10): the
 * morning reading, one each from two more base enrollments, one from a no-cover program on its own enrollment,
 * and a hand-made lesson with no enrollment (D6). Every non-LESSON row is in the future and on base group 2,
 * and no title uses the word "Grace", so groups-browse and search-home keep their counts. Never touches
 * ctx.rand; creates no org, user or group.
 * calendar-lesson-edit: three of today's-week lessons link their ScheduledLesson — 8025 (enrollment 4, day 14, a group-owned
 * version), 8024 (enrollment 2, day 30, text already sent: smsSentAt set) and 8028 (enrollment 4, day 16, two days out,
 * still on the program's version, the first-edit lesson). 8026 and 8027 stay unlinked.
 */
import { FIXTURE_TZ, addDays, localDate as chicagoDate, zonedTime, type FixtureContext } from '../context.js'
import { scheduleId } from '../base.js'
import { ACTIVITIES_PLAYER_IDS, FIXTURE_ENROLLMENT_IDS, FIXTURE_GROUP_IDS, FIXTURE_USER_ID, fixtureId } from '../ids.js'
import { localDate, zonedMidnight } from '../../src/utils/timezone.js'

const GROUP_ID = FIXTURE_GROUP_IDS[1]
const SYDNEY_TZ = 'Australia/Sydney'

export async function full(ctx: FixtureContext): Promise<void> {
  const { prisma } = ctx
  const today = chicagoDate(ctx.now, FIXTURE_TZ)
  const day = (n: number) => addDays(today, n)
  const base = { groupId: GROUP_ID, createdById: FIXTURE_USER_ID, createdAt: ctx.daysAgo(2) }
  const timed = (n: number, hour: number, startTime: string, endTime: string) => ({
    ...base,
    date: zonedTime(day(n), hour),
    timezone: FIXTURE_TZ,
    startTime,
    endTime,
  })

  const sydneyDate = localDate(zonedTime(day(8), 12), SYDNEY_TZ)
  const seriesGroupId = fixtureId('event', 8010)

  const oneOffs = [
    { id: fixtureId('event', 8001), type: 'MEETING' as const, title: 'Leaders huddle', locationName: 'Fellowship Hall', ...timed(2, 18.5, '18:30', '20:00') },
    { id: fixtureId('event', 8002), type: 'ONLINE' as const, title: 'Prayer call', externalUrl: 'https://fixtures.invalid/calendar-home/call', ...timed(3, 19, '19:00', '20:00') },
    { id: fixtureId('event', 8003), type: 'DEADLINE' as const, title: 'Registration closes', ...base, date: zonedTime(day(5), 0), timezone: FIXTURE_TZ, isAllDay: true },
    { id: fixtureId('event', 8004), type: 'SOCIAL' as const, title: 'Game night', ...timed(6, 22, '22:00', '01:00') },
    { id: fixtureId('event', 8005), type: 'OTHER' as const, title: 'Room setup', ...timed(4, 7, '07:00', '07:30') },
    {
      id: fixtureId('event', 8006),
      type: 'MEETING' as const,
      title: 'Sydney partners call',
      ...base,
      date: zonedMidnight(sydneyDate, SYDNEY_TZ),
      timezone: SYDNEY_TZ,
      startTime: '09:00',
      endTime: '10:00',
    },
  ]
  const series = [0, 1, 2, 3].map((k) => ({
    id: fixtureId('event', 8011 + k),
    type: 'MEETING' as const,
    title: 'Tuesday study',
    ...timed(1 + 7 * k, 19, '19:00', '20:30'),
    recurrenceFrequency: 'WEEKLY' as const,
    recurrenceCount: 4,
    recurrenceGroupId: seriesGroupId,
    isRecurrenceParent: k === 0,
  }))

  // LESSON events as enrollment-sync writes them: the enrollment's group, local midnight, a start time, no end.
  const enrollmentId = FIXTURE_ENROLLMENT_IDS[0]
  const enrollment = await prisma.enrollment.findUniqueOrThrow({ where: { id: enrollmentId }, select: { groupId: true, timezone: true } })
  const lessonTz = enrollment.timezone ?? FIXTURE_TZ
  const scheduled = await prisma.scheduledLesson.findMany({ where: { enrollmentId }, select: { id: true, scheduledDate: true } })
  const held = await prisma.event.findMany({ where: { scheduledLessonId: { in: scheduled.map((s) => s.id) } }, select: { scheduledLessonId: true } })
  const heldIds = new Set(held.map((h) => h.scheduledLessonId))
  const lessons = [1, 2, 3].map((k) => {
    const lessonDay = day(k - 1)
    // The enrollment's own day-k schedule when none falls on that date (its run ended before today), so every
    // lesson on the calendar stands for a scheduled lesson and opens the lesson menu (calendar-lesson-edit D2).
    const match =
      scheduled.find((s) => localDate(s.scheduledDate, lessonTz) === lessonDay && !heldIds.has(s.id)) ??
      scheduled.find((s) => s.id === scheduleId(1, k) && !heldIds.has(s.id))
    if (match) heldIds.add(match.id)
    return {
      id: fixtureId('event', 8020 + k),
      groupId: enrollment.groupId,
      type: 'LESSON' as const,
      title: `Day ${k}: Morning reading`,
      date: zonedMidnight(lessonDay, lessonTz),
      startTime: '08:00',
      enrollmentId,
      scheduledLessonId: match?.id ?? null,
      dayNumber: k,
      createdAt: ctx.daysAgo(2),
    }
  })

  // D10: the rest of today's lessons. The no-cover program (activities-player, run earlier) gets its own enrollment
  // with one scheduled lesson today; the hand-made lesson has no enrollment (D6's fallback card).
  const noCoverEnrollmentId = fixtureId('enrollment', 8030)
  await prisma.enrollment.create({
    data: {
      id: noCoverEnrollmentId,
      groupId: FIXTURE_GROUP_IDS[2],
      studyProgramId: ACTIVITIES_PLAYER_IDS.programId,
      startDate: ctx.at(0, 12),
      endDate: ctx.at(0, 12),
      enabledDays: JSON.stringify(['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']),
      smsTime: '08:00',
      timezone: FIXTURE_TZ,
      createdById: FIXTURE_USER_ID,
      createdAt: ctx.daysAgo(2),
    },
  })
  // Its one scheduled lesson for today, on the program's published lesson, so the card opens the lesson menu.
  const noCoverScheduleId = fixtureId('schedule', 8030_001)
  await prisma.scheduledLesson.create({
    data: {
      id: noCoverScheduleId,
      enrollmentId: noCoverEnrollmentId,
      lessonId: ACTIVITIES_PLAYER_IDS.lessonId,
      currentVersionId: ACTIVITIES_PLAYER_IDS.lessonVersionId,
      scheduledDate: zonedMidnight(day(0), FIXTURE_TZ),
      createdAt: ctx.daysAgo(2),
    },
  })
  const enrollmentGroups = await prisma.enrollment.findMany({
    where: { id: { in: [FIXTURE_ENROLLMENT_IDS[1], FIXTURE_ENROLLMENT_IDS[3], noCoverEnrollmentId] } },
    select: { id: true, groupId: true },
  })
  const groupOf = (id: string) => enrollmentGroups.find((e) => e.id === id)!.groupId
  const todayMidnight = zonedMidnight(day(0), FIXTURE_TZ)
  const todayLesson = { date: todayMidnight, type: 'LESSON' as const, scheduledLessonId: null, createdAt: ctx.daysAgo(2) }
  const busyDay = [
    { id: fixtureId('event', 8024), groupId: groupOf(FIXTURE_ENROLLMENT_IDS[1]), enrollmentId: FIXTURE_ENROLLMENT_IDS[1], title: 'Day 30: Walking Through John', dayNumber: 30, startTime: '08:00', scheduledLessonId: scheduleId(2, 30) },
    { id: fixtureId('event', 8025), groupId: groupOf(FIXTURE_ENROLLMENT_IDS[3]), enrollmentId: FIXTURE_ENROLLMENT_IDS[3], title: 'Day 14: Foundations of Faith', dayNumber: 14, startTime: '08:00', scheduledLessonId: scheduleId(4, 14) },
    { id: fixtureId('event', 8026), groupId: groupOf(noCoverEnrollmentId), enrollmentId: noCoverEnrollmentId, title: 'Day 1: Activity Player Samples', dayNumber: 1, startTime: '08:00', scheduledLessonId: noCoverScheduleId },
    { id: fixtureId('event', 8027), groupId: GROUP_ID, title: 'Hand-made lesson', dayNumber: null, startTime: null, isAllDay: true },
  ].map((row) => ({ ...todayLesson, ...row }))

  // The sent lesson (D6): enrollment 2's day-30 text went out today.
  await prisma.scheduledLesson.update({ where: { id: scheduleId(2, 30) }, data: { smsSentAt: ctx.daysAgo(0) } })
  // The first-edit lesson (F16): enrollment 4's day 16, two days out, still on the program's version.
  const firstEdit = {
    id: fixtureId('event', 8028),
    groupId: groupOf(FIXTURE_ENROLLMENT_IDS[3]),
    type: 'LESSON' as const,
    title: 'Day 16: Foundations of Faith',
    date: zonedMidnight(day(2), FIXTURE_TZ),
    startTime: '08:00',
    enrollmentId: FIXTURE_ENROLLMENT_IDS[3],
    scheduledLessonId: scheduleId(4, 16),
    dayNumber: 16,
    createdAt: ctx.daysAgo(2),
  }

  await prisma.event.createMany({ data: [...oneOffs, ...series, ...lessons, ...busyDay, firstEdit] })
}
