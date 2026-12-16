// Decoration shapes, drawn from a catalogue theme's parameters (D9). Every length here is in wu (the iPhone's 440-wide
// reference space) inside a layer the caller scales by `width / 440`; the shapes are the iPhone's `TextThemeDecorations` and
// `FlowThemeLayers` (C-176, C-177), proof values × 440/393.
import type { CSSProperties, ReactNode } from 'react'
import { Ground } from './CoverPage'

export const PAGE_WIDTH = 440
/** The first band: a canvas page's reference height. */
export const BAND = 956
/** A proof value (393 wide) in wu (440 wide). */
export const wu = (proof: number) => (proof * 440) / 393

/** One decoration of a catalogue entry: a text theme's are objects, a Bible theme's plain names; both read the same. */
export interface Decoration {
  kind: string
  color?: string
  opacity?: number
  topBorder?: boolean
}

export function normalizeDecorations(list: unknown): Decoration[] {
  if (!Array.isArray(list)) return []
  return list.flatMap((d): Decoration[] => (typeof d === 'string' ? [{ kind: d }] : d && typeof d.kind === 'string' ? [d as Decoration] : []))
}

export interface PageBackground {
  color?: string
  image?: { mediaId: string; focal?: { x: number; y: number } }
  wash?: { color: string; opacity: number }
  gradient?: { hidden?: boolean; blobs?: { x: number; y: number; r: number; color: string }[] }
}

/** The page's ground: its colour, a stored gradient, its photo and the wash over it, filling the box it is placed in. `width` is the page's, in px. */
export function PageGround({ background, media, width }: { background?: PageBackground; media: Record<string, { url: string }>; width: number }) {
  const image = background?.image ? media[background.image.mediaId]?.url : undefined
  const blobs = background?.gradient && !background.gradient.hidden ? (background.gradient.blobs ?? []) : []
  return (
    <div style={{ position: 'absolute', inset: 0 }}>
      <Ground color={background?.color} imageUrl={image} focal={background?.image?.focal} wash={background?.wash ?? null} />
      {blobs.length ? (
        // Each blob is a radial gradient from its colour at the centre to clear at `r`, all in fractions of the page's width.
        <div
          data-testid="ground-gradient"
          style={{
            position: 'absolute',
            inset: 0,
            background: blobs.map((b) => `radial-gradient(circle ${b.r * width}px at ${b.x * width}px ${b.y * width}px, ${b.color}, transparent)`).join(', '),
          }}
        />
      ) : null}
    </div>
  )
}

function Mark({ kind, style, children }: { kind: string; style: CSSProperties; children?: ReactNode }) {
  return <div data-testid="decoration" data-kind={kind} style={{ position: 'absolute', pointerEvents: 'none', ...style }}>{children}</div>
}

const ruledLine = 'rgba(70, 110, 170, 0.25)'
const ruledMargin = 'rgba(210, 60, 60, 0.5)'

/** The frame's rectangle, shared by `frame` and `corners`: inset 100 / 16 / 100 / 16 (proof) of a page `span` tall. */
const frameRect = (span: number) => ({ left: wu(16), top: wu(100), width: PAGE_WIDTH - 2 * wu(16), height: span - 2 * wu(100) })

/**
 * One decoration's shape. `span` is the height it may run down (a wrapping decoration covers a long page, the accents placed from
 * the top do not move). `ring`, `cross` and `quote` draw nothing here: they are line art, drawn by `<LineArt>` from the theme's
 * default drawing, and stay in the list only because they set the text zone.
 */
