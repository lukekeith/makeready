// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { previewPayloadSchema } from '@makeready/document'
import catalogueFixture from '../../e2e/fixtures/design-catalogue.json'
import payloadFixture from '../../e2e/fixtures/preview-payload.json'
import { PreviewStore } from './PreviewStore'

const fixture = (name: 'design-catalogue.json' | 'preview-payload.json') =>
  name === 'design-catalogue.json' ? catalogueFixture : payloadFixture

type Reply = { status: number; body: unknown }
/** A stand-in for `fetch` that answers by URL and records every call. */
function mockFetch(replies: Record<string, Reply>) {
  const calls: { url: string; method: string; body?: unknown }[] = []
  vi.stubGlobal('fetch', async (input: string, init?: RequestInit) => {
    calls.push({ url: input, method: init?.method ?? 'GET', body: init?.body })
    const reply = replies[input]
    if (!reply) throw new Error(`unmocked ${input}`)
    return new Response(JSON.stringify(reply.body), { status: reply.status, headers: { 'content-type': 'application/json' } })
  })
  return calls
}

/** `mockFetch` over `replies` plus C5's fixture. */
const serve = (replies: Record<string, Reply>) =>
  mockFetch({ ...replies, '/api/design-catalogue': { status: 200, body: fixture('design-catalogue.json') } })
const ok = { status: 200, body: fixture('preview-payload.json') }
const lesson = { kind: 'lesson', id: 'L1' } as const

