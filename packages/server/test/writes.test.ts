/**
 * write-activity D13/D14: a member submits and re-submits a write response; a leader reads every response
 * and who has not written, a member reads only their own.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import request from 'supertest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { bearer } from './helpers/api-auth.js'
import { createContentWorld, destroyContentWorld, seedEnrolledProgram, type ContentWorld, type EnrolledProgram } from './helpers/content-world.js'
import { installLegacyAuthHelpers, legacyAgent } from './helpers/invitations-legacy-fixtures.js'
import { startInvitationHttpServer, stopInvitationHttpServer, type InvitationHttpServer } from './helpers/invitations-http.js'

installLegacyAuthHelpers(app, prisma)

const writeDocument = {
  schemaVersion: 1, kind: 'write', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
  fallback: { title: 'Write', body: '' },
  content: { type: 'write', title: 'Reflect', description: 'What stood out?' },
}
const pollDocument = {
  schemaVersion: 1, kind: 'poll', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
  fallback: { title: 'Poll', body: '' },
  content: { type: 'poll', prompt: { text: 'Which?' }, multiple: false, responseRequired: true, showResults: true, options: [{ id: 'a', label: 'A' }] },
}

describe('write submit and read', () => {
  let w: ContentWorld
  let s: EnrolledProgram
  let w2: ContentWorld
  let server: InvitationHttpServer
  let key: string
  let pollKey: string
  let stranger: { id: string }
  let idle: { id: string }
  let memberAgent: Awaited<ReturnType<typeof legacyAgent>>
  let idleAgent: Awaited<ReturnType<typeof legacyAgent>>
  let strangerAgent: Awaited<ReturnType<typeof legacyAgent>>

  const addActivity = async (activityKey: string, kind: string, document: object) => {
    const top = await prisma.contentActivity.aggregate({ where: { lessonVersionId: s.versionIds[0] }, _max: { position: true } })
    await prisma.contentActivity.create({
      data: { lessonVersionId: s.versionIds[0], activityKey, position: (top._max.position ?? 0) + 1, kind, title: kind, document },
    })
  }

  beforeAll(async () => {
    server = await startInvitationHttpServer(app)
    w = await createContentWorld()
    s = await seedEnrolledProgram(w, { lessons: 1 })
    await prisma.groupMember.create({ data: { groupId: s.groupId, memberId: s.memberId, isActive: true } })
    key = `write-${Date.now()}`
    pollKey = `poll-${Date.now()}`
    await addActivity(key, 'write', writeDocument)
    await addActivity(pollKey, 'poll', pollDocument)
    stranger = await prisma.member.create({ data: { phoneNumber: `+1557${Math.floor(1e7 + Math.random() * 9e7)}` } })
    idle = await prisma.member.create({ data: { phoneNumber: `+1558${Math.floor(1e7 + Math.random() * 9e7)}`, firstName: 'Ann', lastName: 'Lee' } })
    await prisma.groupMember.create({ data: { groupId: s.groupId, memberId: idle.id, isActive: true } })
    w2 = await createContentWorld()
    await seedEnrolledProgram(w2, { lessons: 1 })
    memberAgent = await legacyAgent(server, { memberId: s.memberId })
    idleAgent = await legacyAgent(server, { memberId: idle.id })
    strangerAgent = await legacyAgent(server, { memberId: stranger.id })
  })
  afterAll(async () => {
    await prisma.writeResponse.deleteMany({ where: { activityKey: key } })
    await prisma.member.deleteMany({ where: { id: { in: [stranger.id, idle.id] } } })
    await destroyContentWorld(w2)
    await destroyContentWorld(w)
    await stopInvitationHttpServer(server)
  })

  const submitRaw = (payload: object, agent = memberAgent, to = key) => agent.put(`/api/writes/${to}/response`).send(payload)
  const submitAs = (agent: typeof memberAgent, body: string) => submitRaw({ scheduledLessonId: s.scheduledLessonIds[0], body }, agent)
  const submit = (body: string) => submitAs(memberAgent, body)
  const submitOther = (body: string) => submitAs(idleAgent, body)
  const submitTo = (to: string, body: string) => submitRaw({ scheduledLessonId: s.scheduledLessonIds[0], body }, memberAgent, to)
  const readAsLeader = (a: Pick<ContentWorld, 'leader'>['leader']) =>
    request(app).get(`/api/writes/${key}/responses`).query({ enrollmentId: s.enrollmentId }).set('Authorization', bearer(a.token))
  const readAsMember = (agent: typeof memberAgent) => agent.get(`/api/writes/${key}/responses`).query({ enrollmentId: s.enrollmentId })
  const clear = () => prisma.writeResponse.deleteMany({ where: { activityKey: key } })

  it('re-submit replaces the response', async () => {
    await clear()
    const first = await submit('  First  ')
    expect(first.status).toBe(200); expect(first.body.body).toBe('First')
    const second = await submit('Second')
    const rows = await prisma.writeResponse.findMany({ where: { memberId: s.memberId, activityKey: key } })
    expect(rows.map(r => r.body)).toEqual(['Second'])
    expect(new Date(second.body.updatedAt).getTime()).toBeGreaterThanOrEqual(new Date(first.body.updatedAt).getTime())
  })

  it('refuses a bad body', async () => {
    expect((await submit('   ')).status).toBe(400)
    expect((await submit('x'.repeat(20001))).status).toBe(400)
    expect((await submitRaw({ scheduledLessonId: s.scheduledLessonIds[0], body: 'ok', extra: 1 })).status).toBe(400)
  })

  it('concurrent submits leave one row', async () => {
    await clear()
    await Promise.all(['a', 'b', 'c', 'd'].map(b => submit(b)))
    expect(await prisma.writeResponse.count({ where: { memberId: s.memberId, activityKey: key } })).toBe(1)
  })

  it('leader read', async () => {
    await clear()
    await submit('Mine')
    const r = await readAsLeader(w.leader)
    expect(r.status).toBe(200)
    expect(r.body.count).toBe(1)
    expect(r.body.responses).toEqual([{ member: { id: s.memberId, name: expect.any(String) }, body: 'Mine', updatedAt: expect.any(String) }])
    expect(r.body.notResponded.map((m: any) => m.id)).toEqual(expect.arrayContaining([idle.id]))
    expect(r.body.notResponded.map((m: any) => m.id)).not.toContain(s.memberId)
  })

  it('read 404, 400 and 401', async () => {
    expect((await readAsLeader(w2.leader)).status).toBe(404)
    expect((await request(app).get(`/api/writes/${key}/responses`).set('Authorization', bearer(w.leader.token))).status).toBe(400)
    expect((await request(app).get(`/api/writes/${key}/responses?enrollmentId=${s.enrollmentId}`)).status).toBe(401)
  })

  it('member read', async () => {
    await clear()
    expect((await readAsMember(memberAgent)).body).toEqual({ response: null })
    await submit('Mine')
    await submitOther('Theirs')
    const own = await readAsMember(memberAgent)
    expect(own.body).toEqual({ response: { body: 'Mine', updatedAt: expect.any(String) } })
    expect((await readAsMember(strangerAgent)).status).toBe(404)
  })

  // Last: it deactivates the member.
  it('submit 404s and 401', async () => {
    expect((await submitAs(strangerAgent, 'hi')).status).toBe(404)
    expect((await submitTo('not-a-key', 'hi')).status).toBe(404)
    expect((await submitTo(pollKey, 'hi')).status).toBe(404)
    await prisma.groupMember.update({ where: { groupId_memberId: { groupId: s.groupId, memberId: s.memberId } }, data: { isActive: false } })
    expect((await submit('hi')).status).toBe(404)
    expect((await request(app).put(`/api/writes/${key}/response`).send({ scheduledLessonId: s.scheduledLessonIds[0], body: 'hi' })).status).toBe(401)
  })
})
