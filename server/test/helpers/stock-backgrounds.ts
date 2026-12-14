/**
 * starters-from-backgrounds: test seeds. The five mapped keys (`10-blue-ridge` …) exist only in production
 * and on a synced Local, so a test creates them itself — by upsert on `collectionKey`, which is unique
 * across all media on the shared test database. No fixture row is added for them.
 */
import { prisma } from '../../src/lib/prisma.js'
import { ensureMakeReadyOrg, MAKEREADY_ORG_ID, MAKEREADY_SYSTEM_USER_ID } from '../../src/services/makeready-library.js'
import { findStarterRows, STOCK_BACKGROUND_KEYS, STOCK_IDS } from '../../src/services/stock-photos.js'

type StockId = keyof typeof STOCK_BACKGROUND_KEYS

/** An active MakeReady-org Backgrounds row per id (default all five); an update resets isActive and collection. */
export async function seedMappedBackgrounds(ids: readonly StockId[] = STOCK_IDS) {
  await ensureMakeReadyOrg()
  const out = {} as Record<StockId, Awaited<ReturnType<typeof prisma.media.upsert>>>
  for (const id of ids) {
    const key = STOCK_BACKGROUND_KEYS[id]
    const url = `https://images.test/makeready/${key}.jpeg`
    out[id] = await prisma.media.upsert({
      where: { collectionKey: key },
      create: {
        title: key, url, thumbnailUrl: url.replace('.jpeg', '-thumb.jpeg'), type: 'photo', mimeType: 'image/jpeg',
        organizationId: MAKEREADY_ORG_ID, uploadedBy: MAKEREADY_SYSTEM_USER_ID, source: 'import', uploadStatus: 'ready',
        width: 1320, height: 2868, collection: 'BACKGROUNDS', collectionKey: key, isActive: true,
      },
      update: { isActive: true, collection: 'BACKGROUNDS' },
    })
  }
  return out
}

/** Deactivates the Background mapped to `id`, if there is one. */
export async function hideBackground(id: StockId) {
  await prisma.media.updateMany({ where: { collectionKey: STOCK_BACKGROUND_KEYS[id] }, data: { isActive: false } })
}

/** A MakeReady-org photo row carrying `exifData.stockId` — what the old import used to create. */
export async function seedStarter(id: StockId) {
  await ensureMakeReadyOrg()
  return prisma.media.create({
    data: {
      title: `${id} starter`, url: `${process.env.R2_PUBLIC_URL ?? 'https://images.test'}/makeready/${id}-starter.jpeg`,
      type: 'photo', mimeType: 'image/jpeg', organizationId: MAKEREADY_ORG_ID, uploadedBy: MAKEREADY_SYSTEM_USER_ID,
      source: 'import', uploadStatus: 'ready', exifData: { stockId: id },
    },
  })
}

/** Deletes the rows `findStarterRows` returns. */
export async function removeStarters() {
  const rows = await findStarterRows()
  if (rows.length) await prisma.media.deleteMany({ where: { id: { in: rows.map((r) => r.id) } } })
}
