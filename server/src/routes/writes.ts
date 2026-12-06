import { Router } from 'express'
import { z } from 'zod'
import { requireLeaderOrMember, requireMemberAuth } from '../middleware/auth.js'
import { parseContentBody, sendContentError } from '../services/content-errors.js'
import { getWriteResponses, submitWriteResponse } from '../services/write-response.service.js'

const router = Router()

const submitBody = z.object({ scheduledLessonId: z.string().min(1), body: z.string().trim().min(1).max(20000) }).strict()
const readQuery = z.object({ enrollmentId: z.string().min(1) })

// PUT /api/writes/:activityKey/response: the member's response, replacing any earlier one (D13).
router.put('/:activityKey/response', requireMemberAuth, async (req, res) => {
  try {
    const body = parseContentBody(submitBody, req.body)
    res.json(await submitWriteResponse(req.member!.id, req.params.activityKey, body))
  } catch (err) {
    sendContentError(res, err)
  }
})

// GET /api/writes/:activityKey/responses?enrollmentId=: every response for a leader, the member's own for a member (D14).
router.get('/:activityKey/responses', requireLeaderOrMember, async (req, res) => {
  try {
    const { enrollmentId } = parseContentBody(readQuery, req.query)
    const actor = req.member ? { memberId: req.member.id } : { userId: (req.user as { id: string }).id }
    res.json(await getWriteResponses(actor, req.params.activityKey, enrollmentId))
  } catch (err) {
    sendContentError(res, err)
  }
})

export default router
