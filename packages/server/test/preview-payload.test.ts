/**
 * member-preview C3 (D15, D17, D28, D29, D42, D45): GET /api/preview/:token, the read-only preview payload.
 */
import { randomUUID } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest'
import request from 'supertest'

// The request logger reads VERBOSE_LOGGING when it is imported, so the flag is set before `app` loads.
vi.hoisted(() => { process.env.VERBOSE_LOGGING = 'true' })

import { previewPayloadSchema } from '@makeready/document'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { signPreviewToken } from '../src/services/preview-token.js'
import { bearer } from './helpers/api-auth.js'
import {
  createContentWorld, createMedia, destroyContentWorld, seedEnrolledProgram, textObject,
  type ContentWorld, type EnrolledProgram,
} from './helpers/content-world.js'

const bibleCanvas = JSON.parse(
  readFileSync(new URL('./fixtures/bible-flow-conversion-cases.json', import.meta.url), 'utf8'),
).find((c: any) => c.name === 'owner example').input

let w: ContentWorld
let s: EnrolledProgram
let token: string
let processingVideoId: string
let readyVideoId: string
let readyMediaId: string
let processingMediaId: string
let versionId: string

const claims = (lessonVersionId: string, exp = Math.floor(Date.now() / 1000) + 600, scheduledLessonId: string | null = null) =>
  ({ lessonVersionId, userId: w.leader.userId, scheduledLessonId, exp })

const textDoc = (text: string) => ({
  schemaVersion: 1, kind: 'text', background: { color: '#0E4A4D' },
  content: { type: 'canvas', verticalAnchor: 'center', objects: [textObject(text)] },
  actions: [], chrome: { topAction: 'none' }, fallback: { title: 'x', body: 'y' },
})
const videoDoc = (videoId: string) => ({
  schemaVersion: 1, kind: 'video', background: { color: '#000000' }, content: { type: 'video', videoId },
  actions: [], chrome: { topAction: 'none' }, fallback: { title: 'x', body: 'y' },
})

beforeAll(async () => {
  w = await createContentWorld()
  processingVideoId = randomUUID()
  readyVideoId = randomUUID()
  processingMediaId = (await createMedia(w.orgId, { videoId: processingVideoId })).id
  readyMediaId = (await createMedia(w.orgId, { videoId: readyVideoId })).id
  await prisma.video.update({
    where: { id: readyVideoId },
    data: { status: 'ready', transcriptStatus: 'ready', transcriptSegments: [{ start: 0, end: 1, text: 'hi' }] },
  })
  versionId = w.draftVersionId
  await prisma.lessonVersion.update({ where: { id: versionId }, data: { estimatedSeconds: 120 } })
  const docs: [string, string, unknown][] = [
    ['k1', 'text', textDoc('Hello')],
    ['k2', 'bible', bibleCanvas],
    ['k3', 'video', videoDoc(processingVideoId)],
    ['k4', 'video', videoDoc(readyVideoId)],
  ]
  for (const [i, [activityKey, kind, document]] of docs.entries()) {
    await prisma.contentActivity.create({ data: { lessonVersionId: versionId, activityKey, position: i + 1, kind, title: kind, document: document as any } })
  }
  token = signPreviewToken(claims(versionId))
  s = await seedEnrolledProgram(w, { lessons: 1 })
})

afterAll(async () => { await destroyContentWorld(w) })

const get = (t: string) => request(app).get(`/api/preview/${t}`)

