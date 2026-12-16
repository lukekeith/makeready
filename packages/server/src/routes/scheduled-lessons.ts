import { Router } from 'express'
import { requireAuth } from '../middleware/auth.js'
import { ContentError, sendContentError } from '../services/content-errors.js'
import { openScheduledLessonVersion } from '../services/enrollment-lessons.js'
import { issueScheduledLessonPreview } from '../services/lesson-preview.service.js'

const router = Router()

/**
 * @openapi
 * /api/scheduled-lessons/{id}/version:
 *   get:
 *     tags: [Calendar]
 *     summary: The group's own version of a scheduled lesson, copied from the program's on first call (iPhone lesson edit)
 *     parameters:
 *       - { in: path, name: id, required: true, schema: { type: string }, description: ScheduledLesson id }
 *     responses:
 *       200: { description: "{ version, activities, media, locked } (no success key); locked is true once the lesson's text was sent, and then nothing is copied" }
 *       401: { description: Not authenticated }
 *       404: { description: "{ success: false, error, code: NOT_FOUND } for no schedule, a removed schedule, or a caller who cannot manage its group" }
 */
router.get('/:id/version', requireAuth, async (req, res) => {
  try {
    const payload = await openScheduledLessonVersion((req.user as { id: string }).id, req.params.id)
    if (!payload) throw new ContentError(404, 'NOT_FOUND', 'Not found')
    res.json(payload)
  } catch (err) {
    sendContentError(res, err)
  }
})

// POST /api/scheduled-lessons/:scheduledLessonId/preview-token: a read-only preview token for the schedule's current version (member-preview C2).
router.post('/:scheduledLessonId/preview-token', requireAuth, async (req, res) => {
  try {
    const issued = await issueScheduledLessonPreview((req.user as { id: string }).id, req.params.scheduledLessonId, req.get('host') ?? 'localhost')
    res.status(201).json(issued)
  } catch (err) {
    sendContentError(res, err)
  }
})

export default router
