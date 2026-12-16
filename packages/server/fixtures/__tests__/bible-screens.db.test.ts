/**
 * The bible-books and bible-reader layers against a throwaway database (bible-verse-picker Task 4).
 * Gated on FIXTURES_TEST_DATABASE_URL (db-harness.ts); absent, it prints the skip line.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { parseActivityDocument } from '../../src/services/activity-document.js'
import { FIXTURE_USER_ID, FIXTURE_IDS as ids } from '../ids.js'
import { type FixturesDb, TEST_DB_URL, openFixturesDb } from './db-harness.js'

describe.skipIf(!TEST_DB_URL)('bible screens (bible-verse-picker Task 4)', () => {
  let db: FixturesDb

  beforeAll(async () => {
    db = await openFixturesDb()
  }, 180_000)

  afterAll(async () => {
    if (db) await db.close()
  })

  it('Bible fixtures are valid flow pages, except the one kept for the conversion walk', async () => {
    await db.run('reset', 'full')
    expect(await db.prisma.searchHistory.count({ where: { userId: FIXTURE_USER_ID, searchType: 'bible' } })).toBe(6)
    const acts = await db.prisma.contentActivity.findMany({ where: { lessonVersionId: ids.bibleReader.lessonVersionId, kind: 'bible' } })
    const byKey = new Map(acts.map((a) => [a.activityKey, a.document as any]))
    expect(byKey.get('fixture-bible-1').content).toMatchObject({ type: 'flow', padding: 32, verticalAlignment: 'top' })
    expect(byKey.get('fixture-bible-1').content.blocks.map((b: any) => [b.kind, b.text.slice(0, 8)])).toEqual([['text', 'John 3:1'], ['scripture', 'that he ']])
    expect(byKey.get('fixture-bible-2').content.type).toBe('canvas')
    for (const d of byKey.values()) expect(parseActivityDocument(d, 'bible')).toMatchObject({ ok: true })
  }, 180_000)
})
