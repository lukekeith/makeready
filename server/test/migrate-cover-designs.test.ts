/**
 * cover-designs Task 3 (D9): `migrate:cover-designs` — dry run by default, one transaction per program,
 * every original kept in `activity_document_backups`, `--restore` puts it back only where the page is untouched.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { prisma } from '../src/lib/prisma.js'
import { migrateCoverContent, migrateCoverDesigns } from '../src/scripts/migrate-cover-designs.js'
import { hashLessonContent } from '../src/services/activity-document.js'
import {
  createContentWorld, customizeForEnrollment, destroyContentWorld, seedEnrolledProgram, type ContentWorld,
} from './helpers/content-world.js'

vi.setConfig({ testTimeout: 30_000, hookTimeout: 30_000 })

let w: ContentWorld
let backupIds: string[] = []
let programIds: string[] = []
let rowIds: { published: string; draft: string; groupOwned: string }
let versionIds: { published: string; draft: string; groupOwned: string }

const cover = (theme: string) => ({
  schemaVersion: 1, kind: 'cover', background: { color: '#0E4A4D' },
  content: {
    type: 'cover', theme,
    eyebrow: { text: 'WEEK ONE', font: 'serif' }, title: { size: 40 }, subtitle: { text: 'Sub' },
  },
  actions: [], chrome: { topAction: 'none' }, fallback: { title: 'x', body: 'y' },
})

const activity = (versionId: string, position: number, theme: string) =>
  prisma.contentActivity.create({
    data: { lessonVersionId: versionId, activityKey: `cover-${position}-${theme}`, position, kind: 'cover', title: 'Cover', document: cover(theme) as any },
  })

const recomputed = async (versionId: string) => {
  const v = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: versionId }, include: { activities: true } })
  return hashLessonContent({ title: v.title ?? '', activities: v.activities })
}
const hashOf = async (versionId: string) => (await prisma.lessonVersion.findUniqueOrThrow({ where: { id: versionId } })).contentHash
const documentOf = async (id: string) => (await prisma.contentActivity.findUniqueOrThrow({ where: { id } })).document as any

async function seed() {
  const s = await seedEnrolledProgram(w, { lessons: 1 })
  programIds = [w.programId]
  const published = s.versionIds[0]
  const publishedRow = await activity(published, 2, 'top')
  const draft = await prisma.lessonVersion.create({ data: { lessonId: s.lessonIds[0], number: 2, status: 'DRAFT', title: 'Draft' } })
  const draftRow = await activity(draft.id, 1, 'bottom')
  const group = await customizeForEnrollment(s, 0)
  const groupRow = await activity(group.id, 1, 'middle')
  backupIds = [publishedRow.id, draftRow.id, groupRow.id]
  rowIds = { published: publishedRow.id, draft: draftRow.id, groupOwned: groupRow.id }
  versionIds = { published, draft: draft.id, groupOwned: group.id }
}

beforeEach(async () => {
  w = await createContentWorld()
  await prisma.lessonVersion.delete({ where: { id: w.draftVersionId } })
  await prisma.lesson.delete({ where: { id: w.lessonId } })
  await seed()
})
afterEach(async () => {
  await prisma.activityDocumentBackup.deleteMany({ where: { sourceId: { in: backupIds } } })
  await destroyContentWorld(w)
})

describe('migrateCoverContent', () => {
  it('migrateCoverContent rewrites a legacy cover and leaves a new one alone', () => {
    expect(migrateCoverContent({ type: 'cover', theme: 'top', eyebrow: { text: 'WEEK 1', font: 'serif' }, title: {}, subtitle: { text: 's' } }))
      .toEqual({ type: 'cover', theme: 'numeral', eyebrow: { font: 'serif', visible: true, format: 'day' }, title: {}, subtitle: { text: 's', visible: true } })
    expect(migrateCoverContent({ type: 'cover', theme: 'bottom', eyebrow: { text: null }, title: {}, subtitle: { text: '' } })!.theme).toBe('band')
    expect(migrateCoverContent({ type: 'cover', theme: 'halo', eyebrow: { visible: false, format: 'year' }, title: {}, subtitle: { text: '', visible: true } })).toBeNull()
  })
})

describe('migrateCoverDesigns', () => {
  it('dry run counts and writes nothing; apply rewrites, backs up and rehashes; a second apply changes nothing', async () => {
    const dry = await migrateCoverDesigns({ mode: 'dry-run', programIds })
    expect(dry.counts.changed).toBe(3)
    expect((await documentOf(rowIds.published)).content.theme).toBe('top')
    const applied = await migrateCoverDesigns({ mode: 'apply', programIds })
    expect(applied.counts.changed).toBe(3)
    expect((await documentOf(rowIds.published)).content.theme).toBe('numeral')
    expect(await prisma.activityDocumentBackup.count({ where: { reason: 'cover-designs', sourceId: { in: backupIds } } })).toBe(3)
    for (const v of Object.values(versionIds)) expect(await hashOf(v)).toBe(await recomputed(v))
    expect((await migrateCoverDesigns({ mode: 'apply', programIds })).counts.changed).toBe(0)
  })

  it("another migration's backup survives", async () => {
    await prisma.activityDocumentBackup.create({
      data: { sourceTable: 'content_activities', sourceId: rowIds.published, kind: 'cover', document: { marker: 'other' }, reason: 'other-migration' },
    })
    await migrateCoverDesigns({ mode: 'apply', programIds })
    const backups = await prisma.activityDocumentBackup.findMany({ where: { sourceId: rowIds.published }, orderBy: { reason: 'asc' } })
    expect(backups.map((b) => b.reason)).toEqual(['cover-designs', 'other-migration'])
    expect(backups[1].document).toEqual({ marker: 'other' })
  })

  it('apply leaves updatedAt alone', async () => {
    const before = await prisma.contentActivity.findUniqueOrThrow({ where: { id: rowIds.published } })
    await migrateCoverDesigns({ mode: 'apply', programIds })
    const after = await prisma.contentActivity.findUniqueOrThrow({ where: { id: rowIds.published } })
    expect(after.updatedAt).toEqual(before.updatedAt)
  })

  it('restore puts the original back', async () => {
    await migrateCoverDesigns({ mode: 'apply', programIds })
    await migrateCoverDesigns({ mode: 'restore', programIds })
    expect((await documentOf(rowIds.draft)).content.eyebrow.text).toBe('WEEK ONE')
  })

  it('restore skips a page edited since the migration', async () => {
    await migrateCoverDesigns({ mode: 'apply', programIds })
    const edited = await documentOf(rowIds.groupOwned)
    edited.content.subtitle.text = 'Edited since'
    await prisma.contentActivity.update({ where: { id: rowIds.groupOwned }, data: { document: edited } })
    const r = await migrateCoverDesigns({ mode: 'restore', programIds })
    expect(r.counts.restored).toBe(2)
    expect((await documentOf(rowIds.groupOwned)).content.subtitle.text).toBe('Edited since')
    expect((await documentOf(rowIds.published)).content.theme).toBe('top')
  })

  it('apply together with restore throws', async () => {
    const { parseCoverArgs } = await import('../src/scripts/migrate-cover-designs.js')
    expect(() => parseCoverArgs(['--apply', '--restore'])).toThrow()
    expect(parseCoverArgs([])).toBe('dry-run')
  })
})
