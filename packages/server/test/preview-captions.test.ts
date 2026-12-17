/**
 * member-preview C4 (D6, D18): GET /api/preview/:token/captions/:videoId, WebVTT from a video's transcript segments.
 */
import { randomUUID } from 'node:crypto'
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import request from 'supertest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { segmentsToVtt } from '../src/services/preview-captions.service.js'
import { signPreviewToken } from '../src/services/preview-token.js'
import { createContentWorld, createMedia, destroyContentWorld, type ContentWorld } from './helpers/content-world.js'

let w: ContentWorld
let token: string
let forged: string
let videoWithSegments: string
let videoWithoutTranscript: string
let otherOrgVideo: string

const videoDoc = (videoId: string) => ({
  schemaVersion: 1, kind: 'video', background: { color: '#000000' }, content: { type: 'video', videoId },
  actions: [], chrome: { topAction: 'none' }, fallback: { title: 'x', body: 'y' },
})

beforeAll(async () => {
  w = await createContentWorld()
  videoWithSegments = randomUUID()
  videoWithoutTranscript = randomUUID()
  otherOrgVideo = randomUUID()
  await createMedia(w.orgId, { videoId: videoWithSegments })
  await createMedia(w.orgId, { videoId: videoWithoutTranscript })
  await createMedia(w.otherOrgId, { videoId: otherOrgVideo })
  const segments = [{ text: 'Hello', startMs: 0, endMs: 1500 }]
  await prisma.video.update({ where: { id: videoWithSegments }, data: { transcriptStatus: 'ready', transcriptSegments: segments } })
  await prisma.video.update({ where: { id: otherOrgVideo }, data: { transcriptStatus: 'ready', transcriptSegments: segments } })
  for (const [i, id] of [videoWithSegments, videoWithoutTranscript].entries()) {
    await prisma.contentActivity.create({
      data: { lessonVersionId: w.draftVersionId, activityKey: `v${i}`, position: i + 1, kind: 'video', title: 'v', document: videoDoc(id) as any },
    })
  }
  const claims = { lessonVersionId: w.draftVersionId, userId: w.leader.userId, scheduledLessonId: null, exp: Math.floor(Date.now() / 1000) + 600 }
  token = signPreviewToken(claims)
  forged = `${token.split('.')[0]}.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA`
})

afterAll(async () => { await destroyContentWorld(w) })

describe('segmentsToVtt', () => {
  it('segmentsToVtt writes one cue per segment and skips malformed ones', () => {
    const vtt = segmentsToVtt([
      { text: 'Hello --> world', startMs: 0, endMs: 1500 },
      { text: 'bad', startMs: 2000, endMs: 1000 },
      { text: 'a\n\n\nb', startMs: 3_600_000, endMs: 3_601_250 },
    ])
    expect(vtt).toBe('WEBVTT\n\n00:00:00.000 --> 00:00:01.500\nHello --&gt; world\n\n01:00:00.000 --> 01:00:01.250\na\nb\n')
  })

  it('skips a segment missing a field or with non-finite times, and tolerates a non-array', () => {
    expect(segmentsToVtt([{ startMs: 0, endMs: 5 }, { text: 'x', startMs: 'a', endMs: 5 }, { text: 'y', startMs: 0, endMs: Infinity }, null]))
      .toBe('WEBVTT\n')
    expect(segmentsToVtt(null)).toBe('WEBVTT\n')
  })
})

describe('C4 GET /api/preview/:token/captions/:videoId', () => {
  it('C4 serves VTT for a video in the token version', async () => {
    const res = await request(app).get(`/api/preview/${token}/captions/${videoWithSegments}`)
    expect(res.status).toBe(200)
    expect(res.headers['content-type']).toMatch(/^text\/vtt; charset=utf-8/)
    expect(res.text).toBe('WEBVTT\n\n00:00:00.000 --> 00:00:01.500\nHello\n')
  })

  it('C4 is 404 NO_TRANSCRIPT without segments and for a video outside the version', async () => {
    const a = await request(app).get(`/api/preview/${token}/captions/${videoWithoutTranscript}`)
    const b = await request(app).get(`/api/preview/${token}/captions/${otherOrgVideo}`)
    expect([a.status, a.body.code, b.status, b.body.code]).toEqual([404, 'NO_TRANSCRIPT', 404, 'NO_TRANSCRIPT'])
  })

  it('C4 answers 401 for a forged token', async () => {
    expect((await request(app).get(`/api/preview/${forged}/captions/${videoWithSegments}`)).status).toBe(401)
  })

  it('C4 answers 410 for an expired token', async () => {
    const expired = signPreviewToken({ lessonVersionId: w.draftVersionId, userId: w.leader.userId, scheduledLessonId: null, exp: Math.floor(Date.now() / 1000) - 5 })
    expect((await request(app).get(`/api/preview/${expired}/captions/${videoWithSegments}`)).status).toBe(410)
  })
})
