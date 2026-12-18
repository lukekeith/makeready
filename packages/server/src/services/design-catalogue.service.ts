/**
 * The design catalogue (C5, member-preview D10, D19): every text theme, Bible theme and cover design the renderers
 * need, one committed file, `data/design-catalogue.json`, ported from the Swift catalogues. Read lazily on first use,
 * validated, cached with its etag (the sha256 of the file's bytes). A file that fails validation answers 503 and never
 * stops the API: nothing reads it at boot.
 */
import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { z } from 'zod'
import { lineArtStrokeSchema } from './activity-document.js'
import { ContentError } from './content-errors.js'

/** The catalogue file, resolved from this module's location (src/services and dist/services alike). */
export const CATALOGUE_FILE = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../data/design-catalogue.json')

const hex = z.string().regex(/^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$/)
const triple = <T extends z.ZodTypeAny>(item: T) => z.tuple([item, item, item])
const alignment = z.enum(['center', 'left'])

/** A theme's or design's default drawing, embedded in full; x and y are the box centre (D19). */
const drawingSchema = z.object({
  artKey: z.string().min(1),
  kind: z.enum(['object', 'edge']),
  w: z.number().positive(),
  h: z.number().positive(),
  strokes: z.array(lineArtStrokeSchema).min(1).max(64),
  color: hex,
  tones: z.array(hex).max(2),
  x: z.number(),
  y: z.number(),
  width: z.number().positive(),
  rotation: z.number(),
})

/** One decoration the renderer draws in code; `panel` and `split` carry their parameters. */
const decorationSchema = z.object({
  kind: z.enum(['rule', 'side', 'frame', 'quote', 'ring', 'dots', 'ruled', 'corners', 'cross', 'tab', 'arch', 'panel', 'split']),
  color: hex.optional(),
  opacity: z.number().min(0).max(1).optional(),
  topBorder: z.boolean().optional(),
})

const textBackgroundSchema = z.discriminatedUnion('kind', [
  z.object({ kind: z.literal('solid'), color: hex }),
  z.object({ kind: z.literal('photo'), stockId: z.string().min(1), wash: z.number().min(0).max(1).nullable() }),
  z.object({ kind: z.literal('tint'), stockId: z.string().min(1), wash: hex }),
  z.object({
    kind: z.literal('gradient'),
    base: hex,
    blobs: z.array(z.object({ x: z.number(), y: z.number(), r: z.number(), color: hex })).min(1),
  }),
  z.object({ kind: z.literal('window'), stockId: z.string().min(1), color: hex }),
])

const textThemeSchema = z.object({
  id: z.string().min(1),
  name: z.string().min(1),
  font: z.string().min(1),
  weight: z.union([z.literal(400), z.literal(500), z.literal(700)]),
  italic: z.boolean(),
  ink: hex,
  accent: hex,
  /** Size at short, medium, long, in 440-wide units. */
  sizes: triple(z.number().positive()),
  alignments: triple(alignment),
  /** The layout zone, 440 × 956 units. */
  zone: z.object({ x: z.number(), y: z.number(), width: z.number(), height: z.number() }),
  panelInset: z.number().min(0),
  background: textBackgroundSchema,
  decorations: z.array(decorationSchema),
  /** Per tier (short, medium, long); formerly keyed on the theme id in Swift. */
  textCase: triple(z.enum(['none', 'upper', 'lower'])),
  lineHeight: triple(z.number().positive()),
  needsPhoto: z.boolean(),
  lineArt: drawingSchema.nullable(),
})

const bibleBackgroundSchema = z.discriminatedUnion('kind', [
  z.object({ kind: z.literal('solid'), color: hex }),
  z.object({ kind: z.literal('photo'), stockId: z.string().min(1), wash: z.number().min(0).max(1) }),
  z.object({ kind: z.literal('tint'), stockId: z.string().min(1), rgb: z.string().regex(/^\d{1,3},\d{1,3},\d{1,3}$/) }),
  z.object({ kind: z.literal('gradient'), css: z.string().min(1) }),
])

const bibleThemeSchema = z.object({
  id: z.string().min(1),
  name: z.string().min(1),
  family: z.string().min(1),
  font: z.string().min(1),
  weight: z.union([z.literal(400), z.literal(500), z.literal(700)]),
  italic: z.boolean(),
  ink: hex,
  accent: hex,
  sizes: triple(z.number().positive()),
  alignments: triple(alignment),
  verse: z.enum(['lines', 'margin', 'superscript', 'pill', 'none', 'plain']),
  cite: z.enum(['top', 'bottom', 'badge', 'band']),
  citeFont: z.string().min(1),
  citeSmallCaps: z.boolean(),
  dropCap: z.boolean(),
  padding: z.number().min(0),
  lineHeight: z.number().positive(),
  background: bibleBackgroundSchema,
  decorations: z.array(z.string().min(1)),
  badgeInk: hex.nullable(),
  panel: hex.nullable(),
  split: hex.nullable(),
  band: hex.nullable(),
  needsPhoto: z.boolean(),
  lineArt: drawingSchema.nullable(),
})

const slotSchema = z.object({
  font: z.string().min(1),
  weight: z.union([z.literal(400), z.literal(500), z.literal(700)]),
  italic: z.boolean(),
  size: z.number().positive(),
  color: hex,
  uppercase: z.boolean(),
  anchor: z.enum(['top', 'centre', 'bottom']),
  lineHeight: z.number().positive().nullable(),
})

