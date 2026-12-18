/**
 * text-activity D31/D32/D35/D36: who may read a lesson's versions, the draft that is created on first read,
 * the §Contract shapes of a version and its activities, and the four draft writes (create, replace, delete,
 * reorder), each run under `withDraftLock`.
 */
import { randomUUID } from 'node:crypto'
import type { ContentActivity, LessonVersion, Prisma } from '../generated/prisma/index.js'
import { Prisma as PrismaNs } from '../generated/prisma/index.js'
import { prisma } from '../lib/prisma.js'
import { documentMediaRefs, estimateDocumentSeconds, hashLessonContent, parseActivityDocument } from './activity-document.js'
import { ContentError } from './content-errors.js'
import { assertDocumentMediaAllowed, buildMediaMap, syncActivityMediaUsage, type MediaMap } from './content-media.service.js'
import { canManageOrgContent, enrollmentManageFilter } from './permission.js'
import { versionScope } from './poll-responses.js'
import { activityResponseCounts } from './write-responses.js'
import { summariesFor, youtubeIdOf, youtubeIdsOf, type YouTubeSummary } from './youtube-video.service.js'

type Tx = Prisma.TransactionClient

export interface LessonVersionPayload {
  version: ReturnType<typeof serializeLessonVersion>
  activities: ReturnType<typeof serializeContentActivity>[]
  media: MediaMap
  /** The owning lesson's `theme` (lesson-theme-picker D40), so an editor opened on a pinned version knows it. */
  lessonTheme: string | null
}

type LessonWithProgram = Prisma.LessonGetPayload<{
  include: { program: { select: { organizationId: true; creatorId: true } } }
}>
export type VersionAccess = LessonVersion & { lesson: LessonWithProgram }
export type LessonAccess = LessonWithProgram

const lessonInclude = { program: { select: { organizationId: true, creatorId: true } } } as const

async function canManageLesson(userId: string, lesson: LessonWithProgram): Promise<boolean> {
  const program = lesson.program
  if (!program || lesson.deletedAt) return false
  return canManageOrgContent(userId, program.organizationId, program.creatorId)
}

/** The live lesson with its program when `userId` may manage its content; otherwise null (D35, D36). */
export async function resolveLessonAccess(tx: Tx, userId: string, lessonId: string): Promise<LessonAccess | null> {
  const lesson = await tx.lesson.findUnique({ where: { id: lessonId }, include: lessonInclude })
  if (!lesson || !(await canManageLesson(userId, lesson))) return null
  return lesson
}

const managesEnrollment = async (tx: Tx, userId: string, enrollmentId: string | null) =>
  !!enrollmentId &&
  !!(await tx.enrollment.findFirst({ where: { id: enrollmentId, ...(await enrollmentManageFilter(userId)) }, select: { id: true } }))

/**
 * The version with its lesson and program when `userId` may read it, otherwise null: they manage its program, or
 * its enrollment (D35), or it is the current version of a schedule in an enrollment they manage (D14). Read only.
 */
export async function resolveVersionAccess(tx: Tx, userId: string, versionId: string): Promise<VersionAccess | null> {
  const version = await tx.lessonVersion.findUnique({ where: { id: versionId }, include: { lesson: { include: lessonInclude } } })
  if (!version || version.lesson.deletedAt) return null
  if (await canManageLesson(userId, version.lesson)) return version
  if (await managesEnrollment(tx, userId, version.enrollmentId)) return version
  const scheduled = await tx.scheduledLesson.findFirst({
    where: { currentVersionId: versionId, enrollment: await enrollmentManageFilter(userId) },
    select: { id: true },
  })
  return scheduled ? version : null
}

/**
 * The version when `userId` may write it, otherwise a `ContentError` (D13, D14): 404 for a caller who manages neither
 * the program nor the version's enrollment; a program draft by its program manager; a group's version by its group
 * manager unless a sent schedule points at it (409 `LOCKED`); anything else is 409 `NOT_DRAFT`.
 */
