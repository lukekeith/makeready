/**
 * media-library D2/D15/D18: writing MakeReady's own media. Only the super-admin API
 * (/api/makeready/media) and the import command call these; every generic write route refuses the
 * MakeReady org (routes/media.ts refuseMakeReady).
 */
import sharp from 'sharp'
import { prisma } from '../lib/prisma.js'
import { enrichMediaWithAI } from './media-library.js'
import {
  ensureMakeReadyOrg,
  fromWireCollection,
  MAKEREADY_ORG_ID,
  MAKEREADY_SYSTEM_USER_ID,
  toWireCollection,
  type WireCollection,
} from './makeready-library.js'
import { computeFileHash, extractImageMetadata } from './media-metadata.js'
import { extractKeyFromUrl, objectExists, uploadImageVariants } from './storage.js'

export class MakeReadyMediaError extends Error {
  constructor(public status: 400 | 404 | 409, message: string) {
    super(message)
  }
}

export interface MakeReadyMediaInput {
  image: Buffer
  title: string
  description?: string | null
  altText?: string | null
  tags?: string[]
  d2mSlug?: string | null
  /** cover-designs D11: marks a starter photo; stored as exifData.stockId and looked up by findByStockId. */
  stockId?: string | null
  /** sha256 of the committed stock file, stored as exifData.stockHash so a changed file is noticed on re-import. */
  stockHash?: string | null
  /** theme-backgrounds D1/D14: a Background carries both, or neither. */
  collection?: WireCollection
  collectionKey?: string
}

/** The box a stored original must fit inside (never enlarged). */
export interface SizeLimit {
  width: number
  height: number
}
/** Every MakeReady import but a Background keeps this cap. */
export const STANDARD_LIMIT: SizeLimit = { width: 1200, height: 1200 }
/** theme-backgrounds D6: a Background fills the phone screen. */
export const BACKGROUND_LIMIT: SizeLimit = { width: 1320, height: 2868 }

const normalizeTags = (tags: string[] = []) => [...new Set(tags.map((t) => t.toLowerCase().trim()).filter(Boolean))]

/** The row already imported from d2m under `slug`, if any (slug lives in exifData.d2mSlug). */
export async function findBySlug(slug: string) {
  return prisma.media.findFirst({
    where: { organizationId: MAKEREADY_ORG_ID, exifData: { path: ['d2mSlug'], equals: slug } },
  })
}

/**
 * Writes the JPEG ladder (+ WebP) under `makeready/<baseName>` and returns its public URL, plus the
 * stored original's bytes (callers measure it, D25). `limit` is the box the original fits inside.
 */
export async function writeVariants(
  baseName: string,
  image: Buffer,
  limit: SizeLimit = STANDARD_LIMIT,
): Promise<{ url: string; size: number; original: Buffer }> {
  const [original, medium, thumb] = await Promise.all([
    sharp(image).rotate().resize(limit.width, limit.height, { fit: 'inside', withoutEnlargement: true }).jpeg({ quality: 85 }).toBuffer(),
    sharp(image).rotate().resize(400, null, { withoutEnlargement: true }).jpeg({ quality: 80 }).toBuffer(),
    sharp(image).rotate().resize(150, null, { withoutEnlargement: true }).jpeg({ quality: 75 }).toBuffer(),
  ])
  const { url } = await uploadImageVariants('makeready', baseName, 'jpeg', original, medium, thumb)
  return { url, size: original.length, original }
}

