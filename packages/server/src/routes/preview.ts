import { Router } from 'express'
import { sendContentError } from '../services/content-errors.js'
import { authorizePreviewToken } from '../services/lesson-preview.service.js'
import { buildPreviewPayload } from '../services/preview-payload.service.js'

const router = Router()

/**
 * @openapi
 * /api/preview/{token}:
 *   get:
 *     summary: The read-only preview payload for a lesson version (the token is the only credential)
 *     tags: [Preview]
 *     parameters:
 *       - in: path
 *         name: token
 *         required: true
 *         schema: { type: string }
 *     responses:
 *       200:
 *         description: "{ preview: true, lesson, activities, media, progress, responses, next, streak }"
 *       401:
 *         description: PREVIEW_INVALID
 *       404:
 *         description: PREVIEW_GONE
 *       410:
 *         description: PREVIEW_EXPIRED
 */
// GET /api/preview/:token (C3, D15, D17).
router.get('/:token', async (req, res) => {
  try {
    const claims = await authorizePreviewToken(req.params.token)
    res.set('Cache-Control', 'no-store')
    res.json(await buildPreviewPayload(claims, req.params.token))
  } catch (err) {
    sendContentError(res, err)
  }
})

export default router
