import { describe, expect, it } from 'vitest'
import { railPosition } from './Rail'

// The rail counts the lesson's activities, not the end page (owner 2026-12-16: "not accurate for each activity"), and
// follows the stack as it moves rather than jumping when the active page changes.
describe('railPosition', () => {
  const stage = { height: 800, railPages: 5 }

  it('is the anchor page at rest', () => {
    expect(railPosition({ ...stage, anchor: 3, drag: 0 })).toEqual({ position: 3, fade: 1 })
  })

  it('follows the stack between pages', () => {
    expect(railPosition({ ...stage, anchor: 1, drag: 200 }).position).toBe(1.25)
    expect(railPosition({ ...stage, anchor: 2, drag: -400 }).position).toBe(1.5)
  })

  it('holds on the last activity and fades out as the end page comes in', () => {
    expect(railPosition({ ...stage, anchor: 4, drag: 400 })).toEqual({ position: 4, fade: 0.5 })
    expect(railPosition({ ...stage, anchor: 5, drag: 0 })).toEqual({ position: 4, fade: 0 })
  })

  it('never goes above the first page', () => {
    expect(railPosition({ ...stage, anchor: 0, drag: -300 })).toEqual({ position: 0, fade: 1 })
  })
})
