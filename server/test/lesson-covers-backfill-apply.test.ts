/**
 * lesson-covers-everywhere Task 6 (D2, D3, D4, D6, D9, D11, D13, D14): `applyProgram` gives a program's lesson versions
 * their cover and title under the program and version locks, logging every change first.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { prisma } from '../src/lib/prisma.js'
import { hashLessonContent } from '../src/services/activity-document.js'
import { applyProgram } from '../src/services/lesson-covers-backfill.js'
import { MAKEREADY_ORG_ID } from '../src/services/makeready-library.js'
import {
  createContentWorld, createMedia, customizeForEnrollment, destroyContentWorld, seedEnrolledProgram,
  type ContentWorld, type EnrolledProgram,
} from './helpers/content-world.js'

vi.setConfig({ testTimeout: 30_000, hookTimeout: 30_000 })

let w: ContentWorld
let s: EnrolledProgram
let mediaId: string
let draftId: string
let copyDraftId = ''
let groupId: string

const existingCoverDocument = {
  schemaVersion: 1, kind: 'cover', background: { color: '#221D4F' },
  content: { type: 'cover', theme: 'numeral', eyebrow: { font: 'serif', visible: true, format: 'day' }, title: {}, subtitle: { text: 'Mine', visible: true } },
  actions: [], chrome: { topAction: 'none' }, fallback: { title: 'Day 1', body: 'Update the app to see this.' },
}

/** A lesson holds one draft, so the exact copy of the published version replaces the "Day 1" draft. */
async function replaceDraftWithCopyOfPublished() {
  const published = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: s.versionIds[0] }, include: { activities: true } })
  await prisma.lessonVersion.delete({ where: { id: draftId } })
  const copy = await prisma.lessonVersion.create({
    data: {
      lessonId: s.lessonIds[0], number: 3, status: 'DRAFT', title: published.title, contentHash: published.contentHash,
      estimatedSeconds: published.estimatedSeconds,
    },
  })
  copyDraftId = copy.id
  await prisma.contentActivity.createMany({
    data: published.activities.map((a) => ({
      lessonVersionId: copyDraftId, activityKey: a.activityKey, position: a.position, kind: a.kind, title: a.title,
      document: a.document as any, estimatedSeconds: a.estimatedSeconds,
    })),
  })
}

beforeEach(async () => {
  copyDraftId = ''
  w = await createContentWorld()
  await prisma.lessonVersion.delete({ where: { id: w.draftVersionId } })
  await prisma.lesson.delete({ where: { id: w.lessonId } })
  s = await seedEnrolledProgram(w, { lessons: 1, text: 'The grace of God' })
  mediaId = (await createMedia(MAKEREADY_ORG_ID)).id
  const published = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: s.versionIds[0] }, include: { activities: true } })
  const draft = await prisma.lessonVersion.create({ data: { lessonId: s.lessonIds[0], number: 2, status: 'DRAFT', title: 'Day 1' } })
  draftId = draft.id
  await prisma.contentActivity.create({
    data: { lessonVersionId: draftId, activityKey: 'draft-text', position: 1, kind: 'text', title: 'Text', document: published.activities[0].document as any },
  })
  groupId = (await customizeForEnrollment(s, 0)).id
})
afterEach(async () => {
  await prisma.lessonCoverBackfillChange.deleteMany({ where: { lessonVersionId: { in: [draftId, copyDraftId, groupId, s.versionIds[0]].filter(Boolean) } } })
  await destroyContentWorld(w)
})

