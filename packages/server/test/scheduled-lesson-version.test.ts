/**
 * calendar-lesson-edit D1/D6/D10/D12/D19: GET /api/scheduled-lessons/:id/version gives the group its own version
 * of a scheduled lesson on first open.
 */
import { randomUUID } from 'node:crypto'
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import request from 'supertest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { hashLessonContent } from '../src/services/activity-document.js'
import { setScheduledLessonTitle } from '../src/services/enrollment-lessons.js'
import { bearer } from './helpers/api-auth.js'
import { createContentWorld, createMedia, destroyContentWorld, enrollAnotherGroup, seedEnrolledProgram, textObject, type ContentUser, type ContentWorld, type EnrolledProgram } from './helpers/content-world.js'

const TEXT_CHANGED = {
  schemaVersion: 1,
  kind: 'text',
  background: { color: '#0E4A4D' },
  content: { type: 'canvas', verticalAnchor: 'center', objects: [textObject('Changed')] },
  actions: [],
  chrome: { topAction: 'none' },
  fallback: { title: 'x', body: 'y' },
}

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
    expect(Object.keys(res.body).sort()).toEqual(['activities', 'lessonTheme', 'locked', 'media', 'version'])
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

  it('the version read carries the owning lesson\'s theme, and null for an unthemed lesson (D40)', async () => {
    const themed = await seedEnrolledProgram(w, { lessons: 1 })
    await prisma.lesson.update({ where: { id: themed.lessonIds[0] }, data: { theme: 'lt-shepherd' } })
    const unthemed = await seedEnrolledProgram(w, { lessons: 1 })
    expect((await open(w.leader, themed.scheduledLessonIds[0])).body.lessonTheme).toBe('lt-shepherd')
    expect((await open(w.leader, unthemed.scheduledLessonIds[0])).body.lessonTheme).toBeNull()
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

describe('writing it', () => {
  let w: ContentWorld
  beforeAll(async () => { w = await createContentWorld() })
  afterAll(async () => { await destroyContentWorld(w) })

  const open = (actor: ContentUser, scheduleId: string) =>
    request(app).get(`/api/scheduled-lessons/${scheduleId}/version`).set('Authorization', bearer(actor.token))
  const read = (actor: ContentUser, versionId: string) =>
    request(app).get(`/api/lesson-versions/${versionId}`).set('Authorization', bearer(actor.token))
  const putDoc = (actor: ContentUser, activityId: string, body: object) =>
    request(app).put(`/api/content-activities/${activityId}`).set('Authorization', bearer(actor.token)).send(body)

  /** POST, PATCH order, PUT, DELETE in that order; the DELETE removes the activity the POST made. */
  async function writes(actor: ContentUser, versionId: string, activityId: string) {
    const auth = bearer(actor.token)
    const created = await request(app).post(`/api/lesson-versions/${versionId}/activities`).set('Authorization', auth)
      .send({ kind: 'text', title: 'Added', document: TEXT_CHANGED })
    const newId: string | undefined = created.body.activity?.id
    const reordered = await request(app).patch(`/api/lesson-versions/${versionId}/activities/order`).set('Authorization', auth)
      .send({ activityIds: [activityId, ...(newId ? [newId] : [])] })
    const replaced = await putDoc(actor, activityId, { document: TEXT_CHANGED })
    const removed = await request(app).delete(`/api/content-activities/${newId ?? activityId}`).set('Authorization', auth)
    return [created, reordered, replaced, removed]
  }

  /** Makes the outsider the seeded group's leader: they manage its enrollment but not the program. */
  const groupLeader = (s: EnrolledProgram) =>
    prisma.group.update({ where: { id: s.groupId }, data: { creatorId: w.outsider.userId } })

  it("a group leader edits the group's version and members' schedule reads it", async () => {
    const s = await seedEnrolledProgram(w, { lessons: 1 })
    await groupLeader(s)
    const own = (await open(w.outsider, s.scheduledLessonIds[0])).body
    const put = await putDoc(w.outsider, own.activities[0].id, { document: TEXT_CHANGED })
    expect(put.status).toBe(200)
    const schedule = await prisma.scheduledLesson.findUniqueOrThrow({ where: { id: s.scheduledLessonIds[0] }, include: { currentVersion: { include: { activities: true } } } })
    expect(schedule.currentVersion!.activities[0].document).toEqual(TEXT_CHANGED)
    expect((await prisma.contentActivity.findFirstOrThrow({ where: { lessonVersionId: s.versionIds[0] } })).document).not.toEqual(TEXT_CHANGED)
    expect((await writes(w.outsider, own.version.id, own.activities[0].id)).map((r) => r.status)).toEqual([201, 200, 200, 200])
  })

  it("a group leader saves a copied activity that names the program's image and video, and only new ids are checked", async () => {
    const s = await seedEnrolledProgram(w, { lessons: 1 })
    const image = await createMedia(w.orgId)
    const otherImage = await createMedia(w.orgId)
    const videoId = randomUUID()
    await createMedia(w.orgId, { videoId })
    const named = {
      ...TEXT_CHANGED,
      background: { color: '#0E4A4D', image: { mediaId: image.id, focal: { x: 0.5, y: 0.5 } } },
    }
    const videoDoc = { ...TEXT_CHANGED, kind: 'video', content: { type: 'video', videoId } }
    const base = (await open(w.leader, s.scheduledLessonIds[0])).body
    const first = await putDoc(w.leader, base.activities[0].id, { document: named })
    expect(first.status).toBe(200)
    const vid = await request(app).post(`/api/lesson-versions/${base.version.id}/activities`).set('Authorization', bearer(w.leader.token))
      .send({ kind: 'video', title: 'V', document: videoDoc })
    expect(vid.status).toBe(201)
    await groupLeader(s)
    const edited = { ...named, content: { ...named.content, objects: [textObject('Edited')] } }
    expect((await putDoc(w.outsider, base.activities[0].id, { document: edited })).status).toBe(200)
    expect((await putDoc(w.outsider, vid.body.activity.id, { title: 'Renamed', document: videoDoc })).status).toBe(200)
    const swapped = { ...named, background: { color: '#0E4A4D', image: { mediaId: otherImage.id, focal: { x: 0.5, y: 0.5 } } } }
    const refused = await putDoc(w.outsider, base.activities[0].id, { document: swapped })
    expect([refused.status, refused.body.code]).toEqual([400, 'VALIDATION'])
  })

  it('a sent lesson refuses every write with 409 LOCKED', async () => {
    const s = await seedEnrolledProgram(w, { lessons: 1 })
    const own = (await open(w.leader, s.scheduledLessonIds[0])).body
    await prisma.scheduledLesson.update({ where: { id: s.scheduledLessonIds[0] }, data: { smsSentAt: new Date() } })
    const res = await writes(w.leader, own.version.id, own.activities[0].id)
    expect(res.map((r) => [r.status, r.body.code])).toEqual(Array(4).fill([409, 'LOCKED']))
    expect((await prisma.contentActivity.findMany({ where: { lessonVersionId: own.version.id } })).map((a) => a.id)).toEqual([own.activities[0].id])
  })

  it("a leader of only the group reads the program's version but cannot write it", async () => {
    const s = await seedEnrolledProgram(w, { lessons: 1 })
    expect((await read(w.outsider, s.versionIds[0])).status).toBe(404)
    await groupLeader(s)
    const res = await read(w.outsider, s.versionIds[0])
    expect([res.status, res.body.version.enrollmentId]).toEqual([200, null])
    expect((await writes(w.outsider, s.versionIds[0], res.body.activities[0].id)).map((r) => [r.status, r.body.code])).toEqual(Array(4).fill([404, 'NOT_FOUND']))
    expect((await prisma.scheduledLesson.findUniqueOrThrow({ where: { id: s.scheduledLessonIds[0] } })).currentVersionId).toBe(s.versionIds[0])
  })

  it('NOT_DRAFT still guards a published program version and a group version the caller only reads', async () => {
    const s = await seedEnrolledProgram(w, { lessons: 1 })
    const program = (await read(w.leader, s.versionIds[0])).body
    expect((await writes(w.leader, s.versionIds[0], program.activities[0].id)).map((r) => r.body.code)).toEqual(Array(4).fill('NOT_DRAFT'))
    const own = (await open(w.leader, s.scheduledLessonIds[0])).body
    await prisma.studyProgram.update({ where: { id: w.programId }, data: { creatorId: w.outsider.userId } })
    try {
      expect((await writes(w.outsider, own.version.id, own.activities[0].id)).map((r) => [r.status, r.body.code])).toEqual(Array(4).fill([409, 'NOT_DRAFT']))
    } finally {
      await prisma.studyProgram.update({ where: { id: w.programId }, data: { creatorId: w.leader.userId } })
    }
  })
})

const POLL_DOC = {
  schemaVersion: 1, kind: 'poll', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
  fallback: { title: 'Poll', body: '' },
  content: { type: 'poll', prompt: { text: 'Q' }, options: [], multiple: false, responseRequired: true, showResults: true },
}
const WRITE_DOC = {
  schemaVersion: 1, kind: 'write', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
  fallback: { title: 'Write', body: '' },
  content: { type: 'write', prompt: { text: 'Q' }, responseRequired: true },
}

describe('its answers and minutes', () => {
  let w: ContentWorld
  beforeAll(async () => { w = await createContentWorld() })
  afterAll(async () => { await destroyContentWorld(w) })

  const open = (actor: ContentUser, scheduleId: string) =>
    request(app).get(`/api/scheduled-lessons/${scheduleId}/version`).set('Authorization', bearer(actor.token))
  const read = (actor: ContentUser, versionId: string) =>
    request(app).get(`/api/lesson-versions/${versionId}`).set('Authorization', bearer(actor.token))
  const putDoc = (actor: ContentUser, id: string, body: object) =>
    request(app).put(`/api/content-activities/${id}`).set('Authorization', bearer(actor.token)).send(body)
  const post = (actor: ContentUser, versionId: string, body: object) =>
    request(app).post(`/api/lesson-versions/${versionId}/activities`).set('Authorization', bearer(actor.token)).send(body)
  const del = (actor: ContentUser, id: string) =>
    request(app).delete(`/api/content-activities/${id}`).set('Authorization', bearer(actor.token))
  const order = (actor: ContentUser, versionId: string, activityIds: string[]) =>
    request(app).patch(`/api/lesson-versions/${versionId}/activities/order`).set('Authorization', bearer(actor.token)).send({ activityIds })

  /** A poll or write on lesson 0's published version, answered once by each of two groups. */
  async function seedAnswered(kind: 'poll' | 'write') {
    const s = await seedEnrolledProgram(w, { lessons: 1 })
    const other = await enrollAnotherGroup(s)
    const key = `q-${randomUUID()}`
    await prisma.contentActivity.create({
      data: { lessonVersionId: s.versionIds[0], activityKey: key, position: 5, kind, title: 'Q', document: kind === 'poll' ? POLL_DOC : WRITE_DOC, estimatedSeconds: 5 },
    })
    const answer = (scheduledLessonId: string, memberId: string) => kind === 'poll'
      ? prisma.pollResponse.create({ data: { memberId, scheduledLessonId, activityKey: key, optionId: 'o1' } })
      : prisma.writeResponse.create({ data: { memberId, scheduledLessonId, activityKey: key, body: 'my answer' } })
    const count = (scheduledLessonId: string) => kind === 'poll'
      ? prisma.pollResponse.count({ where: { activityKey: key, scheduledLessonId } })
      : prisma.writeResponse.count({ where: { activityKey: key, scheduledLessonId } })
    const clear = (scheduledLessonId: string) => kind === 'poll'
      ? prisma.pollResponse.deleteMany({ where: { activityKey: key, scheduledLessonId } })
      : prisma.writeResponse.deleteMany({ where: { activityKey: key, scheduledLessonId } })
    await answer(s.scheduledLessonIds[0], s.memberId)
    await answer(other.scheduledLessonId, other.memberId)
    return { s, other, key, count, answer, clear, document: kind === 'poll' ? POLL_DOC : WRITE_DOC }
  }

  it.each(['poll', 'write'] as const)("another group's %s answers neither lock this group nor are deleted by it", async (kind) => {
    const { s, other, key, count, answer, clear, document } = await seedAnswered(kind)
    const own = (await open(w.leader, s.scheduledLessonIds[0])).body
    const mine = own.activities.find((a: any) => a.activityKey === key)
    expect(mine.responseCount).toBe(1)
    expect((await putDoc(w.leader, mine.id, { document })).body.code).toBe(`${kind.toUpperCase()}_LOCKED`)
    await clear(s.scheduledLessonIds[0])
    const put = await putDoc(w.leader, mine.id, { document })
    expect([put.status, put.body.activity.responseCount]).toEqual([200, 0])
    await answer(s.scheduledLessonIds[0], s.memberId)
    expect((await del(w.leader, mine.id)).status).toBe(200)
    expect([await count(s.scheduledLessonIds[0]), await count(other.scheduledLessonId)]).toEqual([0, 1])
  })

  it("a program version still counts every group's answers", async () => {
    const { s, key } = await seedAnswered('poll')
    const body = (await read(w.leader, s.versionIds[0])).body
    expect(body.activities.find((a: any) => a.activityKey === key).responseCount).toBe(2)
  })

  it("each write refreshes the owned version's seconds and hash, never a program draft's", async () => {
    const s = await seedEnrolledProgram(w, { lessons: 1 })
    const own = (await open(w.leader, s.scheduledLessonIds[0])).body
    const check = async () => {
      const v = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: own.version.id }, include: { activities: true } })
      expect(v.estimatedSeconds).toBe(v.activities.reduce((sum, a) => sum + (a.estimatedSeconds ?? 0), 0))
      expect(v.contentHash).toBe(hashLessonContent({ title: v.title ?? '', activities: v.activities }))
      return v.contentHash
    }
    const added = await post(w.leader, own.version.id, { kind: 'text', title: 'New', document: TEXT_CHANGED })
    const id = added.body.activity.id, hashes = [await check()]
    await putDoc(w.leader, id, { title: 'Renamed', document: TEXT_CHANGED }); hashes.push(await check())
    await order(w.leader, own.version.id, [id, own.activities[0].id]); hashes.push(await check())
    await del(w.leader, id); hashes.push(await check())
    expect(new Set(hashes).size).toBe(4)
    const draft = await post(w.leader, w.draftVersionId, { kind: 'text', title: 'Draft', document: TEXT_CHANGED })
    expect(Object.keys(draft.body).sort()).toEqual(['activity', 'media'])
    expect((await prisma.lessonVersion.findUniqueOrThrow({ where: { id: w.draftVersionId } })).contentHash).toBe('')
  })
})
