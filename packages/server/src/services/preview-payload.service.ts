/**
 * member-preview C3 (D17, D28, D29, D45): the preview payload, assembled from a version's activities and their media and
 * filtered to the pinned fields: no `responseCount`, `id`, `lessonVersionId`, `uploaderName`, `presentation` or image variants.
 */
import { prisma } from '../lib/prisma.js'
import type { PreviewPayload } from '@makeready/document'
import { documentMediaRefs } from './activity-document.js'
import { canvasBibleToFlow } from './bible-flow.js'
import { ContentError } from './content-errors.js'
import { summariesFor, youtubeIdOf, youtubeIdsOf } from './youtube-video.service.js'

type PreviewMedia = PreviewPayload['media']

/**
 * Every media row the documents name, keyed by its id and, for a linked video, by `videoId` too. A reference with no row is
 * absent (D45); a video is `ready` only when its Stream status is, and carries `playbackUrl` and `captionsUrl` only then.
 */
async function previewMedia(documents: unknown[], captionsBase: string): Promise<PreviewMedia> {
  const mediaIds = new Set<string>()
  const videoIds = new Set<string>()
  for (const doc of documents) {
    const refs = documentMediaRefs(doc)
    refs.mediaIds.forEach((id) => mediaIds.add(id))
    refs.videoIds.forEach((id) => videoIds.add(id))
  }
  const or = []
  if (mediaIds.size) or.push({ id: { in: [...mediaIds] } })
  if (videoIds.size) or.push({ videoId: { in: [...videoIds] } })
  if (!or.length) return {}

  const rows = await prisma.media.findMany({
    where: { OR: or },
    include: { video: { select: { id: true, playbackUrl: true, status: true, transcriptStatus: true } } },
  })
  const media: PreviewMedia = {}
  for (const m of rows) {
    const isVideo = m.type === 'video'
    const ready = isVideo ? m.video?.status === 'ready' : true
    const entry: PreviewMedia[string] = { url: m.url, kind: isVideo ? 'video' : 'image', ready }
    if (m.width != null) entry.width = m.width
    if (m.height != null) entry.height = m.height
    if (m.thumbnailUrl) entry.posterUrl = m.thumbnailUrl
    if (m.duration != null) entry.durationSeconds = m.duration
    if (m.dominantColor) entry.dominantColor = m.dominantColor
    if (ready && m.video?.playbackUrl) entry.playbackUrl = m.video.playbackUrl
    if (m.video && m.video.transcriptStatus === 'ready') entry.captionsUrl = `${captionsBase}/captions/${m.video.id}`
    media[m.id] = entry
    if (m.videoId) media[m.videoId] = entry
  }
  return media
}

export interface PreviewPayloadInput {
  lessonVersionId: string
  scheduledLessonId?: string | null
  /** The path the captions routes hang under; each ready transcript's `captionsUrl` is `${captionsBase}/captions/${videoId}`. */
  captionsBase: string
}

/** The payload for a version whose access the caller already confirmed. */
export async function buildPreviewPayload(input: PreviewPayloadInput): Promise<PreviewPayload> {
  const version = await prisma.lessonVersion.findUnique({
    where: { id: input.lessonVersionId },
    include: { lesson: { select: { position: true } }, activities: { orderBy: { position: 'asc' } } },
  })
  if (!version) throw new ContentError(404, 'PREVIEW_GONE', 'This preview is no longer available')

  let dayNumber: number | null = version.lesson.position
  let scheduledDate: string | null = null
  if (input.scheduledLessonId) {
    const scheduled = await prisma.scheduledLesson.findUnique({
      where: { id: input.scheduledLessonId },
      select: { lessonId: true, scheduledDate: true },
    })
    if (!scheduled) throw new ContentError(404, 'PREVIEW_GONE', 'This preview is no longer available')
    dayNumber = scheduled.lessonId ? version.lesson.position : null
    scheduledDate = scheduled.scheduledDate.toISOString()
  }

  // D29: a canvas Bible page is sent as flow whatever the write-time flag says.
  const rows = version.activities.map((a) => ({ ...a, document: canvasBibleToFlow(a.document) }))
  const summaries = await summariesFor(prisma, youtubeIdsOf(rows), { fill: true })
  return {
    preview: true,
    lesson: { id: version.lessonId, title: version.title, dayNumber, scheduledDate, estimatedSeconds: version.estimatedSeconds },
    activities: rows.map((a) => ({
      activityKey: a.activityKey,
      position: a.position,
      kind: a.kind as PreviewPayload['activities'][number]['kind'],
      title: a.title,
      document: a.document,
      youtube: a.kind === 'youtube' ? (summaries.get(youtubeIdOf(a)) ?? null) : null,
    })),
    media: await previewMedia(rows.map((r) => r.document), input.captionsBase),
    progress: { lesson: null, activities: {} },
    responses: {},
    next: null,
    streak: null,
  }
}
