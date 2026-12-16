/**
 * content-cutover: a 1.0 VIDEO activity that names its video only by URL (no `videoId`) still imports as a video
 * when the library holds that Cloudflare Stream video.
 */
import { describe, expect, it } from 'vitest'
import { convertActivity, type OldActivity } from '../scripts/content-convert.js'

const UID = '6f3b58eafc8d30006a1721d42ffc6b11'
const old = (over: Partial<OldActivity>): OldActivity => ({
  id: '11111111-1111-4111-8111-111111111111', activityType: 'VIDEO', orderNumber: 1, title: 'Watch',
  readBlocks: [], sourceReferences: [], ...over,
})
const library = new Map([[UID, 'v-ready']])
const ctx = { videoIdForUid: (uid: string) => library.get(uid) }

describe('convertActivity — VIDEO', () => {
  it('finds the video by the Cloudflare uid in its URL when it has no videoId', () => {
    const r = convertActivity(old({ videoId: null, videoUrl: `https://customer-x.cloudflarestream.com/${UID}/manifest/video.m3u8` }), ctx)
    expect(r.activities).toHaveLength(1)
    expect(r.activities[0]).toMatchObject({ kind: 'video', document: { content: { type: 'video', videoId: 'v-ready' } } })
    expect(r.losses).toEqual([])
  })

  it('prefers the URL match over a videoId whose row is gone', () => {
    const r = convertActivity(old({ videoId: 'deleted', videoUrl: `https://videodelivery.net/${UID}` }), { ...ctx, videoExists: () => false })
    expect(r.activities[0].document.content.videoId).toBe('v-ready')
  })

  it('keeps its own videoId when that row exists', () => {
    const r = convertActivity(old({ videoId: 'v-own', videoUrl: `https://videodelivery.net/${UID}` }), { ...ctx, videoExists: () => true })
    expect(r.activities[0].document.content.videoId).toBe('v-own')
  })

  it('is still an empty text page, reported, when the URL names no library video', () => {
    const r = convertActivity(old({ videoId: null, videoUrl: 'https://customer-x.cloudflarestream.com/00000000000000000000000000000000' }), ctx)
    expect(r.activities[0].kind).toBe('text')
    expect(r.losses[0]).toMatch(/names no video/)
  })
})