export function DecorationShape({ decoration, accent, ink, span, pageSpan = span, windowBase }: {
  decoration: Decoration
  accent: string
  ink: string
  span: number
  /** The page's whole height, which the split and the arch fill reach down to (they are not limited to the first band). */
  pageSpan?: number
  /** A `window` ground's base colour, for the arch that cuts a hole in it. */
  windowBase?: string
}) {
  switch (decoration.kind) {
    case 'rule':
      return <Mark kind="rule" style={{ background: accent, left: (PAGE_WIDTH - wu(40)) / 2, top: wu(120), width: wu(40), height: wu(4) }} />
    case 'tab':
      return <Mark kind="tab" style={{ background: accent, left: wu(28), top: wu(120), width: wu(56), height: wu(6) }} />
    case 'side':
      return <Mark kind="side" style={{ background: accent, left: wu(16), top: wu(130), width: wu(4), height: span - 2 * wu(130) }} />
    case 'frame':
      return <Mark kind="frame" style={{ ...frameRect(span), boxSizing: 'border-box', border: `${wu(1.5)}px solid ${accent}`, opacity: 0.75 }} />
    case 'corners': {
      const arm = wu(24)
      const line = wu(2)
      const corner = (right: boolean, bottom: boolean) => (
        <div
          key={`${right}${bottom}`}
          style={{
            position: 'absolute',
            [right ? 'right' : 'left']: 0,
            [bottom ? 'bottom' : 'top']: 0,
            width: arm,
            height: arm,
            boxSizing: 'border-box',
            [`border${bottom ? 'Bottom' : 'Top'}`]: `${line}px solid ${accent}`,
            [`border${right ? 'Right' : 'Left'}`]: `${line}px solid ${accent}`,
          }}
        />
      )
      return <Mark kind="corners" style={frameRect(span)}>{[corner(false, false), corner(true, false), corner(false, true), corner(true, true)]}</Mark>
    }
    case 'dots': {
      // A dot at each tile's centre, solid to 1.4 and softening to clear at 1.6, in ink at 0.18.
      const tile = wu(22)
      return (
        <Mark
          kind="dots"
          style={{
            left: 0,
            top: 0,
            width: PAGE_WIDTH,
            height: span,
            opacity: 0.18,
            backgroundImage: `radial-gradient(circle at center, ${ink} ${wu(1.4)}px, transparent ${wu(1.6)}px)`,
            backgroundSize: `${tile}px ${tile}px`,
          }}
        />
      )
    }
    case 'ruled': {
      const pitch = wu(30)
      const line = wu(1)
      return (
        <Mark
          kind="ruled"
          style={{
            left: 0,
            top: 0,
            width: PAGE_WIDTH,
            height: span,
            backgroundImage: `repeating-linear-gradient(to bottom, transparent 0, transparent ${pitch - line}px, ${ruledLine} ${pitch - line}px, ${ruledLine} ${pitch}px)`,
          }}
        >
          <div style={{ position: 'absolute', left: wu(20), top: 0, width: wu(1.5), height: '100%', background: ruledMargin }} />
        </Mark>
      )
    }
    case 'numeral':
      // The proof strokes "23" at 0.35; filled it is lighter, as on the iPhone.
      return (
        <Mark kind="numeral" style={{ left: wu(10), top: wu(80), fontFamily: 'MR Display, sans-serif', fontWeight: 700, fontSize: wu(220), lineHeight: 'normal', color: accent, opacity: 0.16, whiteSpace: 'nowrap' }}>
          23
        </Mark>
      )
    case 'split':
      return <Mark kind="split" style={{ left: 0, top: BAND * 0.42, width: PAGE_WIDTH, height: Math.max(pageSpan - BAND * 0.42, 0), background: decoration.color }} />
    case 'arch': {
      if (!windowBase) return null
      // The window ground's base colour across the page with an arch-shaped hole over the page's own photo (even-odd).
      const hole = { x: wu(70), y: wu(110), w: PAGE_WIDTH - 2 * wu(70), h: wu(250) }
      const top = wu(120)
      const bottom = wu(6)
      const height = Math.max(pageSpan, BAND)
      const d = [
        `M0 0H${PAGE_WIDTH}V${height}H0Z`,
        `M${hole.x} ${hole.y + top}`,
        `A${top} ${top} 0 0 1 ${hole.x + top} ${hole.y}`,
        `H${hole.x + hole.w - top}`,
        `A${top} ${top} 0 0 1 ${hole.x + hole.w} ${hole.y + top}`,
        `V${hole.y + hole.h - bottom}`,
        `A${bottom} ${bottom} 0 0 1 ${hole.x + hole.w - bottom} ${hole.y + hole.h}`,
        `H${hole.x + bottom}`,
        `A${bottom} ${bottom} 0 0 1 ${hole.x} ${hole.y + hole.h - bottom}Z`,
      ].join('')
      return (
        <Mark kind="arch" style={{ left: 0, top: 0, width: PAGE_WIDTH, height }}>
          <svg width={PAGE_WIDTH} height={height} viewBox={`0 0 ${PAGE_WIDTH} ${height}`} style={{ display: 'block' }}>
            <path d={d} fill={windowBase} fillRule="evenodd" />
          </svg>
        </Mark>
      )
    }
    default:
      return null
  }
}

/** A theme's decorations in catalogue order, the arch and the split first (they are the ground the rest sits on). A panel is drawn by the page, which knows its content. */
export function Decorations({ decorations, accent, ink, span, pageSpan = span, windowBase }: {
  decorations: Decoration[]
  accent: string
  ink: string
  span: number
  pageSpan?: number
  windowBase?: string
}) {
  const ground = decorations.filter((d) => d.kind === 'arch' || d.kind === 'split')
  const shapes = decorations.filter((d) => d.kind !== 'arch' && d.kind !== 'split' && d.kind !== 'panel')
  return (
    <>
      {[...ground, ...shapes].map((d, i) => <DecorationShape key={i} decoration={d} accent={accent} ink={ink} span={span} pageSpan={pageSpan} windowBase={windowBase} />)}
    </>
  )
}

const rgba = (digits: string, opacity: number) =>
  `rgba(${parseInt(digits.slice(0, 2), 16)}, ${parseInt(digits.slice(2, 4), 16)}, ${parseInt(digits.slice(4, 6), 16)}, ${opacity})`

/** A fill: `#RRGGBB`, or `#RRGGBBAA` (a Bible panel's opacity), at a further `opacity`. */
export function fillColor(hex: string, opacity = 1): string {
  const digits = hex.replace('#', '')
  if (digits.length === 8) return rgba(digits, (parseInt(digits.slice(6, 8), 16) / 255) * opacity)
  return opacity === 1 ? `#${digits}` : rgba(digits, opacity)
}

/** The card a panel theme draws behind its content: 14 rounded, an accent band across the top when `topBorder`. */
export function Panel({ rect, fill, accent, topBorder }: { rect: { left: number; top: number; width: number; height: number }; fill: string; accent: string; topBorder: boolean }) {
  return (
    <Mark kind="panel" style={{ ...rect, background: fill, borderRadius: wu(14), overflow: 'hidden' }}>
      {topBorder ? <div style={{ position: 'absolute', left: 0, top: 0, width: '100%', height: wu(6), background: accent }} /> : null}
    </Mark>
  )
}

/** The band a Bible theme draws across the top: 190 tall. */
export function Band({ color }: { color: string }) {
  return <Mark kind="band" style={{ left: 0, top: 0, width: PAGE_WIDTH, height: wu(190), background: color }} />
}
