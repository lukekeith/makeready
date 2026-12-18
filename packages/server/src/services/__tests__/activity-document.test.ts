import { readFileSync } from 'node:fs'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { READING_WPM } from '../../lib/reading-wpm.js'
import {
  documentMediaRefs,
  documentPassages,
  documentText,
  estimateDocumentSeconds,
  hashLessonContent,
  parseActivityDocument,
  DESIGN_ID,
} from '../activity-document.js'

const text = (): any => ({
  schemaVersion: 1,
  kind: 'text',
  background: { color: '#0E4A4D', motion: { mode: 'scroll', rate: 1 } },
  content: {
    type: 'canvas',
    verticalAnchor: 'center',
    objects: [
      { id: 'o1', role: 'eyebrow', text: 'PRAYER', font: 'sans', weight: 700, size: 11,
        lineHeight: 1.2, tracking: 0.12, color: '#FFFFFF', alignment: 'left',
        transform: { x: 220, y: 182, width: 392, scale: 1, rotation: 0 } },
      { id: 'o2', role: 'prayer', text: "God, sometimes it's hard to focus my mind on good things…",
        font: 'sans', weight: 700, size: 28, lineHeight: 1.3, color: '#FFFFFF', alignment: 'left',
        transform: { x: 220, y: 470, width: 392, scale: 1, rotation: 0 } },
    ],
  },
  actions: [
    { id: 'a1', kind: 'addToPrayerList', label: 'Add to Prayer List', placement: 'inline',
      payload: { title: 'A Prayer to Focus My Mind on God', body: "God, sometimes it's hard…" } },
  ],
  chrome: { topAction: 'share' },
  fallback: { title: 'A prayer', body: 'Update the app to see this.' },
})

const envelope = (kind: string, content: unknown): any => ({
  schemaVersion: 1,
  kind,
  background: { color: '#112233' },
  content,
  actions: [],
  chrome: { topAction: 'none' },
  fallback: { title: 'x', body: 'y' },
})

const promptObject = {
  id: 'p', text: 'Prompt', font: 'serif', weight: 400, size: 20, color: '#FFFFFF', alignment: 'center',
  transform: { x: 220, y: 300, width: 392, scale: 1, rotation: 0 },
}

const EXAMPLES: Record<string, any> = {
  text: text(),
  bible: envelope('bible', {
    ...text().content,
    passages: [{ bookNumber: 43, chapterStart: 3, verseStart: 16, chapterEnd: 3, verseEnd: 17 }],
  }),
  video: envelope('video', {
    type: 'video', videoId: 'vid1', posterMediaId: 'poster1', captionsTrack: null,
    presenter: { name: 'Pastor Sam', avatarMediaId: 'avatar1', subtitle: 'Teaching' },
  }),
  youtube: envelope('youtube', { type: 'youtube', youtubeVideoId: 'GQI72THyO5I', startSeconds: 5, endSeconds: 60 }),
  write: envelope('write', { type: 'write', prompt: promptObject, placeholder: 'Write your thoughts' }),
  poll: envelope('poll', {
    type: 'poll', prompt: promptObject, options: [{ id: 'a', label: 'Yes' }, { id: 'b', label: 'No' }], multiple: false,
  }),
  cover: envelope('cover', { type: 'cover', theme: 'middle', eyebrow: { text: null }, title: {}, subtitle: { text: '' } }),
}

const withImage = (doc: any, mediaId: string) => ({
  ...doc,
  background: { ...doc.background, image: { mediaId, focal: { x: 0.5, y: 0.4 } } },
})

function padToBytes(doc: any, bytes: number) {
  const copy = JSON.parse(JSON.stringify(doc))
  copy.fallback.body = ''
  const base = Buffer.byteLength(JSON.stringify(copy))
  copy.fallback.body = 'a'.repeat(bytes - base)
  expect(Buffer.byteLength(JSON.stringify(copy))).toBe(bytes)
  return copy
}