export async function createMakeReadyMedia(input: MakeReadyMediaInput) {
  await ensureMakeReadyOrg()
  if (input.d2mSlug && (await findBySlug(input.d2mSlug))) {
    throw new MakeReadyMediaError(409, `d2m image ${input.d2mSlug} is already imported`)
  }
  if (input.collectionKey && (await prisma.media.findUnique({ where: { collectionKey: input.collectionKey }, select: { id: true } }))) {
    throw new MakeReadyMediaError(409, `background ${input.collectionKey} is already imported`)
  }
  const isBackground = input.collection === 'backgrounds'
  const stem = (input.collectionKey ?? input.d2mSlug ?? input.stockId ?? 'upload').replace(/[^a-z0-9-]/gi, '-').toLowerCase()
  const baseName = `${stem}-${Date.now()}`
  const { url, size, original } = await writeVariants(baseName, input.image, isBackground ? BACKGROUND_LIMIT : STANDARD_LIMIT)
  const meta = await extractImageMetadata(original)
  const media = await prisma.media.create({
    data: {
      title: input.title,
      description: input.description ?? undefined,
      altText: input.altText ?? undefined,
      url,
      thumbnailUrl: url.replace('.jpeg', '-thumb.jpeg'),
      type: 'photo',
      mimeType: 'image/jpeg',
      fileSize: size,
      organizationId: MAKEREADY_ORG_ID,
      uploadedBy: MAKEREADY_SYSTEM_USER_ID,
      source: 'import',
      uploadStatus: 'ready',
      visibility: 'members',
      width: meta.width,
      height: meta.height,
      aspectRatio: meta.aspectRatio,
      dominantColor: meta.dominantColor,
      fileHash: computeFileHash(input.image),
      collection: fromWireCollection(input.collection),
      collectionKey: input.collectionKey ?? undefined,
      exifData: input.d2mSlug ? { d2mSlug: input.d2mSlug } : input.stockId ? { stockId: input.stockId, ...(input.stockHash ? { stockHash: input.stockHash } : {}) } : undefined,
    },
  })
  const tags = normalizeTags(input.tags)
  if (tags.length) await prisma.mediaTag.createMany({ data: tags.map((tag) => ({ mediaId: media.id, tag })), skipDuplicates: true })
  // D7/D21: a Background given neither alt text nor tags is enriched by the AI, without waiting for it.
  if (isBackground && !input.altText && !tags.length) {
    Promise.resolve(enrichMediaWithAI(media.id, media.url, { title: media.title })).catch((error) =>
      console.error(`AI enrichment of background ${media.id} failed:`, error),
    )
  }
  return { ...media, collection: toWireCollection(media.collection), tags }
}

async function requireMakeReadyMedia(id: string) {
  const media = await prisma.media.findFirst({ where: { id, organizationId: MAKEREADY_ORG_ID } })
  if (!media) throw new MakeReadyMediaError(404, 'MakeReady media not found')
  return media
}

export interface MakeReadyMediaPatch {
  title?: string
  description?: string | null
  altText?: string | null
  tags?: string[]
  /** `null` removes the row from its collection; the key stays (D19). */
  collection?: 'backgrounds' | null
  isActive?: boolean
}

/** Edits a MakeReady row; `tags`, when given, replace the row's tags. */
export async function updateMakeReadyMedia(id: string, patch: MakeReadyMediaPatch) {
  const existing = await requireMakeReadyMedia(id)
  if (patch.collection === 'backgrounds' && !existing.collectionKey) {
    throw new MakeReadyMediaError(400, 'a Background needs a collectionKey')
  }
  const media = await prisma.media.update({
    where: { id },
    data: {
      ...(patch.collection !== undefined && { collection: fromWireCollection(patch.collection) }),
      ...(patch.isActive !== undefined && { isActive: patch.isActive }),
      ...(patch.title !== undefined && { title: patch.title }),
      ...(patch.description !== undefined && { description: patch.description }),
      ...(patch.altText !== undefined && { altText: patch.altText }),
    },
  })
  if (patch.tags) {
    const tags = normalizeTags(patch.tags)
    await prisma.mediaTag.deleteMany({ where: { mediaId: id } })
    if (tags.length) await prisma.mediaTag.createMany({ data: tags.map((tag) => ({ mediaId: id, tag })) })
  }
  const tags = await prisma.mediaTag.findMany({ where: { mediaId: id }, select: { tag: true } })
  return { ...media, collection: toWireCollection(media.collection), tags: tags.map((t) => t.tag) }
}

