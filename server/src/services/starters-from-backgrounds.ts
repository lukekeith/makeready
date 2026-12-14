/**
 * starters-from-backgrounds D3/D9/D10: repoint every document that names a starter photo (a media row with
 * `exifData.stockId`) at the Background the stock id maps to, keeping the original in
 * `activity_document_backups` (reason `starters-from-backgrounds`) so `restore` can put it back.
 *
 * Slots: the three `documentMediaRefs` reads — `background.image.mediaId`, `content.posterMediaId`,
 * `content.presenter.avatarMediaId`. A starter whose Background is absent is never swapped; its documents are
 * left as stored and listed. Writes are raw SQL so `updatedAt` stays; `contentHash` is recomputed per version.
 */
import { isDeepStrictEqual } from 'node:util'
import { prisma } from '../lib/prisma.js'
import { hashLessonContent, documentMediaRefs } from './activity-document.js'
import { syncActivityMediaUsage } from './content-media.service.js'
import { findStarterRows, findStockBackground, STOCK_BACKGROUND_KEYS } from './stock-photos.js'
import { deleteFromR2, extractKeyFromUrl } from './storage.js'

export const STARTERS_REASON = 'starters-from-backgrounds'

export type StartersMode = 'dry-run' | 'apply' | 'restore'
type Table = 'content_activities' | 'lesson_template_activities'
export type StarterOutcome =
  | 'would repoint' | 'repointed' | 'left: background missing'
  | 'restored' | 'not restorable: edited since' | 'not restorable: starter gone'
export interface StarterDocumentReport { table: Table; id: string; outcome: StarterOutcome }
export interface StartersResult { documents: StarterDocumentReport[]; missingKeys: string[] }

type Tx = Parameters<Parameters<typeof prisma.$transaction>[0]>[0]
interface Row { id: string; document: any; kind: string; activityKey?: string; versionId?: string }
interface Swap { map: Map<string, string>; missing: Set<string> }

const plain = (value: unknown) => JSON.parse(JSON.stringify(value))
const isObject = (value: unknown): value is Record<string, any> => typeof value === 'object' && value !== null && !Array.isArray(value)

/** The document with every starter id in the three slots swapped, or null when no slot matches. Pure. */
export function repointDocument(document: any, swap: Map<string, string>): any | null {
  if (!isObject(document)) return null
  const next = plain(document)
  let changed = false
  const swapSlot = (holder: any, key: string) => {
    const id = holder?.[key]
    if (typeof id === 'string' && swap.has(id)) { holder[key] = swap.get(id); changed = true }
  }
  swapSlot(next.background?.image, 'mediaId')
  swapSlot(next.content, 'posterMediaId')
  swapSlot(next.content?.presenter, 'avatarMediaId')
  return changed ? next : null
}

/** Starter id → Background id for every starter whose Background exists; the others are `missing` (D9). */
async function buildSwap(missingKeys: Set<string>): Promise<Swap> {
  const map = new Map<string, string>()
  const missing = new Set<string>()
  for (const starter of await findStarterRows()) {
    const background = await findStockBackground(starter.stockId)
    if (background) map.set(starter.id, background.id)
    else {
      missing.add(starter.id)
      missingKeys.add((STOCK_BACKGROUND_KEYS as Record<string, string>)[starter.stockId])
    }
  }
  return { map, missing }
}

const namesMissing = (document: any, missing: Set<string>) => documentMediaRefs(document).mediaIds.some((id) => missing.has(id))

async function writeDocument(tx: Tx, table: Table, id: string, document: unknown) {
  const json = JSON.stringify(document)
  if (table === 'content_activities') {
    await tx.$executeRaw`UPDATE content_activities SET document = ${json}::jsonb WHERE id::text = ${id}`
  } else {
    await tx.$executeRaw`UPDATE lesson_template_activities SET document = ${json}::jsonb WHERE id::text = ${id}`
  }
}

async function rehash(tx: Tx, versionIds: Iterable<string>) {
  for (const id of versionIds) {
    const version = await tx.lessonVersion.findUnique({ where: { id }, select: { title: true, activities: true } })
    if (!version) continue
    const hash = hashLessonContent({ title: version.title ?? '', activities: version.activities })
    await tx.$executeRaw`UPDATE lesson_versions SET "contentHash" = ${hash} WHERE id::text = ${id}`
  }
}

/** Usage rows follow the write for a content activity (SC7); a template row has none. */
async function afterWrite(tx: Tx, row: Row, touched: Set<string>) {
  if (row.activityKey) await syncActivityMediaUsage(tx, row.activityKey)
  if (row.versionId) touched.add(row.versionId)
}