describe('activity document', () => {
  it('accepts the 02 §11 example and one example of every other kind', () => {
    for (const [kind, doc] of Object.entries(EXAMPLES)) expect(parseActivityDocument(doc, kind)).toMatchObject({ ok: true })
  })

  it('keeps unknown fields at every level', () => {
    const doc = { ...text(), futureField: { a: 1 } }
    doc.content.objects[0] = { ...doc.content.objects[0], glow: 'soft' }
    const r: any = parseActivityDocument(doc, 'text')
    expect(r.ok && r.document.futureField).toEqual({ a: 1 })
    expect(r.ok && r.document.content.objects[0].glow).toBe('soft')
  })

  it('refuses a kind mismatch, an unknown kind and a higher schemaVersion', () => {
    expect(parseActivityDocument(text(), 'bible')).toMatchObject({ ok: false, code: 'VALIDATION' })
    expect(parseActivityDocument({ ...text(), kind: 'quiz' }, 'quiz')).toMatchObject({ ok: false, code: 'VALIDATION' })
    expect(parseActivityDocument({ ...text(), schemaVersion: 2 }, 'text')).toMatchObject({ ok: false, code: 'VALIDATION' })
  })

  it('refuses two pinned actions', () => {
    const a = { id: 'a', kind: 'openUrl', label: 'Go', placement: 'pinned', payload: { url: 'https://x.org' } }
    const r = parseActivityDocument({ ...text(), actions: [a, { ...a, id: 'b' }] }, 'text')
    expect(r).toMatchObject({ ok: false, code: 'VALIDATION', error: 'At most one pinned action per page' })
  })

  it('accepts exactly 256 KB and refuses one byte more', () => {
    const at = padToBytes(text(), 262144)
    expect(parseActivityDocument(at, 'text')).toMatchObject({ ok: true })
    expect(parseActivityDocument(padToBytes(text(), 262145), 'text')).toMatchObject({
      ok: false, code: 'TOO_LARGE', error: 'Activity document exceeds 256 KB',
    })
  })

  it('collects media and video refs', () => {
    expect(documentMediaRefs(withImage(text(), 'm1'))).toEqual({ mediaIds: ['m1'], videoIds: [] })
    expect(documentMediaRefs(EXAMPLES.video)).toEqual({ mediaIds: ['poster1', 'avatar1'], videoIds: ['vid1'] })
  })

  it('reads text top to bottom', () => {
    expect(documentText(text())).toBe("PRAYER\nGod, sometimes it's hard to focus my mind on good things…")
  })

  it('orders objects by y, ties by array index', () => {
    const doc = text()
    const [eyebrow, prayer] = doc.content.objects
    doc.content.objects = [prayer, { ...eyebrow, text: 'B', transform: { ...eyebrow.transform, y: 470 } }, eyebrow]
    expect(documentText(doc).split('\n').slice(1)).toEqual([prayer.text, 'B'])
  })

  it('hash ignores key order and sees a position change', () => {
    const a = { activityKey: 'k1', position: 0, kind: 'text', title: 'Text', document: { b: 1, a: 2 } }
    const h = hashLessonContent({ title: 'Day 1', activities: [a] })
    expect(h).toMatch(/^[0-9a-f]{64}$/)
    expect(hashLessonContent({ title: 'Day 1', activities: [{ ...a, document: { a: 2, b: 1 } }] })).toBe(h)
    expect(hashLessonContent({ title: 'Day 1', activities: [{ ...a, position: 1 }] })).not.toBe(h)
  })

  it('refuses an unknown kind at the kind field, not just any envelope failure', () => {
    const r: any = parseActivityDocument({ ...text(), kind: 'quiz' }, 'quiz')
    expect(r.error).toContain('kind')
  })

  describe('rejection rules', () => {
    const obj = (patch: any) => {
      const d = text()
      d.content.objects[0] = { ...d.content.objects[0], ...patch }
      return d
    }
    const withBg = (patch: any) => ({ ...text(), background: { ...text().background, ...patch } })
    const cases: [string, any, string][] = [
      ['bad background hex', withBg({ color: 'red' }), 'background.color'],
      ['bad wash hex', withBg({ wash: { color: '#12', opacity: 0.5 } }), 'background.wash.color'],
      ['wash opacity above 1', withBg({ wash: { color: '#112233', opacity: 2 } }), 'background.wash.opacity'],
      ['focal x out of range', withBg({ image: { mediaId: 'm', focal: { x: 1.5, y: 0 } } }), 'background.image.focal.x'],
      ['motion rate out of range', withBg({ motion: { mode: 'fixed', rate: -0.1 } }), 'background.motion.rate'],
      ['unknown motion mode', withBg({ motion: { mode: 'spin', rate: 0.5 } }), 'background.motion.mode'],
      ['bad topAction', { ...text(), chrome: { topAction: 'x' } }, 'chrome.topAction'],
      ['missing fallback body', { ...text(), fallback: { title: 't' } }, 'fallback.body'],
      ['size zero', obj({ size: 0 }), 'content.objects.0.size'],
      ['width zero', obj({ transform: { x: 0, y: 0, width: 0, scale: 1, rotation: 0 } }), 'content.objects.0.transform.width'],
      ['scale zero', obj({ transform: { x: 0, y: 0, width: 5, scale: 0, rotation: 0 } }), 'content.objects.0.transform.scale'],
      ['bad weight', obj({ weight: 600 }), 'content.objects.0.weight'],
      ['bad font', obj({ font: 'comic' }), 'content.objects.0.font'],
      ['missing text', obj({ text: undefined }), 'content.objects.0.text'],
      ['bad object color', obj({ color: '#FFF' }), 'content.objects.0.color'],
      ['mark start >= end', obj({ marks: [{ kind: 'bold', start: 3, end: 3 }] }), 'start must be below end'],
      ['mark non-integer', obj({ marks: [{ kind: 'bold', start: 0.5, end: 3 }] }), 'content.objects.0.marks.0'],
      ['highlight negative start', obj({ highlights: [{ id: 'h', start: -1, end: 2 }] }), 'content.objects.0.highlights.0'],
      ['non-integer passage', { ...EXAMPLES.bible, content: { ...EXAMPLES.bible.content, passages: [{ bookNumber: 1.5, chapterStart: 1, verseStart: 1, chapterEnd: 1, verseEnd: 1 }] } }, 'content.passages.0.bookNumber'],
    ]
    it.each(cases)('refuses %s', (_name, doc, fragment) => {
      const r: any = parseActivityDocument(doc, doc.kind)
      expect(r.ok).toBe(false)
      expect(r.code).toBe('VALIDATION')
      expect(r.error).toContain(fragment)
    })
  })

  describe('background.gradient (text-activity-v2)', () => {
    const blob = { x: 0.5, y: 0.5, r: 0.5, color: '#3B4BA8' }
    const withGradient = (gradient: any) => ({ ...text(), background: { color: '#1B1F4A', gradient } })

    it('accepts a blob gradient and returns it unchanged, unknown keys included', () => {
      const gradient = { style: 'blobs', base: '#1B1F4A', extra: 1,
        blobs: [{ x: 0.2, y: 1.4, r: 0.6, color: '#3B4BA8', tint: 'keep' }] }
      const res: any = parseActivityDocument(withGradient(gradient), 'text')
      expect(res.ok).toBe(true)
      expect(res.document.background.gradient).toEqual(gradient)
    })

    it('accepts hidden and up to eight blobs', () => {
      const gradient = { style: 'blobs', base: '#1B1F4A', hidden: true, blobs: Array.from({ length: 8 }, () => blob) }
      expect(parseActivityDocument(withGradient(gradient), 'text').ok).toBe(true)
    })

    it.each([
      ['style', { style: 'mesh' }],
      ['no blobs', { blobs: [] }],
      ['nine blobs', { blobs: Array.from({ length: 9 }, () => blob) }],
      ['x below 0', { blobs: [{ ...blob, x: -0.1 }] }],
      ['x above 1', { blobs: [{ ...blob, x: 1.1 }] }],
      ['y above 4', { blobs: [{ ...blob, y: 4.1 }] }],
      ['r above 1', { blobs: [{ ...blob, r: 1.1 }] }],
      ['blob colour', { blobs: [{ ...blob, color: 'blue' }] }],
      ['missing base', { base: undefined }],
      ['bad base', { base: '#12345' }],
      ['hidden not boolean', { hidden: 'yes' }],
    ])('refuses a gradient with a bad %s', (_name, patch) => {
      const gradient = { style: 'blobs', base: '#1B1F4A', blobs: [blob], ...patch }
      const res = parseActivityDocument(withGradient(gradient), 'text')
      expect(res).toMatchObject({ ok: false, code: 'VALIDATION' })
      expect((res as any).error).toContain('background.gradient')
    })
  })

  it('reads passages, empty when absent', () => {
    expect(documentPassages(EXAMPLES.bible)).toEqual([
      { bookNumber: 43, chapterStart: 3, verseStart: 16, chapterEnd: 3, verseEnd: 17 },
    ])
    expect(documentPassages(text())).toEqual([])
  })

  it('reads the prompt of write and poll pages', () => {
    expect(documentText(EXAMPLES.write)).toBe('Prompt')
    expect(documentText(EXAMPLES.poll)).toBe('Prompt\nYes\nNo')
    expect(documentText(EXAMPLES.video)).toBe('')
  })

  describe('poll documents (D13)', () => {
    const POLL = (content: object) => ({
      schemaVersion: 1, kind: 'poll', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
      fallback: { title: 'Poll', body: '' },
      content: { type: 'poll', prompt: { text: '' }, options: [], multiple: false, responseRequired: true, showResults: true, ...content },
    })

    it('an empty poll is valid', () => { expect(parseActivityDocument(POLL({}), 'poll').ok).toBe(true) })

    it('a filled poll with description is valid', () => {
      const doc = POLL({ prompt: { text: 'Which passage?' }, description: { text: 'Pick one' }, options: [{ id: 'a', label: 'John 1' }, { id: 'b', label: 'John 3' }] })
      expect(parseActivityDocument(doc, 'poll').ok).toBe(true)
    })

    it.each([
      ['options', { options: Array.from({ length: 7 }, (_, i) => ({ id: `${i}`, label: `a${i}` })) }],
      ['prompt', { prompt: { text: 'x'.repeat(301) } }],
      ['label', { options: [{ id: 'a', label: 'x'.repeat(121) }] }],
      ['description', { description: { text: 'x'.repeat(1001) } }],
    ])('refuses an over-long %s', (_n, content) => { expect(parseActivityDocument(POLL(content), 'poll').ok).toBe(false) })

    it('trims a label before the length check', () => {
      const doc = POLL({ options: [{ id: 'a', label: `  ${'x'.repeat(120)}  ` }] })
      expect(parseActivityDocument(doc, 'poll').ok).toBe(true)
    })

    it('documentText of a poll lists question, description and labels', () => {
      const doc = POLL({ prompt: { text: 'Q' }, description: { text: 'D' }, options: [{ id: 'a', label: 'A' }, { id: 'b', label: 'B' }] })
      expect(documentText(doc)).toBe('Q\nD\nA\nB')
    })
  })

  describe('write documents (D8, D9)', () => {
    const WRITE = (content: object) => ({
      schemaVersion: 1, kind: 'write', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
      fallback: { title: 'Write', body: '' },
      content: { type: 'write', prompt: { text: '' }, responseRequired: true, ...content },
    })
    const LEGACY_PROMPT = (text: string) => ({ ...promptObject, text })

    it('empty and filled writes are valid', () => {
      expect(parseActivityDocument(WRITE({}), 'write').ok).toBe(true)
      expect(parseActivityDocument(WRITE({ prompt: { text: 'How has God been at work?' }, description: { text: 'Think about this week.' }, responseRequired: false }), 'write').ok).toBe(true)
    })

    it('a legacy prompt validates uncapped', () => {
      expect(parseActivityDocument(WRITE({ prompt: LEGACY_PROMPT('Title\nHelp') }), 'write').ok).toBe(true)
      expect(parseActivityDocument(WRITE({ prompt: LEGACY_PROMPT('x'.repeat(800)) }), 'write').ok).toBe(true)
    })

    it.each([
      ['title', { prompt: { text: 'x'.repeat(501) } }, false],
      ['title at cap', { prompt: { text: 'x'.repeat(500) } }, true],
      ['description', { description: { text: 'x'.repeat(1001) } }, false],
      ['description at cap', { description: { text: 'x'.repeat(1000) } }, true],
    ])('%s', (_n, content, ok) => { expect(parseActivityDocument(WRITE(content), 'write').ok).toBe(ok) })

    it('documentText of a write', () => {
      expect(documentText(WRITE({ prompt: { text: 'T' }, description: { text: 'D' } }))).toBe('T\nD')
      expect(documentText(WRITE({ prompt: { text: 'T' } }))).toBe('T')
      expect(documentText(WRITE({ prompt: LEGACY_PROMPT('Title\nHelp') }))).toBe('Title\nHelp')
    })
  })

  it('estimates seconds for canvas and write, null for video, youtube and poll', () => {
    const words = (n: number) => Array(n).fill('w').join(' ')
    const canvas = text()
    canvas.content.objects = [{ ...canvas.content.objects[0], text: words(100) }]
    expect(estimateDocumentSeconds(canvas)).toBe(30) // 100 / 200 wpm * 60
    const write = JSON.parse(JSON.stringify(EXAMPLES.write))
    write.content.prompt.text = words(50)
    expect(estimateDocumentSeconds(write)).toBe(15)
    expect(estimateDocumentSeconds(EXAMPLES.video)).toBeNull()
    expect(estimateDocumentSeconds(EXAMPLES.youtube)).toBeNull()
    expect(estimateDocumentSeconds(EXAMPLES.poll)).toBeNull()
  })

  it('hash sees a title, kind or document change and ignores input order', () => {
    const a = { activityKey: 'k1', position: 0, kind: 'text', title: 'Text', document: { a: 1 } }
    const b = { activityKey: 'k2', position: 1, kind: 'text', title: 'Two', document: { a: 2 } }
    const h = hashLessonContent({ title: 'Day 1', activities: [a, b] })
    expect(hashLessonContent({ title: 'Day 1', activities: [b, a] })).toBe(h)
    expect(hashLessonContent({ title: 'Day 2', activities: [a, b] })).not.toBe(h)
    expect(hashLessonContent({ title: 'Day 1', activities: [{ ...a, kind: 'bible' }, b] })).not.toBe(h)
    expect(hashLessonContent({ title: 'Day 1', activities: [{ ...a, title: 'Other' }, b] })).not.toBe(h)
    expect(hashLessonContent({ title: 'Day 1', activities: [{ ...a, document: { a: 3 } }, b] })).not.toBe(h)
  })
})

