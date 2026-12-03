/**
 * poll-activity D1/D6: publish refuses a draft poll that is unfinished (422 POLL_INCOMPLETE) or that
 * changes under answers (409 POLL_LOCKED); the PATCH toggle runs the same check before flipping isPublished.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import request from 'supertest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { bearer } from './helpers/api-auth.js'
import { createContentWorld, destroyContentWorld, seedEnrolledProgram, type ContentWorld, type EnrolledProgram } from './helpers/content-world.js'

vi.setConfig({ testTimeout: 30_000, hookTimeout: 30_000 })

const content = (c: object = {}) => ({ type: 'poll', prompt: { text: '' }, options: [], multiple: false, responseRequired: true, showResults: true, ...c })
const POLL = (c: object = {}) => ({
  schemaVersion: 1, kind: 'poll', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
  fallback: { title: 'Poll', body: '' }, content: content(c),
})
const COMPLETE = { prompt: { text: 'Q' }, options: [{ id: 'a', label: 'A' }, { id: 'b', label: 'B' }] }

let w: ContentWorld
beforeEach(async () => { w = await createContentWorld() })
afterEach(async () => { await destroyContentWorld(w) })

const auth = () => bearer(w.leader.token)
const publish = () => request(app).post(`/api/programs/${w.programId}/publish`).set('Authorization', auth()).send({})
const addPoll = (lessonVersionId: string, activityKey: string, document: object, position = 1) =>
  prisma.contentActivity.create({ data: { lessonVersionId, activityKey, position, kind: 'poll', title: 'Poll', document } })

describe('publish refuses an unfinished poll (D6)', () => {
  let draftPollId: string
  beforeEach(async () => {
    await prisma.lessonVersion.update({ where: { id: w.draftVersionId }, data: { title: 'Day one' } })
    draftPollId = (await addPoll(w.draftVersionId, 'poll-empty', POLL())).id
  })
  const setPoll = (id: string, c: object) => prisma.contentActivity.update({ where: { id }, data: { document: POLL(c) } })

  it('POST publish with an empty poll is 422 naming the lesson; nothing publishes', async () => {
    const r = await publish()
    expect(r.status).toBe(422)
    expect(r.body).toMatchObject({ success: false, code: 'POLL_INCOMPLETE', lessons: [{ lessonId: w.lessonId, title: 'Day one' }] })
    expect(r.body.error).toBe('Finish the poll in Day one: add a question and at least 2 answers.')
    expect(await prisma.lessonVersion.count({ where: { id: w.draftVersionId, status: 'DRAFT' } })).toBe(1)
  })

  it('one real answer is incomplete', async () => {
    await setPoll(draftPollId, { prompt: { text: 'Q' }, options: [{ id: 'a', label: 'A' }, { id: 'b', label: '  ' }] })
    expect((await publish()).status).toBe(422)
  })

  it('a complete poll publishes', async () => {
    await setPoll(draftPollId, COMPLETE)
    expect((await publish()).status).toBe(200)
  })

  it('the PATCH toggle refuses an incomplete poll and leaves isPublished false', async () => {
    await prisma.studyProgram.update({ where: { id: w.programId }, data: { isPublished: false } })
    const r = await request(app).patch(`/api/programs/${w.programId}`).set('Authorization', auth()).send({ isPublished: true })
    expect(r.status).toBe(422); expect(r.body.code).toBe('POLL_INCOMPLETE')
    expect((await prisma.studyProgram.findUnique({ where: { id: w.programId } }))!.isPublished).toBe(false)
  })
})

describe('publish refuses an answered poll changed in the draft (D1)', () => {
  let s: EnrolledProgram
  const KEY = 'poll-answered'
  beforeEach(async () => {
    s = await seedEnrolledProgram(w, { lessons: 1 })
    const lessonId = s.lessonIds[0]
    await addPoll(s.versionIds[0], KEY, POLL({ ...COMPLETE }), 2)
    const draft = await prisma.lessonVersion.create({ data: { lessonId, number: 2, status: 'DRAFT', title: 'Day one' } })
    await addPoll(draft.id, KEY, POLL({ ...COMPLETE, prompt: { text: 'Q' } }))
    await prisma.pollResponse.create({ data: { memberId: s.memberId, scheduledLessonId: s.scheduledLessonIds[0], activityKey: KEY, optionId: 'a' } })
    await prisma.lessonVersion.update({ where: { id: w.draftVersionId }, data: { title: 'Untouched' } })
  })

  it('an answered poll changed in the draft blocks publish', async () => {
    await prisma.contentActivity.updateMany({
      where: { activityKey: KEY, lessonVersion: { status: 'DRAFT' } }, data: { document: POLL({ ...COMPLETE, prompt: { text: 'Q2' } }) },
    })
    const r = await publish()
    expect(r.status).toBe(409); expect(r.body.code).toBe('POLL_LOCKED')
    expect(r.body.lessons).toEqual([{ lessonId: s.lessonIds[0], title: 'Day one' }])
    expect(r.body.error).toBe("Members have answered the poll in Day one, so its question and answers can't change.")
  })

  it('an answered unchanged poll publishes', async () => {
    expect((await publish()).status).toBe(200)
  })

  it('an answered key absent from the published version does not block', async () => {
    await prisma.contentActivity.deleteMany({ where: { activityKey: KEY, lessonVersionId: s.versionIds[0] } })
    expect((await publish()).status).toBe(200)
  })
})
