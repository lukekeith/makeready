import { createEngine, RAIL_GEOMETRY, type Engine } from '@makeready/viewer-core'
import { useCallback, useEffect, useLayoutEffect, useRef, type ReactNode } from 'react'
import { editable, interactive, keyDirection, keyGesture, WHEEL_IDLE_MS, WHEEL_VELOCITY_WINDOW_MS, wheelDeltaPx, wheelLiftVelocity } from './desktopInput'
import { markTone, sampleGround, type Tone } from './ground'
import { paintRail, Rail, RAIL_CENTER, RAIL_RIGHT, railPosition } from './Rail'
import { SCRUB_EVENT } from '../render/videoPlayback'

export interface PagerPage {
  key: string
  content: ReactNode
  /** The page's laid-out height; omitted, it is one stage tall. A taller page scrolls inside the pager (`inner`). */
  height?: number
}

const idleFrames = 8
/** Owner 2026-12-16: the rail fades out once nothing has moved for this long, and back in at the next touch. */
const railIdleAfterMs = 2000
const velocityWindowMs = 80
/** A touch that moves less than this is a tap, not a swipe. */
const tapSlop = 10

/**
 * The hand-built pager. `createEngine` owns every position; this component only feeds it pointer events and clock
 * ticks and writes the result straight to the pages' `transform`, outside React: a drag never re-renders anything.
 * The rail is painted the same way, from the same state, so it moves with the stack.
 */