async function resolveWriteAccess(tx: Tx, userId: string, versionId: string): Promise<VersionAccess> {
  const version = await tx.lessonVersion.findUnique({ where: { id: versionId }, include: { lesson: { include: lessonInclude } } })
  if (!version || version.lesson.deletedAt) throw new ContentError(404, 'NOT_FOUND', 'Not found')
  const programManager = await canManageLesson(userId, version.lesson)
  const groupManager = await managesEnrollment(tx, userId, version.enrollmentId)
  if (!programManager && !groupManager) throw new ContentError(404, 'NOT_FOUND', 'Not found')
  if (programManager && version.status === 'DRAFT') return version
  if (groupManager) {
    const sent = await tx.scheduledLesson.findFirst({ where: { currentVersionId: versionId, smsSentAt: { not: null } }, select: { id: true } })
    if (sent) throw new ContentError(409, 'LOCKED', "This lesson was already sent, so it can't be changed.")
    return version
  }
  throw new ContentError(409, 'NOT_DRAFT', 'This lesson version is published')
}

export function serializeLessonVersion(v: LessonVersion) {
  return {
    id: v.id,
    lessonId: v.lessonId,
    enrollmentId: v.enrollmentId,
    number: v.number,
    status: v.status,
    title: v.title,
    estimatedSeconds: v.estimatedSeconds,
    publishedAt: v.publishedAt,
  }
}

/** `responseCount` rides on `poll` and `write` activities only (D14, D12); `youtube` on `youtube` activities only (D12). */
export function serializeContentActivity(a: ContentActivity, responseCount = 0, youtube?: YouTubeSummary | null) {
  return {
    id: a.id,
    lessonVersionId: a.lessonVersionId,
    activityKey: a.activityKey,
    position: a.position,
    kind: a.kind,
    title: a.title,
    document: a.document,
    estimatedSeconds: a.estimatedSeconds,
    ...(a.kind === 'poll' || a.kind === 'write' ? { responseCount } : {}),
    ...(a.kind === 'youtube' ? { youtube: youtube ?? null } : {}),
  }
}

/** D17: the version a count is scoped to: an enrollment-owned version counts only its own group's answers. */
const countScope = (version: { id: string; enrollmentId: string | null }) => (version.enrollmentId ? version.id : undefined)

export async function payloadFor(tx: Tx, version: LessonVersion, lesson?: { theme: string | null }): Promise<LessonVersionPayload> {
  const owner = lesson ?? (await tx.lesson.findUnique({ where: { id: version.lessonId }, select: { theme: true } }))
  const rows = await tx.contentActivity.findMany({ where: { lessonVersionId: version.id }, orderBy: { position: 'asc' } })
  const counts = await activityResponseCounts(tx, rows, countScope(version))
  const summaries = await summariesFor(tx, youtubeIdsOf(rows), { fill: true })
  return {
    version: serializeLessonVersion(version),
    activities: rows.map((r) => serializeContentActivity(r, counts.get(r.activityKey), summaries.get(youtubeIdOf(r)))),
    media: await buildMediaMap(tx, rows.map((r) => r.document)),
    lessonTheme: owner?.theme ?? null,
  }
}

/** Inserts the lesson's program draft from the latest published version (keys kept); never touches media usage (D34). */
async function createDraft(lessonId: string): Promise<LessonVersion> {
  return prisma.$transaction(async (tx) => {
    const latest = await tx.lessonVersion.aggregate({ where: { lessonId, enrollmentId: null }, _max: { number: true } })
    const published = await tx.lessonVersion.findFirst({
      where: { lessonId, enrollmentId: null, status: 'PUBLISHED' },
      orderBy: { number: 'desc' },
      include: { activities: { orderBy: { position: 'asc' } } },
    })
    return tx.lessonVersion.create({
      data: {
        lessonId,
        number: (latest._max.number ?? 0) + 1,
        status: 'DRAFT',
        title: published?.title ?? null,
        estimatedSeconds: published?.estimatedSeconds ?? null,
        basedOnVersionId: published?.id ?? null,
        activities: {
          create: (published?.activities ?? []).map((a) => ({
            activityKey: a.activityKey,
            position: a.position,
            kind: a.kind,
            title: a.title,
            document: a.document as Prisma.InputJsonValue,
            estimatedSeconds: a.estimatedSeconds,
          })),
        },
      },
    })
  })
}

const findDraft = (lessonId: string) =>
  prisma.lessonVersion.findFirst({ where: { lessonId, enrollmentId: null, status: 'DRAFT' } })

