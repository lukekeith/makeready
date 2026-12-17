/**
 * desktop-preview C12-C14 (D1, D3, D5, D6, D18, D22): the session-authenticated preview and captions routes.
 */
import { randomBytes, randomUUID } from 'node:crypto'
import { afterAll, afterEach, beforeAll, describe, expect, it, vi } from 'vitest'
import request from 'supertest'
import { previewPayloadSchema } from '@makeready/document'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { bearer, createUserWithApiKey } from './helpers/api-auth.js'
import {
  createContentWorld, createMedia, destroyContentWorld, seedEnrolledProgram, seedPublishedLesson,
  type ContentWorld, type EnrolledProgram,
} from './helpers/content-world.js'
import { installLegacyAuthHelpers, legacyAgent } from './helpers/invitations-legacy-fixtures.js'

installLegacyAuthHelpers(app, prisma)

let w: ContentWorld
let s: EnrolledProgram
let plain: Awaited<ReturnType<typeof createUserWithApiKey>>
let lessonWithVideo: string
let lessonWithoutVersions: string
let readyVideoId: string

const get = (url: string, token?: string) => {
  const r = request(app).get(url)
  return token ? r.set('Authorization', bearer(token)) : r
}

beforeAll(async () => {
  w = await createContentWorld()
  s = await seedEnrolledProgram(w, { lessons: 1 })
  const stamp = randomBytes(4).toString('hex')
  plain = await createUserWithApiKey({ email: `plain-${stamp}@content.test`, name: `plain ${stamp}` })

  readyVideoId = randomUUID()
  await createMedia(w.orgId, { videoId: readyVideoId })
  await prisma.video.update({
    where: { id: readyVideoId },
    data: { status: 'ready', transcriptStatus: 'ready', transcriptSegments: [{ start: 0, end: 1, text: 'hi' }] },
  })
  const lesson = await prisma.lesson.create({ data: { programId: w.programId, position: 40 } })
  lessonWithVideo = lesson.id
  const version = await prisma.lessonVersion.create({ data: { lessonId: lesson.id, number: 1, status: 'DRAFT', title: 'Video day' } })
  await prisma.contentActivity.create({
    data: {
      lessonVersionId: version.id, activityKey: 'v1', position: 1, kind: 'video', title: 'video',
      document: {
        schemaVersion: 1, kind: 'video', background: { color: '#000000' }, content: { type: 'video', videoId: readyVideoId },
        actions: [], chrome: { topAction: 'none' }, fallback: { title: 'x', body: 'y' },
      } as any,
    },
  })
  lessonWithoutVersions = (await prisma.lesson.create({ data: { programId: w.programId, position: 50 } })).id
})

afterAll(async () => {
  await destroyContentWorld(w)
  await prisma.apiKey.deleteMany({ where: { userId: plain.userId } })
  await prisma.user.deleteMany({ where: { id: plain.userId } })
})