export function Pager({ width, height, pages, railPages = pages.length, photoColour = () => undefined }: {
  width: number
  height: number
  pages: PagerPage[]
  /** How many of the pages, from the first, the rail counts: the lesson's activities, not the end page. */
  railPages?: number
  /** A photo's stored dominant colour, by its url: how the rail reads a photo behind it. */
  photoColour?: (url: string) => string | undefined
}) {
  const stageRef = useRef<HTMLDivElement>(null)
  const railRef = useRef<HTMLDivElement>(null)
  const pageEls = useRef<(HTMLDivElement | null)[]>([])
  const engineRef = useRef<Engine | null>(null)
  const frameRef = useRef<number | null>(null)
  const samples = useRef<{ t: number; y: number }[]>([])
  const lastY = useRef(0)
  const dragging = useRef(false)
  /** Where the current touch landed, and whether it has moved far enough to be a swipe. */
  const touch = useRef<{ x: number; y: number; target: Element; moved: boolean } | null>(null)
  /** Each page's mark tone behind the rail, read from the page as drawn (`sampleGround`). */
  const tones = useRef<Tone[]>([])
  const idleTimer = useRef<ReturnType<typeof setTimeout> | null>(null)

  /** A touch: the rail shows at once and stays while anything is held or moving. */
  const wakeRail = useCallback(() => {
    if (idleTimer.current) clearTimeout(idleTimer.current)
    idleTimer.current = null
    railRef.current?.setAttribute('data-idle', 'false')
  }, [])

  /** Everything is still: the rail fades out after `railIdleAfterMs` unless something wakes it first. */
  const restRail = useCallback(() => {
    if (idleTimer.current) clearTimeout(idleTimer.current)
    idleTimer.current = setTimeout(() => railRef.current?.setAttribute('data-idle', 'true'), railIdleAfterMs)
  }, [])
  const heights = pages.map((p) => p.height ?? height)
  const heightsKey = heights.join(',')
  // Read by `paint`, so the engine isn't rebuilt each time the parent hands down a new pages array.
  const heightsRef = useRef(heights)
  heightsRef.current = heights

  const paint = useCallback(() => {
    const engine = engineRef.current
    const stage = stageRef.current
    if (!engine || !stage) return
    const s = engine.state()
    pageEls.current.forEach((el, i) => {
      if (!el) return
      const near = Math.abs(i - s.anchor) <= 1
      el.style.visibility = near ? 'visible' : 'hidden'
      // The active page is marked, so a page can play its arrival (the end page's checkmark) each time it is reached.
      const active = String(i === s.activeIndex)
      if (el.dataset.active !== active) el.dataset.active = active
      const y = (i - s.anchor) * height - s.drag - (s.inner[i] ?? 0) - (i === s.anchor ? s.overshoot : 0)
      el.style.transform = `translate3d(0, ${y}px, 0)`
    })
    const rail = railRef.current
    if (rail) {
      rail.dataset.active = String(s.activeIndex)
      const { position, fade } = railPosition({ anchor: s.anchor, drag: s.drag, height, railPages })
      // The page under each end of the rail, and where the edge between them crosses it.
      const railTop = height * RAIL_CENTER - RAIL_GEOMETRY.pillHeight / 2
      const pageAt = (y: number) => {
        const sizes = heightsRef.current
        for (let i = Math.max(s.anchor - 1, 0); i <= Math.min(s.anchor + 1, sizes.length - 1); i++) {
          const top = (i - s.anchor) * height - s.drag - (s.inner[i] ?? 0) - (i === s.anchor ? s.overshoot : 0)
          if (y >= top && y < top + sizes[i]) return { i, top }
        }
        return null
      }
      const up = pageAt(railTop)
      const low = pageAt(railTop + RAIL_GEOMETRY.pillHeight - 0.01)
      const upper = tones.current[up?.i ?? s.anchor] ?? 'light'
      const lower = tones.current[low?.i ?? s.anchor] ?? upper
      const edge = up && low && up.i !== low.i ? low.top - railTop : null
      paintRail(rail, { position, fade, railPages, thumb: engine.thumb(), ground: { upper, lower, edge } })
    }
  }, [height, railPages])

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
      const s = engine.state()
      still = !s.settling && s.owner === 'none' && s.overshoot === 0 && JSON.stringify(s) === before ? still + 1 : 0
      if (still >= idleFrames) {
        frameRef.current = null
        stageRef.current?.setAttribute('data-settled', 'true')
        restRail()
        return
      }
      frameRef.current = requestAnimationFrame(frame)
    }
    frameRef.current = requestAnimationFrame(frame)
  }, [paint, restRail, stop])

  // Any touch anywhere wakes the rail, a control's included (capture, so nothing can swallow it). A release that leaves
  // nothing moving starts the idle wait; one that lets the stack settle starts it when the settle ends (`run`).
  useEffect(() => {
    const release = () => { if (!dragging.current && frameRef.current === null) restRail() }
    document.addEventListener('pointerdown', wakeRail, true)
    document.addEventListener('pointerup', release, true)
    document.addEventListener('pointercancel', release, true)
    restRail()
    return () => {
      document.removeEventListener('pointerdown', wakeRail, true)
      document.removeEventListener('pointerup', release, true)
      document.removeEventListener('pointercancel', release, true)
      if (idleTimer.current) clearTimeout(idleTimer.current)
    }
  }, [restRail, wakeRail])

  // C-135 §4 `onScrubbingChange`: the rail stays hidden while a video is scrubbed (01 §8); the touch woke it a moment
  // before (capture), so a scrub's start hides it at once, and the next touch elsewhere brings it back.
  useEffect(() => {
    const onScrub = (e: Event) => {
      if (!(e as CustomEvent<boolean>).detail) return
      if (idleTimer.current) clearTimeout(idleTimer.current)
      idleTimer.current = null
      railRef.current?.setAttribute('data-idle', 'true')
    }
    window.addEventListener(SCRUB_EVENT, onScrub)
    return () => window.removeEventListener(SCRUB_EVENT, onScrub)
  }, [])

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

  // Each page's ground behind the rail, read once the pages are laid out (and again when they or the stage change).
  useLayoutEffect(() => {
    const stage = stageRef.current
    if (!stage) return
    const x = width - RAIL_RIGHT - RAIL_GEOMETRY.pillWidth / 2
    const y = height * RAIL_CENTER
    const points = [-30, 0, 30].map((d) => ({ x, y: y + d }))
    const base = getComputedStyle(stage).backgroundColor
    tones.current = pages.map((_, i) => {
      const el = pageEls.current[i]
      return el ? markTone(sampleGround(el, points, base, photoColour)) : 'light'
    })
    paint()
  }, [width, height, pages, photoColour, paint])

  const onPointerDown = (e: React.PointerEvent) => {
    if (e.button !== 0 || !engineRef.current) return
    // A control keeps its own press: capturing the pointer would retarget its click to the stage.
    if ((e.target as Element).closest(interactive)) return
    stageRef.current?.setPointerCapture(e.pointerId)
    touch.current = { x: e.clientX, y: e.clientY, target: e.target as Element, moved: false }
    stop()
    engineRef.current.begin()
    dragging.current = true
    lastY.current = e.clientY
    samples.current = [{ t: e.timeStamp, y: e.clientY }]
    stageRef.current?.setAttribute('data-settled', 'false')
  }

  const onPointerMove = (e: React.PointerEvent) => {
    if (!dragging.current || !engineRef.current) return
    const t = touch.current
    if (t && !t.moved && Math.hypot(e.clientX - t.x, e.clientY - t.y) > tapSlop) {
      t.moved = true
      // A swipe leaves the page: the keyboard goes with it.
      const active = document.activeElement
      if (active instanceof HTMLElement && active.matches(editable) && stageRef.current?.contains(active)) active.blur()
    }
    engineRef.current.move(lastY.current - e.clientY)
    lastY.current = e.clientY
    samples.current = [...samples.current.filter((s) => e.timeStamp - s.t <= velocityWindowMs), { t: e.timeStamp, y: e.clientY }]
    paint()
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

  /**
   * A tap on a page that takes typing (`data-tap-focus`, the write page) puts the caret at the end of its field. It runs on
   * the click, the gesture iOS raises the keyboard for; the stage holds the pointer, so the tap's own target is the one
   * the touch landed on.
   */
  const onClick = () => {
    const t = touch.current
    touch.current = null
    if (!t || t.moved) return
    const field = t.target.closest('[data-tap-focus]')?.querySelector<HTMLTextAreaElement | HTMLInputElement>('textarea, input')
    if (!field) return
    field.focus({ preventScroll: true })
    const end = field.value.length
    field.setSelectionRange(end, end)
  }

  // Nothing in the viewer scrolls natively — pages move by transform — so a native scroll offset is WebKit revealing a
  // focused field, and is put back at once (owner 2026-12-16: the keyboard covers the page, it never pushes it).
  useEffect(() => {
    const onScroll = (e: Event) => {
      const target = e.target
      if (target === document) {
        if (window.scrollX || window.scrollY) window.scrollTo(0, 0)
        return
      }
      if (!(target instanceof HTMLElement) || target.matches(editable) || !stageRef.current?.contains(target)) return
      if (target.scrollTop || target.scrollLeft) {
        target.scrollTop = 0
        target.scrollLeft = 0
      }
    }
    document.addEventListener('scroll', onScroll, true)
    return () => document.removeEventListener('scroll', onScroll, true)
  }, [])

  // Desktop paging (D9): the wheel drives the engine as a drag does, and the keys turn a page or step a long one. Both listen
  // on the document, not the stage: the pointer need not be over it. Neither is host-conditional.
  useEffect(() => {
    let wheel: { sum: number; samples: { t: number; delta: number }[]; timer: ReturnType<typeof setTimeout> } | null = null
    const liftWheel = () => {
      const engine = engineRef.current
      const gesture = wheel
      wheel = null
      if (!engine || !gesture) return
      engine.lift(wheelLiftVelocity(engine.state().owner, gesture.sum, gesture.samples, height))
      run()
    }
    const onWheel = (e: WheelEvent) => {
      const engine = engineRef.current
      const px = wheelDeltaPx(e, height)
      if (px === null || !engine) return
      e.preventDefault()
      wakeRail()
      // A pointer drag already owns the engine.
      if (dragging.current) return
      if (!wheel) {
        stop()
        engine.begin()
        stageRef.current?.setAttribute('data-settled', 'false')
        wheel = { sum: 0, samples: [], timer: setTimeout(liftWheel, WHEEL_IDLE_MS) }
      }
      clearTimeout(wheel.timer)
      engine.move(px)
      paint()
      wheel.sum += px
      wheel.samples = [...wheel.samples.filter((s) => e.timeStamp - s.t <= WHEEL_VELOCITY_WINDOW_MS), { t: e.timeStamp, delta: px }]
      wheel.timer = setTimeout(liftWheel, WHEEL_IDLE_MS)
    }
    const onKeyDown = (e: KeyboardEvent) => {
      const engine = engineRef.current
      const direction = keyDirection(e)
      if (!direction || !engine || dragging.current || wheel) return
      e.preventDefault()
      wakeRail()
      stop()
      const g = keyGesture(direction, engine.thumb(), height)
      engine.begin()
      engine.move(g.move)
      engine.lift(g.lift)
      paint()
      const s = engine.state()
      if (s.settling || s.overshoot !== 0) {
        stageRef.current?.setAttribute('data-settled', 'false')
        run()
      } else restRail()
    }
    window.addEventListener('wheel', onWheel, { passive: false })
    document.addEventListener('keydown', onKeyDown)
    return () => {
      window.removeEventListener('wheel', onWheel)
      document.removeEventListener('keydown', onKeyDown)
      if (wheel) clearTimeout(wheel.timer)
    }
  }, [height, paint, restRail, run, stop, wakeRail])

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
      onClick={onClick}
    >
      {pages.map((page, i) => (
        <div key={page.key} ref={(el) => { pageEls.current[i] = el }} className="pager-page" style={{ height: heights[i] }}>
          {page.content}
        </div>
      ))}
      <Rail ref={railRef} />
    </div>
  )
}
