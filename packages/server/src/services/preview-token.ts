/**
 * member-preview D15, D30: the preview token. Stateless and signed: `base64url(JSON claims) + '.' + base64url(HMAC-SHA256)`.
 * Verification compares the MAC in constant time before it reads the expiry, so a forged token is `invalid` whatever its `exp`.
 */
import { createHmac, timingSafeEqual } from 'node:crypto'
import { z } from 'zod'

/** The development secret used when `PREVIEW_TOKEN_SECRET` is unset outside production (D30). */
const DEV_SECRET = 'makeready-dev-preview-secret'

/** A preview token lives 15 minutes (D15). */
export const PREVIEW_TOKEN_TTL_SECONDS = 15 * 60

export interface PreviewClaims {
  lessonVersionId: string
  userId: string
  scheduledLessonId: string | null
  /** Unix seconds. */
  exp: number
}

export type PreviewVerification = { ok: true; claims: PreviewClaims } | { ok: false; reason: 'invalid' | 'expired' }

const claimsSchema = z.object({
  lessonVersionId: z.string(),
  userId: z.string(),
  scheduledLessonId: z.string().nullable(),
  exp: z.number(),
})

/** The signing secret, or null in production without `PREVIEW_TOKEN_SECRET` (callers answer 503 `PREVIEW_UNAVAILABLE`). */
export function previewSecret(): string | null {
  const configured = process.env.PREVIEW_TOKEN_SECRET
  if (configured) return configured
  return process.env.NODE_ENV === 'production' ? null : DEV_SECRET
}

const mac = (secret: string, body: string) => createHmac('sha256', secret).update(body).digest()

export function signPreviewToken(claims: PreviewClaims): string {
  const secret = previewSecret()
  if (!secret) throw new Error('PREVIEW_TOKEN_SECRET is not set')
  const body = Buffer.from(JSON.stringify(claims)).toString('base64url')
  return `${body}.${mac(secret, body).toString('base64url')}`
}

export function verifyPreviewToken(token: string): PreviewVerification {
  const invalid = { ok: false, reason: 'invalid' } as const
  const secret = previewSecret()
  const parts = token.split('.')
  if (!secret || parts.length !== 2) return invalid
  const [body, signature] = parts
  const given = Buffer.from(signature, 'base64url')
  const expected = mac(secret, body)
  if (given.length !== expected.length || !timingSafeEqual(given, expected)) return invalid
  let parsed: z.SafeParseReturnType<unknown, PreviewClaims>
  try {
    parsed = claimsSchema.safeParse(JSON.parse(Buffer.from(body, 'base64url').toString('utf8')))
  } catch {
    return invalid
  }
  if (!parsed.success) return invalid
  if (parsed.data.exp <= Math.floor(Date.now() / 1000)) return { ok: false, reason: 'expired' }
  return { ok: true, claims: parsed.data }
}
