/**
 * poll-activity D1/D10/D14: every serialized poll carries `responseCount`, an answered poll refuses
 * replace with 409 POLL_LOCKED, and deleting a poll removes its answers.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import request from 'supertest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { bearer } from './helpers/api-auth.js'
import { createContentWorld, destroyContentWorld, seedEnrolledProgram, type ContentWorld, type EnrolledProgram } from './helpers/content-world.js'

const POLL = (content: object) => ({
  schemaVersion: 1, kind: 'poll', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
  fallback: { title: 'Poll', body: '' },
  content: { type: 'poll', prompt: { text: '' }, options: [], multiple: false, responseRequired: true, showResults: true, ...content },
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

describe('poll responseCount, edit lock and delete cascade', () => {
  let w: ContentWorld
  let s: EnrolledProgram
  beforeAll(async () => {
    w = await createContentWorld()
    s = await seedEnrolledProgram(w, { lessons: 1 })
  })
  afterAll(async () => { await destroyContentWorld(w) })

  /** `n` option picks by the seeded member for `key`. */
  const answer = (key: string, n: number) =>
    prisma.pollResponse.createMany({
      data: Array.from({ length: n }, (_, i) => ({ memberId: s.memberId, scheduledLessonId: s.scheduledLessonIds[0], activityKey: key, optionId: `o${i}` })),
    })
  const newPoll = async () => (await post(w, w.draftVersionId, { kind: 'poll', title: 'Poll', document: POLL({}) })).body.activity

  it('a new poll answers responseCount 0', async () => {
    const c = await post(w, w.draftVersionId, { kind: 'poll', title: 'Poll', document: POLL({}) })
    expect(c.status).toBe(201)
    expect(c.body.activity.responseCount).toBe(0)
  })

  it('every read carries the poll count', async () => {
    const poll = await newPoll()
    const text = (await post(w, w.draftVersionId, { kind: 'text', title: 'Text', document: TEXT })).body.activity
    await answer(poll.activityKey, 3)
    const draft = await request(app).get(`/api/lessons/${w.lessonId}/draft`).set('Authorization', auth(w))
    expect(draft.body.activities.find((a: any) => a.id === poll.id).responseCount).toBe(1)
    expect(draft.body.activities.find((a: any) => a.id === text.id)).not.toHaveProperty('responseCount')
    const ver = await request(app).get(`/api/lesson-versions/${w.draftVersionId}`).set('Authorization', auth(w))
    expect(ver.body.activities.find((a: any) => a.id === poll.id).responseCount).toBe(1)
    const ids = draft.body.activities.map((a: any) => a.id).reverse()
    const ord = await order(w, w.draftVersionId, ids)
    expect(ord.body.activities.find((a: any) => a.id === poll.id).responseCount).toBe(1)
    expect(ord.body.activities.find((a: any) => a.id === text.id)).not.toHaveProperty('responseCount')
    const prog = await request(app).get(`/api/programs/${w.programId}`).set('Authorization', auth(w))
    const all = prog.body.program.lessons.flatMap((l: any) => l.activities)
    expect(all.find((a: any) => a.id === poll.id).responseCount).toBe(1)
    expect(all.find((a: any) => a.id === text.id)).not.toHaveProperty('responseCount')
  })

  it('counts distinct members, not picks (one member, three picks is 1)', async () => {
    const poll = await newPoll()
    await answer(poll.activityKey, 3)
    const r = await put(w, poll.id, { document: POLL({ prompt: { text: 'x' } }) })
    expect(r.status).toBe(409)
    const ver = await request(app).get(`/api/lesson-versions/${w.draftVersionId}`).set('Authorization', auth(w))
    expect(ver.body.activities.find((a: any) => a.id === poll.id).responseCount).toBe(1)
  })

  it('replacing an answered poll is 409 POLL_LOCKED', async () => {
    const poll = await newPoll()
    await answer(poll.activityKey, 1)
    const before = await prisma.contentActivity.findUnique({ where: { id: poll.id } })
    const r = await put(w, poll.id, { document: POLL({ prompt: { text: 'changed' } }) })
    expect(r.status).toBe(409); expect(r.body.code).toBe('POLL_LOCKED')
    expect((await prisma.contentActivity.findUnique({ where: { id: poll.id } }))!.document).toEqual(before!.document)
  })

  it('an unanswered poll still saves', async () => {
    const poll = await newPoll()
    const r = await put(w, poll.id, { document: POLL({ prompt: { text: 'Q' } }) })
    expect(r.status).toBe(200); expect(r.body.activity.responseCount).toBe(0)
  })

  it('deleting an answered poll removes its responses', async () => {
    const poll = await newPoll()
    await answer(poll.activityKey, 2)
    expect((await del(w, poll.id)).status).toBe(200)
    expect(await prisma.pollResponse.count({ where: { activityKey: poll.activityKey } })).toBe(0)
  })
})
