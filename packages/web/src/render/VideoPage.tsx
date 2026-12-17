import { useCallback, useEffect, useRef, useState, type KeyboardEvent, type PointerEvent } from 'react'
import type { ClientPreviewPayload as PreviewPayload } from '@makeready/document'
import {
  captionLines,
  formatRemaining,
  loadCaptionsChoice,
  progressOf,
  saveCaptionsChoice,
  SCRUB_EVENT,
  seekFraction,
} from './videoPlayback'

type MediaMap = PreviewPayload['media']

export interface VideoDocument {
  background?: { color?: string }
  content: {
    videoId: string
    posterMediaId?: string | null
    presenter?: { name?: string | null; subtitle?: string | null; avatarMediaId?: string | null } | null
  }
}

const HLS_MIME = 'application/vnd.apple.mpegurl'
/** 01 §9: the video plays while at least this share of it is on the stage — it pauses at the midline on the way out. */
const ON_STAGE = 0.5
/** C-135 §2 accessibility: VoiceOver's increment and decrement move the position by this much. */
const STEP = 0.05

/**
 * D39: native HLS where the browser plays it, else hls.js loaded only then. Returns a cleanup. A stream that can't load
 * reaches `onFail`: the <video> element's own `error` event for native HLS, hls.js's fatal error otherwise.
 */
function attachSource(video: HTMLVideoElement, url: string, onFail: () => void): () => void {
  if (video.canPlayType(HLS_MIME)) {
    video.src = url
    return () => { video.removeAttribute('src'); video.load() }
  }
  let destroy = () => {}
  let cancelled = false
  void import('hls.js').then(({ default: Hls }) => {
    if (cancelled) return
    if (!Hls.isSupported()) { onFail(); return }
    const hls = new Hls()
    hls.on(Hls.Events.ERROR, (_event, data) => { if (data.fatal) onFail() })
    hls.loadSource(url)
    hls.attachMedia(video)
    destroy = () => hls.destroy()
  })
  return () => { cancelled = true; destroy() }
}

function initials(name: string): string {
  return name.split(/\s+/).filter(Boolean).slice(0, 2).map((word) => word[0]!.toUpperCase()).join('')
}

function PlayGlyph() {
  // play-filled-alt-carbon: its ink is 30 tall, as the pause glyph's (C-135 §2).
  return <svg className="video-glyph" viewBox="0 0 30 30" aria-hidden="true"><path d="M7 2.5v25L28 15z" fill="currentColor" /></svg>
}

function PauseGlyph() {
  // pause-filled: about 25.5 × 30 of ink (C-135 §2).
  return <svg className="video-glyph" viewBox="0 0 30 30" aria-hidden="true"><path d="M2.25 0h8.5v30h-8.5zM19.25 0h8.5v30h-8.5z" fill="currentColor" /></svg>
}

/**
 * A video page, drawn as C-135 VideoPage (01 §9, measured from the recording's first seconds, in MakeReady's style):
 * the video full bleed under a gradient into a black band, the current captions in a box at 68.4 %, the presenter row,
 * and the remaining time, scrubber and play button. It plays while half of it is on the stage — autoplay on arrival,
 * a pause at the midline on the way out and a resume on the way back, unless the viewer paused it — and stops on the
 * last frame. `ready: false` draws the processing card and no player (D45). The ⋯ menu offers Captions only when a
 * captions blob was prefetched (D6, D35); the choice is kept on the device.
 */
