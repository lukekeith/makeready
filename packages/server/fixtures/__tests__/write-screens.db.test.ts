/**
 * The write-activity and write-editor layers against a throwaway database (write-activity Task 6, D17).
 * Gated on FIXTURES_TEST_DATABASE_URL (db-harness.ts); absent, it prints the skip line.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { parseActivityDocument } from '../../src/services/activity-document.js'
import { type FixturesDb, TEST_DB_URL, openFixturesDb } from './db-harness.js'

describe.skipIf(!TEST_DB_URL)('write screens (write-activity Task 6)', () => {
  let db: FixturesDb
  // A scenario runs every layer; the screen name says which one the test is about.
  const runScenario = async (_screen: string, scenario: 'full') => db.run('reset', scenario)

  beforeAll(async () => {
    db = await openFixturesDb()
  }, 180_000)

  afterAll(async () => {
    if (db) await db.close()
  })

  it('full seeds five writes, one answered by 14 members, all valid documents', async () => {
    await runScenario('write-activity', 'full')
    const writes = await db.prisma.contentActivity.findMany({
      where: { kind: 'write', lessonVersion: { status: 'DRAFT', lesson: { program: { name: 'Write Samples' } } } },
    })
    expect(writes).toHaveLength(5)
    const counts = await Promise.all(writes.map((a) => db.prisma.writeResponse.count({ where: { activityKey: a.activityKey } })))
    expect(counts.sort((a, b) => a - b)).toEqual([0, 0, 0, 0, 14])
    for (const a of writes) expect(parseActivityDocument(a.document, 'write').ok).toBe(true)
    expect(writes.some((a) => (a.document as any).content.prompt.text === '')).toBe(true)
    expect(writes.some((a) => 'font' in (a.document as any).content.prompt)).toBe(true)
  }, 180_000)

  it('the answered write is in the published version an enrollment uses, the draft identical, answered by active group members', async () => {
    await runScenario('write-editor', 'full')
    const rows = await db.prisma.writeResponse.findMany({ include: { scheduledLesson: { include: { currentVersion: true, enrollment: true } } } })
    expect(rows).toHaveLength(14)
    const sl = rows[0].scheduledLesson
    expect(sl.currentVersion.status).toBe('PUBLISHED')
    const published = await db.prisma.contentActivity.findFirstOrThrow({ where: { lessonVersionId: sl.currentVersionId, activityKey: rows[0].activityKey } })
    const draft = await db.prisma.contentActivity.findFirstOrThrow({ where: { activityKey: rows[0].activityKey, lessonVersion: { status: 'DRAFT', lessonId: sl.currentVersion.lessonId } } })
    expect(draft.document).toEqual(published.document)
    const members = await db.prisma.groupMember.findMany({ where: { groupId: sl.enrollment.groupId, isActive: true, memberId: { in: rows.map((r) => r.memberId) } } })
    expect(members).toHaveLength(14)
  }, 180_000)

  it('a second reset leaves one copy of the write world', async () => {
    await runScenario('write-activity', 'full')
    await runScenario('write-activity', 'full')
    expect(await db.prisma.writeResponse.count()).toBe(14)
  }, 180_000)
})
