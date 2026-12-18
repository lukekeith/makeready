import { markTone, parseColour } from '../viewer/ground'
import type { ClientPreviewPayload as PreviewPayload } from '@makeready/document'

type YouTubeInfo = PreviewPayload['activities'][number]['youtube']

export interface YouTubeDocument {
  background?: { color?: string }
  content: { youtubeVideoId: string; startSeconds?: number | null; endSeconds?: number | null }
}

/** The privacy-enhanced embed URL; the player starts muted when the app asked for it (P14). */
export function youTubeEmbedUrl(content: YouTubeDocument['content'], muted: boolean): string {
  const params = new URLSearchParams({ playsinline: '1', rel: '0' })
  if (content.startSeconds) params.set('start', String(Math.floor(content.startSeconds)))
  if (content.endSeconds) params.set('end', String(Math.floor(content.endSeconds)))
  if (muted) params.set('mute', '1')
  return `https://www.youtube-nocookie.com/embed/${content.youtubeVideoId}?${params}`
}

/** A YouTube page: the embedded player, or a card naming the video when it cannot be embedded or has no id yet. */
export function YouTubePage({ document, youtube, muted }: { document: YouTubeDocument; youtube: YouTubeInfo; muted: boolean }) {
  const { content } = document
  // D44: the title and channel are toned by the ground they sit on; a page with no ground is light.
  const ground = document.background?.color ? parseColour(document.background.color) : null
  const tone = ground ? markTone(ground) : 'light'
  const embeddable = content.youtubeVideoId !== '' && youtube?.embeddable !== false
  return (
    <div className="youtube-page" data-testid="youtube-page" data-tone={tone} style={{ background: document.background?.color }}>
      {embeddable ? (
        <div className="youtube-stack">
          <iframe
            className="youtube-player"
            title={youtube?.title ?? 'YouTube video'}
            src={youTubeEmbedUrl(content, muted)}
            allow="autoplay; encrypted-media; picture-in-picture"
            allowFullScreen
            // The page's no-referrer policy (D42) would make YouTube refuse the embed; the origin alone never carries the token.
            referrerPolicy="strict-origin-when-cross-origin"
          />
        </div>
      ) : (
        <div className="youtube-processing" data-testid="youtube-unavailable">
          <p className="youtube-processing-title">{youtube?.title ?? 'YouTube video'}</p>
          <p className="youtube-processing-body">This video cannot be shown here.</p>
        </div>
      )}
      {youtube?.channelTitle ? (
        <div className="youtube-presenter">
          <p className="youtube-presenter-name">{youtube.title}</p>
          <p className="youtube-presenter-subtitle">{youtube.channelTitle}</p>
        </div>
      ) : null}
    </div>
  )
}
