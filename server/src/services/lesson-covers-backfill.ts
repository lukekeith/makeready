/**
 * lesson-covers-everywhere: the backfill that gives every lesson a cover and every "Day N" lesson a real title.
 * This half plans a program from the database (`planProgram`) and asks Claude, once per program, for its titles and
 * cover designs (`askClaude`). Neither writes. (D2, D4–D6, D10, D11, D16)
 */
import type { Prisma, PrismaClient } from '../generated/prisma/index.js'
import { z } from 'zod'
import { documentText } from './activity-document.js'
import { claudeClient, CLAUDE_MODELS } from './claude.js'
import { COVER_DESIGNS, designNeedsPhoto } from './lesson-cover-document.js'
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
  const designs = COVER_DESIGNS.filter((d) => hasPictures || !designNeedsPhoto(d.id))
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

/** D6, D10: every lesson needing a cover has a valid design and picture; no adjacent design or picture repeats. */
function validCovers(plan: ProgramPlan, byLesson: Map<string, Reply>): boolean {
  const keys = new Set(plan.pictures.map((p) => p.key))
  const used = new Set<string>()
  let previous: string | null = null
  for (const lesson of plan.lessons) {
    if (!needsCover(lesson)) { previous = null; continue }
    const entry = byLesson.get(lesson.lessonId)
    if (!entry || !entry.design || !COVER_DESIGNS.some((d) => d.id === entry.design)) return false
    if (designNeedsPhoto(entry.design)) {
      if (!entry.picture || !keys.has(entry.picture) || used.has(entry.picture)) return false
      used.add(entry.picture)
    } else if (entry.picture !== null) {
      return false
    }
    if (entry.design === previous) return false
    previous = entry.design
  }
  return true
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

function choicesFrom(plan: ProgramPlan, byLesson: Map<string, Reply>): LessonChoice[] {
  const mediaByKey = new Map(plan.pictures.map((p) => [p.key, p.mediaId]))
  const taken = new Set<string>()
  return plan.lessons.map((lesson) => {
    const entry = byLesson.get(lesson.lessonId)
    const title = needsNewTitle(lesson) && hasContent(lesson) ? acceptableTitle(entry?.title ?? null, taken) : null
    if (!needsCover(lesson)) return { lessonId: lesson.lessonId, title, designId: null, mediaId: null }
    const designId = entry?.design ?? null
    const mediaId = designId && designNeedsPhoto(designId) && entry?.picture ? mediaByKey.get(entry.picture) ?? null : null
    return { lessonId: lesson.lessonId, title, designId, mediaId }
  })
}

/** D10: covers in `middle` with no picture, no new titles. */
function degradedChoices(plan: ProgramPlan): LessonChoice[] {
  return plan.lessons.map((l) => ({ lessonId: l.lessonId, title: null, designId: needsCover(l) ? 'middle' : null, mediaId: null }))
}

/**
 * D5, D6, D10: one message to Claude for the whole program, retried once on a failed or invalid reply, then degraded.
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
    if (validCovers(plan, byLesson)) return { degraded: false, choices: choicesFrom(plan, byLesson) }
  }
  return { degraded: true, choices: degradedChoices(plan) }
}
