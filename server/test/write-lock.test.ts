/**
 * write-activity D2/D7/D12: every serialized write carries `responseCount`, an answered write refuses
 * replace with 409 WRITE_LOCKED, and deleting a write removes its responses.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import request from 'supertest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { bearer } from './helpers/api-auth.js'
import { createContentWorld, destroyContentWorld, seedEnrolledProgram, type ContentWorld, type EnrolledProgram } from './helpers/content-world.js'

const WRITE = (content: object) => ({
  schemaVersion: 1, kind: 'write', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
  fallback: { title: 'Write', body: '' },
  content: { type: 'write', prompt: { text: '' }, responseRequired: true, ...content },
})
const TEXT = {
  schemaVersion: 1, kind: 'text', background: { color: '#0E4A4D' },
  content: { type: 'canvas', verticalAnchor: 'center', objects: [] }, actions: [], chrome: { topAction: 'none' },
  fallback: { title: 'x', body: 'y' },
}

type Actor = Pick<ContentWorld, 'leader'>
const auth = (a: Actor) => bearer(a.leader.token)
const post = (a: Actor, versionId: string, body: unknown) =>
  request(app).post(`/api/lesson-versions/${versionId}/activities`).set('Authorization', auth(a)).send(body as object)
const put = (a: Actor, id: string, body: unknown) =>
  request(app).put(`/api/content-activities/${id}`).set('Authorization', auth(a)).send(body as object)
const del = (a: Actor, id: string) => request(app).delete(`/api/content-activities/${id}`).set('Authorization', auth(a))
const order = (a: Actor, versionId: string, activityIds: string[]) =>
  request(app).patch(`/api/lesson-versions/${versionId}/activities/order`).set('Authorization', auth(a)).send({ activityIds })

describe('write responseCount, edit lock and delete cascade', () => {
  let w: ContentWorld
  let s: EnrolledProgram
  beforeAll(async () => {
    w = await createContentWorld()
    s = await seedEnrolledProgram(w, { lessons: 1 })
  })
  afterAll(async () => { await destroyContentWorld(w) })

  const respond = (key: string, memberId: string, scheduledLessonId: string) =>
    prisma.writeResponse.create({ data: { memberId, scheduledLessonId, activityKey: key, body: 'my answer' } })
  const newWrite = async () => (await post(w, w.draftVersionId, { kind: 'write', title: 'Write', document: WRITE({}) })).body.activity

  it('a new write answers responseCount 0', async () => {
    const c = await post(w, w.draftVersionId, { kind: 'write', title: 'Write', document: WRITE({}) })
    expect(c.status).toBe(201)
    expect(c.body.activity.responseCount).toBe(0)
  })

  it('every read carries the write count', async () => {
    const write = await newWrite()
    const text = (await post(w, w.draftVersionId, { kind: 'text', title: 'Text', document: TEXT })).body.activity
    await respond(write.activityKey, s.memberId, s.scheduledLessonIds[0])
    const draft = await request(app).get(`/api/lessons/${w.lessonId}/draft`).set('Authorization', auth(w))
    expect(draft.body.activities.find((a: any) => a.id === write.id).responseCount).toBe(1)
    expect(draft.body.activities.find((a: any) => a.id === text.id)).not.toHaveProperty('responseCount')
    const ver = await request(app).get(`/api/lesson-versions/${w.draftVersionId}`).set('Authorization', auth(w))
    expect(ver.body.activities.find((a: any) => a.id === write.id).responseCount).toBe(1)
    const ids = ver.body.activities.map((a: any) => a.id)
    const ord = await order(w, w.draftVersionId, [...ids].reverse())
    expect(ord.body.activities.find((a: any) => a.id === write.id).responseCount).toBe(1)
    const prog = await request(app).get(`/api/programs/${w.programId}`).set('Authorization', auth(w))
    const summary = prog.body.program.lessons.flatMap((l: any) => l.activities).find((a: any) => a.id === write.id)
    expect(summary.responseCount).toBe(1)
  })

  it('counts distinct members', async () => {
    const s2 = await seedEnrolledProgram(w, { lessons: 2 })
    const write = await newWrite()
    await respond(write.activityKey, s2.memberId, s2.scheduledLessonIds[0])
    await respond(write.activityKey, s2.memberId, s2.scheduledLessonIds[1])
    const ver = await request(app).get(`/api/lesson-versions/${w.draftVersionId}`).set('Authorization', auth(w))
    expect(ver.body.activities.find((a: any) => a.id === write.id).responseCount).toBe(1)
  })

  it('replacing an answered write is 409 WRITE_LOCKED', async () => {
    const write = await newWrite()
    await respond(write.activityKey, s.memberId, s.scheduledLessonIds[0])
    const r = await put(w, write.id, { document: WRITE({ prompt: { text: 'changed' } }) })
    expect(r.status).toBe(409); expect(r.body.code).toBe('WRITE_LOCKED')
    expect(((await prisma.contentActivity.findUnique({ where: { id: write.id } }))!.document as any).content.prompt.text).toBe('')
  })

  it('an unanswered write still saves', async () => {
    const write = await newWrite()
    const r = await put(w, write.id, { document: WRITE({ prompt: { text: 'T' }, description: { text: 'D' } }) })
    expect(r.status).toBe(200); expect(r.body.activity.responseCount).toBe(0)
  })

  it('deleting an answered write removes its responses', async () => {
    const write = await newWrite()
    await respond(write.activityKey, s.memberId, s.scheduledLessonIds[0])
    expect((await del(w, write.id)).status).toBe(200)
    expect(await prisma.writeResponse.count({ where: { activityKey: write.activityKey } })).toBe(0)
  })
})
