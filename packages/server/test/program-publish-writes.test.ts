/**
 * write-activity D2/D11: publish refuses a draft write without a title (422 WRITE_INCOMPLETE) or one that changes
 * under responses (409 WRITE_LOCKED), in D11's order with the poll checks; the PATCH toggle runs the same check.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import request from 'supertest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { bearer } from './helpers/api-auth.js'
import { createContentWorld, destroyContentWorld, seedEnrolledProgram, type ContentWorld, type EnrolledProgram } from './helpers/content-world.js'

vi.setConfig({ testTimeout: 30_000, hookTimeout: 30_000 })

const WRITE = (c: object = {}) => ({
  schemaVersion: 1, kind: 'write', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
  fallback: { title: 'Write', body: '' },
  content: { type: 'write', prompt: { text: '' }, responseRequired: true, ...c },
})
const POLL = (c: object = {}) => ({
  schemaVersion: 1, kind: 'poll', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
  fallback: { title: 'Poll', body: '' },
  content: { type: 'poll', prompt: { text: '' }, options: [], multiple: false, responseRequired: true, showResults: true, ...c },
})
const TITLED = { prompt: { text: 'T' } }
const COMPLETE_POLL = { prompt: { text: 'Q' }, options: [{ id: 'a', label: 'A' }, { id: 'b', label: 'B' }] }

let w: ContentWorld
beforeEach(async () => { w = await createContentWorld() })
afterEach(async () => { await destroyContentWorld(w) })

const auth = () => bearer(w.leader.token)
const publish = () => request(app).post(`/api/programs/${w.programId}/publish`).set('Authorization', auth()).send({})
const addWrite = (lessonVersionId: string, activityKey: string, document: object, position = 1) =>
  prisma.contentActivity.create({ data: { lessonVersionId, activityKey, position, kind: 'write', title: 'Write', document } })
const addPoll = (lessonVersionId: string, activityKey: string, document: object, position = 1) =>
  prisma.contentActivity.create({ data: { lessonVersionId, activityKey, position, kind: 'poll', title: 'Poll', document } })

describe('publish refuses an untitled write (D11)', () => {
  beforeEach(async () => {
    await prisma.lessonVersion.update({ where: { id: w.draftVersionId }, data: { title: 'Day one' } })
  })

  it('POST publish with an untitled write is 422', async () => {
    await addWrite(w.draftVersionId, 'write-empty', WRITE({ prompt: { text: '   ' } }))
    const r = await publish()
    expect(r.status).toBe(422)
    expect(r.body).toEqual({ success: false, code: 'WRITE_INCOMPLETE', error: 'Add a title to the write activity in Day one.', lessons: [{ lessonId: w.lessonId, title: 'Day one' }] })
    expect(await prisma.lessonVersion.count({ where: { id: w.draftVersionId, status: 'DRAFT' } })).toBe(1)
  })

  it('the PATCH toggle refuses an untitled write', async () => {
    await addWrite(w.draftVersionId, 'write-empty', WRITE({}))
    await prisma.studyProgram.update({ where: { id: w.programId }, data: { isPublished: false } })
    const r = await request(app).patch(`/api/programs/${w.programId}`).set('Authorization', auth()).send({ isPublished: true })
    expect(r.status).toBe(422); expect(r.body.code).toBe('WRITE_INCOMPLETE')
    expect((await prisma.studyProgram.findUnique({ where: { id: w.programId } }))!.isPublished).toBe(false)
  })

  it('a titled write publishes', async () => {
    await addWrite(w.draftVersionId, 'write-ok', WRITE(TITLED))
    expect((await publish()).status).toBe(200)
  })

  it('poll incomplete wins over write incomplete', async () => {
    await addPoll(w.draftVersionId, 'poll-empty', POLL(), 1)
    await addWrite(w.draftVersionId, 'write-empty', WRITE({}), 2)
    expect((await publish()).body.code).toBe('POLL_INCOMPLETE')
  })
})

describe('publish refuses an answered write changed in the draft (D2)', () => {
  let s: EnrolledProgram
  beforeEach(async () => {
    s = await seedEnrolledProgram(w, { lessons: 1 })
    await prisma.lessonVersion.update({ where: { id: w.draftVersionId }, data: { title: 'Untouched' } })
  })

  /** The enrolled lesson's published version holds `published` (unless null); its draft, titled "Day one", holds `draft`. */
  const seedAnsweredWrite = async (opts: { published: object | null; draft: object }, key = 'write-answered') => {
    if (opts.published) await addWrite(s.versionIds[0], key, opts.published, 2)
    const draft = await prisma.lessonVersion.create({ data: { lessonId: s.lessonIds[0], number: 2, status: 'DRAFT', title: 'Day one' } })
    await addWrite(draft.id, key, opts.draft)
    await prisma.writeResponse.create({ data: { memberId: s.memberId, scheduledLessonId: s.scheduledLessonIds[0], activityKey: key, body: 'my answer' } })
    return draft.id
  }
  /** An answered poll whose draft differs from its published copy (poll D1), in the same lesson. */
  const seedChangedAnsweredPoll = async (draftId: string) => {
    await addPoll(s.versionIds[0], 'poll-answered', POLL(COMPLETE_POLL), 3)
    await addPoll(draftId, 'poll-answered', POLL({ ...COMPLETE_POLL, prompt: { text: 'Q2' } }), 2)
    await prisma.pollResponse.create({ data: { memberId: s.memberId, scheduledLessonId: s.scheduledLessonIds[0], activityKey: 'poll-answered', optionId: 'a' } })
  }

  it('an answered write changed in the draft blocks publish', async () => {
    await seedAnsweredWrite({ published: WRITE(TITLED), draft: WRITE({ prompt: { text: 'T2' } }) })
    const r = await publish()
    expect(r.status).toBe(409); expect(r.body.code).toBe('WRITE_LOCKED')
    expect(r.body.lessons).toEqual([{ lessonId: s.lessonIds[0], title: 'Day one' }])
    expect(r.body.error).toBe('Members have responded to the write activity in Day one, so it can\'t change.')
  })

  it('answered but unchanged publishes', async () => {
    await seedAnsweredWrite({ published: WRITE(TITLED), draft: WRITE(TITLED) })
    expect((await publish()).status).toBe(200)
  })

  it('an answered key absent from the published version does not block', async () => {
    await seedAnsweredWrite({ published: null, draft: WRITE(TITLED) })
    expect((await publish()).status).toBe(200)
  })

  it('write incomplete wins over poll locked', async () => {
    const draftId = await seedAnsweredWrite({ published: WRITE(TITLED), draft: WRITE(TITLED) })
    await seedChangedAnsweredPoll(draftId)
    await addWrite(draftId, 'write-empty', WRITE({}), 5)
    expect((await publish()).body.code).toBe('WRITE_INCOMPLETE')
  })

  it('poll locked wins over write locked', async () => {
    const draftId = await seedAnsweredWrite({ published: WRITE(TITLED), draft: WRITE({ prompt: { text: 'T2' } }) })
    await seedChangedAnsweredPoll(draftId)
    expect((await publish()).body.code).toBe('POLL_LOCKED')
  })
})
