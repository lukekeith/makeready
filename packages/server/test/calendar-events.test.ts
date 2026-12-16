/**
 * GET /api/calendar/events (integration) — org + manage scope, active filters, D10 order and the
 * D12 range edge, through real API-key auth against the real database.
 */
import { describe, it, expect, beforeAll, afterAll } from 'vitest'
import request from 'supertest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { createUserWithApiKey, bearer, type TestUserWithToken } from './helpers/api-auth.js'

describe('GET /api/calendar/events', () => {
  let leader: TestUserWithToken
  let stranger: TestUserWithToken
  let stranger2: TestUserWithToken
  let orgA: string, orgB: string, orgC: string
  const stamp = Date.now()
  const ids: Record<string, string> = {}
  let scheduleRowId = ''
  let versionRowId = ''
  const at = (d: string) => new Date(`${d}T12:00:00Z`)

  const get = (user: TestUserWithToken, org: string, start: string, end: string) =>
    request(app)
      .get(`/api/calendar/events?organizationId=${org}&start=${start}&end=${end}`)
      .set('Authorization', bearer(user.token))

  beforeAll(async () => {
    leader = await createUserWithApiKey({ email: `cal-leader-${stamp}@cl.test`, name: 'Cal Leader' })
    stranger = await createUserWithApiKey({ email: `cal-stranger-${stamp}@cl.test`, name: 'Cal Stranger' })

    stranger2 = await createUserWithApiKey({ email: `cal-stranger2-${stamp}@cl.test`, name: 'Cal Stranger Two' })

    orgA = (await prisma.organization.create({ data: { name: `Cal A ${stamp}`, ownerId: stranger.userId } })).id
    orgB = (await prisma.organization.create({ data: { name: `Cal B ${stamp}`, ownerId: leader.userId } })).id
    orgC = (await prisma.organization.create({ data: { name: `Cal C ${stamp}`, ownerId: stranger2.userId } })).id

    const role = await prisma.role.create({ data: { name: `Cal Leader ${stamp}`, organizationId: orgA, isSystem: false } })
    await prisma.userRole.create({ data: { userId: leader.userId, roleId: role.id, organizationId: orgA } })

    const mkGroup = async (n: string, org: string, creatorId: string, isActive = true) =>
      (await prisma.group.create({ data: { name: `Cal ${n} ${stamp}`, code: `cal-${n}-${stamp}`, creatorId, organizationId: org, isActive } })).id
    const g1 = await mkGroup('g1', orgA, stranger.userId)
    const g2 = await mkGroup('g2', orgA, stranger.userId, false)
    const g3 = await mkGroup('g3', orgB, leader.userId)
    const g4 = await mkGroup('g4', orgC, stranger2.userId)

    const mk = async (key: string, groupId: string, data: Record<string, unknown>) => {
      ids[key] = (
        await prisma.event.create({
          data: { groupId, type: 'MEETING', title: key, date: at('2026-03-10'), startTime: '12:00', endTime: '13:00', ...data } as never,
        })
      ).id
    }
    await mk('g1Event', g1, { title: 'G1', date: at('2026-03-12') })
    await mk('g1AllDay', g1, { title: 'All day', isAllDay: true, startTime: null, endTime: null })
    await mk('g1Early', g1, { title: 'Early 08:00', startTime: '08:00', endTime: '09:00' })
    await mk('g1LateA', g1, { title: 'A at 09:00', startTime: '09:00', endTime: '10:00' })
    await mk('g1LateB', g1, { title: 'B at 09:00', startTime: '09:00', endTime: '10:00' })
    await mk('g1Inactive', g1, { title: 'Inactive', isActive: false })
    await mk('g2Event', g2, {})
    await mk('g3Event', g3, {})
    await mk('g4Event', g4, {})
    const mkProgram = async (name: string, coverImageUrl: string | null) =>
      (await prisma.studyProgram.create({ data: { name: `${name} ${stamp}`, coverImageUrl, creatorId: stranger.userId, organizationId: orgA } })).id
    const progCover = await mkProgram('Cal Program', 'https://img.test/cal.jpg')
    const progBare = await mkProgram('Cal Bare', null)
    const mkEnrollment = async (studyProgramId: string) =>
      (await prisma.enrollment.create({
        data: { groupId: g1, studyProgramId, startDate: at('2026-03-11'), endDate: at('2026-03-11'), enabledDays: '["Wed"]', smsTime: '08:00', timezone: 'America/Chicago' },
      })).id
    const enCover = await mkEnrollment(progCover)
    const enBare = await mkEnrollment(progBare)
    const lesson = await prisma.lesson.create({ data: { programId: progCover, position: 1 } })
    versionRowId = (await prisma.lessonVersion.create({ data: { lessonId: lesson.id, number: 1, status: 'PUBLISHED' } })).id
    scheduleRowId = (
      await prisma.scheduledLesson.create({ data: { enrollmentId: enCover, lessonId: lesson.id, scheduledDate: at('2026-03-11'), currentVersionId: versionRowId } })
    ).id
    await mk('lessonCover', g1, { type: 'LESSON', title: 'Lesson cover', date: at('2026-03-11'), enrollmentId: enCover, dayNumber: 14, startTime: '08:00', endTime: null, scheduledLessonId: scheduleRowId })
    await mk('lessonBare', g1, { type: 'LESSON', title: 'Lesson bare', date: at('2026-03-11'), enrollmentId: enBare, dayNumber: 2, startTime: null, endTime: null })
    await mk('lessonLoose', g1, { type: 'LESSON', title: 'Lesson loose', date: at('2026-03-11'), dayNumber: null, startTime: null, endTime: null })
    await mk('edgeEvent', g1, {
      title: 'Edge', date: new Date('2026-02-28T13:00:00Z'), timezone: 'Australia/Sydney', startTime: '09:00', endTime: '10:00',
    })
  })

  afterAll(async () => {
    const orgs = [orgA, orgB, orgC]
    await prisma.event.deleteMany({ where: { group: { organizationId: { in: orgs } } } })
    await prisma.scheduledLesson.deleteMany({ where: { enrollment: { group: { organizationId: { in: orgs } } } } })
    await prisma.enrollment.deleteMany({ where: { group: { organizationId: { in: orgs } } } })
    await prisma.studyProgram.deleteMany({ where: { organizationId: { in: orgs } } })
    await prisma.group.deleteMany({ where: { organizationId: { in: orgs } } })
    await prisma.userRole.deleteMany({ where: { organizationId: { in: orgs } } })
    await prisma.role.deleteMany({ where: { organizationId: { in: orgs } } })
    const userIds = [leader.userId, stranger.userId, stranger2.userId]
    await prisma.apiKey.deleteMany({ where: { userId: { in: userIds } } })
    await prisma.organization.deleteMany({ where: { id: { in: orgs } } })
    await prisma.user.deleteMany({ where: { id: { in: userIds } } })
  })

  it('401s unauthenticated', async () => {
    expect((await request(app).get(`/api/calendar/events?organizationId=${orgA}&start=2026-03-01&end=2026-03-31`)).status).toBe(401)
  })
  it('returns only active events in active managed groups of the requested org', async () => {
    const res = await get(leader, orgA, '2026-03-01', '2026-03-31')
    expect(res.status).toBe(200)
    const got = res.body.events.map((e: any) => e.id)
    expect(got).toEqual(expect.arrayContaining([ids.g1Event, ids.g1AllDay, ids.g1Early, ids.g1LateA, ids.g1LateB]))
    expect(got).not.toContain(ids.g1Inactive)
    expect(got).not.toContain(ids.g2Event)
    expect(got).not.toContain(ids.g3Event)
  })
  it('answers an unmanageable org with an empty list', async () => {
    const res = await get(leader, orgC, '2026-03-01', '2026-03-31')
    expect(res.status).toBe(200)
    expect(res.body).toEqual({ success: true, events: [] })
  })
  it('orders a day all-day first, then start, then title (D10)', async () => {
    const day = (await get(leader, orgA, '2026-03-10', '2026-03-10')).body.events.map((e: any) => e.title)
    expect(day).toEqual(['All day', 'Early 08:00', 'A at 09:00', 'B at 09:00'])
  })
  it('returns a Sydney event at its range edge exactly once, on its local day (D12)', async () => {
    const first = (await get(leader, orgA, '2026-03-01', '2026-03-01')).body.events.filter((e: any) => e.id === ids.edgeEvent)
    expect(first).toHaveLength(1)
    expect(first[0].localDate).toBe('2026-03-01')
    expect((await get(leader, orgA, '2026-02-28', '2026-02-28')).body.events.map((e: any) => e.id)).not.toContain(ids.edgeEvent)
  })
  it('returns the program name, cover and day number on an enrollment lesson (D5)', async () => {
    const ev = (await get(leader, orgA, '2026-03-11', '2026-03-11')).body.events.find((e: any) => e.id === ids.lessonCover)
    expect(ev).toMatchObject({ type: 'LESSON', programName: `Cal Program ${stamp}`, programCoverImageUrl: 'https://img.test/cal.jpg', dayNumber: 14 })
  })
  it('returns a null cover for a program without one (D5)', async () => {
    const ev = (await get(leader, orgA, '2026-03-11', '2026-03-11')).body.events.find((e: any) => e.id === ids.lessonBare)
    expect(ev).toMatchObject({ programName: `Cal Bare ${stamp}`, programCoverImageUrl: null, dayNumber: 2 })
  })
  it('returns all three as null on a non-enrollment event (D5)', async () => {
    const ev = (await get(leader, orgA, '2026-03-12', '2026-03-12')).body.events.find((e: any) => e.id === ids.g1Event)
    expect(ev).toMatchObject({ programName: null, programCoverImageUrl: null, dayNumber: null })
    const loose = (await get(leader, orgA, '2026-03-11', '2026-03-11')).body.events.find((e: any) => e.id === ids.lessonLoose)
    expect(loose).toMatchObject({ programName: null, programCoverImageUrl: null, dayNumber: null })
  })
  it('still returns a lesson SMS time as its startTime', async () => {
    const ev = (await get(leader, orgA, '2026-03-11', '2026-03-11')).body.events.find((e: any) => e.id === ids.lessonCover)
    expect(ev).toMatchObject({ startTime: '08:00', endTime: '09:00', isAllDay: false })
  })
  it('returns the schedule and version of a linked lesson', async () => {
    const events = (await get(leader, orgA, '2026-03-11', '2026-03-11')).body.events
    expect(events.find((e: any) => e.id === ids.lessonCover)).toMatchObject({ scheduledLessonId: scheduleRowId, lessonVersionId: versionRowId })
    expect(events.find((e: any) => e.id === ids.lessonLoose)).toMatchObject({ scheduledLessonId: null, lessonVersionId: null })
  })
})
