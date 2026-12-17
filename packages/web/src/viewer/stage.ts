import { browserInset } from '@makeready/viewer-core'

/** P15: wider screens centre a stage this wide. */
export const STAGE_MAX_WIDTH = 440

export type HeightMode = 'browser' | 'full'

/** D7 (owner 2026-12-16): the preview opens full screen; the toggle switches to browser height. */
export const OPENING_MODE: HeightMode = 'full'

export interface ViewportSize {
  width: number
  height: number
}

/**
 * WKWebView shrinks the page's height to the space above the keyboard. While a field is being edited, a height that only
 * shrinks is that keyboard, so the stage keeps its size and the keyboard covers the bottom (owner 2026-12-16); any other
 * change — nothing edited, a taller page, a new width — is taken.
 */
export function keepWhileEditing(prev: ViewportSize, next: ViewportSize, editing: boolean): ViewportSize {
  return editing && next.width === prev.width && next.height < prev.height ? prev : next
}

export function stageWidth(viewportWidth: number): number {
  return Math.min(viewportWidth, STAGE_MAX_WIDTH)
}

/** D7: browser height is the viewport less a phone browser's bars (D38); full is the whole viewport. */
export function stageHeight(input: { viewportWidth: number; viewportHeight: number; mode: HeightMode }): number {
  const { viewportWidth, viewportHeight, mode } = input
  if (mode === 'full') return viewportHeight
  return Math.max(0, viewportHeight - browserInset(stageWidth(viewportWidth)))
}

/** `02` §4: the reference canvas's height, the clear band under the top chrome (T) and the end space below the content (B), in wu. */
export const REFERENCE_HEIGHT = 956
export const TOP_INSET = 107
export const END_SPACE = 85

/**
 * P6, `02` §4 "scale to fit": a canvas composition that fits the reference band but not the viewport scales down whole, by
 * `(viewport - T - B) / (956u - T - B)`, about (W/2, T). Anything else is 1: a composition that fits, one taller than the
 * reference band (it scrolls, unscaled) and every flow page. `contentHeight` and `viewportHeight` are px; `unit` is px per wu.
 */
export function stageScale(input: { kind: 'canvas' | 'flow'; contentHeight: number; viewportHeight: number; unit: number }): number {
  if (input.kind === 'flow') return 1
  const { contentHeight, viewportHeight, unit } = input
  const top = TOP_INSET * unit
  const bottom = END_SPACE * unit
  const fits = contentHeight <= viewportHeight - top - bottom
  const fitsReference = contentHeight <= REFERENCE_HEIGHT * unit - top - bottom
  if (fits || !fitsReference) return 1
  return (viewportHeight - top - bottom) / (REFERENCE_HEIGHT * unit - top - bottom)
}
