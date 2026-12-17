/** member-preview Task 3 (C5, D19): the served design catalogue. */
import { readFileSync } from 'node:fs'
import { describe, expect, it } from 'vitest'
import request from 'supertest'
import { app } from '../src/index.js'
import { __setCatalogueSourceForTest, designCatalogueSchema, getLessonTheme } from '../src/services/design-catalogue.service.js'
import { getCoverDesigns } from '../src/services/lesson-cover-document.js'
import { BIBLE_THEMES, TEXT_THEMES } from '../fixtures/themes.js'

describe('design catalogue (C5)', () => {
  it('the committed file passes its schema', () => {
    const raw = JSON.parse(readFileSync('data/design-catalogue.json', 'utf8'))
    expect(designCatalogueSchema.safeParse(raw).success).toBe(true)
    expect(raw.textThemes.length).toBeGreaterThan(0)
    expect(raw.bibleThemes.length).toBeGreaterThan(0)
    expect(raw.coverDesigns.length).toBe(34)
  })

  it('C5 returns the catalogue with an ETag and 304 on a match', async () => {
    const a = await request(app).get('/api/design-catalogue')
    expect(a.status).toBe(200)
    expect(a.headers.etag).toMatch(/^"[0-9a-f]{64}"$/)
    expect(a.body.version).toBe(a.headers.etag.slice(1, -1))
    const b = await request(app).get('/api/design-catalogue').set('If-None-Match', a.headers.etag)
    expect(b.status).toBe(304)
  })

  it('an invalid file answers 503 and the API stays up', async () => {
    __setCatalogueSourceForTest('{"version":1}')
    try {
      const res = await request(app).get('/api/design-catalogue')
      expect(res.status).toBe(503)
      expect(res.body).toMatchObject({ success: false, code: 'CATALOGUE_INVALID' })
      expect((await request(app).get('/health').set('User-Agent', 'Mozilla/5.0')).status).toBe(200)
    } finally {
      __setCatalogueSourceForTest(null)
    }
  })

  it('the fixtures read the catalogue', () => {
    const file = JSON.parse(readFileSync('data/design-catalogue.json', 'utf8'))
    expect(TEXT_THEMES.map((t) => t.id)).toEqual(file.textThemes.map((t: any) => t.id))
    expect(BIBLE_THEMES.map((t) => t.id)).toEqual(file.bibleThemes.map((t: any) => t.id))
    expect(TEXT_THEMES[0].sizes).toEqual(file.textThemes[0].sizes)
    expect(getCoverDesigns().map((d) => d.id)).toEqual(file.coverDesigns.map((d: any) => d.id))
  })

  it('the lesson lists, block and lineArtMore are served, not stripped', async () => {
    const raw = JSON.parse(readFileSync('data/design-catalogue.json', 'utf8'))
    const find = (id: string) => raw.coverDesigns.find((d: any) => d.id === id)
    const cover = { ...find('northstar'), id: 'test-cover', block: { top: 590, align: 'center' }, lineArtMore: [find('vine').lineArt] }
    const theme = {
      id: 'test-theme', name: 'Evergreen', group: 'Church year', look: 'dark', for: 'Advent',
      tags: { topic: ['hope'], season: ['advent'], use: [] }, palette: { base: '#1F3B2F', ink: '#F3EAD6', accent: '#C9A96A', font: 'classic' },
      cover: { design: 'evergreen', stockId: 'river', tone: null }, text: 'lt-test-theme', bible: 'lt-test-theme',
      poll: { ground: '#2D5A50' }, write: { ground: '#1A2E25' }, youtube: { ground: '#1F3B2F' },
    }
    const { lessonThemes, lessonTextThemes, lessonBibleThemes, ...old } = raw
    __setCatalogueSourceForTest(JSON.stringify({ ...old, coverDesigns: [...raw.coverDesigns, cover], lessonThemes: [theme] }))
    try {
      const body = (await request(app).get('/api/design-catalogue')).body
      expect([body.lessonThemes, body.lessonTextThemes, body.lessonBibleThemes]).toEqual([[theme], [], []])
      expect([body.coverDesigns.at(-1).block, body.coverDesigns.at(-1).lineArtMore.length]).toEqual([{ top: 590, align: 'center' }, 1])
      expect([getLessonTheme('test-theme')?.name, getLessonTheme('nope'), getLessonTheme(null)]).toEqual(['Evergreen', null, null])
    } finally { __setCatalogueSourceForTest(null) }
  })
})
