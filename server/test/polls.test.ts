/**
 * poll-activity D4/D11/D15/D17: a member submits and re-submits a poll answer; the summary shows a leader
 * names and a member counts.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import request from 'supertest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { bearer, createUserWithApiKey } from './helpers/api-auth.js'
import { createContentWorld, customizeForEnrollment, destroyContentWorld, seedEnrolledProgram, type ContentWorld, type EnrolledProgram } from './helpers/content-world.js'
import { installLegacyAuthHelpers, legacyAgent } from './helpers/invitations-legacy-fixtures.js'
import { startInvitationHttpServer, stopInvitationHttpServer, type InvitationHttpServer } from './helpers/invitations-http.js'

installLegacyAuthHelpers(app, prisma)

const pollDocument = (opts: { multiple: boolean; showResults: boolean }) => ({
  schemaVersion: 1, kind: 'poll', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
  fallback: { title: 'Poll', body: '' },
  content: {
    type: 'poll', prompt: { text: 'Which?' }, multiple: opts.multiple, responseRequired: true, showResults: opts.showResults,
    options: [{ id: 'a', label: 'A' }, { id: 'b', label: 'B' }, { id: 'c', label: 'C' }],
  },
})

describe('poll submit and summary', () => {
  let w: ContentWorld
  let s: EnrolledProgram
  let server: InvitationHttpServer
  let key: string
  let activityId: string
  let stranger: { id: string }
  let idle: { id: string; phoneNumber: string }
  let nameless: { id: string; phoneNumber: string }
  let w2: ContentWorld
  let s2: EnrolledProgram
  let key2: string
  let memberAgent: Awaited<ReturnType<typeof legacyAgent>>
  let strangerAgent: Awaited<ReturnType<typeof legacyAgent>>

  beforeAll(async () => {
    server = await startInvitationHttpServer(app)
    w = await createContentWorld()
    s = await seedEnrolledProgram(w, { lessons: 1 })
    await prisma.groupMember.create({ data: { groupId: s.groupId, memberId: s.memberId, isActive: true } })
    const last = await prisma.contentActivity.aggregate({ where: { lessonVersionId: s.versionIds[0] }, _max: { position: true } })
    key = `poll-${Date.now()}`
    const row = await prisma.contentActivity.create({
      data: {
        lessonVersionId: s.versionIds[0], activityKey: key, position: (last._max.position ?? 0) + 1, kind: 'poll', title: 'Poll',
        document: pollDocument({ multiple: false, showResults: true }),
      },
    })
    activityId = row.id
    stranger = await prisma.member.create({ data: { phoneNumber: `+1557${Math.floor(1e7 + Math.random() * 9e7)}` } })
    idle = await prisma.member.create({ data: { phoneNumber: `+1558${Math.floor(1e7 + Math.random() * 9e7)}`, firstName: 'Ann', lastName: 'Lee' } })
    nameless = await prisma.member.create({ data: { phoneNumber: `+1559${Math.floor(1e7 + Math.random() * 9e7)}` } })
    await prisma.groupMember.createMany({ data: [{ groupId: s.groupId, memberId: idle.id, isActive: true }, { groupId: s.groupId, memberId: nameless.id, isActive: true }] })
    w2 = await createContentWorld()
    s2 = await seedEnrolledProgram(w2, { lessons: 2 })
    key2 = `poll2-${Date.now()}`
    await prisma.groupMember.create({ data: { groupId: s2.groupId, memberId: s2.memberId, isActive: true } })
    const customized = await customizeForEnrollment(s2, 1)
    for (const [versionId, label] of [[s2.versionIds[0], 'Old'], [customized.id, 'New']] as const) {
      const top = await prisma.contentActivity.aggregate({ where: { lessonVersionId: versionId }, _max: { position: true } })
      await prisma.contentActivity.create({
        data: {
          lessonVersionId: versionId, activityKey: key2, position: (top._max.position ?? 0) + 1, kind: 'poll', title: 'Poll',
          document: { ...pollDocument({ multiple: false, showResults: true }), content: { ...pollDocument({ multiple: false, showResults: true }).content, options: [{ id: 'a', label }] } },
        },
      })
    }
    memberAgent = await legacyAgent(server, { memberId: s.memberId })
    strangerAgent = await legacyAgent(server, { memberId: stranger.id })
  })
  afterAll(async () => {
    await prisma.pollResponse.deleteMany({ where: { activityKey: key } })
    await prisma.pollResponse.deleteMany({ where: { activityKey: key2 } })
    await prisma.member.deleteMany({ where: { id: { in: [stranger.id, idle.id, nameless.id] } } })
    await destroyContentWorld(w2)
    await destroyContentWorld(w)
    await stopInvitationHttpServer(server)
  })

  const send = (agent: typeof memberAgent, optionIds: string[]) =>
    agent.put(`/api/polls/${key}/response`).send({ scheduledLessonId: s.scheduledLessonIds[0], optionIds })
  const submit = (optionIds: string[]) => send(memberAgent, optionIds)
  const submitAs = (agent: typeof memberAgent, optionIds: string[]) => send(agent, optionIds)
  const summaryAsLeader = (a: Pick<ContentWorld, 'leader'>['leader']) =>
    request(app).get(`/api/polls/${key}/summary`).query({ enrollmentId: s.enrollmentId }).set('Authorization', bearer(a.token))
  const summaryAsMember = () => memberAgent.get(`/api/polls/${key}/summary`).query({ enrollmentId: s.enrollmentId })
  const setDocument = (opts: { multiple: boolean; showResults: boolean }) =>
    prisma.contentActivity.update({ where: { id: activityId }, data: { document: pollDocument(opts) } })
  const makeMultiple = (multiple: boolean) => setDocument({ multiple, showResults: true })
  const setShowResults = (showResults: boolean) => setDocument({ multiple: false, showResults })
  const clear = () => prisma.pollResponse.deleteMany({ where: { activityKey: key } })

  it('re-submit replaces the pick', async () => {
    await clear()
    expect((await submit(['a'])).body).toEqual({ optionIds: ['a'] })
    await submit(['b'])
    const rows = await prisma.pollResponse.findMany({ where: { memberId: s.memberId, activityKey: key } })
    expect(rows.map(r => r.optionId)).toEqual(['b'])
  })

  it('refuses bad option ids', async () => {
    await makeMultiple(false)
    expect((await submit(['a', 'b'])).status).toBe(400)
    expect((await submit(['zzz'])).status).toBe(400)
    expect((await submit(['a', 'a'])).status).toBe(400)
    expect((await submit([])).status).toBe(400)
  })

  it('multiple stores every pick', async () => {
    await clear()
    await makeMultiple(true)
    await submit(['a', 'c'])
    expect(await prisma.pollResponse.count({ where: { memberId: s.memberId, activityKey: key } })).toBe(2)
    await makeMultiple(false)
  })

  it('a non-member gets 404', async () => { expect((await submitAs(strangerAgent, ['a'])).status).toBe(404) })

  it('concurrent submits leave one pick', async () => {
    for (let round = 0; round < 5; round++) {
      await clear()
      await Promise.all(['a', 'b', 'c', 'a', 'b', 'c'].map(id => submit([id])))
      expect(await prisma.pollResponse.count({ where: { memberId: s.memberId, activityKey: key } })).toBe(1)
    }
  })

  it('leader summary has names', async () => {
    await clear()
    await submit(['b'])
    const r = await summaryAsLeader(w.leader)
    expect(r.status).toBe(200)
    expect(r.body.count).toBe(1)
    expect(r.body.options.find((o: any) => o.id === 'b')).toMatchObject({ label: 'B', count: 1, members: [{ id: s.memberId }] })
    expect([...r.body.notAnswered].sort((x: any, y: any) => x.id.localeCompare(y.id))).toEqual([{ id: idle.id, name: 'Ann Lee' }, { id: nameless.id, name: nameless.phoneNumber }].sort((x, y) => x.id.localeCompare(y.id)))
    expect(r.body.notAnswered.map((m: any) => m.id)).not.toContain(s.memberId)
  })

  it('names are first + last trimmed, or the phone number', async () => {
    await clear()
    await prisma.member.update({ where: { id: idle.id }, data: { firstName: 'Ann', lastName: null } })
    await prisma.member.update({ where: { id: nameless.id }, data: { firstName: ' Bo ', lastName: ' Kim ' } })
    const r = await summaryAsLeader(w.leader)
    const names = Object.fromEntries(r.body.notAnswered.map((m: any) => [m.id, m.name]))
    expect(names[idle.id]).toBe('Ann')
    expect(names[nameless.id]).toBe('Bo Kim')
    const phone = (await prisma.member.findUniqueOrThrow({ where: { id: s.memberId } })).phoneNumber
    await submit(['a'])
    const again = await summaryAsLeader(w.leader)
    expect(again.body.options.find((o: any) => o.id === 'a').members).toEqual([{ id: s.memberId, name: phone }])
    await prisma.member.update({ where: { id: idle.id }, data: { firstName: 'Ann', lastName: 'Lee' } })
    await prisma.member.update({ where: { id: nameless.id }, data: { firstName: null, lastName: null } })
  })

  it('another group leader gets 404', async () => { expect((await summaryAsLeader(w.outsider)).status).toBe(404) })

  it('member summary: counts or 403', async () => {
    await clear()
    await submit(['b'])
    const on = await summaryAsMember()
    expect(on.status).toBe(200); expect(on.body.options[0]).not.toHaveProperty('members'); expect(on.body).not.toHaveProperty('notAnswered')
    expect(on.body.options.find((o: any) => o.id === 'b').count).toBe(1)
    await setShowResults(false)
    expect((await summaryAsMember()).status).toBe(403)
    await setShowResults(true)
  })

  it('summary needs an enrollmentId and a session', async () => {
    expect((await request(app).get(`/api/polls/${key}/summary`).set('Authorization', bearer(w.leader.token))).status).toBe(400)
    expect((await request(app).get(`/api/polls/${key}/summary`).query({ enrollmentId: s.enrollmentId })).status).toBe(401)
  })

  it('submit is 404 for an unknown scheduled lesson, an unknown key, or a key that is not a poll', async () => {
    expect((await memberAgent.put(`/api/polls/${key}/response`).send({ scheduledLessonId: '00000000-0000-0000-0000-000000000000', optionIds: ['a'] })).status).toBe(404)
    expect((await memberAgent.put('/api/polls/no-such-key/response').send({ scheduledLessonId: s.scheduledLessonIds[0], optionIds: ['a'] })).status).toBe(404)
    const textKey = `text-${key}`
    const top = await prisma.contentActivity.aggregate({ where: { lessonVersionId: s.versionIds[0] }, _max: { position: true } })
    await prisma.contentActivity.create({
      data: { lessonVersionId: s.versionIds[0], activityKey: textKey, position: (top._max.position ?? 0) + 1, kind: 'text', title: 'Text', document: pollDocument({ multiple: false, showResults: true }) },
    })
    expect((await memberAgent.put(`/api/polls/${textKey}/response`).send({ scheduledLessonId: s.scheduledLessonIds[0], optionIds: ['a'] })).status).toBe(404)
  })

  it('summary is 404 when no lesson of the enrollment holds the key, or the member is not in the group', async () => {
    const none = await request(app).get('/api/polls/no-such-key/summary').query({ enrollmentId: s.enrollmentId }).set('Authorization', bearer(w.leader.token))
    expect(none.status).toBe(404)
    expect((await strangerAgent.get(`/api/polls/${key}/summary`).query({ enrollmentId: s.enrollmentId })).status).toBe(404)
  })

  it('a leader of another group in the same org gets 404', async () => {
    const stamp = Math.random().toString(16).slice(2, 10)
    const peer = await createUserWithApiKey({ email: `peer-${stamp}@content.test`, name: `peer ${stamp}` })
    const group = await prisma.group.create({ data: { name: `Peer ${stamp}`, code: `pg-${stamp}`, creatorId: peer.userId, organizationId: w.orgId } })
    try {
      expect((await summaryAsLeader(peer)).status).toBe(404)
    } finally {
      await prisma.group.delete({ where: { id: group.id } })
      await prisma.apiKey.deleteMany({ where: { userId: peer.userId } })
      await prisma.user.delete({ where: { id: peer.userId } })
    }
  })

  it('options and labels come from the newest currentVersion holding the key', async () => {
    await prisma.pollResponse.create({ data: { memberId: s2.memberId, scheduledLessonId: s2.scheduledLessonIds[0], activityKey: key2, optionId: 'a' } })
    const r = await request(app).get(`/api/polls/${key2}/summary`).query({ enrollmentId: s2.enrollmentId }).set('Authorization', bearer(w2.leader.token))
    expect(r.status).toBe(200)
    expect(r.body.options).toMatchObject([{ id: 'a', label: 'New', count: 1 }])
  })
})