describe('bible passages (bible-verse-picker)', () => {
  const textObj = (id: string, role: string): any => ({
    id, role, text: 'For God so loved the world', font: 'serif', weight: 400, size: 18, color: '#FFFFFF',
    alignment: 'left', transform: { x: 220, y: 300, width: 392, scale: 1, rotation: 0 },
  })
  const ref = { start: { book: 43, chapter: 3, verse: 16, offset: 9 }, end: { book: 43, chapter: 3, verse: 18 }, translation: 'ENGKJV' }
  const passage = { bookNumber: 43, chapterStart: 3, verseStart: 16, chapterEnd: 3, verseEnd: 18, startOffset: 9, translation: 'ENGKJV' }
  const scripture = (o: any = {}) => ({ ...textObj('s', 'scripture'), listStyle: 'bibleVerse', startNumber: 16, reference: ref, ...o })
  const doc = (objects: any[], passages: any[]) => ({ ...EXAMPLES.bible, content: { ...EXAMPLES.bible.content, objects, passages } })

  it('accepts a D10 document and keeps it intact', () => {
    const r: any = parseActivityDocument(doc([scripture(), textObj('c', 'citation')], [passage]), 'bible')
    expect(r.ok).toBe(true)
    expect(r.document.content.passages[0]).toEqual(passage)
  })

  it.each([
    ['no matching passage', [scripture()], [{ ...passage, verseEnd: 17 }]],
    ['missing translation', [scripture({ reference: { ...ref, translation: undefined } })], [{ ...passage, translation: undefined }]],
    ['cross-chapter', [scripture({ reference: { ...ref, end: { book: 43, chapter: 4, verse: 1 } } })], [{ ...passage, chapterEnd: 4, verseEnd: 1 }]],
    ['reversed', [scripture({ startNumber: 18, reference: { ...ref, start: { book: 43, chapter: 3, verse: 18 }, end: { book: 43, chapter: 3, verse: 16 } } })], [{ ...passage, verseStart: 18, verseEnd: 16, startOffset: undefined }]],
    ['equal offsets', [scripture({ reference: { ...ref, end: { book: 43, chapter: 3, verse: 16, offset: 9 } } })], [{ ...passage, verseEnd: 16, endOffset: 9 }]],
    ['startNumber', [scripture({ startNumber: 1 })], [passage]],
    ['two scriptures', [scripture(), scripture({ id: 's2' })], [passage]],
    ['negative offset', [textObj('b', 'body')], [{ ...passage, startOffset: -1 }]],
  ])('refuses %s', (_n, objects, passages) => {
    expect(parseActivityDocument(doc(objects as any[], passages as any[]), 'bible')).toMatchObject({ ok: false, code: 'VALIDATION' })
  })

  describe('scripture verse-number mode and inset (SC6)', () => {
    const withScripture = (o: any) => doc([scripture(o), textObj('c', 'citation')], [passage])
    const parse = (o: any) => parseActivityDocument(withScripture(o), 'bible')

    it('accepts the three verse-number modes and an inset in range', () => {
      for (const mode of ['gutter', 'hidden', 'inline']) expect(parse({ verseNumbers: mode, inset: 32 }).ok).toBe(true)
      expect(parse({ inset: 16, lineHeight: 1 }).ok).toBe(true)
      expect(parse({ inset: 64, lineHeight: 2 }).ok).toBe(true)
    })
    it('rejects an unknown mode, an inset out of range and a line height out of range', () => {
      expect(parse({ verseNumbers: 'margin' })).toMatchObject({ ok: false, code: 'VALIDATION' })
      expect(parse({ inset: 8 }).ok).toBe(false)
      expect(parse({ inset: 80 }).ok).toBe(false)
      expect(parse({ lineHeight: 2.5 }).ok).toBe(false)
      expect(parse({ lineHeight: 0.9 }).ok).toBe(false)
    })
    it('keeps a scripture object without the new fields valid', () => {
      expect(parse({}).ok).toBe(true)
    })
    it('bounds a legacy scripture object (no reference) the same way', () => {
      const legacy = (o: any) => doc([{ ...textObj('a', 'scripture'), ...o }], [{ bookNumber: 43, chapterStart: 3, verseStart: 16, chapterEnd: 3, verseEnd: 16 }])
      expect(parseActivityDocument(legacy({ verseNumbers: 'gutter', inset: 32 }), 'bible').ok).toBe(true)
      expect(parseActivityDocument(legacy({ inset: 8 }), 'bible').ok).toBe(false)
    })
  })

  describe('scripture vertical alignment (SC7)', () => {
    const withScripture = (o: any) => doc([scripture(o), textObj('c', 'citation')], [passage])

    it('accepts the three vertical alignments', () => {
      for (const v of ['top', 'center', 'bottom'])
        expect(parseActivityDocument(withScripture({ verticalAlignment: v }), 'bible').ok).toBe(true)
    })
    it('rejects an unknown vertical alignment', () => {
      expect(parseActivityDocument(withScripture({ verticalAlignment: 'middle' }), 'bible').ok).toBe(false)
    })
  })

  it('a converter-shaped legacy document stays valid', () => {
    const legacy = doc([textObj('a', 'scripture'), textObj('b', 'scripture'), textObj('c', 'citation')],
      [{ bookNumber: 43, chapterStart: 3, verseStart: 16, chapterEnd: 3, verseEnd: 16 }])
    expect(parseActivityDocument(legacy, 'bible')).toMatchObject({ ok: true })
    expect(parseActivityDocument(EXAMPLES.bible, 'bible')).toMatchObject({ ok: true })
  })
})

