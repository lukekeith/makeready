/**
 * calendar-home layer (calendar-home D6, D16): one event of every kind the Calendar tab wires, on the
 * Fixtures user's org-1 groups and relative to ctx.now — a meeting with a location, an online call with a
 * link, an all-day deadline, a social crossing midnight, an untimed-end "other", a meeting at Sydney's
 * local midnight, a four-week recurring series, and three enrollment-style LESSON events (the base layer
 * writes ScheduledLesson rows, never Event rows). Every non-LESSON row is in the future and on base group 2,
 * and no title uses the word "Grace", so groups-browse and search-home keep their counts. Never touches
 * ctx.rand; creates no org, user or group.
 */
import { FIXTURE_TZ, addDays, localDate as chicagoDate, zonedTime, type FixtureContext } from '../context.js'
import { FIXTURE_ENROLLMENT_IDS, FIXTURE_GROUP_IDS, FIXTURE_USER_ID, fixtureId } from '../ids.js'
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
    const match = scheduled.find((s) => localDate(s.scheduledDate, lessonTz) === lessonDay && !heldIds.has(s.id))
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

  await prisma.event.createMany({ data: [...oneOffs, ...series, ...lessons] })
}
