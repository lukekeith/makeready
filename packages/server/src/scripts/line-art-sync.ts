/**
 * Makes the line_art table match server/data/line-art.json by key (line-art-editing D16).
 *
 * Local:        npm run data:line-art
 * Staging/prod: node dist/scripts/line-art-sync.js
 */

import { prisma } from '../lib/prisma.js'
import { syncLineArt } from '../services/line-art.js'

async function main(): Promise<void> {
  const result = await syncLineArt({ prisma })
  console.log(
    result
      ? `line-art: +${result.added} added, ~${result.updated} updated, -${result.removed} removed`
      : 'line-art: skipped — another sync holds the lock'
  )
}

main()
  .then(() => prisma.$disconnect())
  .then(() => process.exit(0))
  .catch(async (err) => {
    console.error(`line-art: ${(err as Error).message}`)
    await prisma.$disconnect().catch(() => undefined)
    process.exit(1)
  })
