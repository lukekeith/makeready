/**
 * starters-from-backgrounds D1/D2/D8: the nine stock ids a cover design can name are answered by MakeReady
 * Backgrounds — each id maps to a stable `collectionKey` (the same in every environment). The old starter
 * photos (media rows with `exifData.stockId`) are no longer created by any code; `findStarterRows` finds
 * the ones that remain so the repoint + delete job can remove them.
 */
import { prisma } from '../lib/prisma.js'
import { MAKEREADY_ORG_ID } from './makeready-library.js'

/** Stock id → the Background's collectionKey, in list order (D1). */
export const STOCK_BACKGROUND_KEYS = {
  ridge: '10-blue-ridge',
  river: '38-braided-river',
  lake: '11-moonwater',
  'lake-wide': '31-highland-loch',
  milkyway: '41-star-trails',
  // lesson-theme-picker D11/D35 (F4): the proof's m6-m9, each matched by its image to a Backgrounds row.
  meadow: '36-rainbow-pass', // m6: the stormy green valley with a rainbow (the proof's "mountain meadow")
  beam: '17-sea-stacks', // m7: the foggy sea stack with trees at dusk (night coast)
  redrock: '16-canyon-light', // m8: the red slot canyon
  falls: '03-fern-falls', // m9: the waterfall into a green pool, ferns in front
} as const

export type StockId = keyof typeof STOCK_BACKGROUND_KEYS

export const STOCK_IDS = Object.keys(STOCK_BACKGROUND_KEYS) as StockId[]

/** The active Backgrounds row `id` resolves to (D8 — the same filter the covers job uses), or null. */
export async function findStockBackground(id: string) {
  const collectionKey = (STOCK_BACKGROUND_KEYS as Record<string, string>)[id]
  if (!collectionKey) return null
  return prisma.media.findFirst({
    where: { organizationId: MAKEREADY_ORG_ID, collection: 'BACKGROUNDS', isActive: true, collectionKey },
  })
}

/** The MakeReady-org starter rows (exifData.stockId in STOCK_IDS), in STOCK_IDS order. */
export async function findStarterRows(): Promise<{ stockId: string; id: string; url: string }[]> {
  const rows = await prisma.media.findMany({
    where: { organizationId: MAKEREADY_ORG_ID, OR: STOCK_IDS.map((id) => ({ exifData: { path: ['stockId'], equals: id } })) },
    select: { id: true, url: true, exifData: true },
  })
  return rows
    .map((r) => ({ stockId: (r.exifData as { stockId: string }).stockId, id: r.id, url: r.url }))
    .sort((a, b) => STOCK_IDS.indexOf(a.stockId as StockId) - STOCK_IDS.indexOf(b.stockId as StockId))
}

export interface StockListItem {
  id: string
  mediaId: string
  url: string
  thumbnailUrl: string | null
  width: number | null
  height: number | null
}

/** The contract's `stock` array: STOCK_IDS order, a stock id with no usable Background omitted (D2). */
export async function listStock(): Promise<StockListItem[]> {
  const rows = await Promise.all(STOCK_IDS.map((id) => findStockBackground(id)))
  const out: StockListItem[] = []
  STOCK_IDS.forEach((id, i) => {
    const row = rows[i]
    if (row) out.push({ id, mediaId: row.id, url: row.url, thumbnailUrl: row.thumbnailUrl, width: row.width, height: row.height })
  })
  return out
}
