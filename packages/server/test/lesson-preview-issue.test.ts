/**
 * member-preview C1, C2 (D2, D15, D16, D26, D27, D30, D31): issuing a preview token for a lesson and for a scheduled lesson.
 */
import { randomBytes } from 'node:crypto'
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest'
import request from 'supertest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { bearer, createUserWithApiKey } from './helpers/api-auth.js'
import {
  createContentWorld, destroyContentWorld, seedEnrolledProgram, seedPublishedLesson,
  type ContentWorld, type EnrolledProgram,
} from './helpers/content-world.js'
import { verifyPreviewToken } from '../src/services/preview-token.js'

let w: ContentWorld
let s: EnrolledProgram
let lessonWithoutVersions: string
let otherOrgGroupLeader: Awaited<ReturnType<typeof createUserWithApiKey>>
let otherOrgId: string

beforeAll(async () => {
  w = await createContentWorld()
  s = await seedEnrolledProgram(w, { lessons: 1 })
  const bare = await prisma.lesson.create({ data: { programId: w.programId, position: 50 } })
  lessonWithoutVersions = bare.id
  // A group leader in another organisation who created the enrollment's group's enrollment: manages it, not the program.
  const stamp = randomBytes(4).toString('hex')
  otherOrgGroupLeader = await createUserWithApiKey({ email: `gl-${stamp}@content.test`, name: `gl ${stamp}` })
  const org = await prisma.organization.create({ data: { name: `GL Org ${stamp}`, ownerId: otherOrgGroupLeader.userId } })
  otherOrgId = org.id
  await prisma.enrollment.update({ where: { id: s.enrollmentId }, data: { createdById: otherOrgGroupLeader.userId } })
})

afterAll(async () => {
  await destroyContentWorld(w)
  await prisma.apiKey.deleteMany({ where: { userId: otherOrgGroupLeader.userId } })
  await prisma.organization.deleteMany({ where: { id: otherOrgId } })
  await prisma.user.deleteMany({ where: { id: otherOrgGroupLeader.userId } })
})

const c1 = (lessonId: string, token: string) =>
  request(app).post(`/api/lessons/${lessonId}/preview-token`).set('Authorization', bearer(token))
const c2 = (id: string, token: string) =>
  request(app).post(`/api/scheduled-lessons/${id}/preview-token`).set('Authorization', bearer(token))

