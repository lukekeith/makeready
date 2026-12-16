import { Router } from 'express'
import { sendContentError } from '../services/content-errors.js'
import { getDesignCatalogue } from '../services/design-catalogue.service.js'

const router = Router()

/**
 * @openapi
 * /api/design-catalogue:
 *   get:
 *     summary: The design catalogue (text themes, Bible themes, cover designs) with ETag
 *     tags: [Design catalogue]
 *     responses:
 *       200:
 *         description: "{ version, textThemes, bibleThemes, coverDesigns }; version is the ETag's sha256"
 *       304:
 *         description: If-None-Match matched
 *       503:
 *         description: The catalogue file failed validation (CATALOGUE_INVALID)
 */
// GET /api/design-catalogue: public (C5, D19).
router.get('/', (req, res) => {
  try {
    const { etag, body } = getDesignCatalogue()
    res.set('ETag', `"${etag}"`)
    if (req.fresh) return res.status(304).end()
    res.json(body)
  } catch (err) {
    sendContentError(res, err)
  }
})

export default router
