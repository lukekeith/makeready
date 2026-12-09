/**
 * calendar-lesson-edit D1/D6/D10/D12/D19: GET /api/scheduled-lessons/:id/version gives the group its own version
 * of a scheduled lesson on first open.
 */
import { randomUUID } from 'node:crypto'
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import request from 'supertest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { setScheduledLessonTitle } from '../src/services/enrollment-lessons.js'
import { bearer } from './helpers/api-auth.js'
import { createContentWorld, destroyContentWorld, enrollAnotherGroup, seedEnrolledProgram, type ContentUser, type ContentWorld } from './helpers/content-world.js'

describe('the group\'s own version', () => {
  let w: ContentWorld
  beforeAll(async () => { w = await createContentWorld() })
  afterAll(async () => { await destroyContentWorld(w) })

  const open = (actor: ContentUser, scheduleId: string) =>
    request(app).get(`/api/scheduled-lessons/${scheduleId}/version`).set('Authorization', bearer(actor.token))

  it('first open copies the version for the enrollment and leaves the program alone', async () => {
    const s = await seedEnrolledProgram(w, { lessons: 1, text: 'Hello' })
    const other = await enrollAnotherGroup(s)
    const before = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: s.versionIds[0] }, include: { activities: true } })
    const res = await open(w.leader, s.scheduledLessonIds[0])
    expect(res.status).toBe(200)
    expect(Object.keys(res.body).sort()).toEqual(['activities', 'locked', 'media', 'version'])
    expect(res.body.version).toMatchObject({ enrollmentId: s.enrollmentId, status: 'PUBLISHED', number: 2, title: before.title })
    expect(res.body.locked).toBe(false)
    expect(res.body.activities.map((a: any) => [a.activityKey, a.position, a.document])).toEqual(before.activities.map((a) => [a.activityKey, a.position, a.document]))
    const copy = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: res.body.version.id } })
    expect(copy).toMatchObject({ basedOnVersionId: s.versionIds[0], contentHash: before.contentHash, estimatedSeconds: before.estimatedSeconds })
    expect(copy.publishedAt).not.toBeNull()
    expect((await prisma.scheduledLesson.findUniqueOrThrow({ where: { id: s.scheduledLessonIds[0] } })).currentVersionId).toBe(copy.id)
    expect(await prisma.lessonVersion.findUniqueOrThrow({ where: { id: s.versionIds[0] }, include: { activities: true } })).toEqual(before)
    expect((await prisma.scheduledLesson.findUniqueOrThrow({ where: { id: other.scheduledLessonId } })).currentVersionId).toBe(s.versionIds[0])
  })

  it('a second open and a title edit reuse the owned version', async () => {
    const s = await seedEnrolledProgram(w, { lessons: 1 })
    const first = await open(w.leader, s.scheduledLessonIds[0])
    await setScheduledLessonTitle(s.scheduledLessonIds[0], 'Ours')
    const second = await open(w.leader, s.scheduledLessonIds[0])
    expect(second.body.version).toMatchObject({ id: first.body.version.id, title: 'Ours' })
  })

  it('parallel first opens leave one owned version', async () => {
    const s = await seedEnrolledProgram(w, { lessons: 1 })
    const all = await Promise.all(Array.from({ length: 5 }, () => open(w.leader, s.scheduledLessonIds[0])))
    expect(all.every((r) => r.status === 200)).toBe(true)
    expect(new Set(all.map((r) => r.body.version.id)).size).toBe(1)
    expect(await prisma.lessonVersion.count({ where: { enrollmentId: s.enrollmentId } })).toBe(1)
  })

  it('a sent lesson is locked and not copied', async () => {
    const s = await seedEnrolledProgram(w, { lessons: 1 })
    await prisma.scheduledLesson.update({ where: { id: s.scheduledLessonIds[0] }, data: { smsSentAt: new Date() } })
    const res = await open(w.leader, s.scheduledLessonIds[0])
    expect(res.body).toMatchObject({ locked: true, version: { id: s.versionIds[0], enrollmentId: null } })
    expect(await prisma.lessonVersion.count({ where: { enrollmentId: s.enrollmentId } })).toBe(0)
  })

  it('no access, an unknown id and a removed schedule are 404 and copy nothing', async () => {
    const s = await seedEnrolledProgram(w, { lessons: 1 })
    const denied = await open(w.outsider, s.scheduledLessonIds[0])
    expect([denied.status, denied.body.success, denied.body.code]).toEqual([404, false, 'NOT_FOUND'])
    expect((await open(w.leader, randomUUID())).status).toBe(404)
    await prisma.scheduledLesson.update({ where: { id: s.scheduledLessonIds[0] }, data: { removedAt: new Date() } })
    expect((await open(w.leader, s.scheduledLessonIds[0])).status).toBe(404)
    expect(await prisma.lessonVersion.count({ where: { enrollmentId: s.enrollmentId } })).toBe(0)
  })
})
