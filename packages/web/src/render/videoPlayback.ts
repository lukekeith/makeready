/**
 * C-135 VideoPage's playback values, as the page shows them (01 §9): the remaining time counting down, the position
 * as a 0…1 fraction, a seek from where the finger is, the current cue's lines, and the captions choice kept on the
 * device. Pure, so the page stays a thin binding of a <video> element to C-135's look.
 */

/** Remaining time as C-135 shows it (`1:47`): whole seconds rounded up, so it reads 0:00 only at the end. */
export function formatRemaining(durationSeconds: number, currentSeconds: number): string {
  const total = Number.isFinite(durationSeconds) && durationSeconds > 0 ? durationSeconds : 0
  const at = Number.isFinite(currentSeconds) && currentSeconds > 0 ? currentSeconds : 0
  const left = Math.max(0, Math.ceil(total - at - 1e-6))
  return `${Math.floor(left / 60)}:${String(left % 60).padStart(2, '0')}`
}

/** The playback position, 0 to 1; 0 while the length is unknown. */
export function progressOf(currentSeconds: number, durationSeconds: number): number {
  if (!Number.isFinite(durationSeconds) || durationSeconds <= 0 || !Number.isFinite(currentSeconds)) return 0
  return Math.min(1, Math.max(0, currentSeconds / durationSeconds))
}

/** C-135 §2: a touch anywhere on the scrubber band seeks straight to the finger, clamped to the track. */
export function seekFraction(clientX: number, trackLeft: number, trackWidth: number): number {
  if (trackWidth <= 0) return 0
  return Math.min(1, Math.max(0, (clientX - trackLeft) / trackWidth))
}

/** The current cue's lines for the caption box: VTT tags stripped, blank lines dropped, at most two (C-135 §2). */
export function captionLines(cueText: string): string[] {
  return cueText
    .replace(/<[^>]+>/g, '')
    .split(/\r?\n/)
    .map((line) => line.trim())
    .filter(Boolean)
    .slice(0, 2)
}

const CAPTIONS_KEY = 'makeready.viewer.captions'

/** 01 §9: captions are off until turned on, and the choice carries to the next video on this device. */
export function loadCaptionsChoice(storage: Pick<Storage, 'getItem'> | undefined = safeStorage()): boolean {
  try {
    return storage?.getItem(CAPTIONS_KEY) === 'on'
  } catch {
    return false
  }
}

export function saveCaptionsChoice(on: boolean, storage: Pick<Storage, 'setItem'> | undefined = safeStorage()): void {
  try {
    storage?.setItem(CAPTIONS_KEY, on ? 'on' : 'off')
  } catch {
    // Silent: a private window or blocked storage keeps the choice for this page only.
  }
}

function safeStorage(): Storage | undefined {
  try {
    return typeof window === 'undefined' ? undefined : window.localStorage
  } catch {
    return undefined
  }
}

/** The event the page sends while a scrub runs, so the pager keeps the rail hidden (C-135 §4 `onScrubbingChange`). */
export const SCRUB_EVENT = 'viewer-scrub'
