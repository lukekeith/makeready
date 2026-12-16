import { Router } from 'express'
import { requireAuth } from '../middleware/auth.js'
import { ContentError, sendContentError } from '../services/content-errors.js'
import { getOrCreateDraft } from '../services/lesson-version.service.js'
import { issueLessonPreview } from '../services/lesson-preview.service.js'

const router = Router()

// GET /api/lessons/:id/draft: the lesson's draft, created from the latest published version if none (D31).
router.get('/:id/draft', requireAuth, async (req, res) => {
  try {
    const payload = await getOrCreateDraft((req.user as { id: string }).id, req.params.id)
    if (!payload) throw new ContentError(404, 'NOT_FOUND', 'Not found')
    res.json(payload)
  } catch (err) {
    sendContentError(res, err)
  }
})

// POST /api/lessons/:lessonId/preview-token: a read-only preview token for the lesson's draft or latest published version (member-preview C1).
router.post('/:lessonId/preview-token', requireAuth, async (req, res) => {
  try {
    const issued = await issueLessonPreview((req.user as { id: string }).id, req.params.lessonId, req.get('host') ?? 'localhost')
    res.status(201).json(issued)
  } catch (err) {
    sendContentError(res, err)
  }
})

export default router
