/**
 * youtube-activity D15: publish refuses a draft YouTube activity with no video (422 YOUTUBE_INCOMPLETE), after the
 * poll and write checks; the PATCH isPublished toggle runs the same check.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import request from 'supertest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { bearer } from './helpers/api-auth.js'
import { createContentWorld, destroyContentWorld, type ContentWorld } from './helpers/content-world.js'

vi.setConfig({ testTimeout: 30_000, hookTimeout: 30_000 })

const YT = (youtubeVideoId: string) => ({
  schemaVersion: 1, kind: 'youtube', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
  fallback: { title: 'YouTube', body: '' },
  content: { type: 'youtube', youtubeVideoId },
})
const WRITE = (text: string) => ({
  schemaVersion: 1, kind: 'write', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
  fallback: { title: 'Write', body: '' },
  content: { type: 'write', prompt: { text }, responseRequired: true },
})

const LESSON_TITLE = 'Day one'
let w: ContentWorld
let nextPosition = 1
beforeEach(async () => {
  w = await createContentWorld()
  nextPosition = 1
  await prisma.lessonVersion.update({ where: { id: w.draftVersionId }, data: { title: LESSON_TITLE } })
})
afterEach(async () => { await destroyContentWorld(w) })

const auth = () => bearer(w.leader.token)
const publish = () => request(app).post(`/api/programs/${w.programId}/publish`).set('Authorization', auth()).send({})
const togglePublished = async (value: boolean) => {
  await prisma.studyProgram.update({ where: { id: w.programId }, data: { isPublished: !value } })
  return request(app).patch(`/api/programs/${w.programId}`).set('Authorization', auth()).send({ isPublished: value })
}
const addDraftActivity = (kind: string, document: object) => {
  const position = nextPosition++
  return prisma.contentActivity.create({ data: { lessonVersionId: w.draftVersionId, activityKey: `${kind}-${position}`, position, kind, title: kind, document } })
}

describe('publish refuses an empty youtube (D15)', () => {
  it('publish with an empty youtube is 422 naming the lesson', async () => {
    await addDraftActivity('youtube', YT(''))
    const res = await publish()
    expect(res.status).toBe(422)
    expect(res.body).toMatchObject({ success: false, code: 'YOUTUBE_INCOMPLETE', error: `Add a video to the YouTube activity in ${LESSON_TITLE}.`, lessons: [{ lessonId: w.lessonId, title: LESSON_TITLE }] })
  })

  it('the PATCH isPublished toggle refuses it too', async () => {
    await addDraftActivity('youtube', YT(''))
    const res = await togglePublished(true)
    expect(res.status).toBe(422)
    expect(res.body.code).toBe('YOUTUBE_INCOMPLETE')
  })

  it('an untitled write is reported before an empty youtube', async () => {
    await addDraftActivity('write', WRITE(''))
    await addDraftActivity('youtube', YT(''))
    expect((await publish()).body.code).toBe('WRITE_INCOMPLETE')
  })

  it('a filled youtube publishes', async () => {
    await addDraftActivity('youtube', YT('GQI72THyO5I'))
    expect((await publish()).status).toBe(200)
  })
})
