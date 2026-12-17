import type { ClientPreviewPayload as PreviewPayload } from '@makeready/document'

type MediaMap = PreviewPayload['media']

/**
 * D35: fetches every video's captions (C4) when the preview opens and hands back blob URLs, so a Captions On after
 * the token has expired never reaches the server. Returns videoId (the media key) -> blob URL; a failed fetch is omitted.
 */
export async function prefetchCaptions(media: MediaMap): Promise<Record<string, string>> {
  const entries = Object.entries(media).filter(([, entry]) => entry.captionsUrl)
  const fetched = await Promise.all(
    entries.map(async ([id, entry]) => {
      try {
        const reply = await fetch(entry.captionsUrl!)
        if (!reply.ok) return null
        return [id, URL.createObjectURL(await reply.blob())] as const
      } catch {
        return null
      }
    }),
  )
  return Object.fromEntries(fetched.filter((pair): pair is readonly [string, string] => pair !== null))
}
