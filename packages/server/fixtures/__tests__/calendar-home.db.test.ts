/**
 * calendar-home against a throwaway database: after a reset, the calendar's listEvents returns every
 * wired kind, the Sydney event sits on its Sydney day, and a second reset keeps the same event ids.
 * Gated on FIXTURES_TEST_DATABASE_URL.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { addDays } from '../context.js'
import { FIXTURE_ORG_ID, FIXTURE_USER_ID, fixtureId } from '../ids.js'
import { localDate } from '../../src/utils/timezone.js'
import { type FixturesDb, TEST_DB_URL, openFixturesDb } from './db-harness.js'

describe.skipIf(!TEST_DB_URL)('calendar-home fixture', () => {
  let db: FixturesDb

  beforeAll(async () => {
    db = await openFixturesDb()
    await db.run('reset', 'full')
  }, 180_000)

  afterAll(async () => {
    if (db) await db.close()
  })

  it('fills every kind the calendar wires', async () => {
    const { listEvents } = await import('../../src/services/calendarService.js')
    const today = localDate(new Date(), 'America/Chicago')
    const events = await listEvents(FIXTURE_USER_ID, FIXTURE_ORG_ID, addDays(today, -1), addDays(today, 40), 'America/Chicago')
    expect(new Set(events.map((e) => e.type))).toEqual(new Set(['LESSON', 'MEETING', 'ONLINE', 'DEADLINE', 'SOCIAL', 'OTHER']))
    expect(events.some((e) => e.isAllDay && e.startTime === null)).toBe(true)
    expect(events.filter((e) => e.title === 'Tuesday study' && e.isRecurring)).toHaveLength(4)
    expect(events.find((e) => e.title === 'Game night')).toMatchObject({ startTime: '22:00', endTime: '01:00' })
    expect(events.find((e) => e.title === 'Leaders huddle')?.locationName).toBe('Fellowship Hall')
    expect(events.find((e) => e.title === 'Prayer call')?.externalUrl).toBe('https://fixtures.invalid/calendar-home/call')
    const lesson = events.find((e) => e.title === 'Day 1: Morning reading')
    expect(lesson).toMatchObject({ type: 'LESSON', startTime: '08:00', endTime: '09:00', localDate: today })

    // F2: the response size for the D4 window (24 months either side of today).
    const wide = await listEvents(FIXTURE_USER_ID, FIXTURE_ORG_ID, addDays(today, -730), addDays(today, 730), 'America/Chicago')
    console.info(`calendar-home F2: ${wide.length} events, ${JSON.stringify({ success: true, events: wide }).length} bytes`)
  }, 180_000)

  it('puts the Sydney event on its Sydney day', async () => {
    const { listEvents } = await import('../../src/services/calendarService.js')
    const today = localDate(new Date(), 'America/Chicago')
    const sydney = (await listEvents(FIXTURE_USER_ID, FIXTURE_ORG_ID, addDays(today, -1), addDays(today, 40), 'America/Chicago'))
      .find((e) => e.title === 'Sydney partners call')
    const row = await db.prisma.event.findUniqueOrThrow({ where: { id: fixtureId('event', 8006) }, select: { date: true } })
    expect(sydney?.timezone).toBe('Australia/Sydney')
    expect(sydney?.localDate).toBe(localDate(row.date, 'Australia/Sydney'))
    expect(sydney?.localDate).not.toBe(localDate(row.date, 'America/Chicago'))
  }, 180_000)

  it('has a busy lesson day: three enrollments, a no-cover program, a hand-made lesson (D10)', async () => {
    const { listEvents } = await import('../../src/services/calendarService.js')
    const today = localDate(new Date(), 'America/Chicago')
    const lessons = (await listEvents(FIXTURE_USER_ID, FIXTURE_ORG_ID, today, today, 'America/Chicago')).filter((e) => e.type === 'LESSON')
    expect(lessons.length).toBeGreaterThanOrEqual(3)
    expect(new Set(lessons.map((e) => e.enrollmentId).filter(Boolean)).size).toBeGreaterThanOrEqual(3)
    expect(lessons.find((e) => e.title === 'Day 1: Activity Player Samples')).toMatchObject({ programName: 'Activity Player Samples', programCoverImageUrl: null, dayNumber: 1 })
    expect(lessons.find((e) => e.title === 'Hand-made lesson')).toMatchObject({ enrollmentId: null, programName: null, dayNumber: null, isAllDay: true })
    expect(lessons.find((e) => e.title === 'Day 14: Foundations of Faith')).toMatchObject({ programName: 'Foundations of Faith', dayNumber: 14 })
  }, 180_000)

  it('links a group-owned, a sent and an unedited lesson', async () => {
    const { listEvents } = await import('../../src/services/calendarService.js')
    const today = localDate(new Date(), 'America/Chicago')
    const events = await listEvents(FIXTURE_USER_ID, FIXTURE_ORG_ID, today, addDays(today, 2), 'America/Chicago')
    const linked = async (title: string) => {
      const event = events.find((e) => e.title === title)!
      const schedule = await db.prisma.scheduledLesson.findUniqueOrThrow({ where: { id: event.scheduledLessonId! }, include: { currentVersion: true } })
      expect(event.lessonVersionId).toBe(schedule.currentVersionId)
      expect(schedule.enrollmentId).toBe(event.enrollmentId)
      return schedule
    }
    expect((await linked('Day 14: Foundations of Faith')).currentVersion.enrollmentId).not.toBeNull()
    expect((await linked('Day 30: Walking Through John')).smsSentAt).not.toBeNull()
    const fresh = await linked('Day 16: Foundations of Faith')
    expect([fresh.currentVersion.enrollmentId, fresh.smsSentAt]).toEqual([null, null])
    expect(events.find((e) => e.title === 'Hand-made lesson')?.scheduledLessonId).toBeNull()
    // Every timed lesson card is tappable: each one stands for a scheduled lesson.
    await linked('Day 1: Morning reading')
    await linked('Day 1: Activity Player Samples')
  }, 180_000)

  it('a second reset succeeds with the same event ids', async () => {
    const wanted = [8001, 8002, 8003, 8004, 8005, 8006, 8011, 8012, 8013, 8014, 8021, 8022, 8023, 8024, 8025, 8026, 8027, 8028].map((n) => fixtureId('event', n))
    const ids = async () => (await db.prisma.event.findMany({ where: { id: { in: wanted } }, orderBy: { id: 'asc' }, select: { id: true } })).map((r) => r.id)
    const first = await ids()
    expect(first).toHaveLength(18)
    await db.run('reset', 'full')
    expect(await ids()).toEqual(first)
  }, 180_000)
})