describe('C12-C14 session preview routes', () => {
  it('signed out is 401 SIGN_IN_REQUIRED on every session route, no-store', async () => {
    const sl = s.scheduledLessonIds[0]
    for (const url of [`/api/lessons/${w.lessonId}/preview`, `/api/scheduled-lessons/${sl}/preview`, `/api/lessons/${w.lessonId}/preview/captions/v1`, `/api/scheduled-lessons/${sl}/preview/captions/v1`]) {
      const res = await get(url)
      expect([res.status, res.body]).toEqual([401, { success: false, error: expect.any(String), code: 'SIGN_IN_REQUIRED' }])
      expect(res.headers['cache-control']).toBe('no-store')
    }
  })

  it('a non-leader is 403; a leader without access gets the missing-lesson 404', async () => {
    expect((await get(`/api/lessons/${w.lessonId}/preview`, plain.token)).body.code).toBe('LEADERS_ONLY')
    const denied = await get(`/api/lessons/${w.lessonId}/preview`, w.outsider.token)
    const missing = await get('/api/lessons/no-such-lesson/preview', w.outsider.token)
    expect([denied.status, denied.body.code]).toEqual([404, 'NOT_FOUND'])
    expect(denied.body).toEqual(missing.body)
  })

  it('a leader gets the draft as a valid payload with session captions, served as WebVTT', async () => {
    const res = await get(`/api/lessons/${lessonWithVideo}/preview`, w.leader.token)
    expect([res.status, res.headers['cache-control'], res.body.preview]).toEqual([200, 'no-store', true])
    expect(previewPayloadSchema.safeParse(res.body).success).toBe(true)
    expect(res.body.media[readyVideoId].captionsUrl).toBe(`/api/lessons/${lessonWithVideo}/preview/captions/${readyVideoId}`)
    const draft = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: w.draftVersionId } })
    expect((await get(`/api/lessons/${w.lessonId}/preview`, w.leader.token)).body.lesson.title).toBe(draft.title)
    const vtt = await get(`/api/lessons/${lessonWithVideo}/preview/captions/${readyVideoId}`, w.leader.token)
    expect([vtt.status, vtt.headers['content-type']]).toEqual([200, expect.stringMatching(/^text\/vtt/)])
    expect((await get(`/api/lessons/${lessonWithVideo}/preview/captions/nope`, w.leader.token)).body.code).toBe('NO_TRANSCRIPT')
  })

  it('published-only plays; no version is NO_VERSION', async () => {
    const pub = await seedPublishedLesson(w, [{ activityKey: 'k1' }])
    expect((await get(`/api/lessons/${pub.lessonId}/preview`, w.leader.token)).status).toBe(200)
    const none = await get(`/api/lessons/${lessonWithoutVersions}/preview`, w.leader.token)
    expect([none.status, none.body.code]).toEqual([404, 'NO_VERSION'])
  })

  it('a scheduled lesson carries its dayNumber and scheduledDate', async () => {
    const id = s.scheduledLessonIds[0]
    const row = await prisma.scheduledLesson.findUniqueOrThrow({ where: { id } })
    const res = await get(`/api/scheduled-lessons/${id}/preview`, w.leader.token)
    expect(res.body.lesson.scheduledDate).toBe(row.scheduledDate.toISOString())
    expect(res.body.lesson.dayNumber).not.toBeNull()
  })

  it('a real session cookie reaches the route', async () => {
    const agent = await legacyAgent(app, { userId: w.leader.userId })
    expect((await agent.get(`/api/lessons/${w.lessonId}/preview`)).status).toBe(200)
  })
})

describe('C15 desktop-link routes', () => {
  afterEach(() => { vi.unstubAllEnvs() })

  it('development links use the request host and MEMBER_APP_PORT', async () => {
    vi.stubEnv('MEMBER_APP_URL', ''); vi.stubEnv('MEMBER_APP_PORT', '5190')
    const res = await get(`/api/lessons/${w.lessonId}/desktop-link`, w.leader.token).set('Host', '192.168.1.20:3010')
    expect(res.body).toEqual({ url: `http://192.168.1.20:5190/preview/lessons/${w.lessonId}` })
    expect(res.headers['cache-control']).toBe('no-store')
    const sch = await get(`/api/scheduled-lessons/${s.scheduledLessonIds[0]}/desktop-link`, w.leader.token).set('Host', '192.168.1.20:3010')
    expect(sch.body.url).toBe(`http://192.168.1.20:5190/preview/scheduled-lessons/${s.scheduledLessonIds[0]}`)
  })

  it('production links use MEMBER_APP_URL, its absence is 503; signed out 401, no access 404', async () => {
    vi.stubEnv('NODE_ENV', 'production'); vi.stubEnv('MEMBER_APP_URL', '')
    const missing = await get(`/api/lessons/${w.lessonId}/desktop-link`, w.leader.token)
    expect([missing.status, missing.body.code]).toEqual([503, 'PREVIEW_UNAVAILABLE'])
    vi.stubEnv('MEMBER_APP_URL', 'https://api.makeready.org/')
    const ok = await get(`/api/lessons/${w.lessonId}/desktop-link`, w.leader.token)
    expect(ok.body.url).toBe(`https://api.makeready.org/preview/lessons/${w.lessonId}`)
    vi.unstubAllEnvs()
    expect((await get(`/api/lessons/${w.lessonId}/desktop-link`)).status).toBe(401)
    expect((await get(`/api/lessons/${w.lessonId}/desktop-link`, w.outsider.token)).body.code).toBe('NOT_FOUND')
  })
})
