/**
 * text-activity D35: errors on the new content routes are `{ success: false, error, code }`.
 * Services throw `ContentError`; routes hand any thrown error to `sendContentError`.
 */
import type { Response } from 'express'
import type { z } from 'zod'

export type ContentErrorCode = 'VALIDATION' | 'NOT_FOUND' | 'NOT_DRAFT' | 'LOCKED' | 'CONFLICT' | 'TOO_LARGE' | 'IN_USE' | 'INTERNAL' | 'POLL_LOCKED' | 'POLL_INCOMPLETE' | 'WRITE_LOCKED' | 'WRITE_INCOMPLETE' | 'FORBIDDEN' | 'YOUTUBE_INCOMPLETE' | 'YOUTUBE_UNAVAILABLE' | 'YOUTUBE_LOOKUP_FAILED' | 'INVALID_URL' | 'COVER_EXISTS' | 'COVER_NOT_FIRST' | 'CATALOGUE_INVALID' | 'NO_VERSION' | 'PREVIEW_UNAVAILABLE' | 'PREVIEW_GONE' | 'PREVIEW_INVALID' | 'PREVIEW_EXPIRED' | 'NO_TRANSCRIPT' | 'SIGN_IN_REQUIRED' | 'LEADERS_ONLY'

export class ContentError extends Error {
  constructor(
    readonly status: number,
    readonly code: ContentErrorCode,
    message: string,
    /** Extra body fields (e.g. `lessons` on POLL_INCOMPLETE), spread after `success`, `error`, `code`. */
    readonly details?: Record<string, unknown>,
  ) {
    super(message)
    this.name = 'ContentError'
  }
}

/**
 * Writes a `ContentError` as the contract's error body. Anything else is logged and answered
 * 500 `INTERNAL`: Express 4 never catches a rethrow from an async handler, so it would hang.
 */
export function sendContentError(res: Response, err: unknown): Response {
  if (err instanceof ContentError) {
    return res.status(err.status).json({ success: false, error: err.message, code: err.code, ...err.details })
  }
  console.error('Unexpected error on content route:', err)
  return res.status(500).json({ success: false, error: 'Internal server error', code: 'INTERNAL' })
}

/** Parses a request body; a failure is a 400 `VALIDATION` naming the first issue. */
export function parseContentBody<S extends z.ZodTypeAny>(schema: S, body: unknown): z.infer<S> {
  const parsed = schema.safeParse(body)
  if (!parsed.success) {
    const issue = parsed.error.issues[0]
    throw new ContentError(400, 'VALIDATION', [issue.path.join('.'), issue.message].filter(Boolean).join(': '))
  }
  return parsed.data
}
