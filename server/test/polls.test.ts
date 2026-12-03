/**
 * poll-activity D4/D11/D15/D17: a member submits and re-submits a poll answer; the summary shows a leader
 * names and a member counts.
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
    memberAgent = await legacyAgent(server, { memberId: s.memberId })
    strangerAgent = await legacyAgent(server, { memberId: stranger.id })
  })
  afterAll(async () => {
    await prisma.pollResponse.deleteMany({ where: { activityKey: key } })
    await prisma.member.deleteMany({ where: { id: stranger.id } })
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
    await clear()
    await Promise.all([submit(['a']), submit(['b']), submit(['c']), submit(['a'])])
    expect(await prisma.pollResponse.count({ where: { memberId: s.memberId, activityKey: key } })).toBe(1)
  })

  it('leader summary has names', async () => {
    await clear()
    await submit(['b'])
    const r = await summaryAsLeader(w.leader)
    expect(r.status).toBe(200)
    expect(r.body.count).toBe(1)
    expect(r.body.options.find((o: any) => o.id === 'b')).toMatchObject({ label: 'B', count: 1, members: [{ id: s.memberId }] })
    expect(r.body.notAnswered).toEqual(expect.any(Array))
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
})
