/**
 * lesson-covers-everywhere Task 8 (D7, D9): the boot run, `runBackfill` and the CLI's argument parser.
 */
import pg from 'pg'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { prisma } from '../src/lib/prisma.js'
import { runBackfill } from '../src/services/lesson-covers-backfill.js'
import { LESSON_COVERS_JOB, LESSON_COVERS_LOCK_KEY, runLessonCoversBackfillOnce } from '../src/jobs/lesson-covers-backfill.js'
import { parseBackfillArgs } from '../src/scripts/lesson-covers-backfill.js'
import { createContentWorld, destroyContentWorld, seedEnrolledProgram, type ContentWorld, type EnrolledProgram } from './helpers/content-world.js'

vi.setConfig({ testTimeout: 30_000, hookTimeout: 30_000 })

describe('runLessonCoversBackfillOnce', () => {
  afterEach(async () => {
    await prisma.dataJob.deleteMany({ where: { name: LESSON_COVERS_JOB } })
  })

  it('the boot run skips when the marker is finished', async () => {
    await prisma.dataJob.upsert({ where: { name: LESSON_COVERS_JOB }, create: { name: LESSON_COVERS_JOB, finishedAt: new Date() }, update: { finishedAt: new Date() } })
    const run = vi.fn()
    expect(await runLessonCoversBackfillOnce({ run })).toBe('already-done')
    expect(run).not.toHaveBeenCalled()
  })

  it('the boot run applies once and records its summary', async () => {
    await prisma.dataJob.deleteMany({ where: { name: LESSON_COVERS_JOB } })
    const run = vi.fn().mockResolvedValue({ programs: [{ programId: 'p', covers: 2, titles: 1, degraded: true, failed: false, durationMs: 5, choices: [] }], durationMs: 7 })
    expect(await runLessonCoversBackfillOnce({ run })).toBe('done')
    expect(run).toHaveBeenCalledWith(expect.objectContaining({ mode: 'apply' }))
    const job = await prisma.dataJob.findUniqueOrThrow({ where: { name: LESSON_COVERS_JOB } })
    expect(job.finishedAt).not.toBeNull()
    expect(job.summary).toEqual({ programs: 1, covers: 2, titles: 1, degraded: ['p'], failed: [], durationMs: 7 })
  })

  it('an unexpected error in the run is logged, never thrown, and leaves the marker unfinished', async () => {
    await prisma.dataJob.deleteMany({ where: { name: LESSON_COVERS_JOB } })
    const spy = vi.spyOn(console, 'error').mockImplementation(() => {})
    try {
      const run = vi.fn().mockRejectedValue(new Error('boom'))
      await expect(runLessonCoversBackfillOnce({ run })).resolves.toBeDefined()
      expect(spy).toHaveBeenCalledWith('[lesson-covers] error: boom')
      const job = await prisma.dataJob.findUniqueOrThrow({ where: { name: LESSON_COVERS_JOB } })
      expect(job.finishedAt).toBeNull()
    } finally {
      spy.mockRestore()
    }
  })

  it('a second instance skips while the lock is held', async () => {
    await prisma.dataJob.deleteMany({ where: { name: LESSON_COVERS_JOB } })
    const held = new pg.Client({ connectionString: process.env.DIRECT_URL || process.env.DATABASE_URL })
    await held.connect()
    await held.query('SELECT pg_advisory_lock($1)', [LESSON_COVERS_LOCK_KEY])
    try {
      expect(await runLessonCoversBackfillOnce({ run: vi.fn() })).toBe('lock-held')
    } finally {
      await held.query('SELECT pg_advisory_unlock($1)', [LESSON_COVERS_LOCK_KEY])
      await held.end()
    }
  })
})

describe('runBackfill', () => {
  let w: ContentWorld
  let s: EnrolledProgram
  beforeEach(async () => {
    w = await createContentWorld()
    s = await seedEnrolledProgram(w, { lessons: 1, text: 'The grace of God' })
  })
  afterEach(async () => {
    await prisma.lessonCoverBackfillChange.deleteMany({ where: { lessonVersionId: { in: s.versionIds } } })
    await destroyContentWorld(w)
  })

  it('dry run writes nothing; apply writes covers', async () => {
    const send = vi.fn().mockResolvedValue('not json') // degraded: middle covers, no titles
    const dry = await runBackfill({ mode: 'dry-run', programIds: [s.programId], send })
    expect(dry.programs[0].degraded).toBe(true)
    expect(await prisma.contentActivity.count({ where: { kind: 'cover', lessonVersion: { lesson: { programId: s.programId } } } })).toBe(0)
    const applied = await runBackfill({ mode: 'apply', programIds: [s.programId], send })
    expect(applied.programs[0].covers).toBeGreaterThan(0)
  })

  it('a program whose apply throws is marked failed, the run continues, and the lines say so', async () => {
    const w2 = await createContentWorld()
    const s2 = await seedEnrolledProgram(w2, { lessons: 1, text: 'Grace again' })
    const lines: string[] = []
    const send = vi.fn().mockResolvedValue('not json')
    // A bare spy on the client's `$transaction` returns undefined and never runs the callback, so it calls through.
    const realTransaction = prisma.$transaction.bind(prisma) as never
    const spy = vi.spyOn(prisma, '$transaction').mockImplementation(realTransaction).mockRejectedValueOnce(new Error('boom') as never)
    try {
      const run = await runBackfill({ mode: 'apply', programIds: [s.programId, s2.programId], send, log: (l) => lines.push(l) })
      expect(run.programs.map((p) => [p.programId, p.failed])).toEqual([[s.programId, true], [s2.programId, false]])
      expect(run.programs[1].covers).toBeGreaterThan(0)
      const covers2 = run.programs[1].covers
      expect(lines.find((l) => l.startsWith(`[lesson-covers] ${s.programId} covers`))).toMatch(/covers 0 titles 0 \d+ms degraded failed$/)
      expect(lines.find((l) => l.startsWith(`[lesson-covers] ${s2.programId} covers`))).toMatch(new RegExp(`covers ${covers2} titles 0 \\d+ms degraded$`))
      expect(lines[lines.length - 1]).toMatch(
        new RegExp(`^\\[lesson-covers\\] done: programs 2, covers ${covers2}, titles 0, degraded ${[s.programId, s2.programId].join(',')}, failed ${s.programId}, \\d+ms$`)
      )
    } finally {
      // mockRestore would remove the client's `$transaction` for good (it is not an own property), so keep delegating.
      spy.mockImplementation(realTransaction)
      await prisma.lessonCoverBackfillChange.deleteMany({ where: { lessonVersionId: { in: s2.versionIds } } })
      await destroyContentWorld(w2)
    }
  })
})

describe('parseBackfillArgs', () => {
  it('parseBackfillArgs reads the modes and refuses bad combinations', () => {
    expect(parseBackfillArgs([])).toEqual({ mode: 'dry-run' })
    expect(parseBackfillArgs(['--apply', '--program', 'p1'])).toEqual({ mode: 'apply', programId: 'p1' })
    expect(parseBackfillArgs(['--restore', '--lesson', 'l1'])).toEqual({ mode: 'restore', lessonId: 'l1' })
    expect(() => parseBackfillArgs(['--apply', '--restore'])).toThrow('Pass --apply or --restore, not both')
    expect(() => parseBackfillArgs(['--apply', '--lesson', 'l1'])).toThrow('--lesson works with --restore only')
  })
})
