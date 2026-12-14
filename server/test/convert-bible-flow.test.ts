/**
 * activity-preview-edit Task 5 (D14, D19, D20): `convert:bible-flow` — dry run by default, one transaction per program,
 * every original kept in `activity_document_backups`, `--restore` puts it back only where the page is untouched.
 */
import { readFileSync } from 'node:fs'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { prisma } from '../src/lib/prisma.js'
import { convertBibleFlow } from '../src/scripts/convert-bible-flow.js'
import { hashLessonContent } from '../src/services/activity-document.js'
import { publishProgram } from '../src/services/program-publish.service.js'
import {
  createContentWorld, customizeForEnrollment, destroyContentWorld, seedEnrolledProgram, type ContentWorld,
} from './helpers/content-world.js'

vi.setConfig({ testTimeout: 30_000, hookTimeout: 30_000 })

const cases: { name: string; input: any; expected: any }[] = JSON.parse(
  readFileSync(new URL('./fixtures/bible-flow-conversion-cases.json', import.meta.url), 'utf8'),
)
const CASE = cases.find((c) => c.name === 'legacy')!
const FLOW = cases.find((c) => c.name === 'owner example')!.expected
const TEXT_PAGE = {
  schemaVersion: 1, kind: 'text', background: { color: '#0E4A4D' },
  content: { type: 'canvas', verticalAnchor: 'center', objects: [] },
  actions: [], chrome: { topAction: 'none' }, fallback: { title: 'x', body: 'y' },
}

let w: ContentWorld
let templateId: string
let backupIds: string[] = []

interface Seeded {
  scope: { programIds: string[]; templateIds: string[] }
  /** The five canvas Bible rows: published, draft, group-owned, soft-deleted lesson, template. */
  rowIds: { published: string; draft: string; groupOwned: string; deleted: string; template: string }
  versionIds: { published: string; draft: string; groupOwned: string; deleted: string }
}

const activity = (versionId: string, position: number, kind: string, document: unknown) =>
  prisma.contentActivity.create({
    data: { lessonVersionId: versionId, activityKey: `k-${position}-${kind}`, position, kind, title: kind === 'bible' ? 'Bible' : 'Text', document: document as any },
  })

const recomputed = async (versionId: string) => {
  const v = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: versionId }, include: { activities: true } })
  return hashLessonContent({ title: v.title ?? '', activities: v.activities })
}
const hashOf = async (versionId: string) => (await prisma.lessonVersion.findUniqueOrThrow({ where: { id: versionId } })).contentHash
const documentOf = async (id: string) => {
  const row = await prisma.contentActivity.findUnique({ where: { id } })
    ?? await prisma.lessonTemplateActivity.findUniqueOrThrow({ where: { id } })
  return row.document as any
}
const outcomeOf = (r: Awaited<ReturnType<typeof convertBibleFlow>>, id: string) => r.documents.find((d) => d.id === id)?.outcome

async function seed(): Promise<Seeded> {
  const s = await seedEnrolledProgram(w, { lessons: 1 })
  const published = s.versionIds[0]
  const publishedRow = await activity(published, 2, 'bible', CASE.input)
  const publishedVersion = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: published }, include: { activities: true } })
  await prisma.lessonVersion.update({
    where: { id: published },
    data: { contentHash: hashLessonContent({ title: publishedVersion.title ?? '', activities: publishedVersion.activities }) },
  })

  // The draft holds exactly what the published version holds, so a publish after conversion must find no change.
  const draft = await prisma.lessonVersion.create({
    data: { lessonId: s.lessonIds[0], number: 2, status: 'DRAFT', title: publishedVersion.title },
  })
  let draftBibleId = ''
  for (const a of publishedVersion.activities.sort((x, y) => x.position - y.position)) {
    const copy = await prisma.contentActivity.create({
      data: { lessonVersionId: draft.id, activityKey: a.activityKey, position: a.position, kind: a.kind, title: a.title, document: a.document as any },
    })
    if (a.id === publishedRow.id) draftBibleId = copy.id
  }

  const group = await customizeForEnrollment(s, 0)
  const groupRow = await activity(group.id, 1, 'bible', CASE.input)
  await activity(group.id, 2, 'bible', FLOW)
  const groupFull = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: group.id }, include: { activities: true } })
  await prisma.lessonVersion.update({
    where: { id: group.id },
    data: { contentHash: hashLessonContent({ title: groupFull.title ?? '', activities: groupFull.activities }) },
  })

  const deletedLesson = await prisma.lesson.create({ data: { programId: w.programId, position: 9, deletedAt: new Date() } })
  const deletedVersion = await prisma.lessonVersion.create({
    data: { lessonId: deletedLesson.id, number: 1, status: 'PUBLISHED', title: 'Gone', publishedAt: new Date() },
  })
  const deletedRow = await activity(deletedVersion.id, 1, 'bible', CASE.input)
  await activity(deletedVersion.id, 2, 'text', TEXT_PAGE)

  const template = await prisma.lessonTemplate.create({ data: { name: `Convert ${w.programId}`, creatorId: w.leader.userId, organizationId: w.orgId } })
  templateId = template.id
  const templateRow = await prisma.lessonTemplateActivity.create({
    data: { templateId, orderNumber: 1, title: 'Bible', kind: 'bible', document: CASE.input },
  })

  backupIds = [publishedRow.id, draftBibleId, groupRow.id, deletedRow.id, templateRow.id]
  return {
    scope: { programIds: [w.programId], templateIds: [templateId] },
    rowIds: { published: publishedRow.id, draft: draftBibleId, groupOwned: groupRow.id, deleted: deletedRow.id, template: templateRow.id },
    versionIds: { published, draft: draft.id, groupOwned: group.id, deleted: deletedVersion.id },
  }
}

