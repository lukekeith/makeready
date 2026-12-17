/**
 * desktop-preview C12-C14 (D1, D5, D6, D18, D22): who may open a lesson's preview from a desktop browser, on the
 * API's session rather than a token, and the payload / captions they get. The order of checks is fixed: signed in
 * (401), a leader (403), access (404), a version (404 `NO_VERSION`).
 */
import { prisma } from '../lib/prisma.js'
import { ContentError } from './content-errors.js'
import { previewVersionOfLesson, resolveScheduledLessonAccess, viewerUrl } from './lesson-preview.service.js'
import { resolveLessonAccess } from './lesson-version.service.js'
import { canAccessIosApp } from './permission.js'
import { previewCaptions } from './preview-captions.service.js'
import { buildPreviewPayload } from './preview-payload.service.js'

const notFound = () => new ContentError(404, 'NOT_FOUND', 'Not found')
const noVersion = () => new ContentError(404, 'NO_VERSION', 'The lesson has no version to preview')

export interface DesktopPreviewSource {
  lessonVersionId: string
  scheduledLessonId?: string
}

/** The signed-in leader's id, or 401 `SIGN_IN_REQUIRED` / 403 `LEADERS_ONLY` (D5). */
async function requireLeader(user: { id: string } | undefined): Promise<string> {
  if (!user) throw new ContentError(401, 'SIGN_IN_REQUIRED', 'Sign in to preview this lesson')
  if (!(await canAccessIosApp(user.id))) throw new ContentError(403, 'LEADERS_ONLY', 'Desktop preview is for MakeReady leaders')
  return user.id
}

/** A program lesson: its draft, else its latest published version (D1), resolved on every call. */
export async function authorizeDesktopLesson(user: { id: string } | undefined, lessonId: string): Promise<DesktopPreviewSource> {
  const userId = await requireLeader(user)
  if (!(await resolveLessonAccess(prisma, userId, lessonId))) throw notFound()
  const version = await previewVersionOfLesson(prisma, lessonId)
  if (!version) throw noVersion()
  return { lessonVersionId: version.id }
}

/** A scheduled lesson: its current version, carrying the schedule's day and date (D1). */
export async function authorizeDesktopScheduledLesson(user: { id: string } | undefined, scheduledLessonId: string): Promise<DesktopPreviewSource> {
  const userId = await requireLeader(user)
  const schedule = await resolveScheduledLessonAccess(prisma, userId, scheduledLessonId)
  if (!schedule) throw notFound()
  if (!schedule.currentVersionId) throw noVersion()
  return { lessonVersionId: schedule.currentVersionId, scheduledLessonId }
}

/** The preview payload; `PREVIEW_GONE` (a version deleted mid-request) is 404 `NOT_FOUND` on the session routes (D22). */
export async function desktopPayload(source: DesktopPreviewSource, captionsBase: string) {
  try {
    return await buildPreviewPayload({ ...source, captionsBase })
  } catch (err) {
    if (err instanceof ContentError && err.code === 'PREVIEW_GONE') throw notFound()
    throw err
  }
}

/** The WebVTT for a video of the authorized version. */
export function desktopCaptions(source: DesktopPreviewSource, videoId: string): Promise<string> {
  return previewCaptions(source.lessonVersionId, videoId)
}

/**
 * C15: the desktop link for a lesson or scheduled lesson (D1, D10, D13). Signed in (401), then access (404); no leader or
 * version check. The origin follows `viewerUrl`'s rules (503 `PREVIEW_UNAVAILABLE` in production without `MEMBER_APP_URL`).
 */
export async function desktopLink(
  user: { id: string } | undefined,
  target: { kind: 'lesson' | 'scheduledLesson'; id: string },
  requestHost: string,
): Promise<{ url: string }> {
  if (!user) throw new ContentError(401, 'SIGN_IN_REQUIRED', 'Sign in to copy this link')
  const access = target.kind === 'lesson'
    ? await resolveLessonAccess(prisma, user.id, target.id)
    : await resolveScheduledLessonAccess(prisma, user.id, target.id)
  if (!access) throw notFound()
  const path = target.kind === 'lesson' ? `/preview/lessons/${target.id}` : `/preview/scheduled-lessons/${target.id}`
  return { url: viewerUrl(path, requestHost) }
}
