import { describe, expect, it } from 'vitest'
import { parseActivityDocument } from '../../src/services/activity-document.js'
import { SHAPES, shapeOf, shapePages, studyLessons } from '../study-content.js'

const BASE = ['Foundations of Faith', 'Walking Through John']
const each = (names: readonly string[]) => names.flatMap((name) => studyLessons(name).map((lesson, i) => ({ name, lesson, position: i + 1 })))

describe('study content', () => {
  it('titles are 2-6 words, unique, never "Day N" and never mention Grace', () => {
    expect(BASE.map((n) => studyLessons(n).length)).toEqual([21, 30])
    expect(() => studyLessons('No Such Study')).toThrow()
    for (const { lesson } of each(BASE)) {
      const words = lesson.title.trim().split(/\s+/).length
      expect(words >= 2 && words <= 6, lesson.title).toBe(true)
      expect(lesson.title).not.toMatch(/^Day \d+$|grace/i)
    }
    for (const n of BASE) expect(new Set(studyLessons(n).map((l) => l.title)).size).toBe(studyLessons(n).length)
  })

  it('neighbouring lessons never share a shape', () => {
    expect([1, 2, 3, 4, 5, 6, 7, 30].map(shapeOf)).toEqual([1, 2, 3, 4, 5, 6, 1, 6])
    expect(SHAPES).toEqual({
      1: ['text', 'bible', 'write'], 2: ['text', 'video', 'write'], 3: ['bible', 'poll', 'text'],
      4: ['text', 'youtube', 'write'], 5: ['bible', 'text', 'poll', 'write'], 6: ['text', 'write'],
    })
  })

  it('every lesson holds what its shape needs, and its pages are valid', () => {
    for (const { lesson, position } of each(BASE)) {
      const kinds = SHAPES[shapeOf(position)]
      expect(lesson.text.length > 20 && lesson.prompt.length > 10, lesson.title).toBe(true)
      if (kinds.includes('bible')) {
        const e = lesson.excerpt!
        expect(e.verses.length, lesson.title).toBe(e.verseEnd - e.verseStart + 1)
        expect(e.verses.length >= 1 && e.verses.length <= 5).toBe(true)
        expect(e.verses.every((v) => !/^\d/.test(v))).toBe(true)
      }
      if (kinds.includes('poll')) expect(lesson.poll!.options.length >= 2 && lesson.poll!.options.length <= 4).toBe(true)
      const pages = shapePages(lesson, position)
      expect(pages.map((p) => p.kind)).toEqual(kinds)
      for (const p of pages) expect(parseActivityDocument(p.document, p.kind).ok, `${lesson.title} ${p.kind}`).toBe(true)
    }
    for (const n of BASE) expect(new Set(studyLessons(n).map((l) => l.text)).size).toBe(studyLessons(n).length)
  })

  it('Walking Through John follows the chapters, then named passages', () => {
    const john = studyLessons('Walking Through John')
    john.slice(0, 21).forEach((l, i) => {
      expect(l.reference).toBe(`John ${i + 1}`)
      if (l.excerpt) expect([l.excerpt.bookNumber, l.excerpt.chapter]).toEqual([43, i + 1])
    })
    john.slice(21).forEach((l) => expect(l.reference).toMatch(/^John \d+:\d+/))
    const bible: any = shapePages(john[0], 1)[1].document
    const scripture = bible.content.blocks.find((b: any) => b.kind === 'scripture')
    expect([scripture.startNumber, scripture.text]).toEqual([john[0].excerpt!.verseStart, john[0].excerpt!.verses.join('\n')])
    expect(shapePages(john[1], 2)[1]).toMatchObject({ kind: 'video', estimatedSeconds: 1200 })
  })
})
