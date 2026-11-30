import express from 'express'
import request from 'supertest'
import { beforeEach, describe, expect, it, vi } from 'vitest'

const prismaMock = vi.hoisted(() => ({
  group: { findUnique: vi.fn() },
  member: { findUnique: vi.fn() },
}))
vi.mock('../../lib/prisma.js', () => ({ prisma: prismaMock, Prisma: {} }))
vi.mock('../../services/invite.js', () => ({ sendGroupInvite: vi.fn(), getInviteByToken: vi.fn() }))
vi.mock('../../services/permission.js', () => ({ canManageOrgContent: vi.fn() }))
vi.mock('../../services/membership-event.js', () => ({ recordMembershipEvent: vi.fn() }))

import { sendGroupInvite } from '../../services/invite.js'
import { canManageOrgContent } from '../../services/permission.js'
import invitesRoutes from '../invites.js'

const GROUP_ID = '123e4567-e89b-12d3-a456-426614174000'

function appAs(userId: string) {
  const app = express()
  app.use(express.json())
  app.use((req, _res, next) => {
    Object.assign(req, { user: { id: userId, name: 'Leader' }, isAuthenticated: () => true })
    next()
  })
  app.use('/api/invites', invitesRoutes)
  return app
}

beforeEach(() => {
  vi.clearAllMocks()
  prismaMock.group.findUnique.mockResolvedValue({ id: GROUP_ID, name: 'Prayer Team', organizationId: 'org1', creatorId: 'u1' })
  prismaMock.member.findUnique.mockResolvedValue(null)
  vi.mocked(canManageOrgContent).mockResolvedValue(true)
  vi.mocked(sendGroupInvite).mockResolvedValue({ success: true, inviteId: 'inv1', inviteUrl: 'http://x/join' })
})


// Owner ruling 2026-11-29: SMS is not supported yet. When the SMS step fails, the route answers
// with a stable code the apps can match, instead of the raw provider/template error.
describe('POST /api/invites/send when the SMS step fails', () => {
  it('returns 400 with code SMS_UNAVAILABLE', async () => {
    vi.mocked(sendGroupInvite).mockResolvedValue({ success: false, smsFailed: true, error: 'Template not found: group-invite-v1' })
    const res = await request(appAs('u1'))
      .post('/api/invites/send')
      .send({ groupId: GROUP_ID, recipientPhone: '+12145550100', recipientName: 'Tony' })
    expect(res.status).toBe(400)
    expect(res.body).toEqual({ success: false, code: 'SMS_UNAVAILABLE', error: 'SMS invite unavailable' })
  })

  it('keeps the plain error for a non-SMS failure', async () => {
    vi.mocked(sendGroupInvite).mockResolvedValue({ success: false, error: 'Invite is no longer valid' })
    const res = await request(appAs('u1'))
      .post('/api/invites/send')
      .send({ groupId: GROUP_ID, recipientPhone: '+12145550100', recipientName: 'Tony' })
    expect(res.status).toBe(400)
    expect(res.body).toEqual({ success: false, error: 'Invite is no longer valid' })
  })
})
