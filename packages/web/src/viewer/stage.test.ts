import { browserInset } from '@makeready/viewer-core'
import { describe, expect, it } from 'vitest'
import { stageHeight, stageScale, stageWidth } from './stage'

describe('stageScale', () => {
  it('a canvas page taller than the viewport scales; a flow page does not', () => {
    expect(stageScale({ pageHeight: 956, viewportHeight: 700, kind: 'canvas' })).toBeCloseTo(700 / 956)
    expect(stageScale({ pageHeight: 956, viewportHeight: 700, kind: 'flow' })).toBe(1)
  })

  it('a canvas page that fits the viewport is not scaled up', () => {
    expect(stageScale({ pageHeight: 956, viewportHeight: 1200, kind: 'canvas' })).toBe(1)
  })
})

describe('stageWidth', () => {
  it('is the viewport on a phone and a centred 440 on anything wider (P15)', () => {
    expect(stageWidth(393)).toBe(393)
    expect(stageWidth(1280)).toBe(440)
  })
})

describe('stageHeight', () => {
  it('browser height is the viewport minus the inset for the stage width; full is the viewport (D7)', () => {
    expect(stageHeight({ viewportWidth: 393, viewportHeight: 852, mode: 'full' })).toBe(852)
    expect(stageHeight({ viewportWidth: 393, viewportHeight: 852, mode: 'browser' })).toBe(852 - browserInset(393))
  })
})

describe('browserInset', () => {
  it('is larger for wider stages and positive at each measured width (D38)', () => {
    expect(browserInset(375)).toBe(148)
    expect(browserInset(393)).toBe(157)
    expect(browserInset(440)).toBe(160)
  })

  it('uses the nearest measured width for any other', () => {
    expect(browserInset(390)).toBe(157)
    expect(browserInset(430)).toBe(160)
  })
})