describe('C3 GET /api/preview/:token', () => {
  it('a valid token returns the filtered payload that the schema accepts', async () => {
    const res = await get(token)
    expect(res.status).toBe(200)
    expect(res.body.preview).toBe(true)
    expect(res.body.progress).toEqual({ lesson: null, activities: {} })
    expect(res.body.responses).toEqual({})
    expect([res.body.next, res.body.streak]).toEqual([null, null])
    expect(previewPayloadSchema.safeParse(res.body).success).toBe(true)
    expect(JSON.stringify(res.body)).not.toMatch(/responseCount|uploaderName|lessonVersionId/)
    expect(Object.keys(res.body.activities[0]).sort()).toEqual(['activityKey', 'document', 'kind', 'position', 'title', 'youtube'])
    expect(res.body.lesson).toEqual({ id: w.lessonId, title: 'Day 1', dayNumber: 1, scheduledDate: null, estimatedSeconds: 120 })
    expect(res.body.activities.map((a: any) => a.activityKey)).toEqual(['k1', 'k2', 'k3', 'k4'])
  })

  it('needs no session and reads none', async () => {
    const res = await get(token).set('Authorization', bearer(w.outsider.token))
    expect(res.status).toBe(200)
  })

  it('a forged token is 401 even when also expired', async () => {
    const [body] = signPreviewToken(claims(versionId, 1)).split('.')
    const res = await get(`${body}.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA`)
    expect([res.status, res.body.code]).toEqual([401, 'PREVIEW_INVALID'])
  })

  it('an expired token is 410', async () => {
    const res = await get(signPreviewToken(claims(versionId, Math.floor(Date.now() / 1000) - 5)))
    expect([res.status, res.body.code]).toEqual([410, 'PREVIEW_EXPIRED'])
  })

  it('a token whose version was deleted is 404 PREVIEW_GONE', async () => {
    const doomed = await prisma.lessonVersion.create({ data: { lessonId: w.lessonId, number: 90, status: 'PUBLISHED', title: 'Doomed' } })
    const t = signPreviewToken(claims(doomed.id))
    await prisma.lessonVersion.delete({ where: { id: doomed.id } })
    const res = await get(t)
    expect([res.status, res.body.code]).toEqual([404, 'PREVIEW_GONE'])
  })

  it('a canvas Bible page arrives as flow', async () => {
    const bible = (await get(token)).body.activities.find((a: any) => a.kind === 'bible')
    expect(bible.document.content.type).toBe('flow')
  })

  it('a processing video has ready false and no playbackUrl', async () => {
    const m = (await get(token)).body.media[processingVideoId]
    expect(m.ready).toBe(false)
    expect(m).not.toHaveProperty('playbackUrl')
    expect(m).not.toHaveProperty('captionsUrl')
  })

  it('a ready video carries playbackUrl and captionsUrl, keyed by media id and video id', async () => {
    const { media } = (await get(token)).body
    expect(media[readyVideoId]).toEqual(media[readyMediaId])
    expect(media[readyVideoId]).toMatchObject({
      ready: true, kind: 'video', playbackUrl: `https://stream.test/${readyVideoId}.m3u8`,
      captionsUrl: `/api/preview/${token}/captions/${readyVideoId}`,
    })
  })

  it('a media reference with no row is absent from media and is not an error', async () => {
    const ghost = await prisma.contentActivity.create({
      data: { lessonVersionId: versionId, activityKey: 'k5', position: 5, kind: 'video', title: 'g', document: videoDoc(randomUUID()) as any },
    })
    const res = await get(token)
    await prisma.contentActivity.delete({ where: { id: ghost.id } })
    expect(res.status).toBe(200)
    expect(Object.keys(res.body.media).sort()).toEqual([processingVideoId, processingMediaId, readyMediaId, readyVideoId].sort())
  })

  it("an image carries its stored dominant colour, so the viewer's rail can keep its contrast (owner 2026-12-16)", async () => {
    const image = await createMedia(w.orgId)
    await prisma.media.update({ where: { id: image.id }, data: { dominantColor: '#3a5f8c' } })
    const plain = await createMedia(w.orgId)
    const page = (key: string, position: number, mediaId: string) => prisma.contentActivity.create({
      data: { lessonVersionId: versionId, activityKey: key, position, kind: 'text', title: 't', document: { ...textDoc('Photo'), background: { image: { mediaId } } } as any },
    })
    const rows = [await page('k6', 6, image.id), await page('k7', 7, plain.id)]
    const res = await get(token)
    await prisma.contentActivity.deleteMany({ where: { id: { in: rows.map((r) => r.id) } } })
    expect(res.body.media[image.id]).toMatchObject({ kind: 'image', dominantColor: '#3a5f8c' })
    expect(res.body.media[plain.id]).not.toHaveProperty('dominantColor')
    expect(previewPayloadSchema.safeParse(res.body).success).toBe(true)
  })

  it('a scheduled-lesson token carries the scheduled date', async () => {
    const t = signPreviewToken(claims(s.versionIds[0], undefined, s.scheduledLessonIds[0]))
    const res = await get(t)
    expect(res.status).toBe(200)
    expect(res.body.lesson.scheduledDate).toMatch(/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z$/)
    expect(previewPayloadSchema.safeParse(res.body).success).toBe(true)
  })

  it('the scheduled date is the full send timestamp, not its UTC calendar day', async () => {
    const late = new Date('2026-03-05T01:30:00.000Z') // 19:30 the evening before in US Central
    await prisma.scheduledLesson.update({ where: { id: s.scheduledLessonIds[0] }, data: { scheduledDate: late } })
    const res = await get(signPreviewToken(claims(s.versionIds[0], undefined, s.scheduledLessonIds[0])))
    expect(res.status).toBe(200)
    expect(res.body.lesson.scheduledDate).toBe('2026-03-05T01:30:00.000Z')
    expect(previewPayloadSchema.safeParse(res.body).success).toBe(true)
  })

  it('the request log never stores a preview path', async () => {
    await request(app).post(`/api/lessons/${w.lessonId}/preview-token`) // control: a 401 that the logger does store
    await get(token)
    await new Promise((r) => setTimeout(r, 500))
    expect(await prisma.activityLog.count({ where: { route: { contains: '/preview-token' } } })).toBeGreaterThan(0)
    expect(await prisma.activityLog.count({ where: { route: { startsWith: '/api/preview/' } } })).toBe(0)
  })
})