/** The lesson's draft, created from the latest published version on first read (D31); null without access. */
export async function getOrCreateDraft(userId: string, lessonId: string): Promise<LessonVersionPayload | null> {
  const lesson = await resolveLessonAccess(prisma, userId, lessonId)
  if (!lesson) return null
  let draft = await findDraft(lessonId)
  if (!draft) {
    try {
      draft = await createDraft(lessonId)
    } catch (err) {
      // Another request won the one-draft index; read the draft it made.
      if (!(err instanceof PrismaNs.PrismaClientKnownRequestError) || err.code !== 'P2002') throw err
      draft = await findDraft(lessonId)
      if (!draft) throw err
    }
  }
  return payloadFor(prisma, draft, lesson)
}

/** A version read-only, with its activities and media; null without access. */
export async function getLessonVersion(userId: string, versionId: string): Promise<LessonVersionPayload | null> {
  const access = await resolveVersionAccess(prisma, userId, versionId)
  return access ? payloadFor(prisma, access, access.lesson) : null
}

// ---- Draft writes (D32) ----

const POSITION_OFFSET = 10000

/**
 * Runs `fn(tx, version)` in one transaction holding `FOR UPDATE` on the version row: access per D35 (404),
 * then who may write it (`resolveWriteAccess`: 409 `NOT_DRAFT` or `LOCKED`). A P2002 inside becomes 409 `CONFLICT`, never a 500.
 */
export async function withDraftLock<T>(
  versionId: string,
  userId: string,
  fn: (tx: Tx, version: VersionAccess) => Promise<T>,
): Promise<T> {
  try {
    return await prisma.$transaction(async (tx) => {
      await resolveWriteAccess(tx, userId, versionId)
      // `::text` keeps this valid whether ids are uuid (db push) or text (atlas) columns.
      await tx.$queryRaw`SELECT id FROM lesson_versions WHERE id::text = ${versionId} FOR UPDATE`
      // Re-read under the lock: a publish that held it first has already frozen the row.
      const version = await resolveWriteAccess(tx, userId, versionId)
      return await fn(tx, version)
    })
  } catch (err) {
    if (err instanceof PrismaNs.PrismaClientKnownRequestError && err.code === 'P2002') {
      throw new ContentError(409, 'CONFLICT', 'The lesson changed; reload and try again')
    }
    throw err
  }
}

/** D12: what a build that cannot draw a cover shows in its place; `title` is the version title, "Cover" when null or blank. */
export function coverFallback(title: string | null | undefined) {
  return { title: title?.trim() ? title : 'Cover', body: 'Update the app to see this.' }
}

/**
 * Validates a document for `kind` and the media it names; returns it with its reading/playing seconds.
 * On an enrollment-owned version the media and videos its stored activities already name pass (the group's
 * leader may hold no role in the program's org); only newly added ids get the org check.
 */
async function checkedDocument(tx: Tx, userId: string, version: VersionAccess, kind: string, input: unknown) {
  const parsed = parseActivityDocument(input, kind)
  if (!parsed.ok) throw new ContentError(parsed.code === 'TOO_LARGE' ? 413 : 400, parsed.code, parsed.error)
  const refs = documentMediaRefs(parsed.document)
  let toCheck = refs
  if (version.enrollmentId) {
    const stored = await tx.contentActivity.findMany({ where: { lessonVersionId: version.id }, select: { document: true } })
    const named = stored.map((a) => documentMediaRefs(a.document))
    const known = (list: string[][], id: string) => list.some((ids) => ids.includes(id))
    toCheck = {
      mediaIds: refs.mediaIds.filter((id) => !known(named.map((n) => n.mediaIds), id)),
      videoIds: refs.videoIds.filter((id) => !known(named.map((n) => n.videoIds), id)),
    }
  }
  await assertDocumentMediaAllowed(tx, userId, toCheck)
  let estimatedSeconds = estimateDocumentSeconds(parsed.document)
  if (kind === 'video' && refs.videoIds.length) {
    const media = await tx.media.findFirst({ where: { videoId: refs.videoIds[0], duration: { not: null } }, select: { duration: true } })
    estimatedSeconds = media?.duration ?? null
  }
  // D12: a cover's fallback is server-owned; whatever the client sent is overwritten.
  const stored = kind === 'cover' ? { ...parsed.document, fallback: coverFallback(version.title) } : parsed.document
  return { document: stored as Prisma.InputJsonValue, estimatedSeconds }
}