const documentsOf = async (scope: Seeded['scope']) => {
  const rows = await prisma.contentActivity.findMany({
    where: { kind: 'bible', lessonVersion: { lesson: { programId: { in: scope.programIds } } } },
    orderBy: { id: 'asc' },
  })
  const templates = await prisma.lessonTemplateActivity.findMany({
    where: { kind: 'bible', templateId: { in: scope.templateIds } }, orderBy: { id: 'asc' },
  })
  return [...rows, ...templates].map((r) => ({ id: r.id, document: r.document }))
}
const backupCount = () => prisma.activityDocumentBackup.count({ where: { sourceId: { in: backupIds } } })

beforeEach(async () => {
  w = await createContentWorld()
  await prisma.lessonVersion.delete({ where: { id: w.draftVersionId } })
  await prisma.lesson.delete({ where: { id: w.lessonId } })
})
afterEach(async () => {
  await prisma.activityDocumentBackup.deleteMany({ where: { sourceId: { in: backupIds } } })
  if (templateId) await prisma.lessonTemplate.deleteMany({ where: { id: templateId } })
  templateId = ''
  backupIds = []
  await destroyContentWorld(w)
})

describe('convertBibleFlow', () => {
  it('a dry run writes nothing and reports what would be dropped', async () => {
    const { scope } = await seed()
    const before = await documentsOf(scope)
    const hashes = await prisma.lessonVersion.findMany({ where: { lesson: { programId: w.programId } }, select: { id: true, contentHash: true }, orderBy: { id: 'asc' } })
    const r = await convertBibleFlow({ mode: 'dry-run', ...scope })
    expect(r).toMatchObject({ converted: 5, skipped: 1, left: 5, failed: [] })
    expect(await documentsOf(scope)).toEqual(before)
    expect(await prisma.activityDocumentBackup.count({ where: { sourceId: { in: backupIds } } })).toBe(0)
    expect(await prisma.lessonVersion.findMany({ where: { lesson: { programId: w.programId } }, select: { id: true, contentHash: true }, orderBy: { id: 'asc' } })).toEqual(hashes)
    expect(r.documents).toHaveLength(5)
    expect(r.documents[0]).toMatchObject({ kind: 'bible', blocks: CASE.expected.content.blocks.length, outcome: 'would convert' })
    expect(r.documents.map((d) => d.table).sort()).toEqual(
      ['content_activities', 'content_activities', 'content_activities', 'content_activities', 'lesson_template_activities'],
    )
  })

  it('apply converts both tables, backs them up, and publish then sees no change', async () => {
    const { scope, rowIds, versionIds } = await seed()
    const r = await convertBibleFlow({ mode: 'apply', ...scope })
    expect(r).toMatchObject({ converted: 5, left: 0 })
    expect(await backupCount()).toBe(5)
    expect(await documentOf(rowIds.published)).toEqual(CASE.expected)
    expect(await documentOf(rowIds.template)).toEqual(CASE.expected)
    expect(await hashOf(versionIds.published)).toBe(await recomputed(versionIds.published))
    expect(await hashOf(versionIds.groupOwned)).toBe(await recomputed(versionIds.groupOwned))
    expect(await hashOf(versionIds.draft)).toBe('')
    expect((await convertBibleFlow({ mode: 'apply', ...scope })).converted).toBe(0)
    const publish = await publishProgram(w.leader.userId, w.programId)
    expect(publish.programVersion).toBeNull()
  })

  it('apply leaves updatedAt alone and the backup holds the original', async () => {
    const { scope, rowIds } = await seed()
    const before = await prisma.contentActivity.findUniqueOrThrow({ where: { id: rowIds.published } })
    await convertBibleFlow({ mode: 'apply', ...scope })
    const after = await prisma.contentActivity.findUniqueOrThrow({ where: { id: rowIds.published } })
    expect(after.updatedAt).toEqual(before.updatedAt)
    const backup = await prisma.activityDocumentBackup.findUniqueOrThrow({
      where: { sourceTable_sourceId_reason: { sourceTable: 'content_activities', sourceId: rowIds.published, reason: 'bible-flow' } },
    })
    expect(backup).toMatchObject({ kind: 'bible', reason: 'bible-flow', document: CASE.input })
  })

  it("restore leaves another migration's backup", async () => {
    const { scope, rowIds } = await seed()
    await convertBibleFlow({ mode: 'apply', ...scope })
    await prisma.activityDocumentBackup.create({
      data: { sourceTable: 'content_activities', sourceId: rowIds.published, kind: 'bible', document: { marker: 'other' }, reason: 'other-migration' },
    })
    await convertBibleFlow({ mode: 'restore', ...scope })
    const left = await prisma.activityDocumentBackup.findMany({ where: { sourceId: rowIds.published } })
    expect(left.map((b) => b.reason)).toEqual(['other-migration'])
  })

  it('restore returns originals and skips edited and deleted rows', async () => {
    const { scope, rowIds, versionIds } = await seed()
    await convertBibleFlow({ mode: 'apply', ...scope })
    const edited = await documentOf(rowIds.groupOwned)
    edited.content.blocks[0].text = 'Edited since'
    await prisma.contentActivity.update({ where: { id: rowIds.groupOwned }, data: { document: edited } })
    await prisma.contentActivity.delete({ where: { id: rowIds.deleted } })
    const groupHashBefore = await hashOf(versionIds.groupOwned)

    const r = await convertBibleFlow({ mode: 'restore', ...scope })
    expect(r.restored).toBe(3)
    expect(outcomeOf(r, rowIds.groupOwned)).toBe('edited since, skipped')
    expect(outcomeOf(r, rowIds.deleted)).toBe('gone')
    expect(await documentOf(rowIds.published)).toEqual(CASE.input)
    expect(await documentOf(rowIds.template)).toEqual(CASE.input)
    expect(await hashOf(versionIds.published)).toBe(await recomputed(versionIds.published))
    // The group-owned page was skipped, so its version is untouched; a draft never carries a hash.
    expect(await hashOf(versionIds.groupOwned)).toBe(groupHashBefore)
    expect(await hashOf(versionIds.draft)).toBe('')
    // A restored row loses its backup; the two it skipped keep theirs.
    expect(await backupCount()).toBe(2)
  })

  it('a page over the limits is left as canvas and fails the run', async () => {
    const { scope, versionIds } = await seed()
    const objects = Array.from({ length: 41 }, (_, i) => ({
      id: `t${i}`, text: `Line ${i}`, font: 'sans', weight: 400, size: 20, color: '#FFFFFF', alignment: 'left',
      transform: { x: 0, y: i * 10, width: 300, scale: 1, rotation: 0 },
    }))
    const big = await activity(versionIds.deleted, 3, 'bible', { ...CASE.input, content: { ...CASE.input.content, objects } })
    backupIds.push(big.id)
    const r = await convertBibleFlow({ mode: 'apply', ...scope })
    expect(r.failed).toEqual([big.id])
    expect((await documentOf(big.id)).content.type).toBe('canvas')
    expect(r).toMatchObject({ converted: 5, left: 1 })
    expect(await prisma.activityDocumentBackup.count({ where: { sourceId: big.id } })).toBe(0)
    expect(outcomeOf(r, big.id)).toMatch(/^cannot convert/)
  })
})
