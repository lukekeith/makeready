import { uploadToR2 } from './storage.js'

/**
 * YouTube service for extracting video metadata from URLs.
 * Uses oEmbed API (no API key required) for title and thumbnail.
 * Fetches duration by parsing the YouTube video page.
 */

export interface YouTubeMetadata {
  videoId: string
  title: string
  thumbnailUrl: string
  authorName: string
  durationSeconds: number | null
}

/**
 * Extract YouTube video ID from various URL formats:
 * - https://www.youtube.com/watch?v=VIDEO_ID
 * - https://youtu.be/VIDEO_ID
 * - https://www.youtube.com/embed/VIDEO_ID
 * - https://youtube.com/watch?v=VIDEO_ID&t=90
 */
export function extractYouTubeVideoId(url: string): string | null {
  const patterns = [
    /(?:youtube\.com\/watch\?.*v=)([a-zA-Z0-9_-]{11})/,
    /(?:youtu\.be\/)([a-zA-Z0-9_-]{11})/,
    /(?:youtube\.com\/embed\/)([a-zA-Z0-9_-]{11})/,
    /(?:youtube\.com\/v\/)([a-zA-Z0-9_-]{11})/,
    /(?:youtube\.com\/shorts\/)([a-zA-Z0-9_-]{11})/,
  ]

  for (const pattern of patterns) {
    const match = url.match(pattern)
    if (match) return match[1]
  }

  return null
}

/**
 * Extract start time from YouTube URL (t= or start= parameter)
 */
