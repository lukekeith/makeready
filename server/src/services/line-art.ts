import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { z } from 'zod'
import { stableStringify } from './activity-document.js'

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
