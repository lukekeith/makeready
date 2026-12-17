import { describe, expect, it } from 'vitest'
import { railSlots, railWindow } from '../rail'

const near = (x: number) => Math.round(x * 1000) / 1000

// C-133 §2 (ActivityRail.swift): a 23 × 88 pill; slot heights and paint by distance from the capsule; a 4 pt gap. Every
// mark is 4 wide in the web viewer (owner 2026-12-16), the capsule included.
describe('railSlots (C-133 window, morph and window shift)', () => {
  it('at rest draws the capsule and the tapering dots, centred in the pill', () => {
    const slots = railSlots({ position: 0, pageCount: 5 })
    expect(slots.map((s) => s.page)).toEqual([0, 1, 2, 3, 4])
    expect(slots.map((s) => [s.width, s.height])).toEqual([[4, 28], [4, 7], [4, 6], [4, 5], [4, 4]])
    expect(slots.map((s) => near(s.opacity))).toEqual([1, 0.6, 0.4, 0.3, 0.2])
    // 28 + 7 + 6 + 5 + 4 + 4 gaps of 4 = 66, so the column starts 11 down the 88 pill.
    expect(slots[0].centerY).toBe(11 + 14)
    expect(slots[4].centerY).toBe(88 - 11 - 2)
  })

  it('at rest draws exactly the pages railWindow names', () => {
    for (const pageCount of [1, 3, 5, 8]) {
      for (let active = 0; active < pageCount; active++) {
        const { start, slots } = railWindow({ active, pageCount })
        expect(railSlots({ position: active, pageCount }).map((s) => s.page)).toEqual(Array.from({ length: slots }, (_, i) => start + i))
      }
    }
  })

  it('halfway between two pages the capsule is shared: both slots half capsule, half dot', () => {
    const [a, b] = railSlots({ position: 0.5, pageCount: 5 })
    expect([a.width, a.height, near(a.opacity)]).toEqual([4, 17.5, 0.8])
    expect([b.width, b.height, near(b.opacity)]).toEqual([4, 17.5, 0.8])
  })

  it('slides the window continuously: a sixth slot fades in as another fades out', () => {
    const mid = railSlots({ position: 3.5, pageCount: 8 })
    expect(mid).toHaveLength(6)
    expect(near(mid[0].opacity)).toBeLessThan(near(railSlots({ position: 3, pageCount: 8 })[0].opacity))
    // Just short of a page, every slot is where it will be at rest on that page.
    const before = railSlots({ position: 3.999, pageCount: 8 }).filter((s) => s.opacity > 0.01)
    const at = railSlots({ position: 4, pageCount: 8 })
    for (const slot of before) {
      const same = at.find((s) => s.page === slot.page)!
      expect(Math.abs(slot.centerY - same.centerY)).toBeLessThan(0.05)
      expect(Math.abs(slot.height - same.height)).toBeLessThan(0.05)
    }
  })

  it('clamps a position outside the pages', () => {
    expect(railSlots({ position: -2, pageCount: 4 })).toEqual(railSlots({ position: 0, pageCount: 4 }))
    expect(railSlots({ position: 9, pageCount: 4 })).toEqual(railSlots({ position: 3, pageCount: 4 }))
  })

  it('keeps every slot inside the pill', () => {
    for (let p = 0; p <= 7; p += 0.125) {
      for (const s of railSlots({ position: p, pageCount: 8 })) {
        if (s.opacity < 0.01) continue
        expect(s.centerY - s.height / 2).toBeGreaterThanOrEqual(0)
        expect(s.centerY + s.height / 2).toBeLessThanOrEqual(88)
      }
    }
  })
})
