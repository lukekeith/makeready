/**
 * Converts every stored canvas Bible page to the flow shape (activity-preview-edit D14, D18, D19).
 *
 * DRY RUN BY DEFAULT — unlike backfill-note-titles.ts, nothing is written unless you pass a flag:
 *   (no flag)   report what would change, write nothing
 *   --apply     convert; every original goes to activity_document_backups first
 *   --restore   put each original back where the page is untouched since the conversion
 *
 * Local:        npm run convert:bible-flow [-- --apply | --restore]
 * Staging/prod: node dist/scripts/convert-bible-flow.js [--apply | --restore]
 *
 * One transaction per program (study_programs row FOR UPDATE, the same lock publish takes, then its version rows),
 * one per template. A page over the flow limits is reported, left as canvas, and makes the exit code 1.
 */

import { isDeepStrictEqual } from 'node:util'
import { fileURLToPath } from 'node:url'
import { prisma } from '../lib/prisma.js'
import { hashLessonContent, parseActivityDocument } from '../services/activity-document.js'
import { canvasBibleToFlow } from '../services/bible-flow.js'

export type ConvertMode = 'dry-run' | 'apply' | 'restore'

export interface ConvertDocumentReport {
  id: string
  table: 'content_activities' | 'lesson_template_activities'
  kind: string
  blocks: number
  /** Canvas-only features the flow shape has no place for: rotation, effect, animation, label, listStyle. */
  dropped: string[]
  /** Ids that were repeated on the page and got a suffix. */
  changedIds: string[]
  /** How many objects with no text were removed. */
  removedEmpty: number
  outcome: string
}

export interface ConvertResult {
  converted: number
  skipped: number
  restored: number
  left: number
  /** Ids of the pages that can't convert; each is left as canvas. */
  failed: string[]
  documents: ConvertDocumentReport[]
}

interface ConvertOptions { mode: ConvertMode; programIds?: string[]; templateIds?: string[] }
type Tx = Parameters<Parameters<typeof prisma.$transaction>[0]>[0]
type Table = ConvertDocumentReport['table']
interface Row { id: string; document: any }

const REASON = 'bible-flow'
const DROPPED_KEYS = ['effect', 'animation', 'label', 'listStyle'] as const

const plain = (value: unknown) => JSON.parse(JSON.stringify(value))
const contentType = (document: any): string | undefined => document?.content?.type

function describeDrops(canvas: any, flow: any): Pick<ConvertDocumentReport, 'dropped' | 'changedIds' | 'removedEmpty'> {
  const objects: any[] = Array.isArray(canvas?.content?.objects) ? canvas.content.objects : []
  const kept = objects.filter((o) => typeof o?.text === 'string' && o.text.trim() !== '')
  const dropped = new Set<string>()
  if (kept.some((o) => typeof o?.transform?.rotation === 'number' && o.transform.rotation !== 0)) dropped.add('rotation')
  for (const key of DROPPED_KEYS) if (kept.some((o) => o?.[key] !== undefined && o[key] !== null)) dropped.add(key)
  const sourceIds = new Set(objects.map((o) => o?.id))
  const blocks: any[] = Array.isArray(flow?.content?.blocks) ? flow.content.blocks : []
  return {
    dropped: [...dropped],
    changedIds: blocks.map((b) => b.id).filter((id) => !sourceIds.has(id)),
    removedEmpty: objects.length - kept.length,
  }
}

/** D19: SQL writes, so `updatedAt` and every other column stay as they were. */
async function writeDocument(tx: Tx, table: Table, id: string, document: unknown) {
  const json = JSON.stringify(document)
  if (table === 'content_activities') {
    await tx.$executeRaw`UPDATE content_activities SET document = ${json}::jsonb WHERE id::text = ${id}`
  } else {
    await tx.$executeRaw`UPDATE lesson_template_activities SET document = ${json}::jsonb WHERE id::text = ${id}`
  }
}

/** A published or group-owned version carries the hash publish compares drafts against; program drafts keep theirs. */
async function rehash(tx: Tx, versionIds: Iterable<string>) {
  for (const id of versionIds) {
    const version = await tx.lessonVersion.findUnique({
      where: { id }, select: { status: true, enrollmentId: true, title: true, activities: true },
    })
    if (!version || (version.status !== 'PUBLISHED' && !version.enrollmentId)) continue
    const hash = hashLessonContent({ title: version.title ?? '', activities: version.activities })
    await tx.$executeRaw`UPDATE lesson_versions SET "contentHash" = ${hash} WHERE id::text = ${id}`
  }
}

