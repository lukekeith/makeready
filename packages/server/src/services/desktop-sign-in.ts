/**
 * desktop-preview D7, D8, D16: the rules for a desktop viewer's Google sign-in — which return paths are valid, how the OAuth state
 * carries one, and where the visitor lands. The origin of a redirect never comes from the request.
 */

/** D8: the only two viewer routes a sign-in may return to. */
export const RETURN_PATH = /^\/preview\/(lessons|scheduled-lessons)\/[A-Za-z0-9_-]{1,64}$/

const STATE_PREFIX = 'desktop:'

const memberAppUrl = () => process.env.MEMBER_APP_URL?.replace(/\/+$/, '') || undefined

/** The value when it is a string matching `RETURN_PATH`, else null. */
export function validReturnPath(value: unknown): string | null {
  return typeof value === 'string' && RETURN_PATH.test(value) ? value : null
}

/** The OAuth state for a valid return path. */
export function desktopState(path: string): string {
  return `${STATE_PREFIX}${path}`
}

/** The path inside a `desktop:` state, re-validated (passport-oauth2 does not verify state), else null. */
export function desktopPathFromState(state: unknown): string | null {
  if (typeof state !== 'string' || !state.startsWith(STATE_PREFIX)) return null
  return validReturnPath(state.slice(STATE_PREFIX.length))
}

/** Where the callback sends the visitor: `MEMBER_APP_URL` + path in production, the bare path otherwise. */
export function desktopRedirect(path: string, options: { leadersOnly?: boolean } = {}): string {
  const base = process.env.NODE_ENV === 'production' ? memberAppUrl() : undefined
  return `${base ?? ''}${path}${options.leadersOnly ? '?signin=leaders-only' : ''}`
}

/** D16: the callback Google returns a desktop sign-in to, or undefined without `MEMBER_APP_URL` (the configured one applies). */
export function desktopCallbackUrl(): string | undefined {
  const base = memberAppUrl()
  return base ? `${base}/auth/google/callback` : undefined
}