describe('font keys (bible-activity-defaults)', () => {
  it('a text object in the classic face validates', () => {
    const doc = text(); doc.content.objects[1].font = 'classic'
    const r = parseActivityDocument(doc, 'text')
    expect(r.ok).toBe(true)
    expect(r.ok && r.document.content.objects[1].font).toBe('classic')
  })

  it('a font key outside the five is still refused', () => {
    const doc = text(); doc.content.objects[1].font = 'playfair'
    const r = parseActivityDocument(doc, 'text')
    expect(r.ok).toBe(false)
    expect(!r.ok && r.code).toBe('VALIDATION')
  })
})

describe('youtube video ID (youtube-activity D22)', () => {
  const YT = (content: object) => ({
    schemaVersion: 1, kind: 'youtube', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
    fallback: { title: 'YouTube', body: '' }, content: { type: 'youtube', youtubeVideoId: '', ...content },
  })

  it('empty and 11-character IDs are valid; the fixture IDs match', () => {
    for (const id of ['', 'GQI72THyO5I', 'G-2e9mMf7E8']) expect(parseActivityDocument(YT({ youtubeVideoId: id }), 'youtube').ok).toBe(true)
    expect(parseActivityDocument(YT({ youtubeVideoId: 'GQI72THyO5I', startSeconds: 90 }), 'youtube').ok).toBe(true)
  })

  it('a malformed ID is refused', () => {
    for (const id of ['short', 'GQI72THyO5I0', 'GQI72THy/5I', '../../etc/xx']) {
      const r = parseActivityDocument(YT({ youtubeVideoId: id }), 'youtube')
      expect(r.ok).toBe(false)
    }
  })
})

