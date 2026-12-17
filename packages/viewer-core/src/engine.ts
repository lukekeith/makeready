/**
 * The viewer's position engine, `docs/features/activity-viewer/01-experience.md` sections 4-8: a TypeScript
 * port of `packages/iphone/MakeReady/UI2/Viewer/ViewerEngine.swift`, constant for constant. A pure state
 * machine: no React, no MobX, no DOM. `viewer-engine-vectors.json` is the contract both engines pass.
 *
 * Sign convention: `dy`, `velocity`, `drag` and `inner` all grow in the reading direction. Time in `tick` is
 * milliseconds; velocity is points per second.
 *
 * The long-page bounce (the part Swift gains later): scroll momentum reaching a limit overshoots
 * `min(40, 0.012 x arrival speed)` points and returns on the section 6 spring. `drag` stays 0 throughout.
 */

export type Owner = 'none' | 'inner' | 'pager'

export interface EngineStart {
  viewportHeight: number
  pageHeights: number[]
  anchor?: number
  drag?: number
  owner?: Owner
  inner?: number[]
  momentum?: number
  visited?: number[]
}

export interface EngineState {
  anchor: number
  drag: number
  owner: Owner
  inner: number[]
  settling: boolean
  activeIndex: number
  /** The signed overshoot of the latest bounce at its widest: positive past the end, negative past the top. */
  peakOvershoot: number
  /** The bounce's current offset past the limit; 0 when none is playing. */
  overshoot: number
}

export interface Engine {
  /** A finger lands: stops a settle or a bounce and hands the finger to the pager during a settle. */
  begin(): void
  move(dy: number): string[]
  lift(velocity: number): string[]
  tick(dtMs: number): string[]
  state(): EngineState
  /** `inner / maxInner` for a page (default the anchor); null when the page has no scroll range. */
  thumb(page?: number): number | null
}

const velocityProjection = 0.25
const springOmega = 20
const edgeResistance = 0.55
const momentumDecay = 0.998
const endEpsilon = 0.5
const endSpeed = 5
const bounceCap = 40
const bounceGain = 0.012

interface Settle {
  targetPage: number
  targetDrag: number
  direction: number
  remaining: number
  velocity: number
  elapsed: number
}

interface Bounce {
  peak: number
  elapsed: number
}

