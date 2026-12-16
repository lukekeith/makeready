/**
 * lesson-covers-everywhere: the backfill that gives every lesson a cover and every "Day N" lesson a real title.
 * This half plans a program from the database (`planProgram`) and asks Claude, once per program, for its titles and
 * cover designs (`askClaude`). Neither writes; `applyProgram` does, under locks, one transaction per program. (D2–D6, D9–D11, D13, D14, D16)
 */
import type { Prisma, PrismaClient } from '../generated/prisma/index.js'
import { randomUUID } from 'node:crypto'
import { z } from 'zod'
import { prisma } from '../lib/prisma.js'
import { documentText, hashLessonContent } from './activity-document.js'
import { claudeClient, CLAUDE_MODELS } from './claude.js'
import { syncActivityMediaUsage } from './content-media.service.js'
import { sumEstimatedSeconds } from './lesson-estimate.service.js'
import { COVER_ACTIVITY_TITLE, getCoverDesigns, coverDesign, coverDocumentForDesign, designNeedsPhoto } from './lesson-cover-document.js'
import { coverFallback } from './lesson-version.service.js'
import { MAKEREADY_ORG_ID } from './makeready-library.js'

type Db = PrismaClient | Prisma.TransactionClient

const TEXT_LIMIT = 800

export interface LessonPlan {
  lessonId: string
  position: number
  currentTitle: string | null
  text: string
  videoTitles: string[]
  versionIdsNeedingCover: string[]
  versionIdsNeedingTitle: string[]
}

export interface ProgramPlan {
  programId: string
  lessons: LessonPlan[]
  pictures: { mediaId: string; key: string; title: string; tags: string[] }[]
}

export interface LessonChoice {
  lessonId: string
  title: string | null
  designId: string | null
  mediaId: string | null
}

export type AskClaudeResult = { degraded: false; choices: LessonChoice[] } | { degraded: true; choices: LessonChoice[] }

/** D4: a title is replaceable when it is blank or "Day N". */
export function needsTitle(title: string | null): boolean {
  const t = (title ?? '').trim()
  return t === '' || /^Day \d+$/i.test(t)
}

/** D2, D5, D6: everything the job needs to decide for one program, read without writing. */
export async function planProgram(db: Db, programId: string): Promise<ProgramPlan> {
  const lessons = await db.lesson.findMany({
    where: { programId },
    orderBy: { position: 'asc' },
    include: { versions: { orderBy: { number: 'desc' }, include: { activities: { orderBy: { position: 'asc' } } } } },
  })
  const plans: LessonPlan[] = lessons.map((lesson) => {
    const versions = lesson.versions
    const source =
      versions.find((v) => v.enrollmentId === null && v.status === 'DRAFT') ??
      versions.find((v) => v.enrollmentId === null && v.status === 'PUBLISHED') ??
      versions[0]
    const content = (source?.activities ?? []).filter((a) => a.kind !== 'cover')
    const text = content.map((a) => documentText(a.document)).join('\n').slice(0, TEXT_LIMIT)
    const videoTitles = content.filter((a) => a.kind === 'video' || a.kind === 'youtube').map((a) => a.title)
    return {
      lessonId: lesson.id,
      position: lesson.position,
      currentTitle: source?.title ?? null,
      text,
      videoTitles,
      versionIdsNeedingCover: versions.filter((v) => !v.activities.some((a) => a.kind === 'cover')).map((v) => v.id),
      versionIdsNeedingTitle: versions.filter((v) => needsTitle(v.title)).map((v) => v.id),
    }
  })
  const media = await db.media.findMany({
    where: { organizationId: MAKEREADY_ORG_ID, collection: 'BACKGROUNDS', collectionKey: { not: null }, isActive: true },
    orderBy: { collectionKey: 'asc' },
    include: { tags: { select: { tag: true } } },
  })
  const pictures = media.map((m) => ({ mediaId: m.id, key: m.collectionKey as string, title: m.title, tags: m.tags.map((t) => t.tag) }))
  return { programId, lessons: plans, pictures }
}

