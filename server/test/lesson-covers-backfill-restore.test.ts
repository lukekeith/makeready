/**
 * lesson-covers-everywhere Task 7 (D3, D9, D11, D13): `restoreBackfill` undoes what `applyProgram` wrote and
 * leaves, and reports, whatever a leader changed since.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { prisma } from '../src/lib/prisma.js'
import { hashLessonContent } from '../src/services/activity-document.js'
import { applyProgram, restoreBackfill } from '../src/services/lesson-covers-backfill.js'
import {
  createContentWorld, destroyContentWorld, seedEnrolledProgram,
  type ContentWorld, type EnrolledProgram,
} from './helpers/content-world.js'

vi.setConfig({ testTimeout: 30_000, hookTimeout: 30_000 })

let w: ContentWorld
let s: EnrolledProgram
let draftId: string

beforeEach(async () => {
  w = await createContentWorld()
  await prisma.lessonVersion.delete({ where: { id: w.draftVersionId } })
  await prisma.lesson.delete({ where: { id: w.lessonId } })
  s = await seedEnrolledProgram(w, { lessons: 1, text: 'The grace of God' })
  const published = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: s.versionIds[0] }, include: { activities: true } })
  const draft = await prisma.lessonVersion.create({ data: { lessonId: s.lessonIds[0], number: 2, status: 'DRAFT', title: 'Day 1' } })
  draftId = draft.id
  await prisma.contentActivity.create({
    data: { lessonVersionId: draftId, activityKey: 'draft-text', position: 1, kind: 'text', title: 'Text', document: published.activities[0].document as any },
  })
})
afterEach(async () => {
  await prisma.lessonCoverBackfillChange.deleteMany({ where: { lessonVersionId: { in: [draftId, s.versionIds[0]] } } })
  await destroyContentWorld(w)
})

describe('restoreBackfill', () => {
  it('restore removes untouched covers and puts titles back, hashes as before', async () => {
    const order = { orderBy: { position: 'asc' as const } }
    const before = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: draftId }, include: { activities: order } })
    await applyProgram(s.programId, [{ lessonId: s.lessonIds[0], title: 'Grace Upon Grace', designId: 'vine', mediaId: null }])
    const r = await restoreBackfill({ programId: s.programId })
    expect(r.left).toEqual([])
    const after = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: draftId }, include: { activities: order } })
    expect(after.title).toBe('Day 1')
    expect(after.activities.map((a) => [a.id, a.position])).toEqual(before.activities.map((a) => [a.id, a.position]))
    expect(after.contentHash).toBe(hashLessonContent({ title: 'Day 1', activities: before.activities }))
    expect(await prisma.lessonCoverBackfillChange.count({ where: { lessonVersionId: draftId } })).toBe(0)
  })

  it('restore leaves a cover or title a leader changed since, and reports it', async () => {
    await applyProgram(s.programId, [{ lessonId: s.lessonIds[0], title: 'Grace Upon Grace', designId: 'vine', mediaId: null }])
    const cover = await prisma.contentActivity.findFirstOrThrow({ where: { lessonVersionId: draftId, kind: 'cover' } })
    await prisma.contentActivity.update({ where: { id: cover.id }, data: { title: 'Cover sheet' } }) // bumps updatedAt
    await prisma.lessonVersion.update({ where: { id: draftId }, data: { title: 'Leader Renamed' } })
    const r = await restoreBackfill({ lessonId: s.lessonIds[0] })
    expect(r.left).toEqual(expect.arrayContaining([
      { lessonVersionId: draftId, kind: 'cover', reason: 'changed since' },
      { lessonVersionId: draftId, kind: 'title', reason: 'changed since' },
    ]))
    expect(await prisma.contentActivity.findUnique({ where: { id: cover.id } })).not.toBeNull()
    expect((await prisma.lessonVersion.findUniqueOrThrow({ where: { id: draftId } })).title).toBe('Leader Renamed')
  })
})