/** What a draft write reads inside its transaction; `finishActivity` serializes it once the lock is released. */
async function activityResult(tx: Tx, row: ContentActivity, version: VersionAccess) {
  const counts = await activityResponseCounts(tx, [row], countScope(version))
  return { row, responseCount: counts.get(row.activityKey), media: await buildMediaMap(tx, [row.document]) }
}

/** Serializes a write's activity with its `youtube` summary, filled after the draft lock (D13, F9). */
async function finishActivity({ row, responseCount, media }: Awaited<ReturnType<typeof activityResult>>) {
  const summaries = await summariesFor(prisma, youtubeIdsOf([row]), { fill: true })
  return { activity: serializeContentActivity(row, responseCount, summaries.get(youtubeIdOf(row))), media }
}

/**
 * D18: after a write to an enrollment-owned version, its seconds and content hash follow its activities, in the same
 * transaction; a program draft is left for publish to settle.
 */
async function refreshOwnedVersion(tx: Tx, version: VersionAccess) {
  if (!version.enrollmentId) return
  const activities = await tx.contentActivity.findMany({ where: { lessonVersionId: version.id } })
  await tx.lessonVersion.update({
    where: { id: version.id },
    data: {
      estimatedSeconds: activities.reduce((sum, a) => sum + (a.estimatedSeconds ?? 0), 0),
      contentHash: hashLessonContent({ title: version.title ?? '', activities }),
    },
  })
}

/** Gives the version's activities positions 0..n-1 in `orderedIds`, offsetting first so the unique key never collides. */
async function assignPositions(tx: Tx, versionId: string, orderedIds: string[]) {
  await tx.contentActivity.updateMany({ where: { lessonVersionId: versionId }, data: { position: { increment: POSITION_OFFSET } } })
  for (const [index, id] of orderedIds.entries()) {
    await tx.contentActivity.update({ where: { id }, data: { position: index } })
  }
}

/** Appends a new activity (new `activityKey`) to a draft version; a cover (D3) is refused when one exists and is inserted first. */
export async function createActivity(
  userId: string,
  versionId: string,
  input: { kind: string; title: string; document?: unknown },
) {
  const written = await withDraftLock(versionId, userId, async (tx, version) => {
    const { document, estimatedSeconds } = await checkedDocument(tx, userId, version, input.kind, input.document)
    const isCover = input.kind === 'cover'
    if (isCover && (await tx.contentActivity.count({ where: { lessonVersionId: versionId, kind: 'cover' } })) > 0) {
      throw new ContentError(409, 'COVER_EXISTS', 'This lesson already has a cover sheet')
    }
    const last = await tx.contentActivity.aggregate({ where: { lessonVersionId: versionId }, _max: { position: true } })
    const row = await tx.contentActivity.create({
      data: {
        lessonVersionId: versionId,
        activityKey: randomUUID(),
        // A cover is parked past the end, then `assignPositions` below puts it first.
        position: isCover ? POSITION_OFFSET * 2 : (last._max.position ?? -1) + 1,
        kind: input.kind,
        title: input.title,
        document,
        estimatedSeconds,
      },
    })
    if (isCover) {
      const rest = await tx.contentActivity.findMany({
        where: { lessonVersionId: versionId, id: { not: row.id } }, orderBy: { position: 'asc' }, select: { id: true },
      })
      await assignPositions(tx, versionId, [row.id, ...rest.map((r) => r.id)])
    }
    await syncActivityMediaUsage(tx, row.activityKey)
    await refreshOwnedVersion(tx, version)
    return activityResult(tx, (await tx.contentActivity.findUnique({ where: { id: row.id } }))!, version)
  })
  return finishActivity(written)
}

async function versionIdOfActivity(activityId: string): Promise<string> {
  const row = await prisma.contentActivity.findUnique({ where: { id: activityId }, select: { lessonVersionId: true } })
  if (!row) throw new ContentError(404, 'NOT_FOUND', 'Not found')
  return row.lessonVersionId
}