export function createEngine(start: EngineStart): Engine {
  const viewportHeight = start.viewportHeight
  const pageHeights = start.pageHeights
  let anchor = start.anchor ?? 0
  let drag = start.drag ?? 0
  const inner = start.inner ? [...start.inner] : pageHeights.map(() => 0)
  let owner: Owner = start.owner ?? 'none'
  let momentum = start.momentum ?? 0
  const visited = new Set(start.visited ?? [anchor])
  let settle: Settle | null = null
  let bounce: Bounce | null = null
  let peakOvershoot = 0
  let overshoot = 0

  const innerAt = (page: number) => inner[page] ?? 0
  const maxInner = (page: number) => (page >= 0 && page < pageHeights.length ? Math.max(0, pageHeights[page] - viewportHeight) : 0)

  const midlinePage = () => {
    const half = viewportHeight / 2
    if (drag > half && anchor + 1 < pageHeights.length) return anchor + 1
    if (drag < -half && anchor > 0) return anchor - 1
    return anchor
  }

  let activePage = midlinePage()

  function publishActive(): string[] {
    const page = midlinePage()
    if (page === activePage) return []
    activePage = page
    return [`activeChanged:${page}`]
  }

  /** A page's first reveal sets where it starts: 0 from above, its max from below (01 section 4). */
  function revealNeighbor() {
    if (drag > 0 && anchor + 1 < pageHeights.length) {
      visited.add(anchor + 1)
    } else if (drag < 0 && anchor > 0 && !visited.has(anchor - 1)) {
      visited.add(anchor - 1)
      inner[anchor - 1] = maxInner(anchor - 1)
    }
  }

  function rebaseAnchor() {
    while (drag >= viewportHeight && anchor + 1 < pageHeights.length) {
      anchor += 1
      drag -= viewportHeight
    }
    while (drag <= -viewportHeight && anchor > 0) {
      anchor -= 1
      drag += viewportHeight
    }
  }

  /** 1:1 across rest in both directions; past the first page's top the finger moves at `edgeResistance`. */
  function movePager(dy: number) {
    let remaining = dy
    let position = drag
    if (anchor === 0) {
      if (position < 0) {
        const fingerToRest = -position / edgeResistance
        if (remaining >= fingerToRest) {
          remaining -= fingerToRest
          position = 0
        } else {
          position += remaining * edgeResistance
          remaining = 0
        }
      } else if (position + remaining < 0) {
        remaining += position
        position = remaining * edgeResistance
        remaining = 0
      }
    }
    drag = position + remaining
    rebaseAnchor()
    revealNeighbor()
  }

  function beginSettle(velocity: number): string[] {
    const half = viewportHeight / 2
    const projected = drag + velocity * velocityProjection
    let targetPage = anchor
    let targetDrag = 0
    if (projected > half && anchor + 1 < pageHeights.length) {
      targetPage = anchor + 1
      targetDrag = viewportHeight
    } else if (projected < -half && anchor > 0) {
      targetPage = anchor - 1
      targetDrag = -viewportHeight
    }
    const direction = targetDrag >= drag ? 1 : -1
    settle = {
      targetPage,
      targetDrag,
      direction,
      remaining: Math.abs(targetDrag - drag),
      velocity: velocity * direction,
      elapsed: 0,
    }
    return targetPage === anchor ? [] : [`commitStarted:${targetPage}`]
  }

  function tickSettle(dt: number): string[] {
    const spring = settle!
    spring.elapsed += dt
    const omega = springOmega
    const t = spring.elapsed
    const decay = Math.exp(-omega * t)
    // x(t) = (x0 + (omega x0 - v0) t) e^(-omega t), the distance still to go.
    const distance = (spring.remaining + (omega * spring.remaining - spring.velocity) * t) * decay
    const speed = Math.abs((-spring.velocity - omega * (omega * spring.remaining - spring.velocity) * t) * decay)
    if (distance <= 0 || (distance < endEpsilon && speed < endSpeed)) {
      settle = null
      anchor = spring.targetPage
      drag = 0
      return [...publishActive(), `settled:${spring.targetPage}`]
    }
    drag = spring.targetDrag - spring.direction * distance
    revealNeighbor()
    return publishActive()
  }

  /** Scroll momentum decays at 0.998 per millisecond; reaching a limit starts the bounce, never spills into `drag`. */
  function tickMomentum(dtMs: number) {
    const arrival = momentum
    momentum *= Math.pow(momentumDecay, dtMs)
    const next = innerAt(anchor) + momentum * (dtMs / 1000)
    const limit = maxInner(anchor)
    if (next <= 0 || next >= limit) {
      inner[anchor] = Math.min(limit, Math.max(0, next))
      momentum = 0
      const peak = Math.min(bounceCap, bounceGain * Math.abs(arrival)) * (next >= limit ? 1 : -1)
      bounce = { peak, elapsed: 0 }
      peakOvershoot = 0
      return
    }
    inner[anchor] = next
    if (Math.abs(momentum) < endSpeed) momentum = 0
    if (momentum === 0) owner = 'none'
  }

  /**
   * The overshoot offset: a critically damped rise and return, x(t) = peak (t/tp) e^(1 - t/tp) with tp = 1/omega,
   * so it reaches `peak` at tp and decays on the section 6 spring's envelope.
   */
  function tickBounce(dt: number) {
    const b = bounce!
    b.elapsed += dt
    const u = (b.elapsed * springOmega)
    overshoot = b.peak * u * Math.exp(1 - u)
    if (Math.abs(overshoot) > Math.abs(peakOvershoot)) peakOvershoot = overshoot
    if (u > 1 && Math.abs(overshoot) < endEpsilon) {
      bounce = null
      overshoot = 0
      owner = 'none'
    }
  }

  return {
    begin() {
      momentum = 0
      if (bounce) {
        bounce = null
        overshoot = 0
        owner = 'none'
      }
      if (!settle) {
        owner = 'none'
        return
      }
      settle = null
      const page = midlinePage()
      drag -= (page - anchor) * viewportHeight
      anchor = page
      owner = 'pager'
    },

    move(dy) {
      if (dy === 0) return []
      if (owner === 'none') {
        if (dy > 0) owner = innerAt(anchor) < maxInner(anchor) ? 'inner' : 'pager'
        else owner = innerAt(anchor) > 0 ? 'inner' : 'pager'
      }
      if (owner === 'inner') inner[anchor] = Math.min(maxInner(anchor), Math.max(0, innerAt(anchor) + dy))
      else if (owner === 'pager') movePager(dy)
      return publishActive()
    },

    lift(velocity) {
      if (owner === 'inner') {
        momentum = Math.abs(velocity) < endSpeed ? 0 : velocity
        if (momentum === 0) owner = 'none'
        return []
      }
      const outputs = owner === 'pager' && drag !== 0 ? beginSettle(velocity) : []
      owner = 'none'
      return outputs
    },

    tick(dtMs) {
      if (settle) return tickSettle(dtMs / 1000)
      if (bounce) tickBounce(dtMs / 1000)
      else if (momentum !== 0) tickMomentum(dtMs)
      return []
    },

    state() {
      return {
        anchor,
        drag,
        owner,
        inner: [...inner],
        settling: settle !== null,
        activeIndex: activePage,
        peakOvershoot,
        overshoot,
      }
    },

    thumb(page = anchor) {
      const maximum = maxInner(page)
      if (maximum <= 0 || page < 0 || page >= inner.length) return null
      return Math.min(1, Math.max(0, inner[page] / maximum))
    },
  }
}
