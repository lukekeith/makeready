import { useEffect, useRef, useState } from 'react'
import type { ClientPreviewPayload as PreviewPayload } from '@makeready/document'

type MediaMap = PreviewPayload['media']

export interface VideoDocument {
  background?: { color?: string }
  content: {
    videoId: string
    posterMediaId?: string | null
    presenter?: { name?: string | null; subtitle?: string | null } | null
  }
}

const HLS_MIME = 'application/vnd.apple.mpegurl'
/** The share of the video that must be on the stage for it to keep playing. */
const ON_STAGE = 0.5

/** D39: native HLS where the browser plays it, else hls.js loaded only then. Returns a cleanup. */
function attachSource(video: HTMLVideoElement, url: string): () => void {
  if (video.canPlayType(HLS_MIME)) {
    video.src = url
    return () => { video.removeAttribute('src'); video.load() }
  }
  let destroy = () => {}
  let cancelled = false
  void import('hls.js').then(({ default: Hls }) => {
    if (cancelled || !Hls.isSupported()) return
    const hls = new Hls()
    hls.loadSource(url)
    hls.attachMedia(video)
    destroy = () => hls.destroy()
  })
  return () => { cancelled = true; destroy() }
}

/**
 * A video page. `ready: false` draws a processing card and no player (D45); a media id with no entry draws the page
 * without a player. The ⋯ menu offers Captions On/Off only when a captions blob was prefetched (D6, D35).
 */
export function VideoPage({ document, media, captions, muted }: { document: VideoDocument; media: MediaMap; captions: Record<string, string>; muted: boolean }) {
  const { videoId, posterMediaId, presenter } = document.content
  const entry = media[videoId]
  const captionsSrc = captions[videoId]
  const poster = (posterMediaId ? media[posterMediaId]?.url : undefined) ?? entry?.posterUrl
  const pageRef = useRef<HTMLDivElement>(null)
  const videoRef = useRef<HTMLVideoElement>(null)
  const [menuOpen, setMenuOpen] = useState(false)
  const [captionsOn, setCaptionsOn] = useState(false)
  const playbackUrl = entry?.ready ? entry.playbackUrl : undefined

  useEffect(() => {
    const video = videoRef.current
    return video && playbackUrl ? attachSource(video, playbackUrl) : undefined
  }, [playbackUrl])

  // P14: every video starts muted when the app asked for it.
  useEffect(() => { if (videoRef.current) videoRef.current.muted = muted }, [muted, playbackUrl])

  useEffect(() => {
    const track = videoRef.current?.textTracks[0]
    if (track) track.mode = captionsOn ? 'showing' : 'disabled'
  }, [captionsOn, captionsSrc])

  // A video that scrolls off the stage stops, so nothing plays behind another page.
  useEffect(() => {
    const page = pageRef.current
    if (!page || !playbackUrl || typeof IntersectionObserver === 'undefined') return
    const observer = new IntersectionObserver(([seen]) => {
      if (seen && seen.intersectionRatio < ON_STAGE) { videoRef.current?.pause(); setMenuOpen(false) }
    }, { threshold: [0, ON_STAGE] })
    observer.observe(page)
    return () => observer.disconnect()
  }, [playbackUrl])

  return (
    <div ref={pageRef} className="video-page" data-testid="video-page" style={{ background: document.background?.color }}>
      {entry && !entry.ready ? (
        <div className="video-processing" data-testid="video-processing">
          <p className="video-processing-title">Processing</p>
          <p className="video-processing-body">This video will be here shortly.</p>
        </div>
      ) : null}
      {playbackUrl ? (
        <div className="video-stack">
          <div className="video-more">
            <button className="chrome-button video-more-button" aria-label="More" aria-haspopup="menu" aria-expanded={menuOpen} onClick={() => setMenuOpen((open) => !open)}>⋯</button>
            {menuOpen && captionsSrc ? (
              <div className="video-menu" role="menu">
                <button role="menuitem" className="video-menu-item" onClick={() => { setCaptionsOn((on) => !on); setMenuOpen(false) }}>
                  {captionsOn ? 'Captions Off' : 'Captions On'}
                </button>
              </div>
            ) : null}
          </div>
          <video ref={videoRef} className="video-player" controls playsInline muted={muted} poster={poster}>
            {captionsSrc ? <track kind="captions" srcLang="en" label="Captions" src={captionsSrc} {...{ mode: captionsOn ? 'showing' : 'disabled' }} /> : null}
          </video>
        </div>
      ) : null}
      {presenter?.name ? (
        <div className="video-presenter">
          <p className="video-presenter-name">{presenter.name}</p>
          {presenter.subtitle ? <p className="video-presenter-subtitle">{presenter.subtitle}</p> : null}
        </div>
      ) : null}
    </div>
  )
}
