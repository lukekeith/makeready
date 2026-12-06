import { Prisma, type YouTubeVideo } from '../generated/prisma/index.js'
import { prisma } from '../lib/prisma.js'
import { YOUTUBE_VIDEO_ID } from './activity-document.js'
import { ContentError } from './content-errors.js'
import { resolveVersionAccess } from './lesson-version.service.js'
import { deleteFromR2, getPublicUrl } from './storage.js'
import { acceptance, copyCover, extractStartTime, extractYouTubeVideoId, lookupVideos, parseDurationSeconds, type YouTubeApiItem } from './youtube.js'

/**
 * The YouTubeVideo cache: storing a Data API answer (D5), the summary payloads carry (D12) and
 * `summariesFor`, which fills missing IDs on load (D13).
 */

export interface YouTubeSummary {
  videoId: string
  title: string
  channelTitle: string
  durationSeconds: number | null
  coverUrl: string | null
  embeddable: boolean
  privacyStatus: string
}

/** What `summariesFor` reads: the caller's client, or its transaction. */
export interface YouTubeReadClient {
  youTubeVideo: Pick<typeof prisma.youTubeVideo, 'findMany'>
}

const FILL_CHUNK = 50
const FILL_TIMEOUT_MS = 3000
const BACKOFF_MS = 10 * 60 * 1000

const backoffUntil = new Map<string, number>()
const inFlight = new Map<string, Promise<YouTubeVideo | null>>()

/** Test-only: forget the back-off and the in-flight calls. */
export function resetFillState(): void {
  backoffUntil.clear()
  inFlight.clear()
}

function rowData(item: YouTubeApiItem | undefined, fetchedAt: Date) {
  return {
    title: item?.snippet?.title ?? '',
    channelTitle: item?.snippet?.channelTitle ?? '',
    durationSeconds: item?.contentDetails?.duration ? parseDurationSeconds(item.contentDetails.duration) : null,
    embeddable: item?.status?.embeddable ?? false,
    privacyStatus: item?.status?.privacyStatus ?? '',
    unavailableReason: acceptance(item),
    data: (item ?? {}) as Prisma.InputJsonValue,
    fetchedAt,
  }
}

/** Upsert; two lookups of one new ID race on the primary key, so P2002 falls back to update (F14). */
async function storeRow(videoId: string, item: YouTubeApiItem | undefined, coverKey?: string | null): Promise<YouTubeVideo> {
  const data = { ...rowData(item, new Date()), ...(coverKey !== undefined ? { coverKey } : {}) }
  try {
    return await prisma.youTubeVideo.upsert({ where: { videoId }, create: { videoId, coverKey: coverKey ?? null, ...data }, update: data })
  } catch (err) {
    if (err instanceof Prisma.PrismaClientKnownRequestError && err.code === 'P2002') {
      return prisma.youTubeVideo.update({ where: { videoId }, data })
    }
    throw err
  }
}

/** Refresh the row from one Data API answer (`item` undefined = not returned), copying the cover (D5, D6). */
export async function storeLookup(videoId: string, item: YouTubeApiItem | undefined): Promise<YouTubeVideo> {
  const previous = await prisma.youTubeVideo.findUnique({ where: { videoId }, select: { coverKey: true } })
  const coverKey = item && acceptance(item) === null ? await copyCover(videoId, item) : null
  const row = await storeRow(videoId, item, coverKey)
  if (previous?.coverKey && previous.coverKey !== row.coverKey) {
    await deleteFromR2(previous.coverKey).catch(() => undefined)
  }
  return row
}

export function summaryOf(row: YouTubeVideo): YouTubeSummary | null {
  if (row.unavailableReason) return null
  let coverUrl: string | null = null
  if (row.coverKey) {
    try {
      coverUrl = getPublicUrl(row.coverKey)
    } catch {
      coverUrl = null
    }
  }
  return {
    videoId: row.videoId,
    title: row.title,
    channelTitle: row.channelTitle,
    durationSeconds: row.durationSeconds,
    coverUrl,
    embeddable: row.embeddable,
    privacyStatus: row.privacyStatus,
  }
}

/** One Data API call for a chunk: rows first, then the covers. Never throws. */
async function fillChunk(chunk: string[]): Promise<Map<string, YouTubeVideo>> {
  const stored = new Map<string, YouTubeVideo>()
  let items: YouTubeApiItem[]
  try {
    items = await lookupVideos(chunk, { timeoutMs: FILL_TIMEOUT_MS })
  } catch (err) {
    const until = Date.now() + BACKOFF_MS
    for (const id of chunk) backoffUntil.set(id, until)
    console.warn('youtube fill failed:', err instanceof Error ? err.message : err)
    return stored
  }
  try {
    const itemOf = new Map<string, YouTubeApiItem>()
    for (const id of chunk) {
      const item = items.find((i) => i.id === id)
      if (item) itemOf.set(id, item)
      stored.set(id, await storeRow(id, item))
    }
    // Covers copy concurrently (each bounded by copyCover's own timeout), so a slow i.ytimg.com costs
    // one timeout for the whole chunk, not one per video (D13's bound on a read).
    const accepted = [...itemOf].filter(([, item]) => acceptance(item) === null)
    await Promise.all(
      accepted.map(async ([id, item]) => {
        const coverKey = await copyCover(id, item)
        if (coverKey) stored.set(id, await prisma.youTubeVideo.update({ where: { videoId: id }, data: { coverKey } }))
      })
    )
  } catch (err) {
    console.warn('youtube fill store failed:', err instanceof Error ? err.message : err)
  }
  return stored
}

