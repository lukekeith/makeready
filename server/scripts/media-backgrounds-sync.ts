/**
 * `npm run media:backgrounds:sync` (starters-from-backgrounds D5/D12/D13) — mirrors production's
 * Backgrounds into the local library, add-only by key: a key local lacks is downloaded and created
 * in-process through `importBackgrounds` with production's title, alt text and tags; a key local has
 * is never touched. Every fixtures reset runs it; it skips with a warning rather than fail one.
 *
 *   MAKEREADY_API_KEY=mr_… npm run media:backgrounds:sync
 */
import { pathToFileURL } from 'node:url'
import { checkGuard } from '../fixtures/guard.js'
import { FixtureError } from '../fixtures/context.js'
import { assertFixtureBucket, r2Unconfigured } from '../fixtures/images.js'
import { prisma } from '../src/lib/prisma.js'
import { MAKEREADY_ORG_ID } from '../src/services/makeready-library.js'
import { importBackgrounds, type BackgroundItem } from '../src/services/makeready-media.js'

export const PRODUCTION_API = 'https://api.makeready.org'
const USER_AGENT = 'Mozilla/5.0 makeready-import'

export interface SyncResult {
  status: 'synced' | 'skipped'
  reason?: string
  /** Keys added locally, in production's order. */
  created: string[]
  /** How many production keys local already holds as an active Background. */
  present: number
  /** Keys whose download failed. */
  failed: string[]
  /** Active local Backgrounds production lacks. */
  localOnly: string[]
  /** Production keys whose local row is inactive or outside the Backgrounds collection. */
  unusable: string[]
}

interface ProdRow {
  collectionKey: string
  title: string
  altText?: string | null
  tags?: string[] | null
  url: string
}

type Importer = (items: BackgroundItem[]) => Promise<unknown>

export interface SyncOptions {
  env?: NodeJS.ProcessEnv
  fetchImpl?: typeof fetch
  importer?: Importer
  warn?: (line: string) => void
}

/** Every page of production's Backgrounds list, in its order. */
async function listProduction(fetchImpl: typeof fetch, apiKey: string): Promise<ProdRow[]> {
  const rows: ProdRow[] = []
  let cursor: string | null = null
  for (;;) {
    const url = `${PRODUCTION_API}/api/media/browse?collection=backgrounds&limit=200${cursor ? `&cursor=${cursor}` : ''}`
    const res = await fetchImpl(url, { headers: { Authorization: `Bearer ${apiKey}`, 'User-Agent': USER_AGENT } })
    if (!res.ok) throw new Error(`HTTP ${res.status}`)
    const body = (await res.json()) as { data?: ProdRow[]; hasMore?: boolean; nextCursor?: string | null }
    rows.push(...(body.data ?? []))
    if (!body.hasMore || !body.nextCursor) return rows
    cursor = body.nextCursor
  }
}

export async function syncBackgrounds(opts: SyncOptions = {}): Promise<SyncResult> {
  const env = opts.env ?? process.env
  const fetchImpl = opts.fetchImpl ?? fetch
  const importer = opts.importer ?? importBackgrounds
  const warn = opts.warn ?? console.warn
  const result: SyncResult = { status: 'synced', created: [], present: 0, failed: [], localOnly: [], unusable: [] }
  const skip = (reason: string): SyncResult => {
    warn(`Backgrounds sync skipped — ${reason}`)
    return { ...result, status: 'skipped', reason }
  }

  if (env.FIXTURES_TARGET === 'staging') return skip('not for staging')
  if (r2Unconfigured(env)) return skip('no R2 settings')
  const apiKey = env.MAKEREADY_API_KEY
  if (!apiKey) return skip('MAKEREADY_API_KEY is not set')
  const guard = checkGuard(env)
  if (!guard.ok) throw new FixtureError(guard.reason)
  assertFixtureBucket(env)

  let production: ProdRow[]
  try {
    production = await listProduction(fetchImpl, apiKey)
  } catch (error) {
    return skip(`production fetch failed: ${(error as Error).message}`)
  }

  const prodKeys = new Set(production.map((r) => r.collectionKey))
  const local = await prisma.media.findMany({
    where: { collectionKey: { in: [...prodKeys] } },
    select: { collectionKey: true, organizationId: true, collection: true, isActive: true },
  })
  const localByKey = new Map(local.map((m) => [m.collectionKey, m]))
  const localActive = await prisma.media.findMany({
    where: { organizationId: MAKEREADY_ORG_ID, collection: 'BACKGROUNDS', isActive: true, collectionKey: { not: null } },
    select: { collectionKey: true },
  })
  result.localOnly = localActive.map((m) => m.collectionKey as string).filter((k) => !prodKeys.has(k))

  for (const row of production) {
    const existing = localByKey.get(row.collectionKey)
    if (existing) {
      const usable = existing.organizationId === MAKEREADY_ORG_ID && existing.collection === 'BACKGROUNDS' && existing.isActive
      if (usable) result.present++
      else result.unusable.push(row.collectionKey)
      continue
    }
    try {
      const res = await fetchImpl(row.url, { headers: { 'User-Agent': USER_AGENT } })
      if (!res.ok) throw new Error(`HTTP ${res.status}`)
      const file = Buffer.from(await res.arrayBuffer())
      await importer([{ key: row.collectionKey, title: row.title, altText: row.altText ?? '', tags: row.tags ?? [], file }])
      result.created.push(row.collectionKey)
    } catch {
      result.failed.push(row.collectionKey)
    }
  }
  return result
}

async function main(): Promise<void> {
  const r = await syncBackgrounds()
  if (r.status === 'skipped') return
  for (const key of r.created) console.log(`+ ${key}`)
  for (const key of r.failed) console.log(`✗ ${key} (download failed)`)
  for (const key of r.unusable) console.log(`! ${key} (local row is inactive or outside Backgrounds)`)
  for (const key of r.localOnly) console.log(`? ${key} (local only)`)
  console.log(`Backgrounds sync: ${r.created.length} created · ${r.present} already there · ${r.failed.length} failed`)
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main()
    .then(() => process.exit(0))
    .catch((error: unknown) => {
      console.error(`media:backgrounds:sync failed — ${(error as Error).message}`)
      process.exit(1)
    })
}
