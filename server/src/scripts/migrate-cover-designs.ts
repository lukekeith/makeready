/**
 * One-time migration of every stored cover to the 18-design shape (cover-designs D9).
 *
 *   theme `top` -> `numeral`, `bottom` -> `band`; `eyebrow.text` removed;
 *   `eyebrow.visible` and `subtitle.visible` set true and `eyebrow.format` set `day` where absent.
 *
 * NEVER RUN AT DEPLOY. The owner runs it by hand AFTER the iPhone release is live (D9, D10): until then the
 * server stores covers exactly as sent and readers apply the defaults, so released builds keep working.
 *
 * DRY RUN BY DEFAULT — nothing is written unless you pass a flag:
 *   (no flag)   report what would change, write nothing
 *   --apply     rewrite; every original goes to activity_document_backups (reason `cover-designs`) first
 *   --restore   put each original back where the page is untouched since the migration
 *
 * Local:        npm run migrate:cover-designs [-- --apply | --restore]
 * Staging/prod: node dist/scripts/migrate-cover-designs.js [--apply | --restore]
 *
 * Scope: content_activities of kind `cover`, every version (draft, published, group-owned). One transaction per
 * program (study_programs row FOR UPDATE, the same lock publish takes, then its version rows). Raw SQL writes keep
 * `updatedAt`; `contentHash` is recomputed on every version it touches. A second --apply changes nothing.
 */

import { isDeepStrictEqual } from 'node:util'
import { fileURLToPath } from 'node:url'
import { prisma } from '../lib/prisma.js'
import { hashLessonContent } from '../services/activity-document.js'

export type CoverMigrationMode = 'dry-run' | 'apply' | 'restore'
type Outcome = 'changed' | 'unchanged' | 'restored'

export interface CoverMigrationResult {
  mode: CoverMigrationMode
  counts: { scanned: number; changed: number; unchanged: number; restored: number }
  documents: { id: string; outcome: Outcome }[]
}

interface Options { mode: CoverMigrationMode; programIds?: string[] }
type Tx = Parameters<Parameters<typeof prisma.$transaction>[0]>[0]
interface Row { id: string; document: any; versionId: string }

const REASON = 'cover-designs'
const LEGACY_THEMES: Record<string, string> = { top: 'numeral', bottom: 'band' }

const plain = (value: unknown) => JSON.parse(JSON.stringify(value))
const isObject = (value: unknown): value is Record<string, any> => typeof value === 'object' && value !== null && !Array.isArray(value)

/** The rewritten cover content, or null when it already has the new shape. Pure. */
export function migrateCoverContent(content: any): any | null {
  if (!isObject(content)) return null
  const { text: _legacyText, ...eyebrow } = isObject(content.eyebrow) ? content.eyebrow : ({} as Record<string, any>)
  if (eyebrow.visible === undefined) eyebrow.visible = true
  if (eyebrow.format === undefined) eyebrow.format = 'day'
  const subtitle = { ...(isObject(content.subtitle) ? content.subtitle : {}) }
  if (subtitle.visible === undefined) subtitle.visible = true
  const next = {
    ...content,
    theme: typeof content.theme === 'string' && content.theme in LEGACY_THEMES ? LEGACY_THEMES[content.theme] : content.theme,
    eyebrow,
    subtitle,
  }
  return isDeepStrictEqual(plain(next), plain(content)) ? null : next
}

const migrateDocument = (document: any): any | null => {
  const content = migrateCoverContent(document?.content)
  return content ? { ...document, content } : null
}

/** SQL write, so `updatedAt` and every other column stay as they were. */
async function writeDocument(tx: Tx, id: string, document: unknown) {
  const json = JSON.stringify(document)
  await tx.$executeRaw`UPDATE content_activities SET document = ${json}::jsonb WHERE id::text = ${id}`
}

async function rehash(tx: Tx, versionIds: Iterable<string>) {
  for (const id of versionIds) {
    const version = await tx.lessonVersion.findUnique({ where: { id }, select: { title: true, activities: true } })
    if (!version) continue
    const hash = hashLessonContent({ title: version.title ?? '', activities: version.activities })
    await tx.$executeRaw`UPDATE lesson_versions SET "contentHash" = ${hash} WHERE id::text = ${id}`
  }
}

function record(result: CoverMigrationResult, id: string, outcome: Outcome) {
  result.documents.push({ id, outcome })
  result.counts[outcome]++
}

