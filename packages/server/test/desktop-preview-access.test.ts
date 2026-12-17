/**
 * desktop-preview D1, D5: the leader rule moved to `services/permission.ts`, and the payload's captions base.
 */
import { randomBytes, randomUUID } from 'node:crypto'
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { prisma } from '../src/lib/prisma.js'
import { canAccessIosApp } from '../src/services/permission.js'
import { buildPreviewPayload } from '../src/services/preview-payload.service.js'
import { createUserWithApiKey } from './helpers/api-auth.js'
import { createContentWorld, createMedia, destroyContentWorld, type ContentWorld } from './helpers/content-world.js'

const stamp = randomBytes(4).toString('hex')
let w: ContentWorld
let readyVideoId: string
let versionWithReadyVideo: string

beforeAll(async () => {
  w = await createContentWorld()
  readyVideoId = randomUUID()
  await createMedia(w.orgId, { videoId: readyVideoId })
  await prisma.video.update({
    where: { id: readyVideoId },
    data: { status: 'ready', transcriptStatus: 'ready', transcriptSegments: [{ start: 0, end: 1, text: 'hi' }] },
  })
  versionWithReadyVideo = w.draftVersionId
  await prisma.contentActivity.create({
    data: {
      lessonVersionId: versionWithReadyVideo, activityKey: 'k1', position: 1, kind: 'video', title: 'v',
      document: {
        schemaVersion: 1, kind: 'video', background: { color: '#000000' }, content: { type: 'video', videoId: readyVideoId },
        actions: [], chrome: { topAction: 'none' }, fallback: { title: 'x', body: 'y' },
      } as any,
    },
  })
})

afterAll(async () => { await destroyContentWorld(w) })

describe('canAccessIosApp (D5)', () => {
  it('only an active owner or role-holder is a leader', async () => {
    const u = await createUserWithApiKey({ email: `plain-${stamp}@content.test`, name: 'plain' })
    expect(await canAccessIosApp(u.userId)).toBe(false)
    expect(await canAccessIosApp(w.leader.userId)).toBe(true)
    await prisma.user.update({ where: { id: w.leader.userId }, data: { isActive: false } })
    expect(await canAccessIosApp(w.leader.userId)).toBe(false)
    await prisma.user.update({ where: { id: w.leader.userId }, data: { isActive: true } })
  })
})

describe('buildPreviewPayload captionsBase (D1)', () => {
  it('captionsUrl follows captionsBase', async () => {
    const payload = await buildPreviewPayload({ lessonVersionId: versionWithReadyVideo, captionsBase: `/api/lessons/${w.lessonId}/preview` })
    expect(payload.media[readyVideoId].captionsUrl).toBe(`/api/lessons/${w.lessonId}/preview/captions/${readyVideoId}`)
  })
})