async function lockedActivity(tx: Tx, versionId: string, activityId: string) {
  const row = await tx.contentActivity.findFirst({ where: { id: activityId, lessonVersionId: versionId } })
  if (!row) throw new ContentError(404, 'NOT_FOUND', 'Not found')
  return row
}

/** Replaces an activity's whole document (and its title when sent); the stored `kind` and key stay. */
export async function replaceActivity(userId: string, activityId: string, input: { title?: string; document?: unknown }) {
  const versionId = await versionIdOfActivity(activityId)
  const written = await withDraftLock(versionId, userId, async (tx, version) => {
    const current = await lockedActivity(tx, versionId, activityId)
    const scope = versionScope(countScope(version))
    if (current.kind === 'poll' && (await tx.pollResponse.count({ where: { activityKey: current.activityKey, ...scope } })) > 0) {
      throw new ContentError(409, 'POLL_LOCKED', "Members have answered this poll, so it can't be changed.")
    }
    if (current.kind === 'write' && (await tx.writeResponse.count({ where: { activityKey: current.activityKey, ...scope } })) > 0) {
      throw new ContentError(409, 'WRITE_LOCKED', "Members have responded to this write activity, so it can't be changed.")
    }
    const { document, estimatedSeconds } = await checkedDocument(tx, userId, version, current.kind, input.document)
    const row = await tx.contentActivity.update({
      where: { id: activityId },
      data: { document, estimatedSeconds, ...(input.title !== undefined ? { title: input.title } : {}) },
    })
    await syncActivityMediaUsage(tx, row.activityKey)
    await refreshOwnedVersion(tx, version)
    return activityResult(tx, row, version)
  })
  return finishActivity(written)
}

/** Deletes an activity, closes the positions up and drops usage held only by its key. */
export async function deleteActivity(userId: string, activityId: string): Promise<void> {
  const versionId = await versionIdOfActivity(activityId)
  await withDraftLock(versionId, userId, async (tx, version) => {
    const current = await lockedActivity(tx, versionId, activityId)
    const scope = versionScope(countScope(version))
    if (current.kind === 'poll') await tx.pollResponse.deleteMany({ where: { activityKey: current.activityKey, ...scope } })
    if (current.kind === 'write') await tx.writeResponse.deleteMany({ where: { activityKey: current.activityKey, ...scope } })
    await tx.contentActivity.delete({ where: { id: activityId } })
    await syncActivityMediaUsage(tx, current.activityKey)
    const rest = await tx.contentActivity.findMany({ where: { lessonVersionId: versionId }, orderBy: { position: 'asc' }, select: { id: true } })
    await assignPositions(tx, versionId, rest.map((r) => r.id))
    await refreshOwnedVersion(tx, version)
  })
}

/** Reorders a draft's activities; `activityIds` must be exactly the version's set. Resolves to the serialized activities. */
export async function reorderActivities(userId: string, versionId: string, activityIds: string[]) {
  const { rows, counts } = await withDraftLock(versionId, userId, async (tx, version) => {
    const existing = await tx.contentActivity.findMany({ where: { lessonVersionId: versionId }, select: { id: true, kind: true } })
    const wanted = new Set(activityIds)
    const exact = wanted.size === activityIds.length && activityIds.length === existing.length && existing.every((r) => wanted.has(r.id))
    if (!exact) throw new ContentError(400, 'VALIDATION', 'activityIds must be exactly the version\'s activities')
    const cover = existing.find((r) => r.kind === 'cover')
    if (cover && activityIds[0] !== cover.id) throw new ContentError(400, 'COVER_NOT_FIRST', 'The cover sheet must stay first')
    await assignPositions(tx, versionId, activityIds)
    await refreshOwnedVersion(tx, version)
    const rows = await tx.contentActivity.findMany({ where: { lessonVersionId: versionId }, orderBy: { position: 'asc' } })
    return { rows, counts: await activityResponseCounts(tx, rows, countScope(version)) }
  })
  const summaries = await summariesFor(prisma, youtubeIdsOf(rows), { fill: true })
  return rows.map((r) => serializeContentActivity(r, counts.get(r.activityKey), summaries.get(youtubeIdOf(r))))
}
