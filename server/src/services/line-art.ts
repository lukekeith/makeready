import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { z } from 'zod'
import { stableStringify } from './activity-document.js'
import type { Prisma, PrismaClient } from '../generated/prisma/index.js'

// The shared client is imported on demand: the fixtures runner imports this module before its guard has set the
// database URL, and lib/prisma.js reads that URL when it loads.
const sharedPrisma = async () => (await import('../lib/prisma.js')).prisma

/** The library file, resolved from this module's location (src/services and dist/services alike). */
export const LIBRARY_FILE = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../data/line-art.json')

/** D19: a stroke outside these limits is refused. */
export const lineArtStrokeSchema = z
  .object({
    d: z.string().min(1).max(8000),
    tone: z.union([z.literal(1), z.literal(2), z.literal(3)]).optional(),
    opacity: z.number().min(0).max(1).optional(),
    dash: z.array(z.number().positive()).max(8).optional(),
    fill: z.literal(true).optional(),
  })
  .passthrough()

const drawingSchema = z.object({
  id: z.string().min(1),
  name: z.string().min(1),
  kind: z.enum(['object', 'edge']),
  w: z.number().positive(),
  h: z.number().positive(),
  tags: z.array(z.string()),
  strokes: z.array(lineArtStrokeSchema).min(1).max(64),
})

const fileSchema = z.object({
  version: z.literal(1),
  art: z.array(drawingSchema).min(1),
})

export type LibraryDrawing = {
  key: string
  name: string
  kind: 'object' | 'edge'
  w: number
  h: number
  tags: string[]
  strokes: z.infer<typeof lineArtStrokeSchema>[]
}

export class LineArtFileError extends Error {
  constructor(message: string) {
    super(message)
    this.name = 'LineArtFileError'
  }
}

/** Reads and validates the whole library file at call time; a bad file throws and yields nothing. */
export function readLibraryFile(file: string = LIBRARY_FILE): LibraryDrawing[] {
  let raw: unknown
  try {
    raw = JSON.parse(readFileSync(file, 'utf8'))
  } catch (err) {
    throw new LineArtFileError(`line art file unreadable: ${(err as Error).message}`)
  }
  const parsed = fileSchema.safeParse(raw)
  if (!parsed.success) {
    const issue = parsed.error.issues[0]
    throw new LineArtFileError(`line art file invalid at ${issue.path.join('.') || '(root)'}: ${issue.message}`)
  }
  const seen = new Set<string>()
  return parsed.data.art.map(({ id, ...rest }) => {
    if (seen.has(id)) throw new LineArtFileError(`line art file repeats the id "${id}"`)
    seen.add(id)
    return { key: id, ...rest }
  })
}

/** sha256 of the drawing's content — the key and the file position are not part of it. */
export function hashDrawing(drawing: LibraryDrawing): string {
  const { name, kind, w, h, tags, strokes } = drawing
  return createHash('sha256').update(stableStringify({ name, kind, w, h, tags, strokes })).digest('hex')
}

/** The sync's own advisory lock key; an instance that cannot take it skips. */
export const LINE_ART_LOCK_KEY = 1279873876

export type LineArtSyncResult = { added: number; updated: number; removed: number }

const writable = (drawing: LibraryDrawing, position: number, contentHash: string) => ({
  name: drawing.name,
  kind: drawing.kind,
  w: drawing.w,
  h: drawing.h,
  tags: drawing.tags,
  strokes: drawing.strokes as Prisma.InputJsonValue,
  position,
  contentHash,
})

/**
 * Makes `line_art` match the library file by key (D16). The file is read and validated before any write; the
 * writes run in one transaction under an advisory lock. Returns null when another instance holds the lock.
 * Only `line_art` is touched (D17).
 */
export async function syncLineArt({ prisma, file }: { prisma: PrismaClient; file?: string }): Promise<LineArtSyncResult | null> {
  const drawings = readLibraryFile(file)
  return prisma.$transaction(async (tx) => {
    const [{ locked }] = await tx.$queryRaw<{ locked: boolean }[]>`SELECT pg_try_advisory_xact_lock(${LINE_ART_LOCK_KEY}) AS locked`
    if (!locked) return null
    const rows = new Map((await tx.lineArt.findMany()).map((r) => [r.key, r]))
    let added = 0
    let updated = 0
    let removed = 0
    for (const [position, drawing] of drawings.entries()) {
      const contentHash = hashDrawing(drawing)
      const row = rows.get(drawing.key)
      if (!row) {
        await tx.lineArt.create({ data: { key: drawing.key, ...writable(drawing, position, contentHash) } })
        added++
      } else if (row.contentHash !== contentHash) {
        await tx.lineArt.update({ where: { key: drawing.key }, data: writable(drawing, position, contentHash) })
        updated++
      } else if (row.position !== position) {
        await tx.lineArt.update({ where: { key: drawing.key }, data: { position } })
      }
    }
    const keep = new Set(drawings.map((x) => x.key))
    const gone = [...rows.keys()].filter((key) => !keep.has(key))
    if (gone.length) {
      await tx.lineArt.deleteMany({ where: { key: { in: gone } } })
      removed = gone.length
    }
    return { added, updated, removed }
  })
}

export type LineArtListing = {
  art: Pick<LibraryDrawing, 'key' | 'name' | 'kind' | 'w' | 'h' | 'tags' | 'strokes'>[]
  etag: string
}

/** Every drawing in file order with the contract's seven fields, and an ETag over each row's key and content hash. */
export async function listLineArt(): Promise<LineArtListing> {
  const rows = await (await sharedPrisma()).lineArt.findMany({ orderBy: { position: 'asc' } })
  const etag = '"' + createHash('sha256').update(rows.map((r) => `${r.key}:${r.contentHash}`).join('\n')).digest('hex') + '"'
  return {
    art: rows.map((r) => ({
      key: r.key,
      name: r.name,
      kind: r.kind as 'object' | 'edge',
      w: r.w,
      h: r.h,
      tags: r.tags,
      strokes: r.strokes as LibraryDrawing['strokes'],
    })),
    etag,
  }
}

/** The boot-time sync (D16): logs the outcome and always resolves, so a bad file never stops the boot. */
export async function runLineArtSyncOnBoot(): Promise<void> {
  try {
    const result = await syncLineArt({ prisma: await sharedPrisma() })
    if (result) console.log(`[line-art] synced: +${result.added} ~${result.updated} -${result.removed}`)
    else console.log('[line-art] sync skipped — another instance holds the lock')
  } catch (err) {
    console.error(`[line-art] sync failed: ${(err as Error).message}`)
  }
}