export function extractStartTime(url: string): number | null {
  const match = url.match(/[?&](?:t|start)=(?:(\d+)h)?(?:(\d+)m)?(?:(\d+)s?)?(?=[&#]|$)/)
  if (!match || (!match[1] && !match[2] && !match[3])) return null
  return parseInt(match[1] || '0', 10) * 3600 + parseInt(match[2] || '0', 10) * 60 + parseInt(match[3] || '0', 10)
}

/**
 * Parse ISO 8601 duration (PT#H#M#S) to seconds.
 */
export function parseDurationSeconds(duration: string): number | null {
  const match = duration.match(/PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?/)
  if (!match) return null
  const hours = parseInt(match[1] || '0', 10)
  const minutes = parseInt(match[2] || '0', 10)
  const seconds = parseInt(match[3] || '0', 10)
  return hours * 3600 + minutes * 60 + seconds
}

/**
 * Fetch video duration by parsing the YouTube video page HTML.
 * Looks for duration in the page's meta tags or JSON-LD.
 */
async function fetchYouTubeDuration(videoId: string): Promise<number | null> {
  try {
    const response = await fetch(`https://www.youtube.com/watch?v=${videoId}`, {
      headers: {
        'User-Agent': 'Mozilla/5.0 (compatible; MakeReady/1.0)',
      },
    })

    if (!response.ok) return null

    const html = await response.text()

    // Try to find duration in meta tag: <meta itemprop="duration" content="PT5M30S">
    const metaMatch = html.match(/itemprop="duration"[^>]*content="([^"]+)"/)
    if (metaMatch) {
      return parseDurationSeconds(metaMatch[1])
    }

    // Try JSON-LD: "duration":"PT5M30S"
    const jsonLdMatch = html.match(/"duration"\s*:\s*"(PT[^"]+)"/)
    if (jsonLdMatch) {
      return parseDurationSeconds(jsonLdMatch[1])
    }

    // Try approxDurationMs from player response
    const approxMatch = html.match(/"approxDurationMs"\s*:\s*"(\d+)"/)
    if (approxMatch) {
      return Math.round(parseInt(approxMatch[1], 10) / 1000)
    }

    return null
  } catch {
    return null
  }
}

/**
 * Fetch video metadata from YouTube oEmbed API + duration from page.
 * No API key required.
 */
export async function fetchYouTubeMetadata(url: string): Promise<YouTubeMetadata | null> {
  const videoId = extractYouTubeVideoId(url)
  if (!videoId) return null

  try {
    // Fetch oEmbed (required) and duration (best-effort) in parallel
    const [oEmbedResponse, durationSeconds] = await Promise.all([
      fetch(`https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v=${videoId}&format=json`),
      fetchYouTubeDuration(videoId).catch(() => null),
    ])

    if (!oEmbedResponse.ok) return null

    const data = await oEmbedResponse.json() as { title?: string; author_name?: string }

    return {
      videoId,
      title: data.title || '',
      thumbnailUrl: `https://img.youtube.com/vi/${videoId}/hqdefault.jpg`,
      authorName: data.author_name || '',
      durationSeconds,
    }
  } catch (err) {
    console.error('fetchYouTubeMetadata error:', err)
    return null
  }
}

/**
 * Validate that a URL is a valid YouTube video URL.
 */
export function isValidYouTubeUrl(url: string): boolean {
  return extractYouTubeVideoId(url) !== null
}

/**
 * Build a privacy-enhanced YouTube embed URL with parameters.
 */
export function buildYouTubeEmbedUrl(
  videoId: string,
  options?: { start?: number; end?: number; loop?: boolean }
): string {
  const params = new URLSearchParams({
    rel: '0',
    modestbranding: '1',
  })

  if (options?.start) params.set('start', String(options.start))
  if (options?.end) params.set('end', String(options.end))
  if (options?.loop) {
    params.set('loop', '1')
    params.set('playlist', videoId)
  }

  return `https://www.youtube-nocookie.com/embed/${videoId}?${params.toString()}`
}

// ---------------------------------------------------------------------------
// Data API (videos.list), acceptance and the cover copy
// ---------------------------------------------------------------------------

export type UnavailableReason = 'not_found' | 'private' | 'not_embeddable' | 'age_restricted'

export interface YouTubeThumbnail { url: string; width?: number; height?: number }

export interface YouTubeApiItem {
  id: string
  snippet: {
    title?: string
    channelTitle?: string
    thumbnails?: Partial<Record<'maxres' | 'standard' | 'high' | 'medium' | 'default', YouTubeThumbnail>>
    [key: string]: unknown
  }
  contentDetails?: {
    duration?: string
    contentRating?: { ytRating?: string; [key: string]: unknown }
    regionRestriction?: unknown
    [key: string]: unknown
  }
  status?: { privacyStatus?: string; embeddable?: boolean; [key: string]: unknown }
  [key: string]: unknown
}

export class YouTubeApiError extends Error {
  constructor(message: string, public readonly status?: number) {
    super(message)
    this.name = 'YouTubeApiError'
  }
}

const VIDEOS_LIST_URL = 'https://www.googleapis.com/youtube/v3/videos'
const VIDEOS_LIST_PARTS = 'snippet,contentDetails,status,statistics,topicDetails'
const MAX_IDS_PER_CALL = 50
const API_TIMEOUT_MS = 5000
const COVER_TIMEOUT_MS = 5000
const COVER_MAX_BYTES = 5 * 1024 * 1024
const COVER_SIZES = ['maxres', 'standard', 'high', 'medium', 'default'] as const

export async function lookupVideos(
  ids: string[],
  opts: { apiKey?: string; timeoutMs?: number; fetchImpl?: typeof fetch } = {}
): Promise<YouTubeApiItem[]> {
  if (ids.length === 0) return []
  if (ids.length > MAX_IDS_PER_CALL) throw new Error(`lookupVideos takes at most ${MAX_IDS_PER_CALL} IDs`)
  const apiKey = opts.apiKey ?? process.env.YOUTUBE_API_KEY
  if (!apiKey) throw new YouTubeApiError('YOUTUBE_API_KEY is not set')

  const params = new URLSearchParams({ part: VIDEOS_LIST_PARTS, id: ids.join(','), key: apiKey })
  const doFetch = opts.fetchImpl ?? fetch
  try {
    const response = await doFetch(`${VIDEOS_LIST_URL}?${params.toString()}`, {
      signal: AbortSignal.timeout(opts.timeoutMs ?? API_TIMEOUT_MS),
    })
    if (!response.ok) throw new YouTubeApiError(`videos.list answered ${response.status}`, response.status)
    const body = (await response.json()) as { items?: YouTubeApiItem[] }
    return body.items ?? []
  } catch (err) {
    if (err instanceof YouTubeApiError) throw err
    throw new YouTubeApiError(`videos.list failed: ${err instanceof Error ? err.message : String(err)}`)
  }
}

/** D2: null when the video can be used, else why not. Region restrictions never refuse. */
export function acceptance(item: YouTubeApiItem | undefined): UnavailableReason | null {
  if (!item) return 'not_found'
  if (!['public', 'unlisted'].includes(item.status?.privacyStatus ?? '')) return 'private'
  if (item.status?.embeddable !== true) return 'not_embeddable'
  if (item.contentDetails?.contentRating?.ytRating === 'ytAgeRestricted') return 'age_restricted'
  return null
}

/** D6: copy the creator's thumbnail to R2 under a versioned key; null on any failure. */
export async function copyCover(
  videoId: string,
  item: YouTubeApiItem,
  opts: { fetchImpl?: typeof fetch; now?: Date } = {}
): Promise<string | null> {
  try {
    const thumbs = item.snippet?.thumbnails ?? {}
    const raw = COVER_SIZES.map((size) => thumbs[size]?.url).find((u): u is string => !!u)
    if (!raw) return null

    const u = new URL(raw)
    if (u.protocol !== 'https:' || u.hostname !== 'i.ytimg.com') return null

    const doFetch = opts.fetchImpl ?? fetch
    const response = await doFetch(raw, { signal: AbortSignal.timeout(COVER_TIMEOUT_MS), redirect: 'error' })
    if (!response.ok) return null
    const contentType = response.headers.get('content-type') ?? ''
    if (!contentType.startsWith('image/')) return null
    const declared = Number(response.headers.get('content-length'))
    if (Number.isFinite(declared) && declared > COVER_MAX_BYTES) return null

    const buffer = Buffer.from(await response.arrayBuffer())
    if (buffer.length > COVER_MAX_BYTES) return null

    const key = `youtube-covers/${videoId}-${(opts.now ?? new Date()).getTime()}.jpg`
    await uploadToR2(key, buffer, contentType)
    return key
  } catch (err) {
    console.warn(`copyCover failed for ${videoId}:`, err instanceof Error ? err.message : err)
    return null
  }
}
