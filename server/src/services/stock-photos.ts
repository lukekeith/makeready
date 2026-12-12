/**
 * cover-designs D11: the five starter photos a cover design can name. They are ordinary rows in the
 * MakeReady media library (tag `stock`, exifData.stockId), so any leader may place them
 * (assertDocumentMediaAllowed always allows the MakeReady org) and no schema changes.
 * The originals and their source/licence manifest live in server/fixtures/images/stock/.
 */
import { readFile as fsReadFile } from 'node:fs/promises'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { prisma } from '../lib/prisma.js'
import { ensureMakeReadyOrg, MAKEREADY_ORG_ID } from './makeready-library.js'
import { createMakeReadyMedia, writeVariants } from './makeready-media.js'
import { extractKeyFromUrl, objectExists } from './storage.js'

export interface StockPhoto {
  id: string
  title: string
  file: string
  width: number
  height: number
}

/** Proof slots m1–m5, in this order. width/height are the committed original's pixels. */
export const STOCK_PHOTOS: readonly StockPhoto[] = [
  { id: 'ridge', title: 'Mountain ridge', file: 'ridge.jpg', width: 2400, height: 1600 },
  { id: 'river', title: 'Alpine river', file: 'river.jpg', width: 2400, height: 1600 },
  { id: 'lake', title: 'Night lake', file: 'lake.jpg', width: 2400, height: 1600 },
  { id: 'lake-wide', title: 'Night lake, wide', file: 'lake-wide.jpg', width: 2400, height: 1600 },
  { id: 'milkyway', title: 'Milky Way', file: 'milkyway.jpg', width: 2400, height: 1600 },
]

const STOCK_DIR = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../fixtures/images/stock')
const defaultReadFile = (file: string) => fsReadFile(path.join(STOCK_DIR, file))

/** The MakeReady-library row whose exifData.stockId is `id`, or null. */
export async function findByStockId(id: string) {
  return prisma.media.findFirst({
    where: { organizationId: MAKEREADY_ORG_ID, exifData: { path: ['stockId'], equals: id } },
  })
}

/**
 * Idempotent: a stock id with a row is skipped — unless its R2 object is gone (a walk reset empties the
 * bucket while rows survive), when its variants are re-written under the same key.
 */
export async function importStockPhotos(
  readFile: (file: string) => Promise<Buffer> = defaultReadFile,
): Promise<{ created: number; skipped: number; repaired: number }> {
  await ensureMakeReadyOrg()
  const out = { created: 0, skipped: 0, repaired: 0 }
  for (const photo of STOCK_PHOTOS) {
    const existing = await findByStockId(photo.id)
    const image = existing && (await objectExists(extractKeyFromUrl(existing.url) ?? '')) ? null : await readFile(photo.file)
    if (!existing) {
      await createMakeReadyMedia({ image: image!, title: photo.title, altText: photo.title, tags: ['stock'], stockId: photo.id })
      out.created++
    } else if (image) {
      const key = extractKeyFromUrl(existing.url)
      if (key) {
        await writeVariants(key.replace(/^makeready\//, '').replace(/\.jpeg$/, ''), image)
        out.repaired++
      } else out.skipped++
    } else {
      out.skipped++
    }
  }
  return out
}

export interface StockListItem {
  id: string
  mediaId: string
  url: string
  thumbnailUrl: string | null
  width: number
  height: number
}

/** The contract's `stock` array: STOCK_PHOTOS order, a stock id with no (active) row omitted. */
export async function listStock(): Promise<StockListItem[]> {
  const rows = await Promise.all(STOCK_PHOTOS.map((p) => findByStockId(p.id)))
  const out: StockListItem[] = []
  STOCK_PHOTOS.forEach((p, i) => {
    const row = rows[i]
    if (!row || !row.isActive) return
    out.push({ id: p.id, mediaId: row.id, url: row.url, thumbnailUrl: row.thumbnailUrl, width: row.width ?? p.width, height: row.height ?? p.height })
  })
  return out
}
