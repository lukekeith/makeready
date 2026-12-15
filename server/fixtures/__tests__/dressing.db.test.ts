/** After a `full` reset: covers and themes on every fixture lesson (fixtures-covers-and-themes Task 3). */
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { parseActivityDocument } from '../../src/services/activity-document.js'
import { ENROLL_PROGRAM_ID } from '../screens/groups-enroll-program.js'
import { type FixturesDb, TEST_DB_URL, openFixturesDb } from './db-harness.js'

describe.skipIf(!TEST_DB_URL)('dressing (fixtures-covers-and-themes Task 3)', () => {
  let db: FixturesDb

  beforeAll(async () => {
    db = await openFixturesDb()
    await db.run('reset', 'full')
  }, 180_000)

  afterAll(async () => {
    if (db) await db.close()
  })

  it('after a full reset every lesson version has exactly one cover, first, except Romans in 12 Days', async () => {
    const romans = new Set((await db.prisma.lesson.findMany({ where: { programId: ENROLL_PROGRAM_ID } })).map((l) => l.id))
    const versions = await db.prisma.lessonVersion.findMany({ select: { id: true, lessonId: true } })
    const covers = await db.prisma.contentActivity.findMany({ where: { kind: 'cover' }, select: { lessonVersionId: true, position: true } })
    const count = new Map<string, number>()
    for (const c of covers) count.set(c.lessonVersionId, (count.get(c.lessonVersionId) ?? 0) + 1)
    expect(covers.every((c) => c.position === 1)).toBe(true)
    expect(versions.filter((v) => !romans.has(v.lessonId) && count.get(v.id) !== 1)).toEqual([])
    const bare = versions.filter((v) => romans.has(v.lessonId)).map((v) => v.id)
    expect([bare.length, await db.prisma.contentActivity.count({ where: { lessonVersionId: { in: bare } } })]).toEqual([12, 0])
  })

  it('after a full reset the unthemed pages are exactly the opt-out list, and every document parses', async () => {
    const rows = await db.prisma.contentActivity.findMany()
    const themable = rows.filter((a) => {
      const type = (a.document as any)?.content?.type
      return (a.kind === 'text' && type === 'canvas') || (a.kind === 'bible' && type === 'flow')
    })
    expect(themable.length).toBeGreaterThan(20)
    expect([...new Set(themable.filter((a) => !('theme' in (a.document as object))).map((a) => a.activityKey))].sort()).toEqual(
      ['fixture-bible-1', 'fixture-editor-theme-1', 'fixture-editor-theme-2', 'fixture-editor-theme-5', 'fixture-editor-theme-6'])
    expect(rows.filter((a) => !parseActivityDocument(a.document, a.kind).ok).map((a) => a.id)).toEqual([])
  }, 180_000)
})
