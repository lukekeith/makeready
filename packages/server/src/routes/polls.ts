import { Router } from 'express'
import { z } from 'zod'
import { requireLeaderOrMember, requireMemberAuth } from '../middleware/auth.js'
import { parseContentBody, sendContentError } from '../services/content-errors.js'
import { getPollSummary, submitPollResponse } from '../services/poll.service.js'

const router = Router()

const submitBody = z.object({ scheduledLessonId: z.string().min(1), optionIds: z.array(z.string()).min(1) }).strict()
const summaryQuery = z.object({ enrollmentId: z.string().min(1) })

// PUT /api/polls/:activityKey/response: the member's answer, replacing any earlier one (D11, D15).
router.put('/:activityKey/response', requireMemberAuth, async (req, res) => {
  try {
    const body = parseContentBody(submitBody, req.body)
    res.json(await submitPollResponse(req.member!.id, req.params.activityKey, body))
  } catch (err) {
    sendContentError(res, err)
  }
})

// GET /api/polls/:activityKey/summary?enrollmentId=: full for a leader, counts for a member (D4, D17).
router.get('/:activityKey/summary', requireLeaderOrMember, async (req, res) => {
  try {
    const { enrollmentId } = parseContentBody(summaryQuery, req.query)
    const actor = req.member ? { memberId: req.member.id } : { userId: (req.user as { id: string }).id }
    res.json(await getPollSummary(actor, req.params.activityKey, enrollmentId))
  } catch (err) {
    sendContentError(res, err)
  }
})

export default router
