import { browserInset } from '@makeready/viewer-core'
import { describe, expect, it } from 'vitest'
import { keepWhileEditing, OPENING_MODE, stageHeight, stageScale, stageWidth } from './stage'

describe('the opening height (D7, owner 2026-12-16)', () => {
  it('opens full screen; the toggle switches to browser height', () => {
    expect(OPENING_MODE).toBe('full')
  })
})

describe('stageScale (02 §4, scale to fit)', () => {
  const u = 1 // a 440-wide stage; T = 107, B = 85, reference 956
  const band = 956 - 107 - 85 // 764

  it('is 1 when the composition fits the viewport', () => {
    expect(stageScale({ kind: 'canvas', contentHeight: 600, viewportHeight: 956, unit: u })).toBe(1)
    expect(stageScale({ kind: 'canvas', contentHeight: 500, viewportHeight: 760, unit: u })).toBe(1)
  })

  it('fits the reference band but not the viewport: the exact form (vh - T - B) / (956u - T - B)', () => {
    expect(stageScale({ kind: 'canvas', contentHeight: 700, viewportHeight: 700, unit: u })).toBeCloseTo((700 - 107 - 85) / band)
    expect(stageScale({ kind: 'canvas', contentHeight: band, viewportHeight: 760, unit: u })).toBeCloseTo((760 - 192) / band)
    // the unit scales every term together
    expect(stageScale({ kind: 'canvas', contentHeight: band * 0.5, viewportHeight: 380, unit: 0.5 })).toBeCloseTo((380 - 96) / (478 - 96))
  })

  it('taller than the reference band is not scaled: it scrolls', () => {
    expect(stageScale({ kind: 'canvas', contentHeight: band + 1, viewportHeight: 700, unit: u })).toBe(1)
  })

  it('a flow page never scales', () => {
    expect(stageScale({ kind: 'flow', contentHeight: 600, viewportHeight: 500, unit: u })).toBe(1)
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

// WKWebView shrinks the page's height to the space above the keyboard; the stage keeps its height while a field is
// edited, so the keyboard covers the bottom instead of the viewer re-laying out (owner 2026-12-16).
describe('keepWhileEditing', () => {
  const full = { width: 440, height: 956 }
  it('keeps the height when the keyboard takes it while a field is edited', () => {
    expect(keepWhileEditing(full, { width: 440, height: 568 }, true)).toBe(full)
  })
  it('takes the new size when nothing is being edited, when the page grows, or when the width changes', () => {
    expect(keepWhileEditing(full, { width: 440, height: 568 }, false)).toEqual({ width: 440, height: 568 })
    expect(keepWhileEditing({ width: 440, height: 568 }, full, true)).toEqual(full)
    expect(keepWhileEditing(full, { width: 956, height: 300 }, true)).toEqual({ width: 956, height: 300 })
  })
})
