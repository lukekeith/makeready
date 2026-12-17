/**
 * preview-hosting D9: with no viewer folder a /preview page load falls through to requestLogger, which must skip it.
 */
import { describe, expect, it, vi } from 'vitest'
import request from 'supertest'

vi.hoisted(() => {
  process.env.VERBOSE_LOGGING = 'true'
  delete process.env.MEMBER_VIEWER_DIR
})

import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'

describe('member viewer, no build present', () => {
  it('a /preview page load writes no activity-log line (D9)', async () => {
    await request(app).get('/api/lessons/x/preview-token') // control: a line the logger does store
    await request(app).get('/preview/tok-log-check').set('User-Agent', 'Mozilla/5.0')
    await new Promise((r) => setTimeout(r, 500))
    expect(await prisma.activityLog.count({ where: { route: { contains: '/preview-token' } } })).toBeGreaterThan(0)
    expect(await prisma.activityLog.count({ where: { route: { startsWith: '/preview/' } } })).toBe(0)
  })
})
