import { beforeEach, describe, expect, it, vi } from 'vitest'

vi.mock('../storage.js', () => ({
  uploadToR2: vi.fn().mockResolvedValue('https://images.example/x'),
  deleteFromR2: vi.fn(),
}))

import { uploadToR2 } from '../storage.js'
import { acceptance, copyCover, extractStartTime, lookupVideos, parseDurationSeconds } from '../youtube.js'

const item = (over: any = {}) => ({ id: 'GQI72THyO5I', snippet: { title: 'T', channelTitle: 'C', thumbnails: {} }, contentDetails: { duration: 'PT7M43S' }, status: { privacyStatus: 'public', embeddable: true }, ...over })

beforeEach(() => {
  vi.mocked(uploadToR2).mockClear()
  vi.spyOn(console, 'warn').mockImplementation(() => {})
})

describe('youtube service', () => {
  it('start times in every form', () => {
    expect(extractStartTime('https://youtu.be/GQI72THyO5I?t=90')).toBe(90)
    expect(extractStartTime('https://www.youtube.com/watch?v=GQI72THyO5I&t=1m30s')).toBe(90)
    expect(extractStartTime('https://www.youtube.com/watch?v=GQI72THyO5I&start=1h2m3s')).toBe(3723)
    expect(extractStartTime('https://youtu.be/GQI72THyO5I?t=90s')).toBe(90)
    expect(extractStartTime('https://youtu.be/GQI72THyO5I')).toBeNull()
  })

  it('acceptance per D2', () => {
    expect(acceptance(item())).toBeNull()
    expect(acceptance(item({ status: { privacyStatus: 'unlisted', embeddable: true } }))).toBeNull()
    expect(acceptance(undefined)).toBe('not_found')
    expect(acceptance(item({ status: { privacyStatus: 'private', embeddable: true } }))).toBe('private')
    expect(acceptance(item({ status: { privacyStatus: 'public', embeddable: false } }))).toBe('not_embeddable')
    expect(acceptance(item({ contentDetails: { duration: 'PT1M', contentRating: { ytRating: 'ytAgeRestricted' } } }))).toBe('age_restricted')
    expect(acceptance(item({ contentDetails: { duration: 'PT1M', regionRestriction: { blocked: ['DE'] } } }))).toBeNull()
    expect(parseDurationSeconds('PT7M43S')).toBe(463)
  })

  it('lookupVideos calls videos.list once with every part and throws on failure', async () => {
    const fetchImpl = vi.fn().mockResolvedValue(new Response(JSON.stringify({ items: [item()] }), { status: 200 }))
    expect(await lookupVideos(['GQI72THyO5I', 'G-2e9mMf7E8'], { apiKey: 'k', fetchImpl })).toHaveLength(1)
    const url = new URL(fetchImpl.mock.calls[0][0])
    expect(url.searchParams.get('part')).toBe('snippet,contentDetails,status,statistics,topicDetails')
    expect(url.searchParams.get('id')).toBe('GQI72THyO5I,G-2e9mMf7E8')
    await expect(lookupVideos(['GQI72THyO5I'], { apiKey: 'k', fetchImpl: vi.fn().mockResolvedValue(new Response('{}', { status: 403 })) })).rejects.toThrow()
    await expect(lookupVideos(['GQI72THyO5I'], { apiKey: 'k', fetchImpl: vi.fn().mockRejectedValue(new TypeError('net')) })).rejects.toThrow()
  })

  it('lookupVideos answers [] without a request and refuses more than 50 IDs', async () => {
    const fetchImpl = vi.fn()
    expect(await lookupVideos([], { apiKey: 'k', fetchImpl })).toEqual([])
    expect(fetchImpl).not.toHaveBeenCalled()
    await expect(lookupVideos(Array(51).fill('GQI72THyO5I'), { apiKey: 'k', fetchImpl })).rejects.toThrow()
  })

  it('copyCover takes the largest i.ytimg.com thumbnail and a versioned key', async () => {
    const fetchImpl = vi.fn().mockResolvedValue(new Response(new Uint8Array([1, 2, 3]), { status: 200, headers: { 'content-type': 'image/jpeg' } }))
    const thumbs = { high: { url: 'https://i.ytimg.com/vi/x/hq.jpg' }, maxres: { url: 'https://i.ytimg.com/vi/x/max.jpg' } }
    const key = await copyCover('GQI72THyO5I', item({ snippet: { thumbnails: thumbs } }), { fetchImpl, now: new Date(1700000000000) })
    expect(fetchImpl.mock.calls[0][0]).toBe('https://i.ytimg.com/vi/x/max.jpg')
    expect(key).toBe('youtube-covers/GQI72THyO5I-1700000000000.jpg')
    expect(uploadToR2).toHaveBeenCalledWith(key, expect.any(Buffer), 'image/jpeg')
  })

  it('copyCover refuses other hosts, non-images and failures with null', async () => {
    const ok = () => new Response(new Uint8Array([1]), { status: 200, headers: { 'content-type': 'image/jpeg' } })
    expect(await copyCover('GQI72THyO5I', item({ snippet: { thumbnails: { high: { url: 'https://evil.example/x.jpg' } } } }), { fetchImpl: vi.fn().mockResolvedValue(ok()) })).toBeNull()
    expect(await copyCover('GQI72THyO5I', item({ snippet: { thumbnails: { high: { url: 'https://i.ytimg.com/x.jpg' } } } }), { fetchImpl: vi.fn().mockResolvedValue(new Response('<html>', { status: 200, headers: { 'content-type': 'text/html' } })) })).toBeNull()
    expect(await copyCover('GQI72THyO5I', item({ snippet: { thumbnails: { high: { url: 'https://i.ytimg.com/x.jpg' } } } }), { fetchImpl: vi.fn().mockRejectedValue(new Error('x')) })).toBeNull()
  })

  it('copyCover refuses an oversized body', async () => {
    const big = new Response(new Uint8Array(5 * 1024 * 1024 + 1), { status: 200, headers: { 'content-type': 'image/jpeg' } })
    const thumbs = { high: { url: 'https://i.ytimg.com/x.jpg' } }
    expect(await copyCover('GQI72THyO5I', item({ snippet: { thumbnails: thumbs } }), { fetchImpl: vi.fn().mockResolvedValue(big) })).toBeNull()
    expect(uploadToR2).not.toHaveBeenCalled()
  })
})
