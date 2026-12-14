import express from 'express'
import request from 'supertest'
import { describe, expect, it, vi } from 'vitest'

const listLineArt = vi.hoisted(() => vi.fn())
vi.mock('../../services/line-art.js', () => ({ listLineArt }))

import lineArtRoutes from '../line-art.js'

function app(user?: Record<string, unknown>) {
  const a = express()
  a.use((req, _res, next) => {
    if (user) Object.assign(req, { user, apiKeyId: 'test-key', isAuthenticated: () => true })
    else Object.assign(req, { isAuthenticated: () => false })
    next()
  })
  a.use('/api/line-art', lineArtRoutes)
  return a
}

const art = [{ key: 'dove', name: 'Dove', kind: 'object', w: 169.7, h: 212, tags: ['peace'], strokes: [{ d: 'M0,0 L1,1', tone: 2 }] }]
const user = { id: 'u1', isActive: true }

describe('GET /api/line-art (line-art-editing §Contract, D18)', () => {
  it('401 without a session', async () => {
    await request(app()).get('/api/line-art').expect(401)
    expect(listLineArt).not.toHaveBeenCalled()
  })

  it('returns the library with its ETag, 304 when the caller already has it, 500 when the service throws', async () => {
    listLineArt.mockResolvedValue({ art, etag: '"abc123"' })
    const res = await request(app(user)).get('/api/line-art').expect(200)
    expect(res.body).toEqual({ success: true, art })
    expect(res.headers.etag).toBe('"abc123"')
    expect((await request(app(user)).get('/api/line-art').set('If-None-Match', '"abc123"').expect(304)).text).toBe('')
    listLineArt.mockRejectedValueOnce(new Error('db down'))
    expect((await request(app(user)).get('/api/line-art').expect(500)).body).toEqual({ success: false, error: 'Internal server error' })
  })
})
