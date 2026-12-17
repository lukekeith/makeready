import { RAIL_GEOMETRY, railSlots } from '@makeready/viewer-core'
import { forwardRef } from 'react'
import type { Tone } from './ground'

/** At most five slots, plus the one entering while the window slides (C-133 §2). */
const SLOT_ELEMENTS = RAIL_GEOMETRY.maxSlots + 1

/** C-133 §2: the rail's vertical centre sits 81 % down the stage, its right edge 28 in. */
export const RAIL_CENTER = 0.81
export const RAIL_RIGHT = 28

/**
 * Where the rail's capsule is: the stack's own position (`anchor + drag / height`, so it follows the finger and the
 * settle), over the lesson's activities only. Past the last activity it holds there while the end page comes in, and
 * `fade` takes the rail out with it.
 */
export function railPosition(input: { anchor: number; drag: number; height: number; railPages: number }): { position: number; fade: number } {
  const last = Math.max(input.railPages - 1, 0)
  const stack = Math.max(input.anchor + (input.height > 0 ? input.drag / input.height : 0), 0)
  return { position: Math.min(stack, last), fade: Math.min(Math.max(1 - (stack - last), 0), 1) }
}

/**
 * The grounds behind the rail: the tone for the page under its top and the page under its bottom, and where the edge
 * between those pages crosses it (px down the rail), or null when one page is behind all of it.
 */
export interface RailGround {
  upper: Tone
  lower: Tone
  edge: number | null
}

/**
 * Paints the rail for one frame, outside React like the pages. It is drawn twice, a layer per tone: the first in the
 * colour of the page under the rail's top, the second — shown only while a page edge crosses the rail and the two pages
 * differ — in the lower page's colour, each clipped at that edge. Every slot's place, size and paint is `railSlots`; the
 * thumb sits on the capsule while the stack is at rest on a page that scrolls (C-133 §2 Thumb).
 */
export function paintRail(rail: HTMLElement, input: { position: number; fade: number; railPages: number; thumb: number | null; ground: RailGround }): void {
  const slots = railSlots({ position: input.position, pageCount: input.railPages })
  const { upper, lower, edge } = input.ground
  const split = edge !== null && upper !== lower
  const atRest = Math.abs(input.position - Math.round(input.position)) < 1e-3
  const capsule = slots.find((s) => s.distance === 0)
  rail.querySelectorAll<HTMLElement>('.rail-layer').forEach((layer, li) => {
    const shown = li === 0 || split
    layer.dataset.tone = li === 0 ? upper : lower
    layer.dataset.shown = String(shown)
    layer.style.visibility = shown ? 'visible' : 'hidden'
    if (!shown) return
    const cut = Math.min(Math.max(edge ?? 0, 0), RAIL_GEOMETRY.pillHeight)
    layer.style.clipPath = !split ? 'none' : li === 0 ? `inset(0 0 ${RAIL_GEOMETRY.pillHeight - cut}px 0)` : `inset(${cut}px 0 0 0)`
    layer.querySelectorAll<HTMLElement>('.rail-slot').forEach((el, i) => {
      const slot = slots[i]
      if (!slot) {
        el.style.opacity = '0'
        return
      }
      el.style.width = `${slot.width}px`
      el.style.height = `${slot.height}px`
      el.style.transform = `translate3d(${-slot.width / 2}px, ${slot.centerY - slot.height / 2}px, 0)`
      el.style.opacity = String(slot.opacity)
    })
    const thumb = layer.querySelector<HTMLElement>('.rail-thumb')
    if (thumb && capsule && atRest && input.thumb !== null) {
      layer.dataset.thumb = 'true'
      thumb.style.top = `${capsule.centerY - capsule.height / 2 + 2 + Math.min(Math.max(input.thumb, 0), 1) * 16}px`
    } else {
      layer.dataset.thumb = 'false'
    }
  })
  rail.style.opacity = String(input.fade)
}

/** 01 §8's position indicator (C-133). Indicator only: it takes no touches. The pager paints it every frame (`paintRail`). */
export const Rail = forwardRef<HTMLDivElement>(function Rail(_, ref) {
  return (
    <div ref={ref} className="rail" data-testid="rail" data-active="0" data-idle="false" aria-hidden="true">
      {[0, 1].map((layer) => (
        <div key={layer} className="rail-layer" data-testid="rail-layer" data-tone="light" data-shown={layer === 0 ? 'true' : 'false'} data-thumb="false">
          {Array.from({ length: SLOT_ELEMENTS }, (_, i) => (
            <span key={i} className="rail-slot" />
          ))}
          <span className="rail-thumb" />
        </div>
      ))}
    </div>
  )
})