const replySchema = z.object({
  lessons: z.array(z.object({
    lessonId: z.string(),
    title: z.string().nullable(),
    design: z.string().nullable(),
    picture: z.string().nullable(),
  })),
})
type Reply = z.infer<typeof replySchema>['lessons'][number]

const needsCover = (l: LessonPlan) => l.versionIdsNeedingCover.length > 0
const needsNewTitle = (l: LessonPlan) => l.versionIdsNeedingTitle.length > 0
const hasContent = (l: LessonPlan) => l.text.trim() !== '' || l.videoTitles.length > 0

function buildPrompt(plan: ProgramPlan): string {
  const hasPictures = plan.pictures.length > 0
  const designs = getCoverDesigns().filter((d) => hasPictures || !designNeedsPhoto(d.id))
  const lessons = plan.lessons.map((l) => ({
    lessonId: l.lessonId,
    position: l.position,
    currentTitle: l.currentTitle,
    text: l.text,
    videoTitles: l.videoTitles,
    needsTitle: needsNewTitle(l) && hasContent(l),
    needsCover: needsCover(l),
  }))
  return [
    'You are naming the lessons of a Bible study program and choosing a cover design for each.',
    '',
    'LESSONS (in order):',
    JSON.stringify(lessons, null, 1),
    '',
    'COVER DESIGNS (id, family, needsPhoto):',
    ...designs.map((d) => `- ${d.id} (${d.family}, needsPhoto: ${designNeedsPhoto(d.id)})`),
    '',
    'PICTURES (key, title, tags):',
    ...(hasPictures ? plan.pictures.map((p) => `- ${p.key} | ${p.title} | ${p.tags.join(', ')}`) : ['(none)']),
    '',
    'RULES:',
    '- A title is 2 to 6 words, at most 60 characters, with no quotes, no "Day", no numbering, and distinct within the program.',
    '- A lesson with no text and no videoTitles gets "title": null. A lesson that does not need a title gets "title": null.',
    '- For each lesson that needs a cover, give one design id from the list above and, for a design that needs a photo, one picture key from the list; a design that needs no photo gets "picture": null.',
    '- No two adjacent lessons share a design. No picture is used twice in the program.',
    '- A lesson that does not need a cover gets "design": null and "picture": null.',
    '',
    'Reply with ONE JSON object and nothing else, in exactly this shape:',
    '{ "lessons": [ { "lessonId": "<id>", "title": "<string or null>", "design": "<design id or null>", "picture": "<picture key or null>" } ] }',
    'Include every lesson, in order.',
  ].join('\n')
}

async function defaultSend(prompt: string): Promise<string> {
  const message = await claudeClient.messages.create({
    model: CLAUDE_MODELS.sonnet,
    max_tokens: 16384,
    messages: [{ role: 'user', content: prompt }],
  })
  const block = message.content.find((b) => b.type === 'text')
  return block && block.type === 'text' ? block.text : ''
}

/** The first `{…}` block of a reply, parsed and checked against the reply shape; null when it is not that shape. */
function parseReply(raw: string): Reply[] | null {
  const start = raw.indexOf('{')
  const end = raw.lastIndexOf('}')
  if (start < 0 || end <= start) return null
  try {
    const parsed = replySchema.safeParse(JSON.parse(raw.slice(start, end + 1)))
    return parsed.success ? parsed.data.lessons : null
  } catch {
    return null
  }
}