async function migrateRows(tx: Tx, mode: CoverMigrationMode, rows: Row[], result: CoverMigrationResult): Promise<Set<string>> {
  const touched = new Set<string>()
  for (const row of rows) {
    result.counts.scanned++
    const next = migrateDocument(row.document)
    if (!next) { record(result, row.id, 'unchanged'); continue }
    record(result, row.id, 'changed')
    if (mode === 'dry-run') continue
    await tx.activityDocumentBackup.upsert({
      where: { sourceTable_sourceId_reason: { sourceTable: 'content_activities', sourceId: row.id, reason: REASON } },
      create: { sourceTable: 'content_activities', sourceId: row.id, kind: 'cover', document: plain(row.document), reason: REASON },
      update: { kind: 'cover', document: plain(row.document) },
    })
    await writeDocument(tx, row.id, next)
    touched.add(row.versionId)
  }
  return touched
}

/** Put originals back where the stored page still equals what the migration produced. */
async function restoreRows(tx: Tx, rows: Row[], result: CoverMigrationResult): Promise<Set<string>> {
  const touched = new Set<string>()
  const backups = await tx.activityDocumentBackup.findMany({
    where: { sourceTable: 'content_activities', sourceId: { in: rows.map((r) => r.id) }, reason: REASON },
  })
  const backupOf = new Map(backups.map((b) => [b.sourceId, b]))
  for (const row of rows) {
    result.counts.scanned++
    const backup = backupOf.get(row.id)
    const expected = backup ? (migrateDocument(backup.document) ?? backup.document) : null
    if (!backup || !isDeepStrictEqual(plain(row.document), plain(expected))) {
      record(result, row.id, 'unchanged')
      continue
    }
    await writeDocument(tx, row.id, backup.document)
    await tx.activityDocumentBackup.delete({ where: { id: backup.id } })
    touched.add(row.versionId)
    record(result, row.id, 'restored')
  }
  return touched
}

async function migrateProgram(programId: string, mode: CoverMigrationMode, result: CoverMigrationResult) {
  await prisma.$transaction(async (tx) => {
    if (mode !== 'dry-run') {
      // The lock publish takes, then every version row of the program in id order; `::text` fits uuid and text id columns.
      await tx.$queryRaw`SELECT id FROM study_programs WHERE id::text = ${programId} FOR UPDATE`
      await tx.$queryRaw`SELECT v.id FROM lesson_versions v JOIN lessons l ON l.id::text = v."lessonId"::text WHERE l."programId"::text = ${programId} ORDER BY v.id FOR UPDATE OF v`
    }
    const found = await tx.contentActivity.findMany({
      where: { kind: 'cover', lessonVersion: { lesson: { programId } } },
      select: { id: true, document: true, lessonVersionId: true },
      orderBy: { id: 'asc' },
    })
    const rows = found.map((r) => ({ id: r.id, document: r.document, versionId: r.lessonVersionId }))
    const touched = mode === 'restore' ? await restoreRows(tx, rows, result) : await migrateRows(tx, mode, rows, result)
    await rehash(tx, touched)
  }, { timeout: 60_000, maxWait: 30_000 })
}

export async function migrateCoverDesigns(opts: Options): Promise<CoverMigrationResult> {
  const { mode } = opts
  const result: CoverMigrationResult = { mode, counts: { scanned: 0, changed: 0, unchanged: 0, restored: 0 }, documents: [] }
  const programIds = opts.programIds
    ?? (await prisma.studyProgram.findMany({ select: { id: true }, orderBy: { id: 'asc' } })).map((p) => p.id)
  for (const id of programIds) await migrateProgram(id, mode, result)
  return result
}

export function parseCoverArgs(args: string[]): CoverMigrationMode {
  const apply = args.includes('--apply')
  const restore = args.includes('--restore')
  if (apply && restore) throw new Error('Pass --apply or --restore, not both')
  return apply ? 'apply' : restore ? 'restore' : 'dry-run'
}

async function main() {
  const mode = parseCoverArgs(process.argv.slice(2))
  console.log(`Cover designs migration: ${mode}${mode === 'dry-run' ? ' (nothing is written; pass --apply to migrate)' : ''}`)
  const r = await migrateCoverDesigns({ mode })
  for (const d of r.documents.filter((x) => x.outcome !== 'unchanged')) console.log(`content_activities ${d.id} cover ${d.outcome}`)
  const c = r.counts
  console.log(`scanned ${c.scanned}, changed ${c.changed}, unchanged ${c.unchanged}, restored ${c.restored}`)
  await prisma.$disconnect()
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  main().catch(async (err) => {
    console.error(err)
    await prisma.$disconnect()
    process.exit(1)
  })
}
