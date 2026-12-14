/**
 * Lesson covers backfill, once on boot (lesson-covers-everywhere D7).
 *
 * Started from `index.ts`'s `listen` callback in production (staging's image included). Skips when `data_jobs` holds a
 * finished `lesson-covers-backfill` row; otherwise one instance takes an advisory lock, applies the backfill program by
 * program and writes the finished row with its summary. An unexpected error leaves the row unfinished so the next boot
 * retries. Never throws, never blocks boot.
 */

import pg from 'pg'
import { prisma } from '../lib/prisma.js'
import { runBackfill } from '../services/lesson-covers-backfill.js'

export const LESSON_COVERS_JOB = 'lesson-covers-backfill'
export const LESSON_COVERS_LOCK_KEY = 1281574466

export interface LessonCoversJobDeps {
  run?: typeof runBackfill
}

const isFinished = async () => !!(await prisma.dataJob.findUnique({ where: { name: LESSON_COVERS_JOB } }))?.finishedAt

/** One pass under the advisory lock. Never throws. */
export async function runLessonCoversBackfillOnce(deps: LessonCoversJobDeps = {}): Promise<'done' | 'already-done' | 'lock-held'> {
  const run = deps.run ?? runBackfill
  let pool: pg.Pool | null = null
  let client: pg.PoolClient | null = null
  let locked = false
  try {
    if (await isFinished()) return 'already-done'
    pool = new pg.Pool({ connectionString: process.env.DIRECT_URL || process.env.DATABASE_URL, max: 1 })
    pool.on('error', (err) => console.error('[lesson-covers] pool error:', err.message))
    client = await pool.connect()
    const lock = await client.query<{ locked: boolean }>('SELECT pg_try_advisory_lock($1) AS locked', [LESSON_COVERS_LOCK_KEY])
    locked = !!lock.rows[0]?.locked
    if (!locked) return 'lock-held'
    // Another instance may have finished between the first read and the lock.
    if (await isFinished()) return 'already-done'

    await prisma.dataJob.upsert({
      where: { name: LESSON_COVERS_JOB },
      create: { name: LESSON_COVERS_JOB },
      update: { startedAt: new Date() },
    })
    const result = await run({ mode: 'apply' })
    const summary = {
      programs: result.programs.length,
      covers: result.programs.reduce((n, p) => n + p.covers, 0),
      titles: result.programs.reduce((n, p) => n + p.titles, 0),
      degraded: result.programs.filter((p) => p.degraded).map((p) => p.programId),
      failed: result.programs.filter((p) => p.failed).map((p) => p.programId),
      durationMs: result.durationMs,
    }
    await prisma.dataJob.update({ where: { name: LESSON_COVERS_JOB }, data: { finishedAt: new Date(), summary } })
    return 'done'
  } catch (error) {
    console.error(`[lesson-covers] error: ${error instanceof Error ? error.message : String(error)}`)
    // The row stays unfinished, so the next boot retries; the contract has no fourth result, so this reads as skipped.
    return 'lock-held'
  } finally {
    if (client) {
      if (locked) {
        await client.query('SELECT pg_advisory_unlock($1)', [LESSON_COVERS_LOCK_KEY]).catch((err) =>
          console.error('[lesson-covers] unlock failed:', err.message)
        )
      }
      client.release()
    }
    if (pool) await pool.end().catch(() => {})
  }
}

/** Start the one-time run in the background; not awaited. */
export function startLessonCoversBackfillJob(): void {
  console.log('[lesson-covers] Checking whether the backfill has run')
  void runLessonCoversBackfillOnce()
}
