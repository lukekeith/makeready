import { describe, expect, it } from 'vitest'
import { cssUrl, gradientAt, markTone, parseColour, parseLinearGradient } from './ground'

// The rail has no pill behind it (owner 2026-12-16): its marks are white or black, whichever contrasts more with the
// page behind them.
describe('markTone', () => {
  it('draws white marks on dark grounds and black marks on light ones', () => {
    expect(markTone([13, 16, 26])).toBe('light') // the app's background
    expect(markTone([23, 74, 69])).toBe('light') // the write page's green
    expect(markTone([244, 239, 227])).toBe('dark') // cream paper
    expect(markTone([255, 255, 255])).toBe('dark')
  })

  it('picks whichever contrasts more on a middle grey', () => {
    expect(markTone([128, 128, 128])).toBe('dark')
    expect(markTone([90, 90, 90])).toBe('light')
  })
})

describe('parseColour', () => {
  it('reads hex, rgb and rgba', () => {
    expect(parseColour('#3a5f8c')).toEqual([58, 95, 140, 1])
    expect(parseColour('#fff')).toEqual([255, 255, 255, 1])
    expect(parseColour('rgb(1, 2, 3)')).toEqual([1, 2, 3, 1])
    expect(parseColour('rgba(0, 0, 0, 0.6)')).toEqual([0, 0, 0, 0.6])
  })

  it('leaves anything else to the browser', () => {
    expect(parseColour('oklch(0.2 0.02 260)')).toBeNull()
  })
})

describe('linear gradients', () => {
  it('reads a top-to-bottom gradient as the browser reports it', () => {
    expect(parseLinearGradient('linear-gradient(rgba(0, 0, 0, 0) 0%, rgba(0, 0, 0, 0.6) 100%)')).toEqual([
      { colour: 'rgba(0, 0, 0, 0)', at: 0 },
      { colour: 'rgba(0, 0, 0, 0.6)', at: 1 },
    ])
    expect(parseLinearGradient('linear-gradient(to bottom, rgb(1, 2, 3) 40%, rgb(4, 5, 6) 80%)')?.map((s) => s.at)).toEqual([0.4, 0.8])
  })

  it('spreads stops with no position evenly', () => {
    expect(parseLinearGradient('linear-gradient(rgb(0, 0, 0), rgb(9, 9, 9), rgb(255, 255, 255))')?.map((s) => s.at)).toEqual([0, 0.5, 1])
  })

  it('declines a gradient in another direction, a radial one and a repeating one', () => {
    expect(parseLinearGradient('linear-gradient(to right, rgb(0, 0, 0), rgb(9, 9, 9))')).toBeNull()
    expect(parseLinearGradient('radial-gradient(circle, rgb(0, 0, 0), transparent)')).toBeNull()
    expect(parseLinearGradient('repeating-linear-gradient(rgb(0, 0, 0) 0px, rgb(9, 9, 9) 2px)')).toBeNull()
  })

  it('interpolates the colour at a point', () => {
    const stops = [{ colour: [0, 0, 0, 0] as const, at: 0 }, { colour: [0, 0, 0, 0.6] as const, at: 1 }]
    expect(gradientAt(stops, 0.5)).toEqual([0, 0, 0, 0.3])
    expect(gradientAt(stops, -1)).toEqual([0, 0, 0, 0])
    expect(gradientAt(stops, 2)).toEqual([0, 0, 0, 0.6])
  })
})

describe('cssUrl', () => {
  it('reads the url of a background image', () => {
    expect(cssUrl('url("https://images.test/a.jpg")')).toBe('https://images.test/a.jpg')
    expect(cssUrl('none')).toBeNull()
  })
})