/** Convert (or, in a dry run, only report) the Bible rows of one scope. Returns the versions it wrote to. */
async function convertRows(
  tx: Tx, mode: ConvertMode, table: Table, rows: (Row & { versionId?: string })[], result: ConvertResult,
): Promise<Set<string>> {
  const touched = new Set<string>()
  for (const row of rows) {
    const type = contentType(row.document)
    if (type === 'flow') { result.skipped++; continue }
    if (type !== 'canvas') continue

    const flow = canvasBibleToFlow(row.document)
    const parsed = contentType(flow) === 'flow' ? parseActivityDocument(flow, 'bible') : null
    const report: ConvertDocumentReport = {
      id: row.id, table, kind: 'bible',
      blocks: Array.isArray(flow?.content?.blocks) ? flow.content.blocks.length : 0,
      ...describeDrops(row.document, flow),
      outcome: '',
    }
    result.documents.push(report)
    if (!parsed || !parsed.ok) {
      report.outcome = `cannot convert: ${parsed ? parsed.error : 'not a convertible canvas page'}`
      result.failed.push(row.id)
      result.left++
      continue
    }
    result.converted++
    if (mode === 'dry-run') {
      report.outcome = 'would convert'
      result.left++
      continue
    }
    await tx.activityDocumentBackup.upsert({
      where: { sourceTable_sourceId_reason: { sourceTable: table, sourceId: row.id, reason: REASON } },
      create: { sourceTable: table, sourceId: row.id, kind: 'bible', document: plain(row.document), reason: REASON },
      update: { kind: 'bible', document: plain(row.document) },
    })
    await writeDocument(tx, table, row.id, parsed.document)
    if (row.versionId) touched.add(row.versionId)
    report.outcome = 'converted'
  }
  return touched
}

/** Put originals back where the stored page still equals what the conversion produced. */
async function restoreRows(
  tx: Tx, table: Table, rows: (Row & { versionId?: string })[], result: ConvertResult,
): Promise<Set<string>> {
  const touched = new Set<string>()
  const backups = await tx.activityDocumentBackup.findMany({
    where: { sourceTable: table, sourceId: { in: rows.map((r) => r.id) }, reason: REASON },
  })
  const backupOf = new Map(backups.map((b) => [b.sourceId, b]))
  for (const row of rows) {
    const type = contentType(row.document)
    const backup = backupOf.get(row.id)
    if (!backup) {
      if (type === 'flow') result.skipped++
      else if (type === 'canvas') result.left++
      continue
    }
    const report: ConvertDocumentReport = {
      id: row.id, table, kind: backup.kind, blocks: 0, dropped: [], changedIds: [], removedEmpty: 0, outcome: '',
    }
    result.documents.push(report)
    const expected = plain(canvasBibleToFlow(backup.document))
    report.blocks = Array.isArray(expected?.content?.blocks) ? expected.content.blocks.length : 0
    if (!isDeepStrictEqual(plain(row.document), expected)) {
      report.outcome = 'edited since, skipped'
      result.skipped++
      continue
    }
    await writeDocument(tx, table, row.id, backup.document)
    await tx.activityDocumentBackup.delete({ where: { id: backup.id } })
    if (row.versionId) touched.add(row.versionId)
    result.restored++
    result.left++
    report.outcome = 'restored'
  }
  return touched
}

async function convertProgram(programId: string, mode: ConvertMode, result: ConvertResult) {
  await prisma.$transaction(async (tx) => {
    if (mode !== 'dry-run') {
      // The lock publish takes, then every version row of the program in id order; `::text` fits uuid and text id columns.
      await tx.$queryRaw`SELECT id FROM study_programs WHERE id::text = ${programId} FOR UPDATE`
      await tx.$queryRaw`SELECT v.id FROM lesson_versions v JOIN lessons l ON l.id::text = v."lessonId"::text WHERE l."programId"::text = ${programId} ORDER BY v.id FOR UPDATE OF v`
    }
    const found = await tx.contentActivity.findMany({
      where: { kind: 'bible', lessonVersion: { lesson: { programId } } },
      select: { id: true, document: true, lessonVersionId: true },
      orderBy: { id: 'asc' },
    })
    const rows = found.map((r) => ({ id: r.id, document: r.document, versionId: r.lessonVersionId }))
    const touched = mode === 'restore'
      ? await restoreRows(tx, 'content_activities', rows, result)
      : await convertRows(tx, mode, 'content_activities', rows, result)
    await rehash(tx, touched)
  }, { timeout: 60_000, maxWait: 30_000 })
}

