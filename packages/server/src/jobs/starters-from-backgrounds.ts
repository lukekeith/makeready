/**
 * Starters-from-Backgrounds, once on production boot (starters-from-backgrounds D6, D7, D11).
 *
 * Skips when `data_jobs` holds a finished `starters-from-backgrounds` row; otherwise one instance takes an advisory
 * lock and runs the repoint + delete. The row is finished only when no starter row remains; a leftover starter or an
 * error leaves it unfinished so the next boot runs again. Never throws. It runs before the covers job so no new cover
 * is built on a starter.
 */

import pg from 'pg'
import { prisma } from '../lib/prisma.js'
import { runStartersFromBackgrounds } from '../services/starters-from-backgrounds.js'
import { startLessonCoversBackfillJob } from './lesson-covers-backfill.js'

export const STARTERS_JOB = 'starters-from-backgrounds'
export const STARTERS_LOCK_KEY = 1281574467

export interface StartersJobDeps {
  run?: typeof runStartersFromBackgrounds
}

export type StartersJobResult = 'done' | 'unfinished' | 'already-done' | 'lock-held'

const isFinished = async () => !!(await prisma.dataJob.findUnique({ where: { name: STARTERS_JOB } }))?.finishedAt

/** One pass under the advisory lock. Never throws. */
export async function runStartersFromBackgroundsOnce(deps: StartersJobDeps = {}): Promise<StartersJobResult> {
  const run = deps.run ?? runStartersFromBackgrounds
  let pool: pg.Pool | null = null
  let client: pg.PoolClient | null = null
  let locked = false
  try {
    if (await isFinished()) return 'already-done'
    pool = new pg.Pool({ connectionString: process.env.DIRECT_URL || process.env.DATABASE_URL, max: 1 })
    pool.on('error', (err) => console.error('[starters] pool error:', err.message))
    client = await pool.connect()
    const lock = await client.query<{ locked: boolean }>('SELECT pg_try_advisory_lock($1) AS locked', [STARTERS_LOCK_KEY])
    locked = !!lock.rows[0]?.locked
    if (!locked) return 'lock-held'
    // Another instance may have finished between the first read and the lock.
    if (await isFinished()) return 'already-done'

    await prisma.dataJob.upsert({
      where: { name: STARTERS_JOB },
      create: { name: STARTERS_JOB },
      update: { startedAt: new Date() },
    })
    const result = await run({ mode: 'apply' })
    const summary = {
      documents: result.documents,
      missingKeys: result.missingKeys,
      deleted: result.deleted,
      kept: result.kept,
      startersRemaining: result.startersRemaining,
    }
    const finished = result.startersRemaining === 0
    await prisma.dataJob.update({
      where: { name: STARTERS_JOB },
      data: { summary: summary as any, ...(finished ? { finishedAt: new Date() } : {}) },
    })
    return finished ? 'done' : 'unfinished'
  } catch (error) {
    console.error(`[starters] error: ${error instanceof Error ? error.message : String(error)}`)
    return 'unfinished'
  } finally {
    if (client) {
      if (locked) {
        await client.query('SELECT pg_advisory_unlock($1)', [STARTERS_LOCK_KEY]).catch((err) =>
          console.error('[starters] unlock failed:', err.message)
        )
      }
      client.release()
    }
    if (pool) await pool.end().catch(() => {})
  }
}

export interface BootDataJobsDeps {
  starters?: () => Promise<unknown>
  covers?: () => void
}

/** The production boot order (D7): the starters job first, then the covers job — also when the starters job rejects. */
export async function runBootDataJobs(deps: BootDataJobsDeps = {}): Promise<void> {
  const starters = deps.starters ?? runStartersFromBackgroundsOnce
  const covers = deps.covers ?? startLessonCoversBackfillJob
  try {
    console.log('[starters] Checking whether the starters job has run')
    await starters()
  } catch (error) {
    console.error(`[starters] error: ${error instanceof Error ? error.message : String(error)}`)
  }
  try {
    covers()
  } catch (error) {
    console.error(`[starters] could not start the covers job: ${error instanceof Error ? error.message : String(error)}`)
  }
}