/** D18: hides a MakeReady row (isActive false). Covers made from it keep their own rendered copy. */
export async function deleteMakeReadyMedia(id: string) {
  await requireMakeReadyMedia(id)
  await prisma.media.update({ where: { id }, data: { isActive: false } })
}

export interface CatalogItem {
  slug: string
  title: string
  alt: string
  tags: string[]
  file: Buffer
}

/**
 * D15/D20: imports d2m cover images idempotently. A slug already imported is skipped — unless its R2
 * object is gone (a walk reset empties s3mock while the rows survive), when its variants are
 * re-written under the same key.
 */
export async function importFromCatalog(items: CatalogItem[]): Promise<{ created: number; skipped: number; repaired: number }> {
  await ensureMakeReadyOrg()
  const out = { created: 0, skipped: 0, repaired: 0 }
  for (const item of items) {
    const existing = await findBySlug(item.slug)
    if (!existing) {
      await createMakeReadyMedia({ image: item.file, title: item.title, description: item.alt, altText: item.alt, tags: item.tags, d2mSlug: item.slug })
      out.created++
      continue
    }
    const key = extractKeyFromUrl(existing.url)
    if (key && !(await objectExists(key))) {
      const baseName = key.replace(/^makeready\//, '').replace(/\.jpeg$/, '')
      await writeVariants(baseName, item.file)
      out.repaired++
    } else {
      out.skipped++
    }
  }
  return out
}

export interface BackgroundItem {
  key: string
  title: string
  altText: string
  tags: string[]
  file: Buffer
}

/**
 * theme-backgrounds D21: imports Backgrounds idempotently, as importFromCatalog does covers. A key
 * already imported is skipped — unless its R2 object is gone, when its variants are re-written under
 * the same name with the Background box. Items carry alt text and tags, so the AI is never called.
 */
export async function importBackgrounds(items: BackgroundItem[]): Promise<{ created: number; skipped: number; repaired: number }> {
  await ensureMakeReadyOrg()
  const out = { created: 0, skipped: 0, repaired: 0 }
  for (const item of items) {
    const existing = await prisma.media.findUnique({ where: { collectionKey: item.key } })
    if (!existing) {
      await createMakeReadyMedia({
        image: item.file,
        title: item.title,
        altText: item.altText,
        description: item.altText,
        tags: item.tags,
        collection: 'backgrounds',
        collectionKey: item.key,
      })
      out.created++
      continue
    }
    const key = extractKeyFromUrl(existing.url)
    if (key && !(await objectExists(key))) {
      const baseName = key.replace(/^makeready\//, '').replace(/\.jpeg$/, '')
      await writeVariants(baseName, item.file, BACKGROUND_LIMIT)
      out.repaired++
    } else {
      out.skipped++
    }
  }
  return out
}

/** One image in d2m's catalog (`GET /api/projects/makeready/images`), as much as the import reads. */
export interface D2mCatalogImage {
  slug: string
  url: string
  title: string
  alt?: string | null
  retired?: boolean
  terms?: Array<{ taxonomy: string; term: string }>
}

/** D5: the live `Use=cover` images, each with its Subject + Book terms as lower-case tags, by slug. */
export function catalogCovers(catalog: D2mCatalogImage[]): Array<D2mCatalogImage & { tags: string[] }> {
  return catalog
    .filter((i) => !i.retired && (i.terms ?? []).some((t) => t.taxonomy === 'Use' && t.term === 'cover'))
    .map((i) => ({
      ...i,
      tags: normalizeTags((i.terms ?? []).filter((t) => t.taxonomy === 'Subject' || t.taxonomy === 'Book').map((t) => t.term)),
    }))
    .sort((a, b) => a.slug.localeCompare(b.slug))
}
