/**
 * member-preview C3 (D17, D28): the zod schema of `GET /api/preview/:token`'s body, which the web validates its fixtures against.
 * The documents stay open (`passthrough`): the viewer parses each with `parseActivityDocument`.
 */
import { z } from 'zod'
import { ACTIVITY_KINDS } from './schema.js'

const previewMediaEntry = z
  .object({
    url: z.string(),
    width: z.number().optional(),
    height: z.number().optional(),
    kind: z.enum(['image', 'video']),
    posterUrl: z.string().optional(),
    durationSeconds: z.number().optional(),
    ready: z.boolean(),
    /** Only when the video's status is `ready` (D45). */
    playbackUrl: z.string().optional(),
    /** `/api/preview/<token>/captions/<videoId>`, only when the transcript is ready (D18). */
    captionsUrl: z.string().optional(),
  })
  .strict()

const previewYouTube = z
  .object({
    videoId: z.string(),
    title: z.string(),
    channelTitle: z.string(),
    durationSeconds: z.number().nullable(),
    coverUrl: z.string().nullable(),
    embeddable: z.boolean(),
    privacyStatus: z.string(),
  })
  .strict()

export const previewPayloadSchema = z
  .object({
    preview: z.literal(true),
    lesson: z
      .object({
        id: z.string(),
        title: z.string().nullable(),
        /** `Lesson.position`; null when a scheduled lesson has no `lessonId`. */
        dayNumber: z.number().int().nullable(),
        /** ISO date (`YYYY-MM-DD`) for a scheduled-lesson preview; else null. */
        scheduledDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).nullable(),
        estimatedSeconds: z.number().nullable(),
      })
      .strict(),
    activities: z.array(
      z
        .object({
          activityKey: z.string(),
          position: z.number().int(),
          kind: z.enum(ACTIVITY_KINDS),
          title: z.string().nullable(),
          document: z.object({}).passthrough(),
          youtube: previewYouTube.nullable(),
        })
        .strict(),
    ),
    media: z.record(previewMediaEntry),
    progress: z.object({ lesson: z.null(), activities: z.object({}).strict() }).strict(),
    responses: z.object({}).strict(),
    next: z.null(),
    streak: z.null(),
  })
  .strict()

export type PreviewPayload = z.infer<typeof previewPayloadSchema>
