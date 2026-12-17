/**
 * member-preview D2, D15, D16, D26, D31: issuing a preview token for a lesson (C1) or a scheduled lesson (C2), the
 * access rule each token is issued under (re-run on every read by `assertPreviewAccess`), and the viewer URL.
 */
import type { Prisma } from '../generated/prisma/index.js'
import { prisma } from '../lib/prisma.js'
import { ContentError } from './content-errors.js'
import { resolveLessonAccess } from './lesson-version.service.js'
import { canManageOrgContent, enrollmentManageFilter } from './permission.js'
import { PREVIEW_TOKEN_TTL_SECONDS, previewSecret, signPreviewToken, verifyPreviewToken, type PreviewClaims } from './preview-token.js'

type Tx = Prisma.TransactionClient

export interface IssuedPreview {
  token: string
  url: string
  expiresAt: string
  lessonVersionId: string
}

const notFound = () => new ContentError(404, 'NOT_FOUND', 'Not found')
const unavailable = () => new ContentError(503, 'PREVIEW_UNAVAILABLE', 'Preview is not available')

/**
 * The viewer URL for `path` (D31; begins `/`): `MEMBER_APP_URL` whenever it is set, in any environment (staging runs
 * `NODE_ENV=staging`, preview-hosting D4). Without it, production answers 503 `PREVIEW_UNAVAILABLE`; elsewhere the request's Host
 * hostname on `MEMBER_APP_PORT` (default 5180), so the phone and the simulator both reach the Mac's viewer.
 */
export function viewerUrl(path: string, requestHost: string): string {
  const base = process.env.MEMBER_APP_URL?.replace(/\/+$/, '')
  if (base) return `${base}${path}`
  if (process.env.NODE_ENV === 'production') throw unavailable()
  const hostname = new URL(`http://${requestHost}`).hostname
  return `http://${hostname}:${process.env.MEMBER_APP_PORT || '5180'}${path}`
}

function issue(claims: Omit<PreviewClaims, 'exp'>, requestHost: string): IssuedPreview {
  if (!previewSecret()) throw unavailable()
  const exp = Math.floor(Date.now() / 1000) + PREVIEW_TOKEN_TTL_SECONDS
  const token = signPreviewToken({ ...claims, exp })
  return { token, url: viewerUrl(`/preview/${token}`, requestHost), expiresAt: new Date(exp * 1000).toISOString(), lessonVersionId: claims.lessonVersionId }
}

/** The lesson's program draft, else its latest published program version (D2); never creates a row. */
export async function previewVersionOfLesson(tx: Tx, lessonId: string) {
  const draft = await tx.lessonVersion.findFirst({ where: { lessonId, enrollmentId: null, status: 'DRAFT' }, select: { id: true } })
  if (draft) return draft
  return tx.lessonVersion.findFirst({
    where: { lessonId, enrollmentId: null, status: 'PUBLISHED' },
    orderBy: { number: 'desc' },
    select: { id: true },
  })
}

/** The live scheduled lesson (not removed) when the user manages its enrollment or its program's organisation (D26); else null. */
export async function resolveScheduledLessonAccess(tx: Tx, userId: string, scheduledLessonId: string) {
  const schedule = await tx.scheduledLesson.findUnique({
    where: { id: scheduledLessonId },
    select: {
      id: true, removedAt: true, currentVersionId: true,
      enrollment: { select: { id: true, studyProgram: { select: { organizationId: true, creatorId: true } } } },
    },
  })
  if (!schedule || schedule.removedAt) return null
  const manages = await tx.enrollment.findFirst({
    where: { id: schedule.enrollment.id, ...(await enrollmentManageFilter(userId)) },
    select: { id: true },
  })
  const program = schedule.enrollment.studyProgram
  if (manages || (await canManageOrgContent(userId, program.organizationId, program.creatorId))) return schedule
  return null
}

/** C1: a token for the lesson's draft (or latest published) version. */
export async function issueLessonPreview(userId: string, lessonId: string, requestHost: string): Promise<IssuedPreview> {
  if (!previewSecret()) throw unavailable()
  const versionId = await prisma.$transaction(async (tx) => {
    if (!(await resolveLessonAccess(tx, userId, lessonId))) throw notFound()
    const version = await previewVersionOfLesson(tx, lessonId)
    if (!version) throw new ContentError(404, 'NO_VERSION', 'The lesson has no version to preview')
    return version.id
  })
  return issue({ lessonVersionId: versionId, userId, scheduledLessonId: null }, requestHost)
}

/** C2: a token for the scheduled lesson's current version, carrying the scheduled lesson id. */
export async function issueScheduledLessonPreview(userId: string, scheduledLessonId: string, requestHost: string): Promise<IssuedPreview> {
  if (!previewSecret()) throw unavailable()
  const schedule = await resolveScheduledLessonAccess(prisma, userId, scheduledLessonId)
  if (!schedule) throw notFound()
  if (!schedule.currentVersionId) throw new ContentError(404, 'NO_VERSION', 'The lesson has no version to preview')
  return issue({ lessonVersionId: schedule.currentVersionId, userId, scheduledLessonId }, requestHost)
}

/**
 * Re-runs the issuing access rule and that the lesson and version still exist (D15): 404 `PREVIEW_GONE` when the lesson
 * or version was deleted, or the user lost access, since the token was issued.
 */
export async function assertPreviewAccess(claims: PreviewClaims): Promise<void> {
  const gone = () => new ContentError(404, 'PREVIEW_GONE', 'This preview is no longer available')
  const version = await prisma.lessonVersion.findUnique({ where: { id: claims.lessonVersionId }, select: { id: true, lessonId: true } })
  if (!version) throw gone()
  if (claims.scheduledLessonId) {
    if (!(await resolveScheduledLessonAccess(prisma, claims.userId, claims.scheduledLessonId))) throw gone()
    return
  }
  if (!(await resolveLessonAccess(prisma, claims.userId, version.lessonId))) throw gone()
}

/** D15's order for every read under `/api/preview/*`: signature (401), expiry (410), then access (404 `PREVIEW_GONE`). */
export async function authorizePreviewToken(token: string): Promise<PreviewClaims> {
  const verified = verifyPreviewToken(token)
  if (!verified.ok) {
    if (verified.reason === 'expired') throw new ContentError(410, 'PREVIEW_EXPIRED', 'This preview has expired')
    throw new ContentError(401, 'PREVIEW_INVALID', 'Invalid preview token')
  }
  await assertPreviewAccess(verified.claims)
  return verified.claims
}
