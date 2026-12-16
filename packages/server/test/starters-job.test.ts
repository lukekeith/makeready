/**
 * starters-from-backgrounds Task 5 (D6, D7, D11): the run-once boot job and its order ahead of the covers job.
 */
import pg from 'pg'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { prisma } from '../src/lib/prisma.js'
import { STARTERS_JOB, STARTERS_LOCK_KEY, runBootDataJobs, runStartersFromBackgroundsOnce } from '../src/jobs/starters-from-backgrounds.js'

vi.setConfig({ testTimeout: 30_000, hookTimeout: 30_000 })

const result = {
  mode: 'apply' as const,
  documents: [{ table: 'content_activities' as const, id: 'a1', outcome: 'repointed' as const }],
  missingKeys: [] as string[],
  deleted: ['ridge'],
  kept: [] as any[],
  startersRemaining: 0,
}

const job = () => prisma.dataJob.findUniqueOrThrow({ where: { name: STARTERS_JOB } })

async function withLock<T>(fn: () => Promise<T>): Promise<T> {
  const held = new pg.Client({ connectionString: process.env.DIRECT_URL || process.env.DATABASE_URL })
  await held.connect()
  await held.query('SELECT pg_advisory_lock($1)', [STARTERS_LOCK_KEY])
  try {
    return await fn()
  } finally {
    await held.query('SELECT pg_advisory_unlock($1)', [STARTERS_LOCK_KEY])
    await held.end()
  }
}

describe('starters-from-backgrounds boot job', () => {
  afterEach(async () => {
    await prisma.dataJob.deleteMany({ where: { name: STARTERS_JOB } })
  })

  it('a clean run is finished and never repeats', async () => {
    const run = vi.fn().mockResolvedValue(result)
    expect(await runStartersFromBackgroundsOnce({ run })).toBe('done')
    expect(run).toHaveBeenCalledWith({ mode: 'apply' })
    expect((await job()).finishedAt).not.toBeNull()
    expect((await job()).summary).toEqual({ documents: result.documents, missingKeys: [], deleted: ['ridge'], kept: [], startersRemaining: 0 })
    expect(await runStartersFromBackgroundsOnce({ run })).toBe('already-done')
  })

  it('a leftover starter keeps the job unfinished until a later boot', async () => {
    const kept = [{ stockId: 'lake', mediaId: 'm1', documents: [{ table: 'content_activities', id: 'a2' }] }]
    const run = vi.fn().mockResolvedValueOnce({ ...result, deleted: [], missingKeys: ['11-moonwater'], kept, startersRemaining: 1 }).mockResolvedValueOnce(result)
    expect(await runStartersFromBackgroundsOnce({ run })).toBe('unfinished')
    expect((await job()).finishedAt).toBeNull()
    expect((await job()).summary).toMatchObject({ missingKeys: ['11-moonwater'], kept, startersRemaining: 1 })
    expect(await runStartersFromBackgroundsOnce({ run })).toBe('done')
  })

  it('an error or a held lock never throws', async () => {
    expect(await withLock(() => runStartersFromBackgroundsOnce({ run: vi.fn() }))).toBe('lock-held')
    const spy = vi.spyOn(console, 'error').mockImplementation(() => {})
    expect(await runStartersFromBackgroundsOnce({ run: vi.fn().mockRejectedValue(new Error('boom')) })).toBe('unfinished')
    expect(spy).toHaveBeenCalledWith('[starters] error: boom')
    spy.mockRestore()
    expect((await job()).finishedAt).toBeNull()
  })

  it('the covers job waits for the starters job', async () => {
    let release!: () => void
    const starters = vi.fn(() => new Promise<'done'>((resolve) => { release = () => resolve('done') }))
    const covers = vi.fn()
    const boot = runBootDataJobs({ starters, covers })
    await new Promise((r) => setTimeout(r, 20))
    expect(covers).not.toHaveBeenCalled()
    release()
    await boot
    expect(covers).toHaveBeenCalledTimes(1)
    const covers2 = vi.fn()
    await runBootDataJobs({ starters: vi.fn().mockRejectedValue(new Error('x')), covers: covers2 })
    expect(covers2).toHaveBeenCalledTimes(1)
  })
})