describe('bible flow', () => {
  const ref316 = { start: { book: 43, chapter: 3, verse: 16 }, end: { book: 43, chapter: 3, verse: 16 }, translation: 'ENGKJV' }
  const passage316 = { bookNumber: 43, chapterStart: 3, verseStart: 16, chapterEnd: 3, verseEnd: 16, translation: 'ENGKJV' }
  const crossRef = { start: { book: 43, chapter: 3, verse: 16 }, end: { book: 43, chapter: 4, verse: 1 }, translation: 'ENGKJV' }
  const crossPassage = { ...passage316, chapterEnd: 4, verseEnd: 1 }
  const textBlock = (id: string, over: any = {}): any => ({
    id, kind: 'text', text: 'John 3:16', font: 'serif', weight: 400, size: 18, color: '#FFFFFF', alignment: 'left', ...over,
  })
  const scriptureBlock = (id: string, over: any = {}): any => ({
    id, kind: 'scripture', text: 'For God so loved the world', font: 'serif', weight: 400, size: 20, color: '#FFFFFF',
    alignment: 'left', startNumber: 16, reference: ref316, ...over,
  })
  const spacer = (id: string, height: number): any => ({ id, kind: 'spacer', height })
  const flow = (blocks: any[], passages: any[], over: any = {}): any =>
    envelope('bible', { type: 'flow', verticalAlignment: 'top', padding: 32, blocks, passages, ...over })

  it('a flow page reads its blocks in order', () => {
    const doc = flow([textBlock('c', { text: 'John 3:16' }), spacer('g', 48), scriptureBlock('s', { text: 'For God so loved' })], [passage316])
    expect(documentText(doc)).toBe('John 3:16\nFor God so loved')
    expect(estimateDocumentSeconds(doc)).toBe(Math.ceil((6 / READING_WPM) * 60))
    expect(documentPassages(doc)).toEqual([passage316])
  })

  it('a flow page with every block kind, extra passages and no blocks at all validates', () => {
    const full = flow([textBlock('c', { role: 'citation' }), scriptureBlock('s'), spacer('g', 48)], [passage316, { ...passage316, verseStart: 1, verseEnd: 1 }])
    expect(parseActivityDocument(full, 'bible')).toEqual({ ok: true, document: full })
    expect(parseActivityDocument(flow([], []), 'bible').ok).toBe(true)
  })

  it('the same passage twice needs two passage entries', () => {
    const two = [scriptureBlock('a'), scriptureBlock('b')]
    expect(parseActivityDocument(flow(two, [passage316, passage316]), 'bible').ok).toBe(true)
    expect(parseActivityDocument(flow(two, [passage316]), 'bible')).toEqual({
      ok: false, code: 'VALIDATION', error: 'content.blocks.1.reference: no matching passage' })
  })

  it.each([
    ['41 blocks', flow(Array.from({ length: 41 }, (_, i) => spacer(`g${i}`, 48)), []), 'content.blocks'],
    ['11 scripture blocks', flow(Array.from({ length: 11 }, (_, i) => scriptureBlock(`s${i}`)), Array(11).fill(passage316)), 'content.blocks'],
    ['41 passages', flow([], Array(41).fill(passage316)), 'content.passages'],
    ['spacer 300', flow([spacer('g', 300)], []), 'content.blocks.0.height'],
    ['padding 8', flow([], [], { padding: 8 }), 'content.padding'],
    ['unknown kind', flow([{ id: 'x', kind: 'quote' }], []), 'content.blocks.0.kind'],
    ['duplicate ids', flow([spacer('g', 48), spacer('g', 48)], []), 'content.blocks.1.id'],
    ['scripture line height 2.5', flow([scriptureBlock('s', { lineHeight: 2.5 })], [passage316]), 'content.blocks.0.lineHeight'],
    ['unknown vertical alignment', flow([], [], { verticalAlignment: 'middle' }), 'content.verticalAlignment'],
    ['cross-chapter', flow([scriptureBlock('s', { reference: crossRef })], [crossPassage]), 'content.passages.0.chapterEnd'],
  ])('refuses %s', (_name, doc, path) => {
    const r = parseActivityDocument(doc, 'bible')
    expect(r).toMatchObject({ ok: false, code: 'VALIDATION' })
    expect((r as any).error.startsWith(`${path}:`)).toBe(true)
  })

  it('unknown fields and text highlights are kept, and a text page refuses flow', () => {
    const doc = flow([textBlock('t', { glow: 'soft', lineHeight: 3, highlights: [{ id: 'h', start: 0, end: 2, noteMarkdown: 'n' }] })], [])
    const r: any = parseActivityDocument(doc, 'bible')
    expect(r.document.content.blocks[0]).toMatchObject({ glow: 'soft', highlights: [{ id: 'h', noteMarkdown: 'n' }] })
    expect(parseActivityDocument({ ...doc, kind: 'text' }, 'text').ok).toBe(false)
  })

  // theme-artwork SC1, SC2, D8, D17: a flow page carries line art, validated like a text page's.
  const lineArtEntry = (over: Record<string, unknown> = {}) => ({
    id: 'a1', artKey: 'dove', name: 'Dove', kind: 'object', w: 169.7, h: 212,
    strokes: [{ d: 'M0,0 L1,1' }, { d: 'M2,2', tone: 3, opacity: 0.4, dash: [4, 6], fill: true }],
    color: '#F6CB61', transform: { x: 220, y: 300, width: 200, rotation: -12.5 }, ...over,
  })

  it('a flow page takes a valid lineArt and stores it as sent', () => {
    const art = [lineArtEntry({ fromTheme: 'tintteal', future: 1 }), lineArtEntry({ id: 'a2', transform: { x: 428.8, y: 2400, width: 353.66, rotation: 0 } })]
    const r: any = parseActivityDocument(flow([textBlock('t1')], [], { lineArt: art }), 'bible')
    expect(r.ok && r.document.content.lineArt).toEqual(art)
    expect(parseActivityDocument(flow([textBlock('t1')], [], { lineArt: [] }), 'bible').ok).toBe(true)
  })

  it('a flow page refuses a bad lineArt', () => {
    const bad: unknown[][] = [
      Array.from({ length: 13 }, (_, i) => lineArtEntry({ id: `a${i}` })), [lineArtEntry(), lineArtEntry()],
      [lineArtEntry({ strokes: [{ d: 'M0,0', tone: 4 }] })], [lineArtEntry({ transform: { x: 0, y: 0, width: 39, rotation: 0 } })],
      [lineArtEntry({ fromTheme: 'x'.repeat(41) })], [lineArtEntry({ fromTheme: '' })], [lineArtEntry({ fromTheme: 7 })],
    ]
    for (const art of bad) {
      const r: any = parseActivityDocument(flow([textBlock('t1')], [], { lineArt: art }), 'bible')
      expect(r.ok).toBe(false); expect(r.code).toBe('VALIDATION'); expect(r.error).toMatch(/^content\.lineArt/)
    }
  })
})

