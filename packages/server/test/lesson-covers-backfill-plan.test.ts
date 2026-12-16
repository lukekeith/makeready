/**
 * lesson-covers-everywhere Task 5 (D2, D4–D6, D10, D16): planning a program and asking Claude for its titles and
 * covers. Claude is always an injected `send` — no test reaches the real API.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { prisma } from '../src/lib/prisma.js'
import { askClaude, needsTitle, planProgram, type ProgramPlan } from '../src/services/lesson-covers-backfill.js'
import {
  createContentWorld, customizeForEnrollment, destroyContentWorld, seedEnrolledProgram, type ContentWorld,
} from './helpers/content-world.js'

vi.setConfig({ testTimeout: 30_000, hookTimeout: 30_000 })

const lessonPlan = (n: number) => ({
  lessonId: `L${n}`, position: n, currentTitle: `Day ${n}`, text: 'Grace upon grace', videoTitles: [] as string[],
  versionIdsNeedingCover: [`v${n}`], versionIdsNeedingTitle: [`v${n}`],
})
const plan2: ProgramPlan = {
  programId: 'P1',
  lessons: [lessonPlan(1), lessonPlan(2)],
  pictures: [{ mediaId: 'media-ridge', key: 'ridge', title: 'Ridge', tags: ['mountain'] }],
}

describe('needsTitle', () => {
  it('needsTitle matches blank and Day N only', () => {
    for (const t of [null, '', '  ', 'Day 3', 'day 12', ' DAY 7 ']) expect(needsTitle(t)).toBe(true)
    for (const t of ['Day 3 — Grace', 'Grace', 'Day']) expect(needsTitle(t)).toBe(false)
  })
})

describe('askClaude', () => {
  beforeEach(() => { vi.stubEnv('ANTHROPIC_API_KEY', 'test-key') })
  afterEach(() => { vi.unstubAllEnvs() })

  it('askClaude returns valid choices with picture keys mapped to media ids', async () => {
    const send = vi.fn().mockResolvedValue(JSON.stringify({ lessons: [
      { lessonId: 'L1', title: 'Grace Upon Grace', design: 'halo', picture: 'ridge' },
      { lessonId: 'L2', title: 'Light in Darkness', design: 'vine', picture: null },
    ] }))
    const r = await askClaude(plan2, { send })
    expect(send).toHaveBeenCalledTimes(1)
    expect(r).toEqual({ degraded: false, choices: [
      { lessonId: 'L1', title: 'Grace Upon Grace', designId: 'halo', mediaId: 'media-ridge' },
      { lessonId: 'L2', title: 'Light in Darkness', designId: 'vine', mediaId: null },
    ] })
  })

  it('invalid output is retried once, then the program is degraded to middle with no titles', async () => {
    const send = vi.fn().mockResolvedValue('not json')
    const r = await askClaude(plan2, { send })
    expect(send).toHaveBeenCalledTimes(2)
    expect(r).toEqual({ degraded: true, choices: [
      { lessonId: 'L1', title: null, designId: 'middle', mediaId: null },
      { lessonId: 'L2', title: null, designId: 'middle', mediaId: null },
    ] })
  })

  it('a send that throws twice degrades the program', async () => {
    const send = vi.fn().mockRejectedValue(new Error('overloaded'))
    expect((await askClaude(plan2, { send })).degraded).toBe(true)
    expect(send).toHaveBeenCalledTimes(2)
  })

  it('an adjacent-design slip keeps every title and sends only that lesson to middle', async () => {
    const send = vi.fn().mockResolvedValue(JSON.stringify({ lessons: [
      { lessonId: 'L1', title: 'Grace Upon Grace', design: 'vine', picture: null },
      { lessonId: 'L2', title: 'Light in Darkness', design: 'vine', picture: null },
      { lessonId: 'L3', title: 'Walking in Faith', design: 'frame', picture: null },
    ] }))
    const r = await askClaude({ ...plan2, lessons: [...plan2.lessons, lessonPlan(3)] }, { send })
    expect(send).toHaveBeenCalledTimes(1)
    expect(r.degraded).toBe(false)
    expect(r.choices.map((c) => [c.title, c.designId, c.mediaId])).toEqual([
      ['Grace Upon Grace', 'vine', null], ['Light in Darkness', 'middle', null], ['Walking in Faith', 'frame', null],
    ])
  })

  it('a repeated picture keeps every title and sends only the repeat to middle', async () => {
    const send = vi.fn().mockResolvedValue(JSON.stringify({ lessons: [
      { lessonId: 'L1', title: 'Grace Upon Grace', design: 'halo', picture: 'ridge' },
      { lessonId: 'L2', title: 'Light in Darkness', design: 'tint', picture: 'ridge' },
    ] }))
    const r = await askClaude(plan2, { send })
    expect(r.degraded).toBe(false)
    expect(r.choices).toEqual([
      { lessonId: 'L1', title: 'Grace Upon Grace', designId: 'halo', mediaId: 'media-ridge' },
      { lessonId: 'L2', title: 'Light in Darkness', designId: 'middle', mediaId: null },
    ])
  })

  it('a photo design without a listed picture, or a solid design with one, falls back for that lesson only', async () => {
    const reply = (l1: object) => JSON.stringify({ lessons: [{ lessonId: 'L1', title: 'Grace Upon Grace', ...l1 }, { lessonId: 'L2', title: 'Light in Darkness', design: 'vine', picture: null }] })
    for (const bad of [{ design: 'halo', picture: 'nope' }, { design: 'halo', picture: null }, { design: 'frame', picture: 'ridge' }, { design: 'nonesuch', picture: null }]) {
      const r = await askClaude(plan2, { send: vi.fn().mockResolvedValue(reply(bad)) })
      expect(r.degraded).toBe(false)
      expect(r.choices.map((c) => [c.title, c.designId, c.mediaId])).toEqual([['Grace Upon Grace', 'middle', null], ['Light in Darkness', 'vine', null]])
    }
  })

  it('a title breaking a rule is dropped for that lesson only; a lesson with no content gets no title', async () => {
    const empty = { ...plan2, lessons: [plan2.lessons[0], { ...plan2.lessons[1], text: '', videoTitles: [] }] }
    const send = vi.fn().mockResolvedValue(JSON.stringify({ lessons: [
      { lessonId: 'L1', title: 'Day of Grace', design: 'halo', picture: 'ridge' },
      { lessonId: 'L2', title: 'Something Invented', design: 'vine', picture: null },
    ] }))
    const r = await askClaude(empty, { send })
    expect(r.degraded).toBe(false)
    expect(r.choices.map((c) => [c.title, c.designId])).toEqual([[null, 'halo'], [null, 'vine']])
  })

  it('title rules: word count, length, quotes, numbering and duplicates drop only that title', async () => {
    const titled = (title: string | null) => JSON.stringify({ lessons: [
      { lessonId: 'L1', title, design: 'vine', picture: null },
      { lessonId: 'L2', title: 'Light in Darkness', design: 'frame', picture: null },
    ] })
    for (const t of ['Grace', 'One Two Three Four Five Six Seven', 'A "Quoted" Title', '3 Ways To Pray', 'x'.repeat(61) + ' y']) {
      const r = await askClaude(plan2, { send: vi.fn().mockResolvedValue(titled(t)) })
      expect(r.choices.map((c) => c.title)).toEqual([null, 'Light in Darkness'])
    }
    const dup = await askClaude(plan2, { send: vi.fn().mockResolvedValue(titled('light in darkness')) })
    expect(dup.choices.map((c) => c.title)).toEqual(['light in darkness', null])
    const apostrophe = await askClaude(plan2, { send: vi.fn().mockResolvedValue(titled("God's Grace Abounds")) })
    expect(apostrophe.choices[0].title).toBe("God's Grace Abounds")
  })

  it('a lesson whose titles are all real gets no title, and still gets its cover', async () => {
    const titledPlan = { ...plan2, lessons: [{ ...plan2.lessons[0], currentTitle: 'Grace', versionIdsNeedingTitle: [] }, plan2.lessons[1]] }
    const send = vi.fn().mockResolvedValue(JSON.stringify({ lessons: [
      { lessonId: 'L1', title: 'Another Name', design: 'halo', picture: 'ridge' },
      { lessonId: 'L2', title: 'Light in Darkness', design: 'vine', picture: null },
    ] }))
    const r = await askClaude(titledPlan, { send })
    expect(r.choices.map((c) => [c.title, c.designId])).toEqual([[null, 'halo'], ['Light in Darkness', 'vine']])
  })

  it('only designs that need no photo are offered when there are no pictures', async () => {
    const send = vi.fn().mockResolvedValue('not json')
    await askClaude({ ...plan2, pictures: [] }, { send })
    const prompt: string = send.mock.calls[0][0]
    expect(prompt).toContain('vine')
    expect(prompt).not.toContain('halo')
  })

  it('no API key degrades without calling Claude', async () => {
    vi.stubEnv('ANTHROPIC_API_KEY', '')
    const send = vi.fn()
    expect((await askClaude(plan2, { send })).degraded).toBe(true)
    expect(send).not.toHaveBeenCalled()
  })
})

describe('planProgram', () => {
  let w: ContentWorld
  beforeEach(async () => {
    w = await createContentWorld()
    await prisma.lessonVersion.delete({ where: { id: w.draftVersionId } })
    await prisma.lesson.delete({ where: { id: w.lessonId } })
  })
  afterEach(async () => { await destroyContentWorld(w) })

  it('planProgram lists the versions needing a cover and a title across draft, published and group copies', async () => {
    const s = await seedEnrolledProgram(w, { lessons: 1, text: 'Grace upon grace' })
    const draft = await prisma.lessonVersion.create({ data: { lessonId: s.lessonIds[0], number: 2, status: 'DRAFT', title: 'Day 1' } })
    const group = await customizeForEnrollment(s, 0)
    const plan = await planProgram(prisma, s.programId)
    const l = plan.lessons[0]
    expect(new Set(l.versionIdsNeedingCover)).toEqual(new Set([s.versionIds[0], draft.id, group.id]))
    expect(l.versionIdsNeedingTitle).toContain(draft.id) // draft titled 'Day 1'
    expect(l.text.length).toBeLessThanOrEqual(800)
  })
})
