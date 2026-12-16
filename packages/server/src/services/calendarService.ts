/**
 * Calendar home — managed-group events with their local day (calendar-home SPEC §Contract).
 * Pure helpers: range validation (D4), local day (D6), end-time fill (D16), ordering (D10).
 */
import { prisma } from '../lib/prisma.js'
import { groupManageFilter } from './permission.js'
import { isValidTimezone, localDate } from '../utils/timezone.js'

/** Inclusive span the endpoint accepts (D4). */
export const MAX_CALENDAR_SPAN_DAYS = 1500

export interface CalendarEvent {
  id: string
  groupId: string
  groupName: string
  type: 'LESSON' | 'MEETING' | 'ONLINE' | 'DEADLINE' | 'SOCIAL' | 'OTHER'
  title: string
  localDate: string // YYYY-MM-DD
  startTime: string | null // HH:mm; null iff isAllDay
  endTime: string | null // HH:mm; null iff isAllDay; endTime < startTime = crosses midnight
  isAllDay: boolean
  timezone: string | null
  locationName: string | null
  externalUrl: string | null
  isRecurring: boolean
  enrollmentId: string | null
  programName: string | null // the enrollment's program; null without an enrollment
  programCoverImageUrl: string | null
  dayNumber: number | null // Event.dayNumber as stored
  scheduledLessonId: string | null // Event.scheduledLessonId
  lessonVersionId: string | null // that schedule's currentVersionId; null without a schedule
}

/** The Prisma select shape `listEvents` reads. */
export interface CalendarEventRow {
  id: string
  groupId: string
  type: CalendarEvent['type']
  title: string
  date: Date
  startTime: string | null
  endTime: string | null
  isAllDay: boolean
  timezone: string | null
  locationName: string | null
  externalUrl: string | null
  recurrenceGroupId: string | null
  enrollmentId: string | null
  dayNumber: number | null
  scheduledLessonId: string | null
  scheduledLesson: { currentVersionId: string } | null
  group: { name: string }
  enrollment: { timezone: string | null; studyProgram: { name: string; coverImageUrl: string | null } } | null
}

const DATE_RE = /^\d{4}-\d{2}-\d{2}$/
const isRealDate = (d: string) =>
  DATE_RE.test(d) && !Number.isNaN(Date.parse(`${d}T00:00:00Z`)) && new Date(`${d}T00:00:00Z`).toISOString().slice(0, 10) === d

/** The inclusive range, or null for a 400 "Invalid date range". */
export function parseRange(start: string | undefined, end: string | undefined): { start: string; end: string } | null {
  if (!start || !end || !isRealDate(start) || !isRealDate(end)) return null
  if (end < start) return null
  const span = Math.round((Date.parse(`${end}T00:00:00Z`) - Date.parse(`${start}T00:00:00Z`)) / 86_400_000) + 1
  if (span > MAX_CALENDAR_SPAN_DAYS) return null
  return { start, end }
}

/** start + 60 minutes, capped at 23:59 (D16). */
function defaultEndTime(startTime: string): string {
  const [h, m] = startTime.split(':').map(Number)
  const mins = h * 60 + m + 60
  return mins > 23 * 60 + 59 ? '23:59' : `${String(Math.floor(mins / 60)).padStart(2, '0')}:${String(mins % 60).padStart(2, '0')}`
}

export function toCalendarEvent(row: CalendarEventRow, tz: string): CalendarEvent {
  const zone = [row.timezone, row.enrollment?.timezone, tz, 'UTC'].find(
    (z): z is string => typeof z === 'string' && isValidTimezone(z),
  )!
  const isAllDay = row.isAllDay || row.startTime == null
  const startTime = isAllDay ? null : row.startTime
  const endTime = isAllDay || startTime == null ? null : (row.endTime ?? defaultEndTime(startTime))
  return {
    id: row.id,
    groupId: row.groupId,
    groupName: row.group.name,
    type: row.type,
    title: row.title,
    localDate: localDate(row.date, zone),
    startTime,
    endTime,
    isAllDay,
    timezone: row.timezone,
    locationName: row.locationName,
    externalUrl: row.externalUrl,
    isRecurring: row.recurrenceGroupId != null,
    enrollmentId: row.enrollmentId,
    programName: row.enrollment?.studyProgram.name ?? null,
    programCoverImageUrl: row.enrollment?.studyProgram.coverImageUrl ?? null,
    dayNumber: row.dayNumber,
    scheduledLessonId: row.scheduledLessonId,
    lessonVersionId: row.scheduledLesson?.currentVersionId ?? null,
  }
}

const cmp = (a: string, b: string) => (a < b ? -1 : a > b ? 1 : 0)

/** Day, then all-day first, then start, title, id — code-unit order, never localeCompare (D10). */
export function compareCalendarEvents(a: CalendarEvent, b: CalendarEvent): number {
  return (
    cmp(a.localDate, b.localDate) ||
    Number(b.isAllDay) - Number(a.isAllDay) ||
    cmp(a.startTime ?? '', b.startTime ?? '') ||
    cmp(a.title, b.title) ||
    cmp(a.id, b.id)
  )
}

const DAY_MS = 86_400_000

/**
 * The managed-group events whose local day falls in [start, end] (D11 scope, D12 range, D10 order).
 * The query pads `Event.date` by a day before and two after in UTC; `localDate` then decides.
 */
export async function listEvents(userId: string, orgId: string, start: string, end: string, tz: string): Promise<CalendarEvent[]> {
  const startUtc = Date.parse(`${start}T00:00:00Z`)
  const endUtc = Date.parse(`${end}T00:00:00Z`)
  const rows = await prisma.event.findMany({
    where: {
      isActive: true,
      date: { gte: new Date(startUtc - DAY_MS), lt: new Date(endUtc + 2 * DAY_MS) },
      group: { organizationId: orgId, isActive: true, ...(await groupManageFilter(userId)) },
    },
    select: {
      id: true,
      groupId: true,
      type: true,
      title: true,
      date: true,
      startTime: true,
      endTime: true,
      isAllDay: true,
      timezone: true,
      locationName: true,
      externalUrl: true,
      recurrenceGroupId: true,
      enrollmentId: true,
      dayNumber: true,
      scheduledLessonId: true,
      scheduledLesson: { select: { currentVersionId: true } },
      group: { select: { name: true } },
      enrollment: { select: { timezone: true, studyProgram: { select: { name: true, coverImageUrl: true } } } },
    },
  })
  return rows
    .map((row) => toCalendarEvent(row, tz))
    .filter((e) => e.localDate >= start && e.localDate <= end)
    .sort(compareCalendarEvents)
}
