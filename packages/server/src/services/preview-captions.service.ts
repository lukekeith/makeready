/**
 * member-preview C4 (D6, D18): a video's captions as WebVTT, built from its stored `transcriptSegments`
 * (`{ text, startMs, endMs }`) and served only for a video the token's version references.
 */
import { documentMediaRefs } from '@makeready/document'
import { prisma } from '../lib/prisma.js'
import { ContentError } from './content-errors.js'
import type { PreviewClaims } from './preview-token.js'

const noTranscript = () => new ContentError(404, 'NO_TRANSCRIPT', 'No captions for this video')

const pad = (n: number, width: number) => String(n).padStart(width, '0')

function timestamp(ms: number): string {
  const total = Math.floor(ms)
  return `${pad(Math.floor(total / 3_600_000), 2)}:${pad(Math.floor(total / 60_000) % 60, 2)}:${pad(Math.floor(total / 1000) % 60, 2)}.${pad(total % 1000, 3)}`
}

/** One cue per well-formed segment; malformed ones are skipped, `-->` is escaped and runs of blank lines collapse (D18). */
export function segmentsToVtt(segments: unknown): string {
  const cues: string[] = []
  for (const seg of Array.isArray(segments) ? segments : []) {
    const { text, startMs, endMs } = (seg ?? {}) as Record<string, unknown>
    if (typeof text !== 'string' || typeof startMs !== 'number' || typeof endMs !== 'number') continue
    if (!Number.isFinite(startMs) || !Number.isFinite(endMs) || startMs < 0 || endMs <= startMs) continue
    const body = text.replace(/-->/g, '--&gt;').replace(/\r\n?/g, '\n').replace(/\n(?:[ \t]*\n)+/g, '\n').trim()
    if (!body) continue
    cues.push(`${timestamp(startMs)} --> ${timestamp(endMs)}\n${body}\n`)
  }
  return ['WEBVTT\n', ...cues].join('\n')
}

/** The video ids the token's version references: direct `videoId`s and the videos behind referenced media rows. */
async function versionVideoIds(lessonVersionId: string): Promise<Set<string>> {
  const activities = await prisma.contentActivity.findMany({ where: { lessonVersionId }, select: { document: true } })
  const videoIds = new Set<string>()
  const mediaIds = new Set<string>()
  for (const { document } of activities) {
    const refs = documentMediaRefs(document)
    refs.videoIds.forEach((id) => videoIds.add(id))
    refs.mediaIds.forEach((id) => mediaIds.add(id))
  }
  if (mediaIds.size) {
    const rows = await prisma.media.findMany({ where: { id: { in: [...mediaIds] }, videoId: { not: null } }, select: { videoId: true } })
    rows.forEach((r) => r.videoId && videoIds.add(r.videoId))
  }
  return videoIds
}

/** The WebVTT for `videoId`, or 404 `NO_TRANSCRIPT` when the version does not reference it or its transcript is not ready. */
export async function previewCaptions(claims: PreviewClaims, videoId: string): Promise<string> {
  if (!(await versionVideoIds(claims.lessonVersionId)).has(videoId)) throw noTranscript()
  const video = await prisma.video.findUnique({ where: { id: videoId }, select: { transcriptStatus: true, transcriptSegments: true } })
  if (!video || video.transcriptStatus !== 'ready') throw noTranscript()
  return segmentsToVtt(video.transcriptSegments)
}
