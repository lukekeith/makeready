/**
 * member-preview C3 (D17, D28): the zod schema of `GET /api/preview/:token`'s body, which the server's tests pin D28 with and the web's fixtures validate against (the web's own parse is `previewPayloadClientSchema`).
 * The documents stay open (`passthrough`): the viewer parses each with `parseActivityDocument`.
 */
import { z } from 'zod'
import { ACTIVITY_KINDS } from './schema.js'

/**
 * The schema is built twice from one shape: strict (the server's no-leak tests pin D28 with it) and tolerant (the web's parse,
 * so an additive server change never breaks a build already loaded). Tolerant objects strip unknown fields and accept any
 * activity `kind`; the web draws nothing for a kind it does not know (D37).
 */
function buildPreviewPayloadSchema<Kind extends z.ZodTypeAny>(strict: boolean, kind: Kind) {
  const shape = <T extends z.ZodRawShape>(fields: T) => (strict ? z.object(fields).strict() : z.object(fields))

  const previewMediaEntry = shape({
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
    /** The image's stored dominant colour (`#rrggbb`), when it has one: the viewer's rail picks its mark colour from it. */
    dominantColor: z.string().optional(),
  })

  const previewYouTube = shape({
    videoId: z.string(),
    title: z.string(),
    channelTitle: z.string(),
    durationSeconds: z.number().nullable(),
    coverUrl: z.string().nullable(),
    embeddable: z.boolean(),
    privacyStatus: z.string(),
  })

  return shape({
    preview: z.literal(true),
    lesson: shape({
      id: z.string(),
      title: z.string().nullable(),
      /** `Lesson.position`; null when a scheduled lesson has no `lessonId`. */
      dayNumber: z.number().int().nullable(),
      /** The send timestamp (ISO 8601, UTC) for a scheduled-lesson preview, formatted by the client in the device time zone; else null. */
      scheduledDate: z.string().datetime().nullable(),
      estimatedSeconds: z.number().nullable(),
    }),
    activities: z.array(
      shape({
        activityKey: z.string(),
        position: z.number().int(),
        kind,
        title: z.string().nullable(),
        document: z.object({}).passthrough(),
        youtube: previewYouTube.nullable(),
      }),
    ),
    media: z.record(previewMediaEntry),
    progress: shape({ lesson: z.null(), activities: z.object({}).strict() }),
    responses: z.object({}).strict(),
    next: z.null(),
    streak: z.null(),
  })
}

export const previewPayloadSchema = buildPreviewPayloadSchema(true, z.enum(ACTIVITY_KINDS))

/** The web's parse of C3: unknown fields are dropped and any activity `kind` is accepted. */
export const previewPayloadClientSchema = buildPreviewPayloadSchema(false, z.string())

export type PreviewPayload = z.infer<typeof previewPayloadSchema>

/** What the web holds after parsing: `kind` is any string, since a newer server may send a kind this build cannot draw. */
export type ClientPreviewPayload = z.infer<typeof previewPayloadClientSchema>
