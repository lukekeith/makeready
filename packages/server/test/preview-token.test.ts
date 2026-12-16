/**
 * member-preview D15, D30: the preview token is HMAC-signed, verified in constant time before its expiry is read.
 */
import { afterEach, describe, expect, it, vi } from 'vitest'
import { signPreviewToken, verifyPreviewToken } from '../src/services/preview-token.js'

const claims = { lessonVersionId: 'v', userId: 'u', scheduledLessonId: null as string | null }
const nowSeconds = () => Math.floor(Date.now() / 1000)

describe('preview token', () => {
  afterEach(() => vi.unstubAllEnvs())

  it('a forged token is invalid even when also expired', () => {
    const t = signPreviewToken({ ...claims, exp: 1 })
    const forged = t.slice(0, -2) + (t.endsWith('A') ? 'BB' : 'AA')
    expect(verifyPreviewToken(forged)).toEqual({ ok: false, reason: 'invalid' })
    expect(verifyPreviewToken(t)).toEqual({ ok: false, reason: 'expired' })
  })

  it('a valid token returns its claims', () => {
    const exp = nowSeconds() + 60
    const t = signPreviewToken({ ...claims, scheduledLessonId: 's', exp })
    expect(verifyPreviewToken(t)).toEqual({ ok: true, claims: { lessonVersionId: 'v', userId: 'u', scheduledLessonId: 's', exp } })
  })

  it('a token signed with another secret is invalid', () => {
    vi.stubEnv('PREVIEW_TOKEN_SECRET', 'one')
    const t = signPreviewToken({ ...claims, exp: nowSeconds() + 60 })
    vi.stubEnv('PREVIEW_TOKEN_SECRET', 'two')
    expect(verifyPreviewToken(t)).toEqual({ ok: false, reason: 'invalid' })
  })

  it('malformed tokens are invalid', () => {
    for (const bad of ['', 'abc', 'a.b.c', '.', 'e30.']) expect(verifyPreviewToken(bad)).toEqual({ ok: false, reason: 'invalid' })
  })

  it('a correctly signed token whose claims are not the expected shape is invalid', () => {
    const t = signPreviewToken({ lessonVersionId: 5, userId: 'u', scheduledLessonId: null, exp: nowSeconds() + 60 } as never)
    expect(verifyPreviewToken(t)).toEqual({ ok: false, reason: 'invalid' })
  })
})
