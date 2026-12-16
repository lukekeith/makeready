import { describe, expect, it, vi } from 'vitest'
import { hashLessonContent, parseActivityDocument } from '../../src/services/activity-document.js'
import { getCoverDesigns, designNeedsPhoto } from '../../src/services/lesson-cover-document.js'
import { bibleDocument, canvasBibleDocument, scriptureBlock, textDocument, textObject, writeDocument } from '../activity-documents.js'
import type { FixtureContext } from '../context.js'
import { dressVersion, stableHash } from '../dressing.js'
import { fixtureId } from '../ids.js'
import { type ActivitySeed, type VersionSeed, writeVersions } from '../lesson-content.js'
import { eligibleBibleThemes, eligibleTextThemes } from '../themes.js'

const L = fixtureId('lesson', 1005)
const text = (key: string, extra: Partial<ActivitySeed> = {}): ActivitySeed => ({
  id: key, activityKey: key, kind: 'text', title: 'Read', document: textDocument([textObject({ id: 'o1', text: 'Read slowly.' })]), ...extra,
})
const seed = (o: Partial<VersionSeed> = {}): VersionSeed =>
  ({ id: fixtureId('lessonVersion', 1005), lessonId: L, number: 1, title: 'The Word Made Flesh', activities: [text('k1')], ...o })

describe('dressVersion', () => {
  it('a version with no cover gains one, first', () => {
    const out = dressVersion(seed({ coverSubtitle: 'John 1' }), [])
    expect(out.activities!.map((a) => a.kind)).toEqual(['cover', 'text'])
    expect(out.activities![0]).toMatchObject({
      id: fixtureId('contentActivity', 2 ** 47 + 1005), activityKey: 'fixture-cover-1005', title: 'Cover sheet', estimatedSeconds: 3,
    })
    const doc: any = out.activities![0].document
    expect([doc.content.subtitle.text, doc.fallback.title]).toEqual(['John 1', 'The Word Made Flesh'])
    expect(parseActivityDocument(doc, 'cover').ok).toBe(true)
    const empty = dressVersion(seed({ activities: undefined, coverSubtitle: 'x'.repeat(200) }), [])
    expect(empty.activities!.map((a) => a.kind)).toEqual(['cover'])
    expect((empty.activities![0].document as any).content.subtitle.text).toHaveLength(160)
    const own: ActivitySeed = { id: 'c', activityKey: 'own-cover', kind: 'cover', title: 'Cover sheet', document: { kind: 'cover' } }
    const kept = dressVersion(seed({ activities: [own, text('k1')] }), []).activities!
    expect([kept.length, kept[0]]).toEqual([2, own])
  })

  it('the design and the themes come from the hash', () => {
    const noPhoto = getCoverDesigns().filter((d) => !designNeedsPhoto(d.id))
    const out = dressVersion(seed(), [])
    expect((out.activities![0].document as any).content.theme).toBe(noPhoto[stableHash(L) % noPhoto.length].id)
    const themes = eligibleTextThemes(false)
    expect((out.activities![1].document as any).theme).toEqual({ id: themes[stableHash('k1') % themes.length].id })
    expect([stableHash(''), stableHash('a')]).toEqual([0x811c9dc5, 0xe40c292c])
    expect(JSON.stringify(dressVersion(seed(), ['bg-1']))).toBe(JSON.stringify(dressVersion(seed(), ['bg-1'])))
  })

  it('pictures are used only when there are some', () => {
    const sixty = (pictures: string[]) => Array.from({ length: 60 }, (_, i) =>
      dressVersion({ ...seed(), lessonId: fixtureId('lesson', i), activities: [text(`key-${i}`)] }, pictures))
    expect(JSON.stringify(sixty([]))).not.toContain('mediaId')
    const pictures = ['bg-1', 'bg-2', 'bg-3', 'bg-4', 'bg-5', 'bg-6']
    const covers = sixty(pictures).map((v) => v.activities![0].document as any)
    expect(covers.some((d) => d.background.image)).toBe(true)
    for (const d of covers) expect(pictures.includes(d.background.image?.mediaId)).toBe(designNeedsPhoto(d.content.theme))
  })

  it('a draft and its published copy store the same content', () => {
    const hash = (v: VersionSeed) => hashLessonContent({
      title: v.title,
      activities: v.activities!.map((a, k) => ({ activityKey: a.activityKey, position: k + 1, kind: a.kind, title: a.title, document: a.document })),
    })
    const published = dressVersion(seed(), [])
    const draft = dressVersion(seed({ id: fixtureId('lessonVersion', 9999), status: 'DRAFT' }), [])
    expect(hash(draft)).toBe(hash(published))
  })

  it('opted-out and already-themed pages are untouched; only text canvas and Bible flow pages are themed', () => {
    const passages = [{ bookNumber: 43, chapterStart: 3, verseStart: 16, chapterEnd: 3, verseEnd: 16, translation: 'ENGKJV' }]
    const reference = { start: { book: 43, chapter: 3, verse: 16 }, end: { book: 43, chapter: 3, verse: 16 }, translation: 'ENGKJV' }
    const page = (key: string, kind: string, document: unknown): ActivitySeed => ({ id: key, activityKey: key, kind, title: key, document })
    const themed = text('k2', { document: { ...textDocument([textObject({ id: 'o1', text: 'x' })]), theme: { id: 'harvest-moon' } } })
    const flagged = text('k3', { unthemed: 'walk page' })
    const out = dressVersion(seed({ activities: [
      themed, flagged,
      page('flow', 'bible', bibleDocument([scriptureBlock({ id: 'b1', text: 'v', startNumber: 16, reference })], passages)),
      page('canvas', 'bible', canvasBibleDocument([textObject({ id: 'o1', text: 'v' })], passages)),
      page('write', 'write', writeDocument('Why?')),
    ] }), []).activities!
    expect([out[1], out[2]]).toEqual([themed, flagged])
    expect(out[1]).toBe(themed)
    const themes = eligibleBibleThemes(false)
    expect(out.slice(3).map((a) => (a.document as any).theme)).toEqual([{ id: themes[stableHash('flow') % themes.length].id }, undefined, undefined])
    const bare = seed({ bare: 'backfill trial', activities: undefined })
    expect(dressVersion(bare, [])).toBe(bare)
  })
})

describe('writeVersions', () => {
  it('writeVersions stores the dressed list with positions from 1', async () => {
    const prisma = { lessonVersion: { createMany: vi.fn() }, contentActivity: { createMany: vi.fn() } }
    await writeVersions({ prisma } as unknown as FixtureContext, [seed({ estimatedSeconds: 180, activities: [text('k1', { unthemed: 'x' })] })], new Date(0))
    const rows = prisma.contentActivity.createMany.mock.calls[0][0].data
    expect(rows.map((r: any) => [r.kind, r.position, r.estimatedSeconds])).toEqual([['cover', 1, 3], ['text', 2, null]])
    expect(rows[1]).not.toHaveProperty('unthemed')
    expect(prisma.lessonVersion.createMany.mock.calls[0][0].data[0].estimatedSeconds).toBe(180)
  })
})
