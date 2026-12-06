/**
 * youtube-activity D16 / F13: every other limiter skips under NODE_ENV=test, so this one is exported
 * with a `skip` option and its 429 is proved on a small app with the skip off.
 */
import express from 'express'
import request from 'supertest'
import { describe, expect, it } from 'vitest'
import { createLookupLimiter } from '../youtube.js'

function mini() {
  const app = express()
  app.use((req, _res, next) => {
    ;(req as any).user = { id: String(req.headers['x-user']) }
    next()
  })
  app.post('/lookup', createLookupLimiter({ skip: () => false }), (_req, res) => res.json({ ok: true }))
  return app
}

describe('lookup limiter', () => {
  it('the 31st lookup in a minute from one user is 429', async () => {
    const shared = mini()
    const as = (id: string) => request(shared).post('/lookup').set('x-user', id)
    for (let i = 0; i < 30; i++) expect((await as('u1')).status).toBe(200)
    const limited = await as('u1')
    expect(limited.status).toBe(429)
    expect(limited.body).toEqual({ success: false, error: 'Too many video checks, please slow down', code: 'RATE_LIMITED' })
    expect((await as('u2')).status).toBe(200)
  })
})
