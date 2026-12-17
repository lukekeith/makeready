import { Router, type Request, type Response } from 'express'
import { sendContentError } from '../services/content-errors.js'
import {
  authorizeDesktopLesson, authorizeDesktopScheduledLesson, desktopCaptions, desktopLink, desktopPayload, type DesktopPreviewSource,
} from '../services/desktop-preview.service.js'

const router = Router()

type Authorize = (req: Request) => Promise<DesktopPreviewSource>
const lessonSource: Authorize = (req) => authorizeDesktopLesson(req.user as { id: string } | undefined, req.params.lessonId)
const scheduledSource: Authorize = (req) => authorizeDesktopScheduledLesson(req.user as { id: string } | undefined, req.params.scheduledLessonId)

/** Every C12-C14 response, errors included, is `no-store` (D22). */
const noStore = (_req: Request, res: Response, next: () => void) => { res.set('Cache-Control', 'no-store'); next() }

function payloadRoute(authorize: Authorize, captionsBase: (req: Request) => string) {
  return async (req: Request, res: Response) => {
    try {
      res.json(await desktopPayload(await authorize(req), captionsBase(req)))
    } catch (err) {
      sendContentError(res, err)
    }
  }
}

function captionsRoute(authorize: Authorize) {
  return async (req: Request, res: Response) => {
    try {
      const vtt = await desktopCaptions(await authorize(req), req.params.videoId)
      res.type('text/vtt; charset=utf-8').send(vtt)
    } catch (err) {
      sendContentError(res, err)
    }
  }
}

/**
 * @openapi
 * /api/lessons/{lessonId}/preview:
 *   get:
 *     summary: The read-only preview payload for a lesson's draft or latest published version (signed-in leader)
 *     tags: [Preview]
 *     responses:
 *       200: { description: the preview payload }
 *       401: { description: SIGN_IN_REQUIRED }
 *       403: { description: LEADERS_ONLY }
 *       404: { description: NOT_FOUND or NO_VERSION }
 */
router.get('/lessons/:lessonId/preview', noStore, payloadRoute(lessonSource, (req) => `/api/lessons/${req.params.lessonId}/preview`))

/**
 * @openapi
 * /api/scheduled-lessons/{scheduledLessonId}/preview:
 *   get:
 *     summary: The read-only preview payload for a scheduled lesson's current version (signed-in leader)
 *     tags: [Preview]
 *     responses:
 *       200: { description: the preview payload with dayNumber and scheduledDate }
 *       401: { description: SIGN_IN_REQUIRED }
 *       403: { description: LEADERS_ONLY }
 *       404: { description: NOT_FOUND or NO_VERSION }
 */
router.get('/scheduled-lessons/:scheduledLessonId/preview', noStore, payloadRoute(scheduledSource, (req) => `/api/scheduled-lessons/${req.params.scheduledLessonId}/preview`))

/**
 * @openapi
 * /api/lessons/{lessonId}/preview/captions/{videoId}:
 *   get:
 *     summary: WebVTT captions for a video in a lesson's preview version (signed-in leader)
 *     tags: [Preview]
 *     responses:
 *       200: { description: text/vtt }
 *       401: { description: SIGN_IN_REQUIRED }
 *       403: { description: LEADERS_ONLY }
 *       404: { description: NOT_FOUND or NO_TRANSCRIPT }
 */
router.get('/lessons/:lessonId/preview/captions/:videoId', noStore, captionsRoute(lessonSource))

/**
 * @openapi
 * /api/scheduled-lessons/{scheduledLessonId}/preview/captions/{videoId}:
 *   get:
 *     summary: WebVTT captions for a video in a scheduled lesson's preview version (signed-in leader)
 *     tags: [Preview]
 *     responses:
 *       200: { description: text/vtt }
 *       401: { description: SIGN_IN_REQUIRED }
 *       403: { description: LEADERS_ONLY }
 *       404: { description: NOT_FOUND or NO_TRANSCRIPT }
 */
router.get('/scheduled-lessons/:scheduledLessonId/preview/captions/:videoId', noStore, captionsRoute(scheduledSource))

function linkRoute(kind: 'lesson' | 'scheduledLesson', idParam: string) {
  return async (req: Request, res: Response) => {
    try {
      res.json(await desktopLink(req.user as { id: string } | undefined, { kind, id: req.params[idParam] }, req.get('host') ?? ''))
    } catch (err) {
      sendContentError(res, err)
    }
  }
}

/**
 * @openapi
 * /api/lessons/{lessonId}/desktop-link:
 *   get:
 *     summary: The desktop viewer link for a lesson (signed-in user with access)
 *     tags: [Preview]
 *     responses:
 *       200: { description: "{ url }" }
 *       401: { description: SIGN_IN_REQUIRED }
 *       404: { description: NOT_FOUND }
 *       503: { description: PREVIEW_UNAVAILABLE }
 */
router.get('/lessons/:lessonId/desktop-link', noStore, linkRoute('lesson', 'lessonId'))

/**
 * @openapi
 * /api/scheduled-lessons/{scheduledLessonId}/desktop-link:
 *   get:
 *     summary: The desktop viewer link for a scheduled lesson (signed-in user with access)
 *     tags: [Preview]
 *     responses:
 *       200: { description: "{ url }" }
 *       401: { description: SIGN_IN_REQUIRED }
 *       404: { description: NOT_FOUND }
 *       503: { description: PREVIEW_UNAVAILABLE }
 */
router.get('/scheduled-lessons/:scheduledLessonId/desktop-link', noStore, linkRoute('scheduledLesson', 'scheduledLessonId'))

export default router
