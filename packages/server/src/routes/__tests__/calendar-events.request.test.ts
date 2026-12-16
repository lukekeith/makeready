/**
 * GET /api/calendar/events — validation, 401 and the envelope (calendar-home §Contract).
 * The service is mocked; scope is covered by test/calendar-events.test.ts against a real DB.
 */
import express from 'express'
import request from 'supertest'
import { beforeEach, describe, expect, it, vi } from 'vitest'

vi.mock('../../lib/prisma.js', () => ({ prisma: {}, Prisma: {} }))
vi.mock('../../services/calendarService.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../services/calendarService.js')>()),
  listEvents: vi.fn(),
}))

import { listEvents } from '../../services/calendarService.js'
import calendarRoutes from '../calendar.js'

/** requireAuth passes when req.user and req.apiKeyId are set; `user` without an id = an API-key caller. */
function appAs(user: { id?: string; isActive: boolean }) {
  const app = express()
  app.use((req, _res, next) => {
    Object.assign(req, { user, apiKeyId: 'test-key' })
    next()
  })
  app.use('/api/calendar', calendarRoutes)
  return app
}

beforeEach(() => {
  vi.clearAllMocks()
  vi.mocked(listEvents).mockResolvedValue([])
})

describe('GET /api/calendar/events', () => {
  it('401s without a user id', async () => {
    const res = await request(appAs({ isActive: true })).get('/api/calendar/events?organizationId=o1&start=2026-03-01&end=2026-03-31')
    expect(res.status).toBe(401)
  })
  it('400s Invalid query without organizationId', async () => {
    const res = await request(appAs({ id: 'u1', isActive: true })).get('/api/calendar/events?start=2026-03-01&end=2026-03-31')
    expect(res.status).toBe(400)
    expect(res.body).toMatchObject({ success: false, error: 'Invalid query' })
  })
  it('400s Invalid query on a bad tz', async () => {
    const res = await request(appAs({ id: 'u1', isActive: true })).get('/api/calendar/events?organizationId=o1&start=2026-03-01&end=2026-03-31&tz=Not%2FAZone')
    expect(res.body).toMatchObject({ success: false, error: 'Invalid query' })
  })
  it.each(['', 'start=2026-03-31&end=2026-03-01', 'start=2024-01-01&end=2028-02-09', 'start=2026-02-30&end=2026-03-01'])(
    '400s Invalid date range for %s', async (q) => {
      const res = await request(appAs({ id: 'u1', isActive: true })).get(`/api/calendar/events?organizationId=o1&${q}`)
      expect(res.status).toBe(400)
      expect(res.body).toEqual({ success: false, error: 'Invalid date range' })
      expect(listEvents).not.toHaveBeenCalled()
    })
  it('passes user, org, range and tz (default UTC) to the service', async () => {
    const res = await request(appAs({ id: 'u1', isActive: true })).get('/api/calendar/events?organizationId=o1&start=2026-03-01&end=2026-03-31')
    expect(res.body).toEqual({ success: true, events: [] })
    expect(listEvents).toHaveBeenCalledWith('u1', 'o1', '2026-03-01', '2026-03-31', 'UTC')
  })
  it('500s with the envelope when the service throws', async () => {
    vi.mocked(listEvents).mockRejectedValue(new Error('boom'))
    const spy = vi.spyOn(console, 'error').mockImplementation(() => {})
    const res = await request(appAs({ id: 'u1', isActive: true })).get('/api/calendar/events?organizationId=o1&start=2026-03-01&end=2026-03-31')
    expect(res.status).toBe(500)
    expect(res.body).toEqual({ success: false, error: 'Failed to load calendar events' })
    spy.mockRestore()
  })
})
