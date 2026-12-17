import { Router } from 'express'
import { sendContentError } from '../services/content-errors.js'
import { authorizePreviewToken } from '../services/lesson-preview.service.js'
import { previewCaptions } from '../services/preview-captions.service.js'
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
    res.json(await buildPreviewPayload({
      lessonVersionId: claims.lessonVersionId,
      scheduledLessonId: claims.scheduledLessonId,
      captionsBase: `/api/preview/${req.params.token}`,
    }))
  } catch (err) {
    sendContentError(res, err)
  }
})

/**
 * @openapi
 * /api/preview/{token}/captions/{videoId}:
 *   get:
 *     summary: WebVTT captions for a video in the token's lesson version (the token is the only credential)
 *     tags: [Preview]
 *     parameters:
 *       - in: path
 *         name: token
 *         required: true
 *         schema: { type: string }
 *       - in: path
 *         name: videoId
 *         required: true
 *         schema: { type: string }
 *     responses:
 *       200:
 *         description: text/vtt
 *       401:
 *         description: PREVIEW_INVALID
 *       404:
 *         description: NO_TRANSCRIPT or PREVIEW_GONE
 *       410:
 *         description: PREVIEW_EXPIRED
 */
// GET /api/preview/:token/captions/:videoId (C4, D6, D18).
router.get('/:token/captions/:videoId', async (req, res) => {
  try {
    const claims = await authorizePreviewToken(req.params.token)
    const vtt = await previewCaptions(claims.lessonVersionId, req.params.videoId)
    res.set('Cache-Control', 'no-store')
    res.type('text/vtt; charset=utf-8').send(vtt)
  } catch (err) {
    sendContentError(res, err)
  }
})

export default router
