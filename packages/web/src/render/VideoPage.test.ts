import { readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { createElement } from 'react'
import { renderToStaticMarkup } from 'react-dom/server'
import { describe, expect, it } from 'vitest'
import { VideoPage, type VideoDocument } from './VideoPage'
import { captionLines, formatRemaining, loadCaptionsChoice, progressOf, saveCaptionsChoice, seekFraction } from './videoPlayback'

const css = readFileSync(join(dirname(fileURLToPath(import.meta.url)), '../viewer/viewer.css'), 'utf8')

function rule(selector: string): string {
  const match = css.match(new RegExp(`(^|\\n)${selector.replace(/[.[\]'=()+*]/g, '\\$&')}\\s*\\{([^}]*)\\}`))
  if (!match) throw new Error(`no ${selector} rule in viewer.css`)
  return match[2]
}

const media = {
  'video-1': { url: '/v.m3u8', kind: 'video', ready: true, playbackUrl: '/v.m3u8', posterUrl: '/poster.jpg', durationSeconds: 107 },
  'avatar-1': { url: '/sam.jpg', kind: 'image' },
} as any

function draw(content: Partial<VideoDocument['content']> = {}, extra: { captions?: Record<string, string>; media?: any } = {}): string {
  const document: VideoDocument = {
    content: { videoId: 'video-1', presenter: { name: 'Pastor Sam', subtitle: 'Luke 15:4', avatarMediaId: 'avatar-1' }, ...content },
  }
  return renderToStaticMarkup(createElement(VideoPage, { document, media: extra.media ?? media, captions: extra.captions ?? {}, muted: false }))
}

describe('the playback values (C-135 §4)', () => {
  it('shows the remaining time counting down, rounded up, 0:00 only at the end', () => {
    expect(formatRemaining(107, 0)).toBe('1:47')
    expect(formatRemaining(107, 0.4)).toBe('1:47')
    expect(formatRemaining(107, 106.2)).toBe('0:01')
    expect(formatRemaining(107, 107)).toBe('0:00')
    expect(formatRemaining(Number.NaN, 3)).toBe('0:00')
  })

  it('gives the position as 0 to 1, 0 while the length is unknown', () => {
    expect(progressOf(10.7, 107)).toBeCloseTo(0.1)
    expect(progressOf(200, 107)).toBe(1)
    expect(progressOf(5, 0)).toBe(0)
  })

  it('seeks straight to the finger on the track, clamped', () => {
    expect(seekFraction(52 + 165, 52, 330)).toBeCloseTo(0.5)
    expect(seekFraction(10, 52, 330)).toBe(0)
    expect(seekFraction(500, 52, 330)).toBe(1)
  })

  it('takes a cue\'s first two lines, tags stripped', () => {
    expect(captionLines('<i>and he went</i>\nlooking for it\nuntil he found it')).toEqual(['and he went', 'looking for it'])
    expect(captionLines('  \n')).toEqual([])
  })

  it('keeps the captions choice on the device, off by default, and survives blocked storage', () => {
    const store = new Map<string, string>()
    const storage = { getItem: (k: string) => store.get(k) ?? null, setItem: (k: string, v: string) => void store.set(k, v) }
    expect(loadCaptionsChoice(storage)).toBe(false)
    saveCaptionsChoice(true, storage)
    expect(loadCaptionsChoice(storage)).toBe(true)
    const blocked = { getItem: () => { throw new Error('blocked') }, setItem: () => { throw new Error('blocked') } }
    expect(loadCaptionsChoice(blocked)).toBe(false)
    expect(() => saveCaptionsChoice(true, blocked)).not.toThrow()
  })
})

// Owner 2026-12-17: the web video page is C-135 VideoPage (01 §9, the recording's first seconds) in MakeReady's style.
describe('the video page (C-135)', () => {
  it('draws the video full bleed with no browser controls, under the gradient and band', () => {
    const out = draw()
    expect(out).toContain('class="video-player"')
    expect(out).not.toMatch(/<video[^>]*\scontrols/)
    expect(out).toContain('class="video-gradient"')
    expect(out).toContain('class="video-band"')
    expect(out).toContain('poster="/poster.jpg"')
  })

  it('draws the presenter row: the ringed photo, the name and the reference, no Follow', () => {
    const out = draw()
    expect(out).toMatch(/class="video-presenter-avatar"[^>]*>.*<img[^>]*src="\/sam.jpg"/)
    expect(out).toContain('>Pastor Sam<')
    expect(out).toContain('>Luke 15:4<')
    expect(out).toContain('aria-label="Pastor Sam, Luke 15:4"')
    expect(out).not.toMatch(/Follow/)
  })

  it('falls back to the initials when the presenter has no photo', () => {
    expect(draw({ presenter: { name: 'Pastor Sam' } })).toMatch(/class="video-presenter-initials"[^>]*>PS</)
  })

  it('draws the control row: remaining time, the scrubber and the play button', () => {
    const out = draw()
    expect(out).toContain('class="video-time">1:47<')
    expect(out).toMatch(/role="slider"[^>]*aria-label="Playback position"/)
    expect(out).toContain('aria-valuetext="1:47 remaining"')
    expect(out).toContain('aria-label="Play"')
  })

  it('shows no caption box while captions are off', () => {
    expect(draw({}, { captions: { 'video-1': 'blob:x' } })).not.toContain('class="video-captions"')
  })

  it('keeps the processing card for a video that is not ready', () => {
    const out = draw({}, { media: { 'video-1': { url: '', kind: 'video', ready: false } } })
    expect(out).toContain('data-testid="video-processing"')
    expect(out).not.toContain('class="video-player"')
  })

  it('is laid out as C-135 measures it', () => {
    expect(rule('.video-page')).toContain('background: var(--color-black-100)')
    expect(rule('.video-player')).toContain('object-fit: cover')
    expect(rule('.video-player')).toContain('pointer-events: none')
    expect(rule('.video-band')).toContain('height: calc(env(safe-area-inset-bottom, 0px) + 140px)')
    expect(rule('.video-gradient')).toContain('height: 25%')
    const box = rule('.video-captions')
    expect(box).toContain('top: 68.4%')
    expect(box).toContain('background: var(--color-black-50)')
    expect(box).toContain('border-radius: var(--radius-card-sm)')
    expect(box).toContain('padding: 1px 9px')
    expect(rule('.video-caption-line')).toContain('19px/29px')
    expect(rule('.video-caption-line + .video-caption-line')).toContain('color: var(--color-white-80)')
    expect(rule('.video-presenter')).toContain('bottom: calc(env(safe-area-inset-bottom, 0px) + 74px)')
    expect(rule('.video-presenter-avatar')).toContain('border: 2px solid var(--color-white-100)')
    expect(rule('.video-presenter-name')).toContain('font: var(--type-callout-bold)')
    expect(rule('.video-presenter-reference')).toContain('font: var(--type-byline)')
    expect(rule('.video-controls')).toContain('bottom: calc(env(safe-area-inset-bottom, 0px) + 22px)')
    expect(rule('.video-time')).toContain('font-variant-numeric: tabular-nums')
    expect(rule('.video-track')).toContain('height: 6px')
    expect(rule('.video-track')).toContain('background: var(--color-white-50)')
    expect(rule('.video-thumb')).toContain('width: 8px')
    expect(rule('.video-play')).toContain('width: 44px')
  })
})