describe('PreviewStore', () => {
  let posted: unknown[]
  beforeEach(() => {
    posted = []
    ;(window as any).webkit = { messageHandlers: { lessonPreview: { postMessage: (m: unknown) => posted.push(m) } } }
  })
  afterEach(() => {
    delete (window as any).webkit
    vi.unstubAllGlobals()
  })

  it('a 410 marks the store expired and tells the host', async () => {
    mockFetch({
      '/api/preview/t': { status: 410, body: { success: false, code: 'PREVIEW_EXPIRED' } },
      '/api/design-catalogue': { status: 200, body: fixture('design-catalogue.json') },
    })
    const s = new PreviewStore()
    await s.load({ kind: 'token', id: 't' })
    expect(s.status).toBe('expired')
    expect(posted).toEqual([{ type: 'expired' }])
  })

  it('a valid payload and catalogue make the store ready', async () => {
    const calls = mockFetch({
      '/api/preview/t': { status: 200, body: fixture('preview-payload.json') },
      '/api/design-catalogue': { status: 200, body: fixture('design-catalogue.json') },
    })
    const s = new PreviewStore()
    await s.load({ kind: 'token', id: 't' })
    expect(s.status).toBe('ready')
    expect(s.payload?.preview).toBe(true)
    expect(s.catalogue?.textThemes.length).toBeGreaterThan(0)
    expect(calls.every((c) => c.method === 'GET')).toBe(true)
    expect(posted).toEqual([])
  })

  it('the fixture payload validates against the C3 schema', () => {
    expect(previewPayloadSchema.safeParse(fixture('preview-payload.json')).success).toBe(true)
  })

  it('a forged token, a gone version, a network failure and a malformed body all fail', async () => {
    for (const reply of [
      { status: 401, body: { code: 'PREVIEW_INVALID' } },
      { status: 404, body: { code: 'PREVIEW_GONE' } },
      { status: 200, body: { preview: false } },
    ]) {
      mockFetch({ '/api/preview/t': reply, '/api/design-catalogue': { status: 200, body: fixture('design-catalogue.json') } })
      const s = new PreviewStore()
      await s.load({ kind: 'token', id: 't' })
      expect(s.status).toBe('failed')
    }
    vi.stubGlobal('fetch', async () => { throw new TypeError('offline') })
    const s = new PreviewStore()
    await s.load({ kind: 'token', id: 't' })
    expect(s.status).toBe('failed')
    expect(posted).toEqual([])
  })

  it('a payload with extra fields and an unknown activity kind still loads (D37, additive server changes)', async () => {
    const body: any = structuredClone(payloadFixture)
    body.futureField = 1
    body.lesson.futureField = 'x'
    body.activities[0].futureField = true
    body.activities.push({ ...structuredClone(body.activities[0]), activityKey: 'act-future', kind: 'hologram' })
    const first = Object.values(body.media)[0] as any
    if (first) first.futureField = 1
    expect(previewPayloadSchema.safeParse(body).success).toBe(false)
    mockFetch({
      '/api/preview/t': { status: 200, body },
      '/api/design-catalogue': { status: 200, body: fixture('design-catalogue.json') },
    })
    const s = new PreviewStore()
    await s.load({ kind: 'token', id: 't' })
    expect(s.status).toBe('ready')
    expect(s.payload?.activities.map((a) => a.kind)).not.toContain('hologram')
  })

  it('the token is URL-encoded into the path', async () => {
    const calls = mockFetch({
      '/api/preview/a%2Fb': { status: 410, body: {} },
      '/api/design-catalogue': { status: 200, body: fixture('design-catalogue.json') },
    })
    await new PreviewStore().load({ kind: 'token', id: 'a/b' })
    expect(calls.map((c) => c.url)).toContain('/api/preview/a%2Fb')
  })

  it('?muted=1 sets muted', () => {
    expect(new PreviewStore('?muted=1').muted).toBe(true)
    expect(new PreviewStore('').muted).toBe(false)
    expect(new PreviewStore('?muted=0').muted).toBe(false)
  })

  it('a lesson source fetches C12, a scheduled one C13', async () => {
    const calls = serve({ '/api/lessons/L1/preview': ok, '/api/scheduled-lessons/S1/preview': ok })
    const s = new PreviewStore('')
    await s.load(lesson); expect(s.status).toBe('ready')
    await s.load({ kind: 'scheduledLesson', id: 'S1' })
    expect(calls.map((c) => c.url)).toContain('/api/scheduled-lessons/S1/preview')
  })

  it.each([
    [401, 'SIGN_IN_REQUIRED', 'signIn'], [403, 'LEADERS_ONLY', 'leadersOnly'],
    [404, 'NOT_FOUND', 'noAccess'], [404, 'NO_VERSION', 'nothingToPreview'], [500, 'INTERNAL', 'failed'],
  ])('%i %s → %s', async (status, code, expected) => {
    serve({ '/api/lessons/L1/preview': { status, body: { success: false, error: 'x', code } } })
    const s = new PreviewStore('')
    await s.load(lesson)
    expect(s.status).toBe(expected)
  })

  it('a user whose session user was deleted (C12 answers 500) fails', async () => {
    serve({ '/api/lessons/L1/preview': { status: 500, body: { success: false, error: 'Failed to deserialize user' } } })
    const s = new PreviewStore('')
    await s.load(lesson)
    expect(s.status).toBe('failed')
  })

  it('the sign-in and leaders-only screens drop the query', async () => {
    window.history.replaceState(null, '', '/preview/lessons/L1?signin=leaders-only')
    serve({ '/api/lessons/L1/preview': { status: 403, body: { code: 'LEADERS_ONLY' } } })
    await new PreviewStore('?signin=leaders-only').load(lesson)
    expect(window.location.search).toBe('')
  })

  it('?signin=leaders-only turns a 401 into leaders-only, but a 200 still plays', async () => {
    serve({ '/api/lessons/L1/preview': { status: 401, body: { code: 'SIGN_IN_REQUIRED' } } })
    const s = new PreviewStore('?signin=leaders-only')
    await s.load(lesson)
    expect(s.status).toBe('leadersOnly')
    serve({ '/api/lessons/L1/preview': ok })
    await s.retry()
    expect(s.status).toBe('ready')
  })

  it('retry reloads the stored source; devSignIn posts the Fixtures login, then reloads', async () => {
    const calls = serve({ '/api/scheduled-lessons/S1/preview': { status: 500, body: {} } })
    const s = new PreviewStore('')
    await s.load({ kind: 'scheduledLesson', id: 'S1' })
    await s.retry()
    expect(calls.filter((c) => c.url === '/api/scheduled-lessons/S1/preview')).toHaveLength(2)
    const more = serve({ '/auth/dev-login': { status: 200, body: { success: true } }, '/api/scheduled-lessons/S1/preview': ok })
    await s.devSignIn()
    const login = more.find((c) => c.url === '/auth/dev-login')
    expect(login?.method).toBe('POST')
    expect(login?.body).toBe('{"email":"fixtures@makeready.local"}')
    expect(s.status).toBe('ready')
  })
})
