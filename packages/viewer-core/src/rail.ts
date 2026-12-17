/** Which pages the rail shows: a window of at most five that contains the active page (01 section 8). */
export function railWindow(input: { active: number; pageCount: number }): { start: number; slots: number } {
  const { active, pageCount } = input
  const slots = Math.min(5, Math.max(0, pageCount))
  const start = Math.min(Math.max(active - 2, 0), pageCount - slots)
  return { start: Math.max(0, start), slots }
}

/** C-133 §2's literal geometry (ActivityRail.swift): the pill, the gap, and each slot's size and paint by distance. */
export const RAIL_GEOMETRY = {
  pillWidth: 23,
  pillHeight: 88,
  slotGap: 4,
  maxSlots: 5,
  /**
   * Index 0 is the 4 × 28 capsule; 1...4 are the 7, 6, 5 and 4 tall marks. Every mark is 4 wide with 2 px corners in the
   * web viewer (owner 2026-12-16); C-133's 8 × 28 capsule and round 7…4 dots remain the iPhone's.
   */
  widths: [4, 4, 4, 4, 4],
  heights: [28, 7, 6, 5, 4],
  /** White at these opacities: white100, white60, white40, white30, white20. */
  opacities: [1, 0.6, 0.4, 0.3, 0.2],
} as const

export interface RailSlot {
  /** The page this slot stands for. */
  page: number
  /** Its centre's distance from the pill's top. */
  centerY: number
  width: number
  height: number
  /** White's opacity: by distance, times the slot's weight while the window slides. */
  opacity: number
  /** Its distance from the capsule, in pages. */
  distance: number
}

/** Reads a by-distance table between its entries; past the last entry holds the last value. */
function interpolate(table: readonly number[], distance: number): number {
  const clamped = Math.min(Math.max(distance, 0), table.length - 1)
  const lower = Math.floor(clamped)
  const upper = Math.min(lower + 1, table.length - 1)
  return table[lower] + (table[upper] - table[lower]) * (clamped - lower)
}

/**
 * C-133 §2 Window, Morph and Window shift, as ActivityRail.swift computes them: every slot's place, size and paint with
 * the capsule at `position` (pages, fractional between two). The leaving and entering slots count toward the column by
 * their weight, so the column stays centred and slides rather than jumping when a sixth slot appears.
 */
export function railSlots(input: { position: number; pageCount: number }): RailSlot[] {
  const g = RAIL_GEOMETRY
  const count = Math.max(input.pageCount, 1)
  const position = Math.min(Math.max(input.position, 0), count - 1)
  const slotCount = Math.min(g.maxSlots, count)
  const start = Math.min(Math.max(position - 2, 0), count - slotCount)
  const first = Math.floor(start)
  const fraction = start - first
  const drawn = fraction > 0 ? slotCount + 1 : slotCount

  const sized = Array.from({ length: drawn }, (_, index) => {
    const page = first + index
    const distance = Math.abs(page - position)
    let weight = 1
    if (fraction > 0 && index === 0) weight = 1 - fraction
    if (fraction > 0 && index === drawn - 1) weight = fraction
    return { page, distance, width: interpolate(g.widths, distance), height: interpolate(g.heights, distance), weight }
  })

  const total = sized.reduce((sum, s, i) => sum + (s.height + (i === sized.length - 1 ? 0 : g.slotGap)) * s.weight, 0)
  const leading = sized.length > 0 ? (1 - sized[0].weight) * (sized[0].height + g.slotGap) : 0
  let top = (g.pillHeight - total) / 2 - leading

  return sized.map((s) => {
    const slot: RailSlot = {
      page: s.page,
      centerY: top + s.height / 2,
      width: s.width,
      height: s.height,
      opacity: interpolate(g.opacities, s.distance) * s.weight,
      distance: s.distance,
    }
    top += s.height + g.slotGap
    return slot
  })
}