/** D10: a cover design carries only the parameters of one of the 24 layouts each renderer has in code. */
const coverDesignSchema = z.object({
  id: z.string().min(1),
  family: z.enum(['fullPhoto', 'photoShape', 'colourised', 'solid', 'lineArt']),
  solidColor: hex.nullable(),
  wash: z.object({ color: hex, opacity: z.number().min(0).max(1) }).nullable(),
  starterStockId: z.string().min(1).nullable(),
  baseColor: hex.nullable(),
  eyebrow: slotSchema,
  title: slotSchema,
  subtitle: slotSchema,
  lineArt: drawingSchema.nullable(),
  /**
   * Where the title block sits (D32), in the proof's cover units: the 393-wide page, as web `lineArtBlock`.
   * `top` and `right` are in those units, not the 440-wide units the text themes use.
   */
  block: z.object({ top: z.number(), align: z.enum(['left', 'center']), right: z.number().optional() }).optional(),
  /** Further drawings, drawn after `lineArt` in order (D33). */
  lineArtMore: z.array(drawingSchema).max(4).optional(),
})

const hex6 = z.string().regex(/^#[0-9A-Fa-f]{6}$/)

/** A lesson theme (D17): the one choice that sets a lesson's cover and each page kind's look. */
const lessonThemeSchema = z.object({
  id: z.string().regex(/^[a-z][a-z0-9-]{1,36}$/),
  name: z.string().min(1),
  group: z.enum(['Church year', 'Topics', 'Scripture', 'People', 'Moods & places']),
  look: z.enum(['light', 'dark', 'photo', 'bright']),
  for: z.string().min(1),
  tags: z.object({ topic: z.array(z.string()), season: z.array(z.string()), use: z.array(z.string()) }),
  palette: z.object({ base: hex6, ink: hex6, accent: hex6, font: z.enum(['display', 'sans', 'serif', 'mono', 'classic']) }),
  cover: z.object({ design: z.string().min(1), stockId: z.string().min(1).nullable(), tone: hex6.nullable() }),
  text: z.string().min(1),
  bible: z.string().min(1),
  poll: z.object({ ground: hex6 }),
  write: z.object({ ground: hex6 }),
  youtube: z.object({ ground: hex6 }),
})

const uniqueIds = (items: { id: string }[], ctx: z.RefinementCtx) => {
  const seen = new Set<string>()
  items.forEach((item, i) => {
    if (seen.has(item.id)) ctx.addIssue({ code: 'custom', path: [i, 'id'], message: 'id must be unique' })
    seen.add(item.id)
  })
}

export const designCatalogueSchema = z.object({
  version: z.literal(1),
  textThemes: z.array(textThemeSchema).min(1).superRefine(uniqueIds),
  bibleThemes: z.array(bibleThemeSchema).min(1).superRefine(uniqueIds),
  coverDesigns: z.array(coverDesignSchema).min(1).superRefine(uniqueIds),
  // Lesson-only entries (D17): own keys so released builds never list them; default [] so an older file still serves.
  lessonThemes: z.array(lessonThemeSchema).default([]).superRefine(uniqueIds),
  lessonTextThemes: z.array(textThemeSchema).default([]).superRefine(uniqueIds),
  lessonBibleThemes: z.array(bibleThemeSchema).default([]).superRefine(uniqueIds),
})

export type DesignCatalogueFile = z.infer<typeof designCatalogueSchema>
export type CatalogueTextTheme = DesignCatalogueFile['textThemes'][number]
export type CatalogueBibleTheme = DesignCatalogueFile['bibleThemes'][number]
export type CatalogueCoverDesign = DesignCatalogueFile['coverDesigns'][number]
export type CatalogueLessonTheme = DesignCatalogueFile['lessonThemes'][number]

/** C5's body: the file's content with `version` replaced by the etag's hash. */
export type DesignCatalogue = Omit<DesignCatalogueFile, 'version'> & { version: string }

export interface LoadedCatalogue {
  /** The sha256 of the file, hex; the ETag header is this in quotes. */
  etag: string
  body: DesignCatalogue
}

let cached: LoadedCatalogue | null = null
let sourceOverride: string | null = null

/** Test only: serve `source` instead of the file (null restores the file) and drop the cache. */
export function __setCatalogueSourceForTest(source: string | null): void {
  sourceOverride = source
  cached = null
}

/** Freeze in place so no consumer of the shared body can corrupt what C5 serves. */
function deepFreeze<T>(value: T): T {
  if (value && typeof value === 'object' && !Object.isFrozen(value)) {
    Object.freeze(value)
    Object.values(value).forEach(deepFreeze)
  }
  return value
}

const invalid = (why: string) => new ContentError(503, 'CATALOGUE_INVALID', `Design catalogue unavailable: ${why}`)

/** The parsed catalogue and its etag, read and validated on first call. A bad file throws a 503 `ContentError`. */
export function getDesignCatalogue(): LoadedCatalogue {
  if (cached) return cached
  let source: string
  try {
    source = sourceOverride ?? readFileSync(CATALOGUE_FILE, 'utf8')
  } catch (err) {
    throw invalid(`unreadable (${(err as Error).message})`)
  }
  let raw: unknown
  try {
    raw = JSON.parse(source)
  } catch (err) {
    throw invalid(`not JSON (${(err as Error).message})`)
  }
  const parsed = designCatalogueSchema.safeParse(raw)
  if (!parsed.success) {
    const issue = parsed.error.issues[0]
    throw invalid(`invalid at ${issue.path.join('.') || '(root)'}: ${issue.message}`)
  }
  const etag = createHash('sha256').update(source).digest('hex')
  cached = { etag, body: deepFreeze({ ...parsed.data, version: etag }) }
  return cached
}

/** The served `lessonThemes` entry for an id, or null: no id, no such theme, or an invalid catalogue. */
export function getLessonTheme(id: string | null): CatalogueLessonTheme | null {
  if (!id) return null
  try {
    return getDesignCatalogue().body.lessonThemes.find((t) => t.id === id) ?? null
  } catch {
    return null
  }
}