describe('bible canvas to flow switch (D17)', () => {
  const cases: any[] = JSON.parse(
    readFileSync(new URL('../../../test/fixtures/bible-flow-conversion-cases.json', import.meta.url), 'utf8'),
  )
  afterEach(() => vi.unstubAllEnvs())

  it('a canvas Bible page is returned unchanged with the switch off and as flow with it on', () => {
    const canvas = cases.find((c) => c.name === 'owner example')!
    expect(parseActivityDocument(canvas.input, 'bible')).toEqual({ ok: true, document: canvas.input })
    vi.stubEnv('BIBLE_FLOW_CONVERT_ON_WRITE', 'true')
    expect(parseActivityDocument(canvas.input, 'bible')).toEqual({ ok: true, document: canvas.expected })
  })

  it('with the switch on, a malformed canvas and one over 40 objects are validation errors', () => {
    vi.stubEnv('BIBLE_FLOW_CONVERT_ON_WRITE', 'true')
    const { input } = cases.find((c) => c.name === 'owner example')!
    const bad = { ...input, content: { ...input.content, objects: [{ id: 'x' }] } }
    expect(parseActivityDocument(bad, 'bible')).toMatchObject({ ok: false, code: 'VALIDATION' })
    const note = input.content.objects.find((o: any) => o.id === 'note')
    const many = { ...input, content: { ...input.content, objects: Array.from({ length: 41 }, (_, i) => ({ ...note, id: `n${i}` })) } }
    expect(parseActivityDocument(many, 'bible')).toMatchObject({ ok: false, code: 'VALIDATION' })
  })
})

