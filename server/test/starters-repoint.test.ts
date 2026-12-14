/**
 * starters-from-backgrounds Task 3 (D3, D9, D10): the repoint swaps a starter's media id for its mapped
 * Background's in every document, keeps the original in a backup keyed by reason, and `restore` puts back
 * only what is untouched since and whose starter still exists.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { prisma } from '../src/lib/prisma.js'
import { hashLessonContent } from '../src/services/activity-document.js'
import { repointDocument, repointStarters, STARTERS_REASON } from '../src/services/starters-from-backgrounds.js'
import {
  createContentWorld, customizeForEnrollment, destroyContentWorld, seedEnrolledProgram, type ContentWorld,
} from './helpers/content-world.js'
import { hideBackground, removeStarters, seedMappedBackgrounds, seedStarter } from './helpers/stock-backgrounds.js'

vi.setConfig({ testTimeout: 30_000, hookTimeout: 30_000 })

let w: ContentWorld
let bg: Awaited<ReturnType<typeof seedMappedBackgrounds>>
let ridge: Awaited<ReturnType<typeof seedStarter>>
let lake: Awaited<ReturnType<typeof seedStarter>>
let backupIds: string[] = []
let templateId = ''

const cover = () => ({
  schemaVersion: 1, kind: 'cover',
  background: { color: '#0E4A4D', image: { mediaId: ridge.id, focal: { x: 0.2, y: 0.8 } } },
  content: { type: 'cover', theme: 'halo' },
})

const activity = (versionId: string, position: number) =>
  prisma.contentActivity.create({
    data: { lessonVersionId: versionId, activityKey: `starter-${position}-${versionId}`, position, kind: 'cover', title: 'Cover', document: cover() as any },
  })

const recomputed = async (versionId: string) => {
  const v = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: versionId }, include: { activities: true } })
  return hashLessonContent({ title: v.title ?? '', activities: v.activities })
}
const hashOf = async (versionId: string) => (await prisma.lessonVersion.findUniqueOrThrow({ where: { id: versionId } })).contentHash
const documentOf = async (id: string) => {
  const row = (await prisma.contentActivity.findUnique({ where: { id } })) ?? (await prisma.lessonTemplateActivity.findUniqueOrThrow({ where: { id } }))
  return row.document as any
}

async function seed() {
  const s = await seedEnrolledProgram(w, { lessons: 1 })
  const published = s.versionIds[0]
  const publishedRow = await activity(published, 2)
  const draft = await prisma.lessonVersion.create({ data: { lessonId: s.lessonIds[0], number: 2, status: 'DRAFT', title: 'Draft' } })
  const draftRow = await activity(draft.id, 1)
  const group = await customizeForEnrollment(s, 0)
  const groupRow = await activity(group.id, 1)
  const template = await prisma.lessonTemplate.create({ data: { name: `Starters ${w.programId}`, creatorId: w.leader.userId, organizationId: w.orgId } })
  templateId = template.id
  const templateRow = await prisma.lessonTemplateActivity.create({
    data: { templateId, orderNumber: 1, title: 'Cover', kind: 'cover', document: cover() as any },
  })
  backupIds = [publishedRow.id, draftRow.id, groupRow.id, templateRow.id]
  return {
    rowIds: { published: publishedRow.id, draft: draftRow.id, groupOwned: groupRow.id, template: templateRow.id },
    versionIds: { published, draft: draft.id, groupOwned: group.id },
    scope: { programIds: [w.programId], templateIds: [templateId] },
  }
}

beforeEach(async () => {
  w = await createContentWorld()
  await prisma.lessonVersion.delete({ where: { id: w.draftVersionId } })
  await prisma.lesson.delete({ where: { id: w.lessonId } })
  bg = await seedMappedBackgrounds(['ridge'])
  ridge = await seedStarter('ridge')
  lake = await seedStarter('lake')
  await hideBackground('lake')
})
afterEach(async () => {
  await prisma.activityDocumentBackup.deleteMany({ where: { sourceId: { in: backupIds } } })
  if (templateId) await prisma.lessonTemplate.deleteMany({ where: { id: templateId } })
  templateId = ''
  await removeStarters()
  await destroyContentWorld(w)
})

describe('starters-from-backgrounds repoint', () => {
  it('repointDocument swaps the three slots only', () => {
    const swap = new Map([['s1', 'b1']])
    const doc = (id: string) => ({ kind: 'video', background: { color: '#000', image: { mediaId: id, focal: { x: 0.2, y: 0.8 } } }, content: { posterMediaId: id, presenter: { name: 'A', avatarMediaId: id } } })
    expect(repointDocument(doc('s1'), swap)).toEqual(doc('b1'))
    expect(repointDocument(doc('other'), swap)).toBeNull()
  })

  it('apply rewrites every version and the template', async () => {
    const { rowIds, versionIds, scope } = await seed()
    const before = await prisma.contentActivity.findUniqueOrThrow({ where: { id: rowIds.published } })
    await prisma.activityDocumentBackup.create({ data: { sourceTable: 'content_activities', sourceId: rowIds.published, kind: 'cover', document: { marker: 'covers' }, reason: 'cover-designs' } })

    const poster = { schemaVersion: 1, kind: 'video', background: { color: '#000000' }, content: { type: 'video', posterMediaId: lake.id } }
    const left = await prisma.contentActivity.create({ data: { lessonVersionId: versionIds.draft, activityKey: 'lake-poster', position: 8, kind: 'video', title: 'Video', document: poster } })

    const dry = await repointStarters({ mode: 'dry-run', ...scope })
    expect(dry.documents.filter((d) => d.outcome === 'would repoint')).toHaveLength(4)
    expect((await documentOf(rowIds.published)).background.image.mediaId).toBe(ridge.id)

    const r = await repointStarters({ mode: 'apply', ...scope })
    for (const id of Object.values(rowIds)) {
      expect((await documentOf(id)).background.image).toEqual({ mediaId: bg.ridge.id, focal: { x: 0.2, y: 0.8 } })
      expect(r.documents).toContainEqual(expect.objectContaining({ id, outcome: 'repointed' }))
    }
    for (const v of Object.values(versionIds)) expect(await hashOf(v)).toBe(await recomputed(v))
    expect((await prisma.contentActivity.findUniqueOrThrow({ where: { id: rowIds.published } })).updatedAt).toEqual(before.updatedAt)
    const backups = await prisma.activityDocumentBackup.findMany({ where: { sourceId: rowIds.published }, orderBy: { reason: 'asc' } })
    expect(backups.map((b) => b.reason)).toEqual(['cover-designs', STARTERS_REASON])
    const usage = await prisma.mediaUsage.findMany({ where: { resourceId: before.activityKey } })
    expect(usage.map((u) => u.mediaId)).toEqual([bg.ridge.id])
    expect((await documentOf(left.id)).content.posterMediaId).toBe(lake.id)
    expect(r.documents).toContainEqual({ table: 'content_activities', id: left.id, outcome: 'left: background missing' })
    expect(r.missingKeys).toEqual(['11-moonwater'])
    expect((await repointStarters({ mode: 'apply', ...scope })).documents.filter((d) => d.outcome === 'repointed')).toEqual([])
  })

  it('restore puts back only what is untouched', async () => {
    const { rowIds, scope } = await seed()
    await repointStarters({ mode: 'apply', ...scope })
    const edited = { ...(await documentOf(rowIds.draft)), background: { color: '#FFFFFF' } }
    await prisma.contentActivity.update({ where: { id: rowIds.draft }, data: { document: edited } })
    let r = await repointStarters({ mode: 'restore', programIds: scope.programIds, templateIds: [] })
    expect(r.documents).toContainEqual({ table: 'content_activities', id: rowIds.published, outcome: 'restored' })
    expect(r.documents).toContainEqual({ table: 'content_activities', id: rowIds.draft, outcome: 'not restorable: edited since' })
    expect((await documentOf(rowIds.published)).background.image.mediaId).toBe(ridge.id)
    await prisma.media.delete({ where: { id: ridge.id } })
    r = await repointStarters({ mode: 'restore', programIds: [], templateIds: scope.templateIds })
    expect(r.documents).toContainEqual({ table: 'lesson_template_activities', id: rowIds.template, outcome: 'not restorable: starter gone' })
    expect(await prisma.activityDocumentBackup.count({ where: { reason: STARTERS_REASON, sourceId: { in: [rowIds.draft, rowIds.template] } } })).toBe(2)
  })
})
