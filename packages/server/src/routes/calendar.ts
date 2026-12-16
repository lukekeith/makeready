/**
 * Calendar home route (docs/features/calendar-home/SPEC.md §Contract). Thin: the scope, range and
 * ordering rules live in services/calendarService.ts.
 *
 *   GET /api/calendar/events?organizationId=&start=&end=&tz=
 */
import { Router } from 'express'
import { z } from 'zod'
import { requireAuth } from '../middleware/auth.js'
import { listEvents, parseRange } from '../services/calendarService.js'
import { isValidTimezone } from '../utils/timezone.js'

const router = Router()

// Every param declared, or z.object strips it.
const eventsQuery = z.object({
  organizationId: z.string().min(1).max(64),
  start: z.string().max(10).optional(),
  end: z.string().max(10).optional(),
  tz: z.string().min(1).max(64).default('UTC'),
})

/**
 * @openapi
 * /api/calendar/events:
 *   get:
 *     tags: [Calendar]
 *     summary: Managed-group events with their local day, for the UI 2.0 Calendar (iPhone)
 *     parameters:
 *       - { in: query, name: organizationId, required: true, schema: { type: string } }
 *       - { in: query, name: start, required: true, schema: { type: string, example: "2026-03-01" } }
 *       - { in: query, name: end, required: true, schema: { type: string, example: "2026-03-31" } }
 *       - { in: query, name: tz, schema: { type: string, example: America/Chicago } }
 *     responses:
 *       200: { description: "{ success, events: CalendarEvent[] } ordered by day, all-day first, start, title; each event carries scheduledLessonId and lessonVersionId (the schedule's currentVersionId), both null without a schedule; [] for an org the caller cannot manage" }
 *       400: { description: Invalid query or Invalid date range (end before start, span over 1,500 days) }
 *       401: { description: Not authenticated }
 */
router.get('/events', requireAuth, async (req, res) => {
  const userId = (req.user as { id?: string } | undefined)?.id
  if (!userId) return res.status(401).json({ success: false, error: 'Not authenticated' })
  try {
    const parsed = eventsQuery.safeParse(req.query)
    if (!parsed.success || !isValidTimezone(parsed.data.tz)) {
      return res.status(400).json({ success: false, error: 'Invalid query' })
    }
    const { organizationId, tz } = parsed.data
    const range = parseRange(parsed.data.start, parsed.data.end)
    if (!range) return res.status(400).json({ success: false, error: 'Invalid date range' })
    res.json({ success: true, events: await listEvents(userId, organizationId, range.start, range.end, tz) })
  } catch (error) {
    console.error('Error loading calendar events:', error)
    res.status(500).json({ success: false, error: 'Failed to load calendar events' })
  }
})

export default router
