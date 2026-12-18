/**
 * The poll-activity and poll-editor layers against a throwaway database (poll-activity Task 6, D16).
 * Gated on FIXTURES_TEST_DATABASE_URL (db-harness.ts); absent, it prints the skip line.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { parseActivityDocument } from '../../src/services/activity-document.js'
import { POLL_ACTIVITY_IDS } from '../ids.js'
import { type FixturesDb, TEST_DB_URL, openFixturesDb } from './db-harness.js'

describe.skipIf(!TEST_DB_URL)('poll screens (poll-activity Task 6)', () => {
  let db: FixturesDb
  // A scenario runs every layer; the screen name says which one the test is about.
  const runScenario = async (_screen: string, scenario: 'full') => db.run('reset', scenario)

  beforeAll(async () => {
    db = await openFixturesDb()
  }, 180_000)

  afterAll(async () => {
    if (db) await db.close()
  })

  it('full seeds four polls, one answered by 14 members', async () => {
    await runScenario('poll-activity', 'full')
    const polls = await db.prisma.contentActivity.findMany({ where: { kind: 'poll', lessonVersion: { status: 'DRAFT', lesson: { programId: POLL_ACTIVITY_IDS.programId } } } })
    const counts = await Promise.all(polls.map((p) => db.prisma.pollResponse.count({ where: { activityKey: p.activityKey } })))
    expect(counts.sort((a, b) => a - b)).toEqual([0, 0, 0, 14])
    expect(polls.some((p) => (p.document as any).content.options.length === 0)).toBe(true)
  }, 180_000)

  it('the answered poll is in the published version an enrollment uses, with the draft identical, answered by group members', async () => {
    await runScenario('poll-editor', 'full')
    const answered = await db.prisma.pollResponse.findMany({ include: { scheduledLesson: { include: { currentVersion: true, enrollment: true } } } })
    expect(answered).toHaveLength(14)
    const key = answered[0].activityKey
    const sl = answered[0].scheduledLesson
    expect(sl.currentVersion.status).toBe('PUBLISHED')
    const published = await db.prisma.contentActivity.findFirstOrThrow({ where: { lessonVersionId: sl.currentVersionId, activityKey: key } })
    const draft = await db.prisma.contentActivity.findFirstOrThrow({ where: { activityKey: key, lessonVersion: { status: 'DRAFT', lessonId: sl.currentVersion.lessonId } } })
    expect(draft.document).toEqual(published.document)
    const members = await db.prisma.groupMember.findMany({ where: { groupId: sl.enrollment.groupId, memberId: { in: answered.map((r) => r.memberId) } } })
    expect(new Set(members.map((m) => m.memberId)).size).toBe(14)
  }, 180_000)

  it('the filled poll has a question, a description and three answers; every poll document validates', async () => {
    await runScenario('poll-activity', 'full')
    const polls = await db.prisma.contentActivity.findMany({ where: { kind: 'poll' } })
    expect(polls.filter((p) => !parseActivityDocument(p.document, 'poll').ok)).toEqual([])
    const filled = polls.filter((p) => (p.document as any).content.options.length === 3 && (p.document as any).content.description)
    expect(filled.length).toBeGreaterThan(0)
    expect((filled[0].document as any).content).toMatchObject({ multiple: false, responseRequired: true, showResults: true })
  }, 180_000)

  it('a second reset leaves one copy of the poll world', async () => {
    await runScenario('poll-activity', 'full')
    await runScenario('poll-activity', 'full')
    expect(await db.prisma.pollResponse.count()).toBe(14)
  }, 180_000)
})