describe('C1 POST /api/lessons/:lessonId/preview-token', () => {
  it('issues a token for the draft and creates no version', async () => {
    const before = await prisma.lessonVersion.count({ where: { lessonId: w.lessonId } })
    const res = await c1(w.lessonId, w.leader.token).set('Host', '192.168.1.20:3010')
    expect(res.status).toBe(201)
    expect(res.body.lessonVersionId).toBe(w.draftVersionId)
    expect(res.body.url).toBe(`http://192.168.1.20:5180/preview/${res.body.token}`)
    expect(Date.parse(res.body.expiresAt) - Date.now()).toBeGreaterThan(14 * 60_000)
    expect(await prisma.lessonVersion.count({ where: { lessonId: w.lessonId } })).toBe(before)
  })

  it('the token carries the version, the user and no scheduled lesson', async () => {
    const res = await c1(w.lessonId, w.leader.token)
    const verified = verifyPreviewToken(res.body.token)
    expect(verified).toMatchObject({ ok: true, claims: { lessonVersionId: w.draftVersionId, userId: w.leader.userId, scheduledLessonId: null } })
  })

  it('falls back to the latest published version', async () => {
    const pub = await seedPublishedLesson(w, [{ activityKey: 'k1' }])
    const res = await c1(pub.lessonId, w.leader.token)
    expect(res.status).toBe(201)
    expect(res.body.lessonVersionId).toBe(pub.versionId)
  })

  it('for a lesson with no version is 404 NO_VERSION', async () => {
    const res = await c1(lessonWithoutVersions, w.leader.token)
    expect(res.status).toBe(404)
    expect(res.body.code).toBe('NO_VERSION')
    expect(await prisma.lessonVersion.count({ where: { lessonId: lessonWithoutVersions } })).toBe(0)
  })

  it('without a session is 401', async () => {
    expect((await request(app).post(`/api/lessons/${w.lessonId}/preview-token`)).status).toBe(401)
  })

  it('production without MEMBER_APP_URL answers 503 PREVIEW_UNAVAILABLE, and with it builds the url from it', async () => {
    vi.stubEnv('NODE_ENV', 'production'); vi.stubEnv('PREVIEW_TOKEN_SECRET', 'prod-secret'); vi.stubEnv('MEMBER_APP_URL', '')
    const missing = await c1(w.lessonId, w.leader.token)
    expect([missing.status, missing.body.code]).toEqual([503, 'PREVIEW_UNAVAILABLE'])
    vi.stubEnv('MEMBER_APP_URL', 'https://api.makeready.org')
    const ok = await c1(w.lessonId, w.leader.token)
    expect(ok.status).toBe(201)
    expect(ok.body.url).toBe(`https://api.makeready.org/preview/${ok.body.token}`)
    vi.unstubAllEnvs()
  })

  // preview-hosting rollout 2026-12-16: staging runs NODE_ENV=staging, so MEMBER_APP_URL must win whenever it is set.
  it('any environment with MEMBER_APP_URL builds the url from it (staging runs NODE_ENV=staging)', async () => {
    vi.stubEnv('NODE_ENV', 'staging'); vi.stubEnv('PREVIEW_TOKEN_SECRET', 'staging-secret')
    vi.stubEnv('MEMBER_APP_URL', 'https://staging.api.makeready.org/')
    const ok = await c1(w.lessonId, w.leader.token)
    expect(ok.status).toBe(201)
    expect(ok.body.url).toBe(`https://staging.api.makeready.org/preview/${ok.body.token}`)
    vi.unstubAllEnvs()
  })

  it('development without MEMBER_APP_URL builds the url from the request host and MEMBER_APP_PORT', async () => {
    vi.stubEnv('NODE_ENV', 'development'); vi.stubEnv('MEMBER_APP_URL', ''); vi.stubEnv('MEMBER_APP_PORT', '5190')
    const ok = await c1(w.lessonId, w.leader.token)
    expect(ok.status).toBe(201)
    expect(ok.body.url).toMatch(new RegExp(`^http://(127\\.0\\.0\\.1|localhost):5190/preview/${ok.body.token}$`))
    vi.unstubAllEnvs()
  })

  it('production without the secret answers 503 PREVIEW_UNAVAILABLE', async () => {
    vi.stubEnv('NODE_ENV', 'production'); vi.stubEnv('PREVIEW_TOKEN_SECRET', '')
    const res = await c1(w.lessonId, w.leader.token)
    expect([res.status, res.body.code]).toEqual([503, 'PREVIEW_UNAVAILABLE'])
    vi.unstubAllEnvs()
  })
})

describe('C2 POST /api/scheduled-lessons/:scheduledLessonId/preview-token', () => {
  it('issues a token for the schedule\'s current version and carries the scheduled lesson id', async () => {
    const res = await c2(s.scheduledLessonIds[0], w.leader.token)
    expect(res.status).toBe(201)
    expect(res.body.lessonVersionId).toBe(s.versionIds[0])
    expect(verifyPreviewToken(res.body.token)).toMatchObject({ ok: true, claims: { scheduledLessonId: s.scheduledLessonIds[0] } })
  })

  it('issues to a group leader managing the enrollment from another organisation', async () => {
    const res = await c2(s.scheduledLessonIds[0], otherOrgGroupLeader.token)
    expect(res.status).toBe(201)
  })

  it('on a removed scheduled lesson is 404 NOT_FOUND', async () => {
    await prisma.scheduledLesson.update({ where: { id: s.scheduledLessonIds[0] }, data: { removedAt: new Date() } })
    const res = await c2(s.scheduledLessonIds[0], w.leader.token)
    await prisma.scheduledLesson.update({ where: { id: s.scheduledLessonIds[0] }, data: { removedAt: null } })
    expect([res.status, res.body.code]).toEqual([404, 'NOT_FOUND'])
  })

  it('on an unknown scheduled lesson is 404 NOT_FOUND', async () => {
    const res = await c2('00000000-0000-0000-0000-000000000000', w.leader.token)
    expect([res.status, res.body.code]).toEqual([404, 'NOT_FOUND'])
  })
})

describe('access', () => {
  it('an outsider gets 404 NOT_FOUND on C1 and C2', async () => {
    const a = await c1(w.lessonId, w.outsider.token)
    const b = await c2(s.scheduledLessonIds[0], w.outsider.token)
    expect([a.status, a.body.code, b.status, b.body.code]).toEqual([404, 'NOT_FOUND', 404, 'NOT_FOUND'])
  })
})

describe('the old route', () => {
  it('POST /api/preview-token is gone', async () => {
    const res = await request(app).post('/api/preview-token').set('Authorization', bearer(w.leader.token)).send({})
    expect(res.status).toBe(404)
  })
})