describe('cover kind', () => {
  const cover = (content: Record<string, unknown> = {}, extra: Record<string, unknown> = {}) => ({
    schemaVersion: 1, kind: 'cover', background: { color: '#1C1C1E' }, actions: [], chrome: { topAction: 'none' },
    fallback: { title: 'Day 1', body: 'Update the app to see this.' },
    content: { type: 'cover', theme: 'middle', eyebrow: { text: null }, title: {}, subtitle: { text: '' }, ...content },
    ...extra,
  })

  it('a cover validates for each theme and with a null or typed eyebrow', () => {
    for (const theme of ['middle', 'top', 'center', 'bottom']) expect(parseActivityDocument(cover({ theme }), 'cover').ok).toBe(true)
    expect(parseActivityDocument(cover({ eyebrow: { text: 'WEEK ONE', font: 'serif', color: '#FFFFFF' } }), 'cover').ok).toBe(true)
    expect(parseActivityDocument(cover({ theme: 'Left' }), 'cover').ok).toBe(false)
  })

  it('a cover validates for every design id and the two legacy ids', () => {
    const ids = ['middle','center','poster','viewfinder','whisper','band','split','arch','polaroid','porthole','tint','horizon','halo','evergreen','frame','numeral','stack','notebook','top','bottom']
    for (const theme of ids) expect(parseActivityDocument(cover({ theme }), 'cover').ok).toBe(true)
    expect(parseActivityDocument(cover({ theme: 'Left' }), 'cover').ok).toBe(false)
  })

  it('a cover takes any well-formed design id', () => {
    for (const theme of ['middle','summit','northstar','top','bottom','lighthouse','a1','x-y']) expect(parseActivityDocument(cover({ theme }), 'cover').ok).toBe(true)
    for (const theme of ['', 'Halo', '1abc', '-abc', 'a b', 'a'.repeat(41)]) expect(parseActivityDocument(cover({ theme }), 'cover').ok).toBe(false)
  })

  it('eyebrow text is optional; switches and format validate', () => {
    expect(parseActivityDocument(cover({ eyebrow: { visible: false, format: 'monthYear' }, subtitle: { text: '', visible: false } }), 'cover').ok).toBe(true)
    for (const format of ['day','monthDay','weekday','year','monthYear']) expect(parseActivityDocument(cover({ eyebrow: { format } }), 'cover').ok).toBe(true)
    expect(parseActivityDocument(cover({ eyebrow: { format: 'month' } }), 'cover').ok).toBe(false)
    expect(parseActivityDocument(cover({ eyebrow: { visible: 'yes' } }), 'cover').ok).toBe(false)
    expect(parseActivityDocument(cover({ subtitle: { text: '', visible: 1 } }), 'cover').ok).toBe(false)
    expect(parseActivityDocument(cover({ eyebrow: { text: 'x'.repeat(61) } }), 'cover').ok).toBe(false)
  })

  it('title size widens to 20–72', () => {
    for (const size of [20, 72]) expect(parseActivityDocument(cover({ title: { size } }), 'cover').ok).toBe(true)
    for (const size of [19, 73, 40.5]) expect(parseActivityDocument(cover({ title: { size } }), 'cover').ok).toBe(false)
  })

  it('cover limits and actions are refused', () => {
    expect(parseActivityDocument(cover({ eyebrow: { text: 'x'.repeat(61) } }), 'cover').ok).toBe(false)
    expect(parseActivityDocument(cover({ eyebrow: { text: '' } }), 'cover').ok).toBe(false)
    expect(parseActivityDocument(cover({ subtitle: { text: 'x'.repeat(161) } }), 'cover').ok).toBe(false)
    expect(parseActivityDocument(cover({ subtitle: { text: 'x'.repeat(160) } }), 'cover').ok).toBe(true)
    expect(parseActivityDocument(cover({ title: { font: 'comic' } }), 'cover').ok).toBe(false)
    const withAction = cover({}, { actions: [{ id: 'a', kind: 'openUrl', label: 'Go', placement: 'inline', payload: {} }] })
    expect(parseActivityDocument(withAction, 'cover')).toMatchObject({ ok: false, code: 'VALIDATION', error: 'actions: a cover has no actions' })
  })

  it('cover title and subtitle sizes validate at their range ends', () => {
    for (const size of [20, 72]) expect(parseActivityDocument(cover({ title: { size } }), 'cover').ok).toBe(true)
    for (const size of [12, 28]) expect(parseActivityDocument(cover({ subtitle: { text: '', size } }), 'cover').ok).toBe(true)
    expect(parseActivityDocument(cover(), 'cover').ok).toBe(true)
  })

  it('cover sizes outside the range or fractional are refused with the path', () => {
    for (const size of [19, 73, 40.5]) {
      const r: any = parseActivityDocument(cover({ title: { size } }), 'cover')
      expect(r.ok).toBe(false); expect(r.code).toBe('VALIDATION'); expect(r.error).toMatch(/^content\.title\.size/)
    }
    for (const size of [11, 29]) {
      const r: any = parseActivityDocument(cover({ subtitle: { text: '', size } }), 'cover')
      expect(r.ok).toBe(false); expect(r.error).toMatch(/^content\.subtitle\.size/)
    }
  })

  it('an eyebrow size passes through unvalidated', () => {
    const r: any = parseActivityDocument(cover({ eyebrow: { text: null, size: 99 } }), 'cover')
    expect(r.ok && r.document.content.eyebrow.size).toBe(99)
  })

  it('a cover keeps unknown keys', () => {
    const r: any = parseActivityDocument(cover({ extra: 1, subtitle: { text: 'S', glow: true } }), 'cover')
    expect(r.ok && r.document.content.extra).toBe(1)
    expect(r.ok && r.document.content.subtitle.glow).toBe(true)
  })

  it('documentText and the estimate read a cover', () => {
    expect(documentText(cover({ eyebrow: { text: 'WEEK ONE' }, subtitle: { text: 'Grace' } }))).toBe('WEEK ONE\nGrace')
    expect(documentText(cover({ subtitle: { text: 'Grace' } }))).toBe('Grace')
    expect(documentText(cover())).toBe('')
    expect(estimateDocumentSeconds(cover())).toBe(3)
  })
})

describe('text and Bible theme (text-themes)', () => {
  const coverExample = (): any => ({
    schemaVersion: 1, kind: 'cover', background: { color: '#1C1C1E' }, actions: [], chrome: { topAction: 'none' },
    fallback: { title: 'Day 1', body: 'Update the app to see this.' },
    content: { type: 'cover', theme: 'middle', eyebrow: { text: null }, title: {}, subtitle: { text: '' } },
  })

  it('theme takes any well-formed id on text and bible', () => {
    for (const kind of ['text', 'bible']) {
      const r: any = parseActivityDocument({ ...EXAMPLES[kind], theme: { id: 'future-theme-2', note: 'x' } }, kind)
      expect(r.ok).toBe(true)
      expect(r.document.theme).toEqual({ id: 'future-theme-2', note: 'x' })
    }
    expect(parseActivityDocument(text(), 'text')).toMatchObject({ ok: true })
    expect(DESIGN_ID.safeParse('middle').success).toBe(true)
  })

  it('a malformed, missing or null theme is refused', () => {
    for (const theme of [{ id: 'Paper' }, { id: '9lives' }, { id: 'a' }, { id: 'x'.repeat(41) }, {}, null]) {
      expect(parseActivityDocument({ ...text(), theme }, 'text')).toMatchObject({ ok: false, code: 'VALIDATION' })
    }
  })

  it('theme on any other kind is refused', () => {
    for (const kind of ['video', 'youtube', 'write', 'poll']) {
      const r = parseActivityDocument({ ...EXAMPLES[kind], theme: { id: 'paper' } }, kind)
      expect(r).toEqual({ ok: false, code: 'VALIDATION', error: 'theme: only text and Bible pages take a theme' })
    }
    expect(parseActivityDocument({ ...coverExample(), theme: { id: 'paper' } }, 'cover')).toMatchObject({ ok: false })
  })

  it('themeOverrides keeps the five keys and refuses others', () => {
    const ok = text(); ok.content.objects[0].themeOverrides = ['font', 'weight', 'size', 'color', 'alignment']
    const r: any = parseActivityDocument(ok, 'text')
    expect(r.ok && r.document.content.objects[0].themeOverrides).toEqual(['font', 'weight', 'size', 'color', 'alignment'])
    const bad = text(); bad.content.objects[0].themeOverrides = ['rotation']
    expect(parseActivityDocument(bad, 'text')).toMatchObject({ ok: false })
    const w600 = { ...text(), theme: { id: 'citrus' } }; w600.content.objects[0].weight = 600
    expect(parseActivityDocument(w600, 'text')).toMatchObject({ ok: false })
  })
})