async function repointRows(tx: Tx, mode: StartersMode, table: Table, rows: Row[], swap: Swap, result: StartersResult): Promise<Set<string>> {
  const touched = new Set<string>()
  for (const row of rows) {
    const next = repointDocument(row.document, swap.map)
    if (!next) {
      if (namesMissing(row.document, swap.missing)) result.documents.push({ table, id: row.id, outcome: 'left: background missing' })
      continue
    }
    if (mode === 'dry-run') { result.documents.push({ table, id: row.id, outcome: 'would repoint' }); continue }
    await tx.activityDocumentBackup.upsert({
      where: { sourceTable_sourceId_reason: { sourceTable: table, sourceId: row.id, reason: STARTERS_REASON } },
      create: { sourceTable: table, sourceId: row.id, kind: row.kind, document: plain(row.document), reason: STARTERS_REASON },
      update: { kind: row.kind, document: plain(row.document) },
    })
    await writeDocument(tx, table, row.id, next)
    await afterWrite(tx, row, touched)
    result.documents.push({ table, id: row.id, outcome: 'repointed' })
  }
  return touched
}

/** Put originals back where the stored page still equals what the repoint produced and its starters still exist. */
async function restoreRows(tx: Tx, table: Table, rows: Row[], swap: Swap, result: StartersResult): Promise<Set<string>> {
  const touched = new Set<string>()
  const backups = await tx.activityDocumentBackup.findMany({
    where: { sourceTable: table, sourceId: { in: rows.map((r) => r.id) }, reason: STARTERS_REASON },
  })
  const backupOf = new Map(backups.map((b) => [b.sourceId, b]))
  for (const row of rows) {
    const backup = backupOf.get(row.id)
    if (!backup) continue
    const named = documentMediaRefs(backup.document).mediaIds
    const present = new Set((await tx.media.findMany({ where: { id: { in: named } }, select: { id: true } })).map((m) => m.id))
    if (named.some((id) => !present.has(id))) {
      result.documents.push({ table, id: row.id, outcome: 'not restorable: starter gone' })
      continue
    }
    const expected = repointDocument(backup.document, swap.map) ?? backup.document
    if (!isDeepStrictEqual(plain(row.document), plain(expected))) {
      result.documents.push({ table, id: row.id, outcome: 'not restorable: edited since' })
      continue
    }
    await writeDocument(tx, table, row.id, backup.document)
    await tx.activityDocumentBackup.delete({ where: { id: backup.id } })
    await afterWrite(tx, row, touched)
    result.documents.push({ table, id: row.id, outcome: 'restored' })
  }
  return touched
}

async function runProgram(programId: string, mode: StartersMode, swap: Swap, result: StartersResult) {
  await prisma.$transaction(async (tx) => {
    if (mode !== 'dry-run') {
      // The lock publish takes, then every version row of the program in id order; `::text` fits uuid and text id columns.
      await tx.$queryRaw`SELECT id FROM study_programs WHERE id::text = ${programId} FOR UPDATE`
      await tx.$queryRaw`SELECT v.id FROM lesson_versions v JOIN lessons l ON l.id::text = v."lessonId"::text WHERE l."programId"::text = ${programId} ORDER BY v.id FOR UPDATE OF v`
    }
    const found = await tx.contentActivity.findMany({
      where: { lessonVersion: { lesson: { programId } } },
      select: { id: true, document: true, kind: true, activityKey: true, lessonVersionId: true },
      orderBy: { id: 'asc' },
    })
    const rows: Row[] = found.map((r) => ({ id: r.id, document: r.document, kind: r.kind, activityKey: r.activityKey, versionId: r.lessonVersionId }))
    const touched = mode === 'restore'
      ? await restoreRows(tx, 'content_activities', rows, swap, result)
      : await repointRows(tx, mode, 'content_activities', rows, swap, result)
    await rehash(tx, touched)
  }, { timeout: 60_000, maxWait: 30_000 })
}

async function runTemplate(templateId: string, mode: StartersMode, swap: Swap, result: StartersResult) {
  await prisma.$transaction(async (tx) => {
    if (mode !== 'dry-run') {
      await tx.$queryRaw`SELECT id FROM lesson_template_activities WHERE "templateId"::text = ${templateId} ORDER BY id FOR UPDATE`
    }
    const found = await tx.lessonTemplateActivity.findMany({
      where: { templateId }, select: { id: true, document: true, kind: true }, orderBy: { id: 'asc' },
    })
    const rows: Row[] = found.map((r) => ({ id: r.id, document: r.document, kind: r.kind ?? 'unknown' }))
    if (mode === 'restore') await restoreRows(tx, 'lesson_template_activities', rows, swap, result)
    else await repointRows(tx, mode, 'lesson_template_activities', rows, swap, result)
  }, { timeout: 60_000, maxWait: 30_000 })
}

