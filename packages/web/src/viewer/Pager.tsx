import { createEngine, type Engine } from '@makeready/viewer-core'
import { useCallback, useLayoutEffect, useRef, useState, type ReactNode } from 'react'
import { Rail } from './Rail'

export interface PagerPage {
  key: string
  content: ReactNode
  /** The page's laid-out height; omitted, it is one stage tall. A taller page scrolls inside the pager (`inner`). */
  height?: number
}

const railHideAfterMs = 1500
const idleFrames = 8
const velocityWindowMs = 80
const interactive = 'button, a, input, textarea, select'

/**
 * The hand-built pager. `createEngine` owns every position; this component only feeds it pointer events and clock
 * ticks and writes the result straight to the pages' `transform`, outside React: a drag never re-renders anything.
 * React state changes only when the active page does (the rail's window).
 */
export function Pager({ width, height, pages }: { width: number; height: number; pages: PagerPage[] }) {
  const stageRef = useRef<HTMLDivElement>(null)
  const railRef = useRef<HTMLDivElement>(null)
  const pageEls = useRef<(HTMLDivElement | null)[]>([])
  const engineRef = useRef<Engine | null>(null)
  const frameRef = useRef<number | null>(null)
  const railTimer = useRef<ReturnType<typeof setTimeout> | null>(null)
  const samples = useRef<{ t: number; y: number }[]>([])
  const lastY = useRef(0)
  const dragging = useRef(false)
  const [active, setActive] = useState(0)
  const heights = pages.map((p) => p.height ?? height)
  const heightsKey = heights.join(',')

  const paint = useCallback(() => {
    const engine = engineRef.current
    const stage = stageRef.current
    if (!engine || !stage) return
    const s = engine.state()
    pageEls.current.forEach((el, i) => {
      if (!el) return
      const near = Math.abs(i - s.anchor) <= 1
      el.style.visibility = near ? 'visible' : 'hidden'
      const y = (i - s.anchor) * height - s.drag - (s.inner[i] ?? 0) - (i === s.anchor ? s.overshoot : 0)
      el.style.transform = `translate3d(0, ${y}px, 0)`
    })
    setActive((prev) => (prev === s.activeIndex ? prev : s.activeIndex))
    const thumb = engine.thumb()
    const rail = railRef.current
    if (rail) {
      rail.dataset.thumb = thumb === null ? 'false' : 'true'
      rail.style.setProperty('--rail-thumb', String(thumb ?? 0))
    }
  }, [height])

  const showRail = useCallback(() => {
    const rail = railRef.current
    if (!rail) return
    rail.dataset.visible = 'true'
    if (railTimer.current) clearTimeout(railTimer.current)
    railTimer.current = setTimeout(() => { rail.dataset.visible = 'false' }, railHideAfterMs)
  }, [])

  const stop = useCallback(() => {
    if (frameRef.current !== null) cancelAnimationFrame(frameRef.current)
    frameRef.current = null
  }, [])

  /** Runs the clock after a lift until the engine has been still for a few frames. */
  const run = useCallback(() => {
    stop()
    let previous = performance.now()
    let still = 0
    const frame = (now: number) => {
      const engine = engineRef.current
      if (!engine) return
      const before = JSON.stringify(engine.state())
      engine.tick(now - previous)
      previous = now
      paint()
      showRail()
      const s = engine.state()
      still = !s.settling && s.owner === 'none' && s.overshoot === 0 && JSON.stringify(s) === before ? still + 1 : 0
      if (still >= idleFrames) {
        frameRef.current = null
        stageRef.current?.setAttribute('data-settled', 'true')
        return
      }
      frameRef.current = requestAnimationFrame(frame)
    }
    frameRef.current = requestAnimationFrame(frame)
  }, [paint, showRail, stop])

  // A new stage height (the D7 toggle, a rotation) or new page heights rebuild the engine on the page the reader is on.
  useLayoutEffect(() => {
    const anchor = Math.min(engineRef.current?.state().activeIndex ?? 0, pages.length - 1)
    stop()
    engineRef.current = createEngine({ viewportHeight: height, pageHeights: heights, anchor })
    stageRef.current?.setAttribute('data-settled', 'true')
    paint()
    return stop
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [height, heightsKey, paint, stop])

  const onPointerDown = (e: React.PointerEvent) => {
    if (e.button !== 0 || !engineRef.current) return
    // A control keeps its own press: capturing the pointer would retarget its click to the stage.
    if ((e.target as Element).closest(interactive)) return
    stageRef.current?.setPointerCapture(e.pointerId)
    stop()
    engineRef.current.begin()
    dragging.current = true
    lastY.current = e.clientY
    samples.current = [{ t: e.timeStamp, y: e.clientY }]
    stageRef.current?.setAttribute('data-settled', 'false')
  }

  const onPointerMove = (e: React.PointerEvent) => {
    if (!dragging.current || !engineRef.current) return
    engineRef.current.move(lastY.current - e.clientY)
    lastY.current = e.clientY
    samples.current = [...samples.current.filter((s) => e.timeStamp - s.t <= velocityWindowMs), { t: e.timeStamp, y: e.clientY }]
    paint()
    showRail()
  }

  const onPointerEnd = (e: React.PointerEvent) => {
    if (!dragging.current || !engineRef.current) return
    dragging.current = false
    const first = samples.current[0]
    const span = e.timeStamp - first.t
    const velocity = span > 0 ? ((first.y - e.clientY) / span) * 1000 : 0
    engineRef.current.lift(velocity)
    run()
  }

  return (
    <div
      ref={stageRef}
      className="stage"
      data-testid="stage"
      data-settled="true"
      style={{ width, height }}
      onPointerDown={onPointerDown}
      onPointerMove={onPointerMove}
      onPointerUp={onPointerEnd}
      onPointerCancel={onPointerEnd}
    >
      {pages.map((page, i) => (
        <div key={page.key} ref={(el) => { pageEls.current[i] = el }} className="pager-page" style={{ height: heights[i] }}>
          {page.content}
        </div>
      ))}
      <Rail ref={railRef} active={active} pageCount={pages.length} />
    </div>
  )
}
