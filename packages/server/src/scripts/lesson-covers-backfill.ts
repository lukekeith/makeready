/**
 * Lesson covers backfill by hand (lesson-covers-everywhere D7, D9): gives every lesson a cover and retitles blank or
 * "Day N" lessons, with Claude choosing the titles and designs.
 *
 * DRY RUN BY DEFAULT — nothing is written unless you pass a flag:
 *   (no flag)   print, per lesson, `position: <old title> → <new title or "(kept)">, <design> <picture key>`
 *   --apply     write covers and titles; every change is logged in lesson_cover_backfill_changes first
 *   --restore   delete each inserted cover still untouched and put back each title still as the job wrote it;
 *               prints the restored counts and every row it left
 *   --program <id>   one program (dry run, --apply or --restore)
 *   --lesson <id>    one lesson (--restore only)
 *
 * Local:        npm run data:lesson-covers [-- --apply | --restore] [--program <id>] [--lesson <id>]
 * Staging/prod: node dist/scripts/lesson-covers-backfill.js [--apply | --restore] [--program <id>] [--lesson <id>]
 *
 * It never touches the `data_jobs` marker that the boot run uses, so running it by hand neither marks the boot run
 * done nor re-arms it. `--apply --program <id>` re-runs a degraded program.
 */

import { fileURLToPath } from 'node:url'
import { prisma } from '../lib/prisma.js'
import { planProgram, restoreBackfill, runBackfill } from '../services/lesson-covers-backfill.js'

export interface BackfillArgs {
  mode: 'dry-run' | 'apply' | 'restore'
  programId?: string
  lessonId?: string
}

export function parseBackfillArgs(args: string[]): BackfillArgs {
  const apply = args.includes('--apply')
  const restore = args.includes('--restore')
  if (apply && restore) throw new Error('Pass --apply or --restore, not both')
  const valueOf = (flag: string): string | undefined => {
    const at = args.indexOf(flag)
    if (at === -1) return undefined
    const value = args[at + 1]
    if (!value || value.startsWith('--')) throw new Error(`${flag} needs an id`)
    return value
  }
  const programId = valueOf('--program')
  const lessonId = valueOf('--lesson')
  if (lessonId && !restore) throw new Error('--lesson works with --restore only')
  return { mode: apply ? 'apply' : restore ? 'restore' : 'dry-run', ...(programId ? { programId } : {}), ...(lessonId ? { lessonId } : {}) }
}

async function printDryRun(programIds: string[] | undefined) {
  const run = await runBackfill({ mode: 'dry-run', programIds })
  for (const program of run.programs) {
    const plan = await planProgram(prisma, program.programId)
    const keyOf = new Map(plan.pictures.map((p) => [p.mediaId, p.key]))
    console.log(`Program ${program.programId}${program.degraded ? ' (degraded)' : ''}`)
    for (const lesson of plan.lessons) {
      const choice = program.choices.find((c) => c.lessonId === lesson.lessonId)
      if (!choice) continue
      const picture = choice.mediaId ? (keyOf.get(choice.mediaId) ?? choice.mediaId) : 'no picture'
      console.log(`  ${lesson.position}: ${lesson.currentTitle ?? ''} → ${choice.title ?? '(kept)'}, ${choice.designId ?? 'has cover'} ${picture}`)
    }
  }
}

async function main() {
  const args = parseBackfillArgs(process.argv.slice(2))
  if (args.mode === 'restore') {
    const result = await restoreBackfill({ programId: args.programId, lessonId: args.lessonId })
    console.log(`[lesson-covers] restored covers ${result.restored.covers}, titles ${result.restored.titles}, left ${result.left.length}`)
    for (const row of result.left) console.log(`  left ${row.kind} ${row.lessonVersionId}: ${row.reason}`)
  } else if (args.mode === 'apply') {
    await runBackfill({ mode: 'apply', programIds: args.programId ? [args.programId] : undefined })
  } else {
    await printDryRun(args.programId ? [args.programId] : undefined)
  }
  await prisma.$disconnect()
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  main().catch(async (error) => {
    console.error(error)
    await prisma.$disconnect()
    process.exit(1)
  })
}
