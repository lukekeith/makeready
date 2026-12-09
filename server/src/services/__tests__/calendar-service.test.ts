import { describe, expect, it } from 'vitest'
import { compareCalendarEvents, toCalendarEvent, parseRange, type CalendarEvent, type CalendarEventRow } from '../calendarService.js'

const row = (over: Partial<CalendarEventRow>): CalendarEventRow => ({
  id: 'e1',
  groupId: 'g1',
  type: 'MEETING',
  title: 'T',
  date: new Date('2026-03-10T12:00:00Z'),
  startTime: null,
  endTime: null,
  isAllDay: false,
  timezone: null,
  locationName: null,
  externalUrl: null,
  recurrenceGroupId: null,
  enrollmentId: null,
  dayNumber: null,
  scheduledLessonId: null,
  scheduledLesson: null,
  group: { name: 'G' },
  enrollment: null,
  ...over,
})

describe('calendarService helpers', () => {
  it('maps the schedule and its current version', () => {
    const r = row({ type: 'LESSON', scheduledLessonId: 's1', scheduledLesson: { currentVersionId: 'v1' } })
    expect(toCalendarEvent(r, 'UTC')).toMatchObject({ scheduledLessonId: 's1', lessonVersionId: 'v1' })
    expect(toCalendarEvent(row({}), 'UTC')).toMatchObject({ scheduledLessonId: null, lessonVersionId: null })
  })
  it('places a Sydney lesson at local midnight on its own day', () => {
    const r = row({ type: 'LESSON', date: new Date('2026-03-09T13:00:00Z'), startTime: '08:00', enrollment: { timezone: 'Australia/Sydney', studyProgram: { name: 'P', coverImageUrl: null } }, enrollmentId: 'en1' })
    expect(toCalendarEvent(r, 'America/Chicago').localDate).toBe('2026-03-10')
  })
  it('places a Chicago lesson at local midnight on its own day', () => {
    const r = row({ type: 'LESSON', date: new Date('2026-03-10T05:00:00Z'), startTime: '08:00', enrollment: { timezone: 'America/Chicago', studyProgram: { name: 'P', coverImageUrl: null } } })
    expect(toCalendarEvent(r, 'UTC').localDate).toBe('2026-03-10')
  })
  it('uses Event.timezone before the enrollment zone', () => {
    const r = row({ date: new Date('2026-03-10T03:00:00Z'), startTime: '22:00', endTime: '23:00', timezone: 'America/Chicago', enrollment: { timezone: 'Australia/Sydney', studyProgram: { name: 'P', coverImageUrl: null } } })
    expect(toCalendarEvent(r, 'UTC')).toMatchObject({ localDate: '2026-03-09', startTime: '22:00', endTime: '23:00', timezone: 'America/Chicago', isAllDay: false })
  })
  it('falls back to the request tz for a null-zone event', () => {
    const r = row({ date: new Date('2026-03-09T20:00:00Z'), startTime: '07:00' })
    expect(toCalendarEvent(r, 'Australia/Sydney').localDate).toBe('2026-03-10')
    expect(toCalendarEvent(r, 'UTC').localDate).toBe('2026-03-09')
  })
  it('skips an invalid stored zone', () => {
    const r = row({ date: new Date('2026-03-09T20:00:00Z'), timezone: 'Not/AZone' })
    expect(toCalendarEvent(r, 'Australia/Sydney').localDate).toBe('2026-03-10')
  })
  it('nulls both times on an all-day event', () => {
    expect(toCalendarEvent(row({ date: new Date('2026-03-10T12:00:00Z'), isAllDay: true, startTime: '09:00', endTime: '10:00' }), 'UTC'))
      .toMatchObject({ isAllDay: true, startTime: null, endTime: null })
    expect(toCalendarEvent(row({ date: new Date('2026-03-10T12:00:00Z'), endTime: '10:00' }), 'UTC'))
      .toMatchObject({ isAllDay: true, startTime: null, endTime: null })
  })
  it('marks a recurring row and passes group, location and url through', () => {
    const e = toCalendarEvent(row({ date: new Date('2026-03-10T12:00:00Z'), recurrenceGroupId: 's1', locationName: 'Hall', externalUrl: 'https://x.test', group: { name: 'Men' } }), 'UTC')
    expect(e).toMatchObject({ isRecurring: true, locationName: 'Hall', externalUrl: 'https://x.test', groupName: 'Men' })
    expect(toCalendarEvent(row({ date: new Date('2026-03-10T12:00:00Z') }), 'UTC').isRecurring).toBe(false)
  })
  it('fills a missing end with start + 60, capped at 23:59 (D16)', () => {
    const at = (startTime: string) => toCalendarEvent(row({ date: new Date('2026-03-10T12:00:00Z'), startTime }), 'UTC').endTime
    expect(at('08:00')).toBe('09:00')
    expect(at('22:59')).toBe('23:59')
    expect(at('23:30')).toBe('23:59')
    expect(at('23:59')).toBe('23:59')
  })
  it('keeps a stored overnight end', () => {
    expect(toCalendarEvent(row({ date: new Date('2026-03-10T12:00:00Z'), startTime: '22:00', endTime: '01:00' }), 'UTC').endTime).toBe('01:00')
  })
  it('records where a lesson one hour off local midnight across the DST fall-back lands (F5)', () => {
    // 2026-11-02 local midnight in Chicago is 06:00Z; a setDate walk from CDT leaves 05:00Z (23:00 the day before).
    const r = row({ type: 'LESSON', date: new Date('2026-11-02T05:00:00Z'), startTime: '08:00', enrollment: { timezone: 'America/Chicago', studyProgram: { name: 'P', coverImageUrl: null } } })
    expect(toCalendarEvent(r, 'UTC').localDate).toBe('2026-11-01')
  })
  it('maps the enrollment program and the day number', () => {
    const r = row({ type: 'LESSON', dayNumber: 14, enrollmentId: 'en1', enrollment: { timezone: 'America/Chicago', studyProgram: { name: 'Walking Through John', coverImageUrl: 'https://img.test/john.jpg' } } })
    expect(toCalendarEvent(r, 'UTC')).toMatchObject({ programName: 'Walking Through John', programCoverImageUrl: 'https://img.test/john.jpg', dayNumber: 14 })
  })
  it('nulls the program fields without an enrollment but keeps dayNumber', () => {
    expect(toCalendarEvent(row({ type: 'LESSON', dayNumber: 3 }), 'UTC')).toMatchObject({ programName: null, programCoverImageUrl: null, dayNumber: 3 })
    expect(toCalendarEvent(row({}), 'UTC')).toMatchObject({ programName: null, programCoverImageUrl: null, dayNumber: null })
  })
  it('parseRange accepts the inclusive 1,500-day boundary and refuses each bad input', () => {
    expect(parseRange('2024-01-01', '2028-02-08')).toEqual({ start: '2024-01-01', end: '2028-02-08' }) // 1,500 days
    expect(parseRange('2024-01-01', '2028-02-09')).toBeNull()                                         // 1,501
    expect(parseRange('2026-03-10', '2026-03-10')).toEqual({ start: '2026-03-10', end: '2026-03-10' })
    expect(parseRange(undefined, '2026-03-10')).toBeNull()
    expect(parseRange('2026-03-10', undefined)).toBeNull()
    expect(parseRange('2026-3-10', '2026-03-12')).toBeNull()
    expect(parseRange('2026-02-30', '2026-03-12')).toBeNull()
    expect(parseRange('2026-03-12', '2026-03-10')).toBeNull()
  })
  it('orders by day, all-day first, start, title, id (D10)', () => {
    const e = (id: string, localDate: string, startTime: string | null, title: string) =>
      ({ id, localDate, startTime, isAllDay: startTime == null, title } as CalendarEvent)
    const list = [e('5', '2026-03-11', null, 'A'), e('4', '2026-03-10', '09:00', 'B'), e('3', '2026-03-10', '09:00', 'A'),
      e('2b', '2026-03-10', '08:00', 'A'), e('2a', '2026-03-10', '08:00', 'A'), e('1', '2026-03-10', null, 'Z')]
    expect(list.sort(compareCalendarEvents).map((x) => x.id)).toEqual(['1', '2a', '2b', '3', '4', '5'])
  })
})