/**
 * Summaries for the valid IDs among `videoIds` (D22). Missing ones are looked up in one call per 50 when
 * `fill` is on and a key is set (D13, D23); fill writes through the global client, so callers inside a
 * transaction pass `fill: false`. Refused, unknown or failed IDs answer null; invalid IDs get no entry.
 */
export async function summariesFor(
  db: YouTubeReadClient,
  videoIds: string[],
  opts: { fill: boolean }
): Promise<Map<string, YouTubeSummary | null>> {
  const ids = [...new Set(videoIds)].filter((id) => YOUTUBE_VIDEO_ID.test(id))
  const out = new Map<string, YouTubeSummary | null>()
  if (ids.length === 0) return out

  const rows = new Map<string, YouTubeVideo>()
  for (const row of await db.youTubeVideo.findMany({ where: { videoId: { in: ids } } })) rows.set(row.videoId, row)

  const missing = ids.filter((id) => !rows.has(id))
  if (opts.fill && process.env.YOUTUBE_API_KEY && missing.length > 0) {
    const due = missing.filter((id) => !((backoffUntil.get(id) ?? 0) > Date.now()))
    const waits: Promise<void>[] = []
    const fresh: string[] = []
    for (const id of due) {
      const pending = inFlight.get(id)
      if (pending) waits.push(pending.then((row) => { if (row) rows.set(id, row) }))
      else fresh.push(id)
    }
    for (let i = 0; i < fresh.length; i += FILL_CHUNK) {
      const chunk = fresh.slice(i, i + FILL_CHUNK)
      const call = fillChunk(chunk)
      for (const id of chunk) {
        const p = call.then((stored) => stored.get(id) ?? null)
        inFlight.set(id, p)
        void p.finally(() => { if (inFlight.get(id) === p) inFlight.delete(id) })
        waits.push(p.then((row) => { if (row) rows.set(id, row) }))
      }
    }
    await Promise.all(waits)
  }

  for (const id of ids) {
    const row = rows.get(id)
    out.set(id, row ? summaryOf(row) : null)
  }
  return out
}

/** The video ID a `youtube` activity row holds; '' when it is another kind or has no video yet. */
export function youtubeIdOf(row: { kind: string; document: unknown }): string {
  if (row.kind !== 'youtube') return ''
  const id = (row.document as { content?: { youtubeVideoId?: unknown } } | null)?.content?.youtubeVideoId
  return typeof id === 'string' ? id : ''
}

/** The `content.youtubeVideoId` of each `youtube` row that has one: the IDs a payload's summaries are read for. */
export function youtubeIdsOf(rows: { kind: string; document: unknown }[]): string[] {
  return rows.map(youtubeIdOf).filter((id) => id !== '')
}

const lookupFailed = () => new ContentError(503, 'YOUTUBE_LOOKUP_FAILED', "Couldn't check the video")

/**
 * `POST /api/youtube/lookup` (D16): the row for the link's video, refreshed from the Data API, or from the
 * cache when no key is set outside production (D23). Never writes the activity.
 */
export async function lookupByUrl(
  userId: string,
  url: string,
  activityId: string
): Promise<{ videoId: string; startSeconds: number | null; youtube: YouTubeSummary }> {
  const activity = await prisma.contentActivity.findUnique({ where: { id: activityId } })
  if (!activity || activity.kind !== 'youtube' || !(await resolveVersionAccess(prisma, userId, activity.lessonVersionId))) {
    throw new ContentError(404, 'NOT_FOUND', 'Not found')
  }
  const videoId = extractYouTubeVideoId(url)
  if (!videoId) throw new ContentError(400, 'INVALID_URL', "That isn't a YouTube link")

  let row: YouTubeVideo | null
  if (process.env.YOUTUBE_API_KEY) {
    let items: YouTubeApiItem[]
    try {
      items = await lookupVideos([videoId])
    } catch (err) {
      console.warn('youtube lookup failed:', err instanceof Error ? err.message : err)
      throw lookupFailed()
    }
    row = await storeLookup(videoId, items.find((i) => i.id === videoId))
  } else if (process.env.NODE_ENV === 'production') {
    throw lookupFailed()
  } else {
    row = await prisma.youTubeVideo.findUnique({ where: { videoId } })
    if (!row) throw lookupFailed()
  }

  const youtube = summaryOf(row)
  if (!youtube) {
    throw new ContentError(422, 'YOUTUBE_UNAVAILABLE', 'We couldn\'t find that video', { reason: row.unavailableReason })
  }
  return { videoId, startSeconds: extractStartTime(url), youtube }
}
