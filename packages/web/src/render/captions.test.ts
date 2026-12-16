// @vitest-environment happy-dom
import { afterEach, describe, expect, it, vi } from 'vitest'
import { prefetchCaptions } from './captions'

describe('prefetchCaptions (D35)', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('fetches each captionsUrl once and skips failures', async () => {
    const calls: string[] = []
    vi.stubGlobal('fetch', async (url: string) => {
      calls.push(url)
      if (url === '/c/1') return new Response('WEBVTT\n', { status: 200, headers: { 'content-type': 'text/vtt' } })
      if (url === '/c/3') throw new Error('offline')
      return new Response('', { status: 404 })
    })
    const m = await prefetchCaptions({ a: { captionsUrl: '/c/1' }, b: { captionsUrl: '/c/2' }, c: {}, d: { captionsUrl: '/c/3' } } as any)
    expect(Object.keys(m)).toEqual(['a'])
    expect(m.a).toMatch(/^blob:/)
    expect(calls).toEqual(['/c/1', '/c/2', '/c/3'])
  })
})