/** Repoint (or, per `mode`, preview or restore) every program and template document; an omitted scope means all. */
export async function repointStarters(opts: { mode: StartersMode; programIds?: string[]; templateIds?: string[] }): Promise<StartersResult> {
  const result: StartersResult = { documents: [], missingKeys: [] }
  const missingKeys = new Set<string>()
  const swap = await buildSwap(missingKeys)
  const programIds = opts.programIds
    ?? (await prisma.studyProgram.findMany({ select: { id: true }, orderBy: { id: 'asc' } })).map((p) => p.id)
  const templateIds = opts.templateIds
    ?? (await prisma.lessonTemplate.findMany({ select: { id: true }, orderBy: { id: 'asc' } })).map((t) => t.id)
  for (const id of programIds) await runProgram(id, opts.mode, swap, result)
  for (const id of templateIds) await runTemplate(id, opts.mode, swap, result)
  result.missingKeys = [...missingKeys]
  return result
}

export interface KeptStarter { stockId: string; mediaId: string; documents: { table: Table; id: string }[] }
export interface DeleteStartersResult { deleted: string[]; kept: KeptStarter[] }
export interface StartersRunResult extends StartersResult, DeleteStartersResult {
  mode: StartersMode
  /** Starter rows left when the run ends. */
  startersRemaining: number
}

/** Documents (both tables) naming `mediaId` in a D9 slot — a document scan, never `media_usages` (D11). */
async function documentsNaming(mediaId: string): Promise<KeptStarter['documents']> {
  const activities = await prisma.$queryRaw<{ id: string }[]>`
    SELECT id::text AS id FROM content_activities
     WHERE document #>> '{background,image,mediaId}' = ${mediaId} OR document #>> '{content,posterMediaId}' = ${mediaId} OR document #>> '{content,presenter,avatarMediaId}' = ${mediaId}
     ORDER BY id`
  const templates = await prisma.$queryRaw<{ id: string }[]>`
    SELECT id::text AS id FROM lesson_template_activities
     WHERE document #>> '{background,image,mediaId}' = ${mediaId} OR document #>> '{content,posterMediaId}' = ${mediaId} OR document #>> '{content,presenter,avatarMediaId}' = ${mediaId}
     ORDER BY id`
  return [
    ...activities.map((r) => ({ table: 'content_activities' as const, id: r.id })),
    ...templates.map((r) => ({ table: 'lesson_template_activities' as const, id: r.id })),
  ]
}

/** The stored objects behind a starter's url: the jpeg, its md and thumb, and their webp siblings. */
function storedObjectKeys(url: string): string[] {
  const key = extractKeyFromUrl(url)
  if (!key) return []
  const base = key.replace(/\.jpeg$/, '')
  return ['', '-md', '-thumb'].flatMap((variant) => ['jpeg', 'webp'].map((ext) => `${base}${variant}.${ext}`))
}

/** Delete every starter no document names: its stored objects first (an error stops before the row), then the row. */
export async function deleteStarters(): Promise<DeleteStartersResult> {
  const result: DeleteStartersResult = { deleted: [], kept: [] }
  for (const starter of await findStarterRows()) {
    const documents = await documentsNaming(starter.id)
    if (documents.length) { result.kept.push({ stockId: starter.stockId, mediaId: starter.id, documents }); continue }
    for (const key of storedObjectKeys(starter.url)) await deleteFromR2(key)
    await prisma.media.delete({ where: { id: starter.id } })
    result.deleted.push(starter.stockId)
  }
  return result
}

/** The whole job: repoint, then (apply without `keepStarters`) delete. Dry run and restore never delete (D10). */
export async function runStartersFromBackgrounds(
  opts: { mode: StartersMode; keepStarters?: boolean; programIds?: string[]; templateIds?: string[] },
): Promise<StartersRunResult> {
  const repointed = await repointStarters(opts)
  const removal: DeleteStartersResult = opts.mode === 'apply' && !opts.keepStarters ? await deleteStarters() : { deleted: [], kept: [] }
  return { mode: opts.mode, ...repointed, ...removal, startersRemaining: (await findStarterRows()).length }
}