async function convertTemplate(templateId: string, mode: ConvertMode, result: ConvertResult) {
  await prisma.$transaction(async (tx) => {
    if (mode !== 'dry-run') {
      await tx.$queryRaw`SELECT id FROM lesson_template_activities WHERE "templateId"::text = ${templateId} AND kind = 'bible' ORDER BY id FOR UPDATE`
    }
    const found = await tx.lessonTemplateActivity.findMany({
      where: { templateId, kind: 'bible' }, select: { id: true, document: true }, orderBy: { id: 'asc' },
    })
    const rows = found.map((r) => ({ id: r.id, document: r.document }))
    if (mode === 'restore') await restoreRows(tx, 'lesson_template_activities', rows, result)
    else await convertRows(tx, mode, 'lesson_template_activities', rows, result)
  }, { timeout: 60_000, maxWait: 30_000 })
}

/** Backups whose page no longer exists. They are kept and reported; a deleted page can't be tied to a program. */
async function reportGone(result: ConvertResult) {
  const gone = await prisma.$queryRaw<{ id: string; sourceTable: Table; sourceId: string; kind: string }[]>`
    SELECT b.id::text AS id, b."sourceTable", b."sourceId", b.kind FROM activity_document_backups b
    WHERE (b."sourceTable" = 'content_activities' AND NOT EXISTS (SELECT 1 FROM content_activities c WHERE c.id::text = b."sourceId"))
       OR (b."sourceTable" = 'lesson_template_activities' AND NOT EXISTS (SELECT 1 FROM lesson_template_activities t WHERE t.id::text = b."sourceId"))
    ORDER BY b."sourceId"`
  for (const b of gone) {
    result.documents.push({
      id: b.sourceId, table: b.sourceTable, kind: b.kind, blocks: 0, dropped: [], changedIds: [], removedEmpty: 0, outcome: 'gone',
    })
  }
}

export async function convertBibleFlow(opts: ConvertOptions): Promise<ConvertResult> {
  const { mode } = opts
  const result: ConvertResult = { converted: 0, skipped: 0, restored: 0, left: 0, failed: [], documents: [] }
  const programIds = opts.programIds
    ?? (await prisma.studyProgram.findMany({ select: { id: true }, orderBy: { id: 'asc' } })).map((p) => p.id)
  const templateIds = opts.templateIds
    ?? (await prisma.lessonTemplate.findMany({ select: { id: true }, orderBy: { id: 'asc' } })).map((t) => t.id)
  for (const id of programIds) await convertProgram(id, mode, result)
  for (const id of templateIds) await convertTemplate(id, mode, result)
  if (mode === 'restore') await reportGone(result)
  return result
}

async function main() {
  const args = process.argv.slice(2)
  const apply = args.includes('--apply')
  const restore = args.includes('--restore')
  if (apply && restore) throw new Error('Pass --apply or --restore, not both')
  const mode: ConvertMode = apply ? 'apply' : restore ? 'restore' : 'dry-run'
  console.log(`Bible flow conversion: ${mode}${mode === 'dry-run' ? ' (nothing is written; pass --apply to convert)' : ''}`)

  const r = await convertBibleFlow({ mode })
  for (const d of r.documents) {
    const notes = [
      d.dropped.length ? `dropped ${d.dropped.join('/')}` : '',
      d.changedIds.length ? `renamed ids ${d.changedIds.join(',')}` : '',
      d.removedEmpty ? `removed ${d.removedEmpty} empty` : '',
    ].filter(Boolean)
    console.log(`${d.table} ${d.id} ${d.kind} blocks=${d.blocks} ${d.outcome}${notes.length ? ` [${notes.join('; ')}]` : ''}`)
  }
  console.log(`converted ${r.converted}, skipped ${r.skipped}, restored ${r.restored}, left ${r.left}, failed ${r.failed.length}`)
  if (r.failed.length > 0) {
    console.log('Pages that cannot convert (left as canvas):')
    for (const id of r.failed) {
      const d = r.documents.find((x) => x.id === id)
      console.log(`  ${d?.table ?? ''} ${id}: ${d?.outcome ?? ''}`)
    }
  }
  await prisma.$disconnect()
  if (r.failed.length > 0) process.exit(1)
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  main().catch(async (err) => {
    console.error(err)
    await prisma.$disconnect()
    process.exit(1)
  })
}