describe('lesson theme and page style (lesson-theme-picker)', () => {
  const env = (kind: string, content: unknown, extra: Record<string, unknown> = {}) => ({
    schemaVersion: 1, kind, background: { color: '#2D5A50' }, content, chrome: { topAction: 'none' }, fallback: { title: 'x', body: 'y' }, ...extra,
  })
  const poll = { type: 'poll', prompt: { text: 'Q' }, options: [] }
  const canvas = { type: 'canvas', verticalAnchor: 'center', objects: [] }
  const style = { ink: '#F3EAD6', accent: '#C9A96A', font: 'classic' }

  it('style is for poll and write only; lessonTheme is for any kind, by form', () => {
    const ok = parseActivityDocument(env('poll', poll, { style, lessonTheme: 'evergreen' }), 'poll')
    expect(ok.ok && [(ok.document as any).style, (ok.document as any).lessonTheme]).toEqual([style, 'evergreen'])
    expect(parseActivityDocument(env('write', { type: 'write', prompt: { text: 'Q' } }, { style }), 'write').ok).toBe(true)
    expect(parseActivityDocument(env('text', canvas, { style }), 'text')).toEqual({ ok: false, code: 'VALIDATION', error: 'style: only poll and write pages take a style' })
    for (const bad of [{ ...style, ink: '#FFF' }, { ...style, font: 'comic' }, { ink: '#000000' }]) {
      expect(parseActivityDocument(env('poll', poll, { style: bad }), 'poll')).toMatchObject({ ok: false, code: 'VALIDATION' })
    }
    expect(parseActivityDocument(env('text', canvas, { lessonTheme: 'not-in-any-catalogue' }), 'text').ok).toBe(true)
    expect(parseActivityDocument(env('poll', poll, { lessonTheme: 'Bad Id' }), 'poll').ok).toBe(false)
  })
})

describe('content.lineArt', () => {
  const entry = (over: Record<string, unknown> = {}) => ({
    id: 'a1', artKey: 'dove', name: 'Dove', kind: 'object', w: 169.7, h: 212,
    strokes: [{ d: 'M0,0 L1,1' }, { d: 'M2,2', tone: 3, opacity: 0.4, dash: [4, 6], fill: true }],
    color: '#F6CB61', transform: { x: 220, y: 300, width: 200, rotation: -12.5 }, ...over,
  })
  const withArt = (kind: string, lineArt: unknown) => { const doc: any = structuredClone(EXAMPLES[kind]); doc.content.lineArt = lineArt; return doc }

  it('a valid lineArt is accepted on text and cover and stored as sent', () => {
    for (const kind of ['text', 'cover']) {
      const art = [entry({ future: { glow: 1 }, tones: ['#FFFFFF', '#000000'] }), entry({ id: 'a2', kind: 'edge', transform: { x: 0, y: -40, width: 880, rotation: 720, skew: 1 } })]
      const r: any = parseActivityDocument(withArt(kind, art), kind)
      expect(r.ok && r.document.content.lineArt).toEqual(art)
      expect(parseActivityDocument(withArt(kind, []), kind).ok).toBe(true)
    }
  })

  it('the limits are refused with a content.lineArt path', () => {
    const t = (width: number) => ({ transform: { x: 220, y: 300, width, rotation: 0 } })
    const bad: unknown[][] = [
      Array.from({ length: 13 }, (_, i) => entry({ id: `a${i}` })), [entry(), entry()],
      [entry({ strokes: Array(65).fill({ d: 'M0,0' }) })], [entry({ strokes: [{ d: 'x'.repeat(8001) }] })],
      [entry({ strokes: [{ d: 'M0,0', tone: 4 }] })], [entry({ strokes: [{ d: 'M0,0', fill: false }] })],
      [entry({ color: 'red' })], [entry({ tones: ['#FFFFFF', '#000000', '#111111'] })], [entry({ transform: undefined })],
      [entry({ name: 'n'.repeat(81) })], [entry({ w: 0 })], [entry(t(39))], [entry(t(881))],
    ]
    for (const kind of ['text', 'cover']) for (const art of bad) {
      const r: any = parseActivityDocument(withArt(kind, art), kind)
      expect(r.ok).toBe(false); expect(r.code).toBe('VALIDATION'); expect(r.error).toMatch(/^content\.lineArt/)
    }
  })

  it('a Bible page keeps a lineArt it is given, unvalidated', () => {
    const r: any = parseActivityDocument(withArt('bible', [{ nonsense: true }]), 'bible')
    expect(r.ok && r.document.content.lineArt).toEqual([{ nonsense: true }])
  })

  it('lineArt is part of the document and changes the lesson content hash on text and cover', () => {
    for (const kind of ['text', 'cover']) {
      const hashOf = (lineArt?: unknown) => {
        const r: any = parseActivityDocument(lineArt === undefined ? structuredClone(EXAMPLES[kind]) : withArt(kind, lineArt), kind)
        expect(r.ok).toBe(true)
        return hashLessonContent({ title: 'Day 1', activities: [{ activityKey: 'k1', position: 0, kind, title: 'A', document: r.document }] })
      }
      const bare = hashOf()
      const withDove = hashOf([entry()])
      expect(withDove).not.toBe(bare)
      expect(hashOf([entry()])).toBe(withDove)
      expect(hashOf([entry({ color: '#112233' })])).not.toBe(withDove)
    }
  })

  it('an oversized document is TOO_LARGE before its shape is checked', () => {
    const huge = Array.from({ length: 12 }, (_, i) => entry({ id: `a${i}`, strokes: Array(64).fill({ d: 'M'.repeat(8000) }) }))
    expect(parseActivityDocument(withArt('text', huge), 'text')).toMatchObject({ ok: false, code: 'TOO_LARGE' })
  })

  // theme-artwork SC2, D17: the mark on an untouched theme default.
  it('fromTheme round-trips on text and cover and its length is checked', () => {
    for (const kind of ['text', 'cover']) {
      const art = [entry({ fromTheme: 'deepteal' })]
      const r: any = parseActivityDocument(withArt(kind, art), kind)
      expect(r.ok && r.document.content.lineArt).toEqual(art)
      expect(parseActivityDocument(withArt(kind, [entry({ fromTheme: 'x'.repeat(40) })]), kind).ok).toBe(true)
      expect(parseActivityDocument(withArt(kind, [entry({ fromTheme: 'x'.repeat(41) })]), kind)).toMatchObject({ ok: false, code: 'VALIDATION' })
    }
  })
})