const TITLE_QUOTES = /["“”‘`]|(^|\s)['’]|['’](\s|$)/

/** D5: a title that keeps every rule, else null. `taken` holds the lowercased titles already accepted in this program. */
function acceptableTitle(raw: string | null, taken: Set<string>): string | null {
  const title = raw?.trim()
  if (!title) return null
  const words = title.split(/\s+/).length
  if (words < 2 || words > 6 || title.length > 60) return null
  if (TITLE_QUOTES.test(title) || /\bday\b/i.test(title) || /^\d/.test(title)) return null
  if (taken.has(title.toLowerCase())) return null
  taken.add(title.toLowerCase())
  return title
}

/**
 * D5, D6: titles are kept one lesson at a time; a cover choice that breaks a rule (unknown design, photo design without
 * a listed or unused picture, solid design with a picture, same design as the previous lesson) falls back to `middle`
 * with no picture for that lesson only. Every other lesson's choice stands.
 */
function choicesFrom(plan: ProgramPlan, byLesson: Map<string, Reply>): LessonChoice[] {
  const mediaByKey = new Map(plan.pictures.map((p) => [p.key, p.mediaId]))
  const taken = new Set<string>()
  const usedPictures = new Set<string>()
  let previous: string | null = null
  return plan.lessons.map((lesson) => {
    const entry = byLesson.get(lesson.lessonId)
    const title = needsNewTitle(lesson) && hasContent(lesson) ? acceptableTitle(entry?.title ?? null, taken) : null
    if (!needsCover(lesson)) { previous = null; return { lessonId: lesson.lessonId, title, designId: null, mediaId: null } }
    let designId: string | null = entry?.design ?? null
    let mediaId: string | null = null
    let valid = designId !== null && coverDesign(designId) !== undefined && designId !== previous
    if (valid && designNeedsPhoto(designId as string)) {
      const key = entry?.picture ?? null
      mediaId = key ? mediaByKey.get(key) ?? null : null
      valid = mediaId !== null && !usedPictures.has(key as string)
      if (valid) usedPictures.add(key as string)
    } else if (valid && entry?.picture) {
      valid = false
    }
    if (!valid) { designId = 'middle'; mediaId = null }
    previous = designId
    return { lessonId: lesson.lessonId, title, designId, mediaId }
  })
}

/** D10: covers in `middle` with no picture, no new titles. */
function degradedChoices(plan: ProgramPlan): LessonChoice[] {
  return plan.lessons.map((l) => ({ lessonId: l.lessonId, title: null, designId: needsCover(l) ? 'middle' : null, mediaId: null }))
}

/**
 * D5, D6, D10: one message to Claude for the whole program, retried once on a failed or unparseable reply, then degraded. A reply that parses is never rejected for a cover-rule slip (see choicesFrom).
 * Never writes and never opens a transaction (D11) — the caller applies the choices.
 */
export async function askClaude(plan: ProgramPlan, deps: { send?: (prompt: string) => Promise<string> } = {}): Promise<AskClaudeResult> {
  if (!process.env.ANTHROPIC_API_KEY) return { degraded: true, choices: degradedChoices(plan) }
  if (!plan.lessons.some((l) => needsCover(l) || needsNewTitle(l))) {
    return { degraded: false, choices: plan.lessons.map((l) => ({ lessonId: l.lessonId, title: null, designId: null, mediaId: null })) }
  }
  const send = deps.send ?? defaultSend
  const prompt = buildPrompt(plan)
  for (let attempt = 0; attempt < 2; attempt++) {
    let reply: Reply[] | null = null
    try {
      reply = parseReply(await send(prompt))
    } catch {
      reply = null
    }
    if (!reply) continue
    const byLesson = new Map(reply.map((r) => [r.lessonId, r]))
    return { degraded: false, choices: choicesFrom(plan, byLesson) }
  }
  return { degraded: true, choices: degradedChoices(plan) }
}

/** The offset `assignPositions` (lesson-version.service.ts) uses so `(lessonVersionId, position)` never collides while rows move. */
const POSITION_OFFSET = 10_000

/**
 * D2, D3, D4, D6, D9, D11, D13: gives every version of the program's lessons its cover and retitles blank / "Day N"
 * versions, in ONE transaction holding the program row and every version row. Each change is logged first; raw SQL
 * keeps `updatedAt`. A version that changed since planning is skipped and counted once.
 */
export async function applyProgram(programId: string, choices: LessonChoice[]): Promise<{ covers: number; titles: number; skipped: number }> {
  const result = { covers: 0, titles: 0, skipped: 0 }
  await prisma.$transaction(async (tx) => {
    // The lock publish takes, then every version row of the program in id order; `::text` fits uuid and text id columns.
    await tx.$queryRaw`SELECT id FROM study_programs WHERE id::text = ${programId} FOR UPDATE`
    await tx.$queryRaw`SELECT v.id FROM lesson_versions v JOIN lessons l ON l.id::text = v."lessonId"::text WHERE l."programId"::text = ${programId} ORDER BY v.id FOR UPDATE OF v`
    const lessons = await tx.lesson.findMany({
      where: { programId, id: { in: choices.map((c) => c.lessonId) } },
      include: { versions: { orderBy: { id: 'asc' }, include: { activities: { orderBy: { position: 'asc' } } } } },
    })
    const byLesson = new Map(lessons.map((l) => [l.id, l]))
    for (const choice of choices) {
      const lesson = byLesson.get(choice.lessonId)
      if (!lesson) continue
      const activityKey = randomUUID()
      let insertedCover = false
      for (const version of lesson.versions) {
        const hasCover = version.activities.some((a) => a.kind === 'cover')
        const wantsCover = !hasCover && choice.designId !== null
        const retitle = choice.title !== null && needsTitle(version.title)
        const stale = (hasCover && choice.designId !== null) || (choice.title !== null && !needsTitle(version.title))
          || (!hasCover && choice.designId === null)
        if (stale) result.skipped++
        if (!wantsCover && !retitle) continue
        const finalTitle = retitle ? (choice.title as string) : version.title
        if (retitle) {
          await tx.lessonCoverBackfillChange.create({
            data: { lessonVersionId: version.id, kind: 'title', previousTitle: version.title, newTitle: choice.title },
          })
          await tx.$executeRaw`UPDATE lesson_versions SET title = ${choice.title} WHERE id::text = ${version.id}`
          result.titles++
          const existing = version.activities.find((a) => a.kind === 'cover')
          if (existing) {
            const fallback = JSON.stringify(coverFallback(finalTitle))
            await tx.$executeRaw`UPDATE content_activities SET document = jsonb_set(document, '{fallback}', ${fallback}::jsonb) WHERE id::text = ${existing.id}`
          }
        }
        if (wantsCover) {
          const coverId = randomUUID()
          await tx.lessonCoverBackfillChange.create({ data: { lessonVersionId: version.id, kind: 'cover', activityId: coverId } })
          await tx.$executeRaw`UPDATE content_activities SET position = position + ${POSITION_OFFSET} WHERE "lessonVersionId"::text = ${version.id}`
          await tx.$executeRaw`UPDATE content_activities SET position = position - ${POSITION_OFFSET - 1} WHERE "lessonVersionId"::text = ${version.id}`
          const document = JSON.stringify(coverDocumentForDesign({ designId: choice.designId as string, mediaId: choice.mediaId, title: finalTitle }))
          await tx.$executeRaw`
            INSERT INTO content_activities (id, "lessonVersionId", "activityKey", position, kind, title, document, "estimatedSeconds", "createdAt", "updatedAt")
            SELECT ${coverId}::uuid, v.id, ${activityKey}, 0, 'cover', ${COVER_ACTIVITY_TITLE}, ${document}::jsonb, 3,
              (now() AT TIME ZONE 'UTC'), (now() AT TIME ZONE 'UTC')
            FROM lesson_versions v WHERE v.id::text = ${version.id}`
          result.covers++
          if (choice.mediaId) insertedCover = true
        }
        const activities = await tx.contentActivity.findMany({ where: { lessonVersionId: version.id } })
        const contentHash = hashLessonContent({ title: finalTitle ?? '', activities })
        const seconds = sumEstimatedSeconds(activities)
        await tx.$executeRaw`UPDATE lesson_versions SET "contentHash" = ${contentHash}, "estimatedSeconds" = ${seconds}::integer WHERE id::text = ${version.id}`
      }
      if (insertedCover) await syncActivityMediaUsage(tx, activityKey)
    }
  }, { timeout: 60_000, maxWait: 30_000 })
  return result
}

export interface RestoreLeft { lessonVersionId: string; kind: 'cover' | 'title'; reason: string }
export interface RestoreResult { restored: { covers: number; titles: number }; left: RestoreLeft[] }

/**
 * D3, D9, D11, D13: undoes what `applyProgram` logged, one transaction per program under the same two locks. An inserted
 * cover goes only while its activity is untouched (`updatedAt` = `createdAt`); a title goes back only while it still
 * equals the one the job wrote. Anything a leader changed since is left, reported, and its log row stays.
 */
export async function restoreBackfill(scope: { programId?: string; lessonId?: string } = {}): Promise<RestoreResult> {
  const result: RestoreResult = { restored: { covers: 0, titles: 0 }, left: [] }
  const versionWhere = scope.lessonId ? { lessonId: scope.lessonId } : scope.programId ? { lesson: { programId: scope.programId } } : null
  let versionIds: string[] | null = null
  if (versionWhere) versionIds = (await prisma.lessonVersion.findMany({ where: versionWhere, select: { id: true } })).map((v) => v.id)
  const changes = await prisma.lessonCoverBackfillChange.findMany({
    where: versionIds ? { lessonVersionId: { in: versionIds } } : {},
    orderBy: { createdAt: 'asc' },
  })
  if (changes.length === 0) return result

  const versions = await prisma.lessonVersion.findMany({
    where: { id: { in: [...new Set(changes.map((c) => c.lessonVersionId))] } },
    select: { id: true, lesson: { select: { programId: true } } },
  })
  const programOf = new Map(versions.map((v) => [v.id, v.lesson.programId]))
  const byProgram = new Map<string, typeof changes>()
  for (const change of changes) {
    const programId = programOf.get(change.lessonVersionId)
    if (!programId) {
      result.left.push({ lessonVersionId: change.lessonVersionId, kind: change.kind === 'cover' ? 'cover' : 'title', reason: 'gone' })
      continue
    }
    byProgram.set(programId, [...(byProgram.get(programId) ?? []), change])
  }

  for (const [programId, rows] of byProgram) {
    await prisma.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM study_programs WHERE id::text = ${programId} FOR UPDATE`
      await tx.$queryRaw`SELECT v.id FROM lesson_versions v JOIN lessons l ON l.id::text = v."lessonId"::text WHERE l."programId"::text = ${programId} ORDER BY v.id FOR UPDATE OF v`
      const touched = new Set<string>()
      const mediaKeys = new Set<string>()
      const left = (row: (typeof rows)[number], reason: string) =>
        result.left.push({ lessonVersionId: row.lessonVersionId, kind: row.kind === 'cover' ? 'cover' : 'title', reason })

      // Covers first, so a restored title's fallback only touches a cover that stays.
      for (const row of [...rows].sort((a, b) => (a.kind === 'cover' ? 0 : 1) - (b.kind === 'cover' ? 0 : 1))) {
        if (row.kind === 'cover') {
          const activity = row.activityId ? await tx.contentActivity.findUnique({ where: { id: row.activityId } }) : null
          if (!activity) { left(row, 'gone'); continue }
          if (activity.updatedAt.getTime() !== activity.createdAt.getTime()) { left(row, 'changed since'); continue }
          await tx.contentActivity.delete({ where: { id: activity.id } })
          // The exact inverse of the insert: every activity after the cover's slot moves up one, gaps kept.
          await tx.$executeRaw`UPDATE content_activities SET position = position + ${POSITION_OFFSET} WHERE "lessonVersionId"::text = ${row.lessonVersionId} AND position > ${activity.position}`
          await tx.$executeRaw`UPDATE content_activities SET position = position - ${POSITION_OFFSET + 1} WHERE "lessonVersionId"::text = ${row.lessonVersionId} AND position >= ${POSITION_OFFSET}`
          mediaKeys.add(activity.activityKey)
          touched.add(row.lessonVersionId)
          result.restored.covers++
        } else {
          const version = await tx.lessonVersion.findUnique({ where: { id: row.lessonVersionId } })
          if (!version) { left(row, 'gone'); continue }
          if (version.title !== row.newTitle) { left(row, 'changed since'); continue }
          await tx.$executeRaw`UPDATE lesson_versions SET title = ${row.previousTitle} WHERE id::text = ${row.lessonVersionId}`
          const fallback = JSON.stringify(coverFallback(row.previousTitle))
          await tx.$executeRaw`UPDATE content_activities SET document = jsonb_set(document, '{fallback}', ${fallback}::jsonb) WHERE "lessonVersionId"::text = ${row.lessonVersionId} AND kind = 'cover'`
          touched.add(row.lessonVersionId)
          result.restored.titles++
        }
        await tx.lessonCoverBackfillChange.delete({ where: { id: row.id } })
      }

      for (const versionId of touched) {
        const version = await tx.lessonVersion.findUniqueOrThrow({ where: { id: versionId }, include: { activities: true } })
        const contentHash = hashLessonContent({ title: version.title ?? '', activities: version.activities })
        const seconds = sumEstimatedSeconds(version.activities)
        await tx.$executeRaw`UPDATE lesson_versions SET "contentHash" = ${contentHash}, "estimatedSeconds" = ${seconds}::integer WHERE id::text = ${versionId}`
      }
      for (const key of mediaKeys) await syncActivityMediaUsage(tx, key)
    }, { timeout: 60_000, maxWait: 30_000 })
  }
  return result
}

export interface BackfillProgramResult {
  programId: string
  covers: number
  titles: number
  degraded: boolean
  failed: boolean
  durationMs: number
  choices: LessonChoice[]
}
export interface BackfillRun { programs: BackfillProgramResult[]; durationMs: number }

const idList = (ids: string[]) => (ids.length ? ids.join(',') : 'none')

/**
 * D7, D9, D10: walks programs by id, plans, asks Claude and (in `apply`) writes, one program at a time. `dry-run` writes
 * nothing and opens no locking transaction. A program whose planning, asking or apply throws is logged, marked `failed`, and the run goes on.
 * Programs with no lesson needing a cover or a title are skipped without a line.
 */
export async function runBackfill(opts: {
  mode: 'dry-run' | 'apply'
  programIds?: string[]
  send?: (prompt: string) => Promise<string>
  log?: (line: string) => void
}): Promise<BackfillRun> {
  const log = opts.log ?? ((line: string) => console.log(line))
  const started = Date.now()
  const programIds = opts.programIds
    ?? (await prisma.studyProgram.findMany({ select: { id: true }, orderBy: { id: 'asc' } })).map((p) => p.id)
  const programs: BackfillProgramResult[] = []
  for (const programId of programIds) {
    const programStarted = Date.now()
    let covers = 0
    let titles = 0
    let degraded = false
    let failed = false
    let choices: LessonChoice[] = []
    try {
      const plan = await planProgram(prisma, programId)
      if (!plan.lessons.some((l) => l.versionIdsNeedingCover.length > 0 || l.versionIdsNeedingTitle.length > 0)) continue
      const asked = await askClaude(plan, { send: opts.send })
      degraded = asked.degraded
      choices = asked.choices
      if (opts.mode === 'apply') {
        const applied = await applyProgram(programId, asked.choices)
        covers = applied.covers
        titles = applied.titles
      } else {
        const byLesson = new Map(asked.choices.map((c) => [c.lessonId, c]))
        for (const lesson of plan.lessons) {
          const choice = byLesson.get(lesson.lessonId)
          if (choice?.designId) covers += lesson.versionIdsNeedingCover.length
          if (choice?.title) titles += lesson.versionIdsNeedingTitle.length
        }
      }
    } catch (error) {
      failed = true
      covers = 0
      titles = 0
      log(`[lesson-covers] ${programId} error: ${error instanceof Error ? error.message : String(error)}`)
    }
    const durationMs = Date.now() - programStarted
    programs.push({ programId, covers, titles, degraded, failed, durationMs, choices })
    log(`[lesson-covers] ${programId} covers ${covers} titles ${titles} ${durationMs}ms${degraded ? ' degraded' : ''}${failed ? ' failed' : ''}`)
  }
  const durationMs = Date.now() - started
  log(
    `[lesson-covers] done: programs ${programs.length}, covers ${programs.reduce((n, p) => n + p.covers, 0)}, titles ${programs.reduce((n, p) => n + p.titles, 0)}, ` +
    `degraded ${idList(programs.filter((p) => p.degraded).map((p) => p.programId))}, failed ${idList(programs.filter((p) => p.failed).map((p) => p.programId))}, ${durationMs}ms`
  )
  return { programs, durationMs }
}
