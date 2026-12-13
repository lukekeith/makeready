/**
 * `npm run media:stock:import` (cover-designs D11) — puts the five starter photos into MakeReady's
 * media library. Idempotent. Staging/production: `node dist/scripts/media-stock-import.js`.
 */
import { importStockPhotos } from '../services/stock-photos.js'
import { prisma } from '../lib/prisma.js'

importStockPhotos()
  .then((out) => console.log(`stock photos: ${out.created} created, ${out.repaired} repaired, ${out.replaced} replaced, ${out.skipped} already there`))
  .catch((err) => {
    console.error(err)
    process.exitCode = 1
  })
  .finally(() => prisma.$disconnect())
