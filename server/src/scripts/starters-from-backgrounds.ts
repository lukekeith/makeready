/**
 * Starters → Backgrounds by hand (starters-from-backgrounds D3, D4, D6, D10): repoints every document that names a
 * starter photo at the Background it maps to, then deletes the starters nothing names any more.
 *
 * DRY RUN BY DEFAULT — nothing is written unless you pass a flag:
 *   (no flag)                  list each document that would be repointed
 *   --apply                    repoint, then delete the unreferenced starters and their stored files
 *   --apply --keep-starters    repoint only; the starters stay, so --restore still works
 *   --restore                  put back each document still as the repoint wrote it (starter must still exist)
 *
 * Local:        npm run data:starters [-- --apply [--keep-starters] | --restore]
 * Staging/prod: node dist/scripts/starters-from-backgrounds.js [--apply [--keep-starters] | --restore]
 *
 * It never touches the `data_jobs` marker the boot run uses.
 */

import { fileURLToPath } from 'node:url'
import { prisma } from '../lib/prisma.js'
import { runStartersFromBackgrounds, type StartersMode } from '../services/starters-from-backgrounds.js'

export interface StartersArgs {
  mode: StartersMode
  keepStarters: boolean
}

export function parseStartersArgs(args: string[]): StartersArgs {
  const apply = args.includes('--apply')
  const restore = args.includes('--restore')
  const keepStarters = args.includes('--keep-starters')
  if (apply && restore) throw new Error('Pass --apply or --restore, not both')
  if (keepStarters && !apply) throw new Error('--keep-starters goes with --apply')
  return { mode: apply ? 'apply' : restore ? 'restore' : 'dry-run', keepStarters }
}

async function main() {
  const args = parseStartersArgs(process.argv.slice(2))
  const result = await runStartersFromBackgrounds(args)
  for (const doc of result.documents) console.log(`  ${doc.table} ${doc.id}: ${doc.outcome}`)
  if (result.missingKeys.length) console.log(`[starters] Backgrounds missing: ${result.missingKeys.join(', ')}`)
  for (const kept of result.kept) console.log(`[starters] kept ${kept.stockId}, still named by ${kept.documents.length} document(s)`)
  console.log(`[starters] ${result.mode}: ${result.documents.length} document(s), deleted ${result.deleted.length}, starters remaining ${result.startersRemaining}`)
  await prisma.$disconnect()
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  main().catch(async (error) => {
    console.error(error)
    await prisma.$disconnect()
    process.exit(1)
  })
}
