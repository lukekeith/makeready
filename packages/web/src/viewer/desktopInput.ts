/** Pure helpers behind the Pager's desktop paging (D9): the wheel delta normaliser, the lift velocity and the key filter. */

export const WHEEL_IDLE_MS = 120
export const WHEEL_VELOCITY_WINDOW_MS = 80
export const WHEEL_COMMIT_PX = 60
export const KEY_SCROLL_FRACTION = 0.8
export const TURN_VELOCITY_STAGES = 3

export const interactive = 'button, a, input, textarea, select'
export const editable = 'textarea, input, [contenteditable]'

const LINE_PX = 16

/** A wheel event's vertical delta in pixels, or null for a pinch (`ctrlKey`) or a horizontal wheel. */
export function wheelDeltaPx(
  e: { deltaX: number; deltaY: number; deltaMode: number; ctrlKey: boolean },
  height: number,
): number | null {
  if (e.ctrlKey || Math.abs(e.deltaX) > Math.abs(e.deltaY)) return null
  if (e.deltaMode === 1) return e.deltaY * LINE_PX
  if (e.deltaMode === 2) return e.deltaY * height
  return e.deltaY
}

/**
 * The velocity (px/s) to lift a wheel gesture with: a committed turn, or the measured one over the last 80 ms. A page's
 * own scroll (`owner` is 'inner') lifts with 0: the OS has already delivered its inertia in the wheel deltas, so a
 * second one would fling the page, where D9 has a long page scroll first "exactly as a drag".
 */
export function wheelLiftVelocity(owner: string, sum: number, samples: { t: number; delta: number }[], height: number): number {
  if (owner === 'inner') return 0
  if (Math.abs(sum) > WHEEL_COMMIT_PX) return Math.sign(sum) * TURN_VELOCITY_STAGES * height
  const last = samples[samples.length - 1]
  if (!last) return 0
  const recent = samples.filter((s) => s.t >= last.t - WHEEL_VELOCITY_WINDOW_MS)
  const span = last.t - recent[0].t
  if (span === 0) return 0
  return (recent.reduce((total, s) => total + s.delta, 0) / span) * 1000
}

/** Which way a keydown pages, or null when the key is not the Pager's to handle. */
export function keyDirection(e: {
  key: string
  shiftKey: boolean
  metaKey: boolean
  ctrlKey: boolean
  altKey: boolean
  repeat: boolean
  isComposing: boolean
  target: EventTarget | null
}): 'next' | 'previous' | null {
  if (e.repeat || e.metaKey || e.ctrlKey || e.altKey || e.isComposing) return null
  if (e.target instanceof Element && e.target.matches(`${interactive}, ${editable}, video`)) return null
  switch (e.key) {
    case 'ArrowDown':
    case 'ArrowRight':
    case 'PageDown':
      return 'next'
    case 'ArrowUp':
    case 'ArrowLeft':
    case 'PageUp':
      return 'previous'
    case ' ':
      return e.shiftKey ? 'previous' : 'next'
    default:
      return null
  }
}

/** The engine call for a key: a step through a long page not yet at its end, otherwise a page turn. */
export function keyGesture(
  direction: 'next' | 'previous',
  thumb: number | null,
  height: number,
): { move: number; lift: number } {
  const sign = direction === 'next' ? 1 : -1
  const scrolls = thumb !== null && (direction === 'next' ? thumb < 0.999 : thumb > 0.001)
  return scrolls
    ? { move: sign * KEY_SCROLL_FRACTION * height, lift: 0 }
    : { move: sign, lift: sign * TURN_VELOCITY_STAGES * height }
}