export function VideoPage({ document, media, captions, muted }: { document: VideoDocument; media: MediaMap; captions: Record<string, string>; muted: boolean }) {
  const { videoId, posterMediaId, presenter } = document.content
  const entry = media[videoId]
  const captionsSrc = captions[videoId]
  const poster = (posterMediaId ? media[posterMediaId]?.url : undefined) ?? entry?.posterUrl
  const avatarUrl = presenter?.avatarMediaId ? media[presenter.avatarMediaId]?.url : undefined
  const playbackUrl = entry?.ready ? entry.playbackUrl : undefined
  const presenterName = presenter?.name?.trim() ?? ''
  const reference = presenter?.subtitle?.trim() ?? ''

  const pageRef = useRef<HTMLDivElement>(null)
  const videoRef = useRef<HTMLVideoElement>(null)
  const trackRef = useRef<HTMLDivElement>(null)
  /** The viewer's own pause, kept across leaving and returning (01 §9). */
  const userPaused = useRef(false)
  const onStage = useRef(false)
  const scrubbing = useRef(false)

  const [menuOpen, setMenuOpen] = useState(false)
  const [captionsOn, setCaptionsOn] = useState(false)
  const [lines, setLines] = useState<string[]>([])
  const [playing, setPlaying] = useState(false)
  const [buffering, setBuffering] = useState(false)
  const [current, setCurrent] = useState(0)
  const [duration, setDuration] = useState<number>(entry?.durationSeconds ?? 0)
  /** The stream wouldn't load (owner walk 2026-12-17: staging's fixture videos 404). The play button tries again. */
  const [failed, setFailed] = useState(false)
  const [attempt, setAttempt] = useState(0)
  const playOnAttach = useRef(false)

  // The device's captions choice, read once mounted (storage isn't there while rendering on the server).
  useEffect(() => { setCaptionsOn(loadCaptionsChoice()) }, [])

  useEffect(() => {
    const video = videoRef.current
    if (!video || !playbackUrl) return undefined
    setFailed(false)
    const detach = attachSource(video, playbackUrl, () => { setFailed(true); setBuffering(false); setPlaying(false) })
    if (playOnAttach.current) {
      playOnAttach.current = false
      video.play()?.catch(() => setPlaying(false))
    }
    return detach
  }, [playbackUrl, attempt])

  // P14: every video starts muted when the app asked for it.
  useEffect(() => { if (videoRef.current) videoRef.current.muted = muted }, [muted, playbackUrl])

  const tryPlay = useCallback(() => {
    const video = videoRef.current
    if (!video || userPaused.current || video.ended) return
    // A browser that refuses to start (no gesture yet, or a host that requires one) leaves the play button showing.
    video.play()?.catch(() => setPlaying(false))
  }, [])

  // The <video> element is the truth: the page mirrors what it reports.
  useEffect(() => {
    const video = videoRef.current
    if (!video) return
    const sync = () => { setCurrent(video.currentTime); if (Number.isFinite(video.duration) && video.duration > 0) setDuration(video.duration) }
    const on = {
      play: () => setPlaying(true),
      pause: () => setPlaying(false),
      playing: () => { setPlaying(true); setBuffering(false) },
      waiting: () => setBuffering(true),
      canplay: () => setBuffering(false),
      timeupdate: sync,
      durationchange: sync,
      loadedmetadata: sync,
      seeked: sync,
      ended: () => { setPlaying(false); sync() },
      // Native HLS: the manifest or a segment wouldn't load.
      error: () => { setFailed(true); setBuffering(false); setPlaying(false) },
    }
    for (const [name, fn] of Object.entries(on)) video.addEventListener(name, fn)
    return () => { for (const [name, fn] of Object.entries(on)) video.removeEventListener(name, fn) }
  }, [playbackUrl])

  // Captions: the browser never draws them; the page reads the current cue into C-135's box.
  useEffect(() => {
    const track = videoRef.current?.textTracks[0]
    if (!track) return
    track.mode = captionsOn ? 'hidden' : 'disabled'
    if (!captionsOn) { setLines([]); return }
    const read = () => {
      const cues = Array.from(track.activeCues ?? []) as VTTCue[]
      setLines(captionLines(cues.map((cue) => cue.text).join('\n')))
    }
    read()
    track.addEventListener('cuechange', read)
    return () => track.removeEventListener('cuechange', read)
  }, [captionsOn, captionsSrc, playbackUrl])

  // 01 §9: autoplay as the page arrives, pause at the midline on the way out, resume at the midline on the way back.
  useEffect(() => {
    const page = pageRef.current
    if (!page || !playbackUrl || typeof IntersectionObserver === 'undefined') return
    const observer = new IntersectionObserver(([seen]) => {
      if (!seen) return
      const now = seen.intersectionRatio >= ON_STAGE
      if (now === onStage.current) return
      onStage.current = now
      if (now) tryPlay()
      else { videoRef.current?.pause(); setMenuOpen(false) }
    }, { threshold: [0, ON_STAGE, 1] })
    observer.observe(page)
    return () => observer.disconnect()
  }, [playbackUrl, tryPlay])

  const togglePlay = () => {
    const video = videoRef.current
    if (!video) return
    // After a failed load the play button tries the stream again, and plays it if it comes.
    if (failed) { userPaused.current = false; playOnAttach.current = true; setFailed(false); setAttempt((n) => n + 1); return }
    if (!video.paused) { userPaused.current = true; video.pause(); return }
    userPaused.current = false
    if (video.ended || (duration > 0 && video.currentTime >= duration - 0.05)) video.currentTime = 0
    video.play()?.catch(() => setPlaying(false))
  }

  const seekTo = (fraction: number) => {
    const video = videoRef.current
    if (!video || !(duration > 0)) return
    video.currentTime = fraction * duration
    setCurrent(video.currentTime)
  }

  const setScrubbing = (on: boolean) => {
    if (scrubbing.current === on) return
    scrubbing.current = on
    window.dispatchEvent(new CustomEvent(SCRUB_EVENT, { detail: on }))
  }

  const seekFromPointer = (clientX: number) => {
    const rect = trackRef.current?.getBoundingClientRect()
    if (rect) seekTo(seekFraction(clientX, rect.left, rect.width))
  }

  // C-135 §2: the band claims the touch — it seeks straight away and never moves the pager.
  const onScrubDown = (e: PointerEvent<HTMLDivElement>) => {
    e.stopPropagation()
    e.currentTarget.setPointerCapture?.(e.pointerId)
    setScrubbing(true)
    seekFromPointer(e.clientX)
  }
  const onScrubMove = (e: PointerEvent<HTMLDivElement>) => { if (scrubbing.current) { e.stopPropagation(); seekFromPointer(e.clientX) } }
  const onScrubEnd = (e: PointerEvent<HTMLDivElement>) => { if (scrubbing.current) { e.stopPropagation(); setScrubbing(false) } }
  const onScrubKey = (e: KeyboardEvent<HTMLDivElement>) => {
    const delta = e.key === 'ArrowRight' || e.key === 'ArrowUp' ? STEP : e.key === 'ArrowLeft' || e.key === 'ArrowDown' ? -STEP : 0
    if (!delta) return
    e.preventDefault()
    e.stopPropagation()
    seekTo(Math.min(1, Math.max(0, progressOf(current, duration) + delta)))
  }

  const toggleCaptions = () => {
    setCaptionsOn((on) => { saveCaptionsChoice(!on); return !on })
    setMenuOpen(false)
  }

  const progress = progressOf(current, duration)
  const remaining = formatRemaining(duration, current)

  return (
    <div ref={pageRef} className="video-page" data-testid="video-page" data-playing={playing}>
      {entry && !entry.ready ? (
        <div className="video-processing" data-testid="video-processing">
          <p className="video-processing-title">Processing</p>
          <p className="video-processing-body">This video will be here shortly.</p>
        </div>
      ) : null}
      {playbackUrl ? (
        <>
          <video ref={videoRef} className="video-player" playsInline preload="auto" muted={muted} poster={poster} data-buffering={buffering}>
            {captionsSrc ? <track kind="captions" srcLang="en" label="Captions" src={captionsSrc} /> : null}
          </video>
          <div className="video-gradient" aria-hidden="true" />
          <div className="video-band" aria-hidden="true" />
          {lines.length > 0 ? (
            <div className="video-captions" data-testid="video-captions" role="note" aria-label={lines.join(' ')}>
              {lines.map((line, i) => <p key={i} className="video-caption-line">{line}</p>)}
            </div>
          ) : null}
          {failed ? (
            <div className="video-error" role="status">This video can’t be played right now.</div>
          ) : null}
          {buffering && !failed ? (
            <div className="video-spinner" role="status" aria-label="Buffering"><span className="video-spinner-ring" aria-hidden="true" /></div>
          ) : null}
          <div className="video-controls">
            <span className="video-time">{remaining}</span>
            <div
              className="video-scrub"
              role="slider"
              tabIndex={0}
              aria-label="Playback position"
              aria-valuemin={0}
              aria-valuemax={100}
              aria-valuenow={Math.round(progress * 100)}
              aria-valuetext={`${remaining} remaining`}
              onPointerDown={onScrubDown}
              onPointerMove={onScrubMove}
              onPointerUp={onScrubEnd}
              onPointerCancel={onScrubEnd}
              onKeyDown={onScrubKey}
            >
              <div ref={trackRef} className="video-track">
                <div className="video-progress" style={{ width: `${progress * 100}%` }} />
                <div className="video-thumb" style={{ left: `${progress * 100}%` }} />
              </div>
            </div>
            <button type="button" className="video-play" aria-label={playing ? 'Pause' : 'Play'} onClick={togglePlay}>
              {playing ? <PauseGlyph /> : <PlayGlyph />}
            </button>
          </div>
          {captionsSrc ? (
            <div className="video-more">
              <button className="video-more-button" aria-label="More" aria-haspopup="menu" aria-expanded={menuOpen} onClick={() => setMenuOpen((open) => !open)}>⋯</button>
              {menuOpen ? (
                <div className="video-menu" role="menu">
                  <button role="menuitem" className="video-menu-item" onClick={toggleCaptions}>
                    {captionsOn ? 'Captions Off' : 'Captions On'}
                  </button>
                </div>
              ) : null}
            </div>
          ) : null}
        </>
      ) : null}
      {presenterName ? (
        <div className="video-presenter" role="group" aria-label={reference ? `${presenterName}, ${reference}` : presenterName}>
          <span className="video-presenter-avatar" aria-hidden="true">
            {avatarUrl ? <img src={avatarUrl} alt="" /> : <span className="video-presenter-initials">{initials(presenterName)}</span>}
          </span>
          <span className="video-presenter-text" aria-hidden="true">
            <span className="video-presenter-name">{presenterName}</span>
            {reference ? <span className="video-presenter-reference">{reference}</span> : null}
          </span>
        </div>
      ) : null}
    </div>
  )
}
