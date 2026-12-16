import { Router } from 'express'
import { requireAuth } from '../middleware/auth.js'
import { listLineArt } from '../services/line-art.js'

const router = Router()

/**
 * @openapi
 * /api/line-art:
 *   get:
 *     tags: [Line art]
 *     summary: The line-art library (line-art-editing D18)
 *     description: >
 *       Every drawing in the library file's order. Search and tag filtering run on the caller.
 *       The response carries an ETag; a matching If-None-Match is answered with 304 and no body.
 *       Requires a leader session or an API key — member phone sessions are not served.
 *     security:
 *       - userSession: []
 *     parameters:
 *       - in: header
 *         name: If-None-Match
 *         required: false
 *         schema:
 *           type: string
 *     responses:
 *       200:
 *         description: "{ success, art: [{ key, name, kind: object|edge, w, h, tags, strokes: [{ d, tone?, opacity?, dash?, fill? }] }] }"
 *       304:
 *         description: The caller's copy is current
 *       401:
 *         description: Not authenticated
 *       500:
 *         description: Internal server error
 */
router.get('/', requireAuth, async (_req, res) => {
  try {
    const { art, etag } = await listLineArt()
    res.set('ETag', etag)
    res.json({ success: true, art })
  } catch (error) {
    console.error('Error listing line art:', error)
    res.status(500).json({ success: false, error: 'Internal server error' })
  }
})

export default router
