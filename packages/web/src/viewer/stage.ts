import { browserInset } from '@makeready/viewer-core'

/** P15: wider screens centre a stage this wide. */
export const STAGE_MAX_WIDTH = 440

export type HeightMode = 'browser' | 'full'

export function stageWidth(viewportWidth: number): number {
  return Math.min(viewportWidth, STAGE_MAX_WIDTH)
}

/** D7: browser height is the viewport less a phone browser's bars (D38); full is the whole viewport. */
export function stageHeight(input: { viewportWidth: number; viewportHeight: number; mode: HeightMode }): number {
  const { viewportWidth, viewportHeight, mode } = input
  if (mode === 'full') return viewportHeight
  return Math.max(0, viewportHeight - browserInset(stageWidth(viewportWidth)))
}

/** P6: a canvas page too tall for the viewport scales down whole; a flow page takes the viewport as its minimum and never scales. */
export function stageScale(input: { pageHeight: number; viewportHeight: number; kind: 'canvas' | 'flow' }): number {
  if (input.kind === 'flow' || input.pageHeight <= input.viewportHeight) return 1
  return input.viewportHeight / input.pageHeight
}
