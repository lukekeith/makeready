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

  // lesson-theme-picker agent walk round 1 (E5): an env with no API.Bible key can still open Psalm 23 in the KJV, from
  // the reader and from a reference search — the translation resolves and the chapter is served from the cache.
  it('Psalm 23 opens in the KJV with no API.Bible call, and a reset keeps one row of each', async () => {
    await db.run('reset', 'full')
    await db.run('reset', 'full')
    const { BIBLE_READER_KJV_ID } = await import('../screens/bible-reader.js')
    const { resolveBibleId } = await import('../../src/services/bible-metadata.js')
    const { getChapterVerses } = await import('../../src/services/bible-chapter.js')
    expect(await resolveBibleId('KJV')).toBe(BIBLE_READER_KJV_ID)
    const chapter = await getChapterVerses(BIBLE_READER_KJV_ID, 'PSA', 23, { skipFums: true })
    expect(chapter.verses.map((v) => v.verse)).toEqual([1, 2, 3, 4, 5, 6])
    expect(chapter.verses[0].text).toBe('The LORD is my shepherd; I shall not want.')
    expect(await db.prisma.bibleContentCache.count({ where: { bibleId: BIBLE_READER_KJV_ID } })).toBe(1)
    // Already expired, so the versions list still refreshes from API.Bible wherever there is a key.
    const version = await db.prisma.apiBibleVersion.findUniqueOrThrow({ where: { apiBibleId: BIBLE_READER_KJV_ID } })
    expect(version.expiresAt.getTime()).toBeLessThan(Date.now())
  }, 360_000)
})
