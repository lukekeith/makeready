/**
 * The activities-editor and activities-player layers against a throwaway database (text-activity Task 17).
 * Gated on FIXTURES_TEST_DATABASE_URL (db-harness.ts); absent, it prints the skip line.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { parseActivityDocument } from '../../src/services/activity-document.js'
import { buildMediaMap, videoActivityUseCount, videoVersionUseCount } from '../../src/services/content-media.service.js'
import { thumbnailFromDocument } from '../../src/services/next-study-thumbnail.js'
import { SAMPLE_POSTER_URL } from '../activity-samples.js'
import { VIDEO_THUMBNAIL_URL } from '../screens/groups-detail.js'
import { videoActivityKey } from '../base.js'
import { BIBLE_THEMES } from '../themes.js'
import { FIXTURE_IDS as ids, fixtureId } from '../ids.js'
import { type FixturesDb, TEST_DB_URL, openFixturesDb } from './db-harness.js'

describe.skipIf(!TEST_DB_URL)('activities screens (text-activity Task 17)', () => {
  let db: FixturesDb
  // A scenario runs every layer; the screen name says which one the test is about.
  const runScenario = async (_screen: string, scenario: 'full') => db.run('reset', scenario)

  beforeAll(async () => {
    db = await openFixturesDb()
  }, 180_000)

  afterAll(async () => {
    if (db) await db.close()
  })

  it('the full player scenario holds every kind, a long page and the six-block Bible example', async () => {
    await runScenario('activities-player', 'full')
    const acts = await db.prisma.contentActivity.findMany({ where: { lessonVersionId: ids.activitiesPlayer.lessonVersionId } })
    expect(new Set(acts.map((a) => a.kind))).toEqual(new Set(['cover', 'text', 'bible', 'video', 'youtube', 'write']))
    const bible = acts.find((a) => a.kind === 'bible')!.document as any
    // The dressing themes this Bible flow page (applyBibleTheme), and the theme's citation placement moves each citation
    // beside its own scripture block: b1 (John 3:16) with b2, b5 (John 1:3) with b6. Without pictures the page's
    // activityKey hashes to 'lamp' (cite 'bottom': scripture, then citation); with pictures to 'tintwine' (cite 'top').
    const theme = BIBLE_THEMES.find((t) => t.id === bible.theme.id)!
    expect(['lamp', 'tintwine']).toContain(theme.id)
    const bottom = theme.cite === 'bottom'
    expect(bible.content.blocks.map((b: any) => b.role ?? b.kind)).toEqual(
      bottom ? ['scripture', 'citation', 'body', 'spacer', 'scripture', 'citation'] : ['citation', 'scripture', 'body', 'spacer', 'citation', 'scripture'],
    )
    expect(bible.content.blocks.map((b: any) => b.id)).toEqual(bottom ? ['b2', 'b1', 'b3', 'b4', 'b6', 'b5'] : ['b1', 'b2', 'b3', 'b4', 'b5', 'b6'])
    expect(bible.content.passages).toHaveLength(2)
    expect(parseActivityDocument(bible, 'bible')).toMatchObject({ ok: true })
    expect(acts.some((a) => (a.document as any).background?.image?.mediaId)).toBe(true)
    const long = acts.find((a) => a.title === 'Long text')!
    expect((long.document as any).content.objects[0].text.length).toBeGreaterThan(2000)
  }, 180_000)

  it('the player lesson is published as version 1 and also has a draft', async () => {
    await runScenario('activities-player', 'full')
    const versions = await db.prisma.lessonVersion.findMany({ where: { lessonId: ids.activitiesPlayer.lessonId }, orderBy: { number: 'asc' } })
    expect(versions.map((v) => [v.number, v.status])).toEqual([[1, 'PUBLISHED'], [2, 'DRAFT']])
    const pv = await db.prisma.programVersionLesson.findMany({ where: { lessonId: ids.activitiesPlayer.lessonId } })
    expect(pv.map((r) => r.lessonVersionId)).toEqual([ids.activitiesPlayer.lessonVersionId])
  }, 180_000)

  it('the editor lesson holds its draft with every kind', async () => {
    await runScenario('activities-editor', 'full')
    const acts = await db.prisma.contentActivity.findMany({ where: { lessonVersionId: ids.activitiesEditor.lessonVersionId } })
    expect(new Set(acts.map((a) => a.kind))).toEqual(new Set(['cover', 'text', 'bible', 'video', 'youtube', 'write']))
  }, 180_000)

  it('the Cover Samples lesson starts with a valid styled cover then a text page', async () => {
    await runScenario('activities-editor', 'full')
    const acts = await db.prisma.contentActivity.findMany({
      where: { lessonVersionId: ids.activitiesEditor.coverLessonVersionId }, orderBy: { position: 'asc' },
    })
    expect(acts.map((a) => a.kind)).toEqual(['cover', 'text'])
    expect(parseActivityDocument(acts[0].document, 'cover')).toMatchObject({ ok: true })
    expect((acts[0].document as any).content.title.size).toBe(52)
  }, 180_000)

  it('the Cover Samples program carries a plain cover and a legacy top cover', async () => {
    await runScenario('activities-editor', 'full')
    const plain = await db.prisma.contentActivity.findFirstOrThrow({ where: { lessonVersionId: ids.activitiesEditor.coverPlainLessonVersionId, kind: 'cover' } })
    expect((plain.document as any).background).toEqual({ color: '#1C1C1E' })
    expect(parseActivityDocument(plain.document, 'cover')).toMatchObject({ ok: true })
    const legacy = await db.prisma.contentActivity.findFirstOrThrow({ where: { lessonVersionId: ids.activitiesEditor.coverLegacyLessonVersionId, kind: 'cover' } })
    expect((legacy.document as any).content).toMatchObject({ theme: 'top', eyebrow: { text: 'WEEK ONE' } })
  }, 180_000)

  it('the Text Theme Samples lesson carries the walk\'s six pages', async () => {
    await runScenario('activities-editor', 'full')
    const pages = await db.prisma.contentActivity.findMany({
      where: { lessonVersionId: ids.activitiesEditor.textThemeLessonVersionId, kind: 'text' }, orderBy: { position: 'asc' },
    })
    expect(pages).toHaveLength(6)
    expect(pages.map((p) => p.title)).toEqual(['Short line', 'Rotated', 'Paper', 'Unknown theme', 'Long note', 'Ten short lines'])
    for (const p of pages) expect(parseActivityDocument(p.document, 'text')).toMatchObject({ ok: true })
    expect((pages[2].document as any).theme).toEqual({ id: 'paper' })
    expect((pages[2].document as any).content.objects[0]).toMatchObject({ font: 'serif', weight: 700 })
    expect((pages[2].document as any).background).toEqual({ color: '#F4EFE3' })
    expect((pages[3].document as any).theme).toEqual({ id: 'harvest-moon' })
    expect((pages[5].document as any).content.objects[0].text.split('\n')).toHaveLength(10)
    expect((pages[4].document as any).content.objects[0].text.length).toBeGreaterThan(350)
    expect((pages[1].document as any).content.objects[0].transform.rotation).toBe(14)
  }, 180_000)

  it('the editor draft ends with a posterless, draft-only video', async () => {
    await runScenario('activities-editor', 'full')
    const acts = await db.prisma.contentActivity.findMany({
      where: { lessonVersionId: ids.activitiesEditor.lessonVersionId }, orderBy: { position: 'asc' },
    })
    const last = acts.at(-1)!, doc = last.document as any, id = doc.content.videoId
    expect([last.activityKey, last.kind, doc.content.posterMediaId]).toEqual(['fixture-editor-8', 'video', null])
    const map = await db.prisma.$transaction((tx: any) => buildMediaMap(tx, [doc]))
    expect(thumbnailFromDocument(doc, map)).toBe(SAMPLE_POSTER_URL)
    expect(await Promise.all([videoActivityUseCount(db.prisma, id), videoVersionUseCount(db.prisma, id)])).toEqual([1, 1])
  }, 180_000)

  it('the published videos have the Media and usage rows a save writes', async () => {
    await runScenario('activities-player', 'full')
    const player = await db.prisma.contentActivity.findFirstOrThrow({ where: { lessonVersionId: ids.activitiesPlayer.lessonVersionId, kind: 'video' } })
    const playerVideo = (player.document as any).content.videoId
    const counts = (id: string) => Promise.all([videoActivityUseCount(db.prisma, id), videoVersionUseCount(db.prisma, id)])
    expect(await counts(playerVideo)).toEqual([1, 2])
    // Activities (usage rows, saved for the two base studies only): Foundations of Faith and Walking Through John, 21 + 30 lessons.
    // Versions (document scan): those 51, plus enrollment 4's two customized versions, plus the ten list studies' shape-2
    // Watch pages (one per lesson at position 2, 8, 14, ...: 3+3+5+4+3+4+3+3+4+3 = 35). Those pages carry keys of their
    // own (programs 100-109) but no usage rows: the list studies seed none, so only the version count sees them.
    const watch = fixtureId('video', 1)
    expect(await counts(watch)).toEqual([51, 88])
    const media = await db.prisma.media.findMany({ where: { videoId: watch } })
    expect(media.map((m) => [m.type, m.thumbnailUrl])).toEqual([['video', VIDEO_THUMBNAIL_URL]])
    const row = await db.prisma.contentActivity.findFirstOrThrow({ where: { activityKey: videoActivityKey(1, 1) } })
    const map = await db.prisma.$transaction((tx: any) => buildMediaMap(tx, [row.document]))
    expect(thumbnailFromDocument(row.document, map)).toBe(VIDEO_THUMBNAIL_URL)
  }, 180_000)

  it('every fixture document validates except the fallback row', async () => {
    await runScenario('activities-editor', 'full')
    await runScenario('activities-player', 'full')
    const bad = (await db.prisma.contentActivity.findMany()).filter((a) => !parseActivityDocument(a.document, a.kind).ok)
    expect(bad.map((a) => a.id)).toEqual([])
  }, 180_000)
})
