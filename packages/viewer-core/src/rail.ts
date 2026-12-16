/** Which pages the rail shows: a window of at most five that contains the active page (01 section 8). */
export function railWindow(input: { active: number; pageCount: number }): { start: number; slots: number } {
  const { active, pageCount } = input
  const slots = Math.min(5, Math.max(0, pageCount))
  const start = Math.min(Math.max(active - 2, 0), pageCount - slots)
  return { start: Math.max(0, start), slots }
}