describe('applyProgram', () => {
  it('apply covers draft, published and group versions with one key, one design and the new title', async () => {
    const r = await applyProgram(s.programId, [{ lessonId: s.lessonIds[0], title: 'Grace Upon Grace', designId: 'halo', mediaId }])
    expect(r.covers).toBe(3)
    const covers = await prisma.contentActivity.findMany({ where: { kind: 'cover', lessonVersion: { lessonId: s.lessonIds[0] } } })
    expect(covers).toHaveLength(3)
    expect(new Set(covers.map((c) => c.activityKey)).size).toBe(1)
    expect(covers.every((c) => c.position === 0 && (c.document as any).content.theme === 'halo')).toBe(true)
    const draft = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: draftId } })
    expect(draft.title).toBe('Grace Upon Grace')
    expect((covers.find((c) => c.lessonVersionId === draftId)!.document as any).fallback.title).toBe('Grace Upon Grace')
    expect(await prisma.mediaUsage.count({ where: { resourceId: covers[0].activityKey } })).toBeGreaterThan(0)
  })

  it('an untouched draft still hashes equal to its published version and keeps its updatedAt', async () => {
    await replaceDraftWithCopyOfPublished()
    const before = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: copyDraftId } })
    await applyProgram(s.programId, [{ lessonId: s.lessonIds[0], title: null, designId: 'vine', mediaId: null }])
    const [draft, published] = await Promise.all([copyDraftId, s.versionIds[0]].map((id) => prisma.lessonVersion.findUniqueOrThrow({ where: { id }, include: { activities: true } })))
    expect(draft.contentHash).toBe(published.contentHash)
    expect(draft.contentHash).toBe(hashLessonContent({ title: draft.title ?? '', activities: draft.activities }))
    expect(draft.estimatedSeconds).toBe((before.estimatedSeconds ?? 0) + 3)
    expect(draft.updatedAt).toEqual(before.updatedAt)
  })

  it('a covered version keeps its cover and only its fallback follows a new title; a real title is never changed', async () => {
    await prisma.lessonVersion.update({ where: { id: s.versionIds[0] }, data: { title: 'Named By Leader' } })
    const existing = await prisma.contentActivity.create({
      data: { lessonVersionId: draftId, activityKey: 'existing-cover', position: 0, kind: 'cover', title: 'Cover sheet', document: existingCoverDocument as any },
    })
    await applyProgram(s.programId, [{ lessonId: s.lessonIds[0], title: 'Grace Upon Grace', designId: 'halo', mediaId }])
    const kept = await prisma.contentActivity.findUniqueOrThrow({ where: { id: existing.id } })
    expect(kept.document).toEqual({ ...existingCoverDocument, fallback: { title: 'Grace Upon Grace', body: 'Update the app to see this.' } })
    expect((await prisma.lessonVersion.findUniqueOrThrow({ where: { id: s.versionIds[0] } })).title).toBe('Named By Leader')
  })

  it('every change is logged before it is made', async () => {
    await applyProgram(s.programId, [{ lessonId: s.lessonIds[0], title: 'Grace Upon Grace', designId: 'vine', mediaId: null }])
    const log = await prisma.lessonCoverBackfillChange.findMany({ where: { lessonVersionId: draftId } })
    const cover = await prisma.contentActivity.findFirstOrThrow({ where: { lessonVersionId: draftId, kind: 'cover' } })
    expect(log.map((c) => [c.kind, c.activityId, c.previousTitle, c.newTitle]).sort()).toEqual([
      ['cover', cover.id, null, null], ['title', null, 'Day 1', 'Grace Upon Grace'],
    ])
  })

  it('a version that gained a cover or a real title since planning is skipped', async () => {
    const choices = [{ lessonId: s.lessonIds[0], title: 'Grace Upon Grace', designId: 'vine', mediaId: null }]
    await prisma.lessonVersion.update({ where: { id: draftId }, data: { title: 'Leader Wrote This' } })
    const r = await applyProgram(s.programId, choices)
    expect((await prisma.lessonVersion.findUniqueOrThrow({ where: { id: draftId } })).title).toBe('Leader Wrote This')
    expect(r.skipped).toBeGreaterThan(0)
    const again = await applyProgram(s.programId, choices)
    expect(again.covers).toBe(0)
  })
})
