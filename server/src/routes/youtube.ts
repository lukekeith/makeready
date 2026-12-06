import { Router } from 'express'
import rateLimit from 'express-rate-limit'
import { z } from 'zod'
import { requireAuth } from '../middleware/auth.js'
import { parseContentBody, sendContentError } from '../services/content-errors.js'
import { lookupByUrl } from '../services/youtube-video.service.js'

const router = Router()

const lookupBody = z.object({ url: z.string().min(1).max(2000), activityId: z.string().min(1) })

/** 30 lookups a minute per user (D16). `skip` defaults to off under NODE_ENV=test; a test passes its own (F13). */
export function createLookupLimiter({ skip = () => process.env.NODE_ENV === 'test' }: { skip?: () => boolean } = {}) {
  return rateLimit({
    windowMs: 60_000,
    max: 30,
    standardHeaders: true,
    legacyHeaders: false,
    skip,
    keyGenerator: (req) => (req.user as { id: string }).id,
    message: { success: false, error: 'Too many video checks, please slow down', code: 'RATE_LIMITED' },
  })
}

export const lookupLimiter = createLookupLimiter()

// POST /api/youtube/lookup: checks a pasted link against the Data API; never writes the activity.
router.post('/lookup', requireAuth, lookupLimiter, async (req, res) => {
  try {
    const body = parseContentBody(lookupBody, req.body)
    res.json(await lookupByUrl((req.user as { id: string }).id, body.url, body.activityId))
  } catch (err) {
    sendContentError(res, err)
  }
})

export default router
