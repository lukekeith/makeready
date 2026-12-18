import type { CSSProperties, ReactNode } from 'react'
import { TOP_INSET, END_SPACE, REFERENCE_HEIGHT, stageScale } from '../viewer/stage'
import type { DesignCatalogue } from '../stores/PreviewStore'
import { lookupCover, type CatalogueEntry } from './catalogue'
import { LineArt, drawingFromEntry, type LineArtDrawing } from './LineArt'
import { FAMILY, drawnWeight } from './text-metrics'

/** The page's width in wu, the iPhone's reference space; every length below is in wu and the whole page scales by `width / 440`. */
const PAGE_WIDTH = 440
/** A canvas page's reference height: a 440-wide Pro Max screen. A page this tall that does not fit the viewport scales down whole (P6). */
/** A proof value (393 wide) in wu (440 wide). */
const u = (proof: number) => (proof * 440) / 393

const SHAPES = 1
const ART = 2
const TEXTS = 3

export interface CoverContent {
  theme?: string
  lineArt?: Parameters<typeof drawingFromEntry>[0][]
  eyebrow?: { text?: string | null; visible?: boolean; format?: string; font?: string; color?: string }
  title?: { font?: string; color?: string; size?: number }
  subtitle?: { text?: string; visible?: boolean; font?: string; color?: string; size?: number }
}

export interface CoverDocument {
  background?: { color?: string; image?: { mediaId: string; focal?: { x: number; y: number } }; wash?: { color: string; opacity: number } }
  content: CoverContent
}

export interface CoverLesson {
  title: string | null
  dayNumber: number | null
  scheduledDate: string | null
}

const dateFormats: Record<string, Intl.DateTimeFormatOptions> = {
  monthDay: { month: 'short', day: 'numeric' },
  weekday: { weekday: 'long' },
  year: { year: 'numeric' },
  monthYear: { month: 'short', year: 'numeric' },
}

/**
 * The cover's date line (cover-designs D8, D28): the stored format, else the stored text, else the day. A null
 * `scheduledDate` is today in the device's time zone; a scheduled one is its instant in the device's time zone.
 * `isDay` says the line is the day format, which numeral's number and split's seal draw as the day itself.
 */
export function dateLine(
  eyebrow: CoverContent['eyebrow'],
  dayNumber: number | null,
  scheduledDate: string | null,
  now: Date = new Date(),
): { text: string; isDay: boolean } | null {
  if (eyebrow?.visible === false) return null
  const format = eyebrow?.format ?? (eyebrow?.text ? undefined : 'day')
  if (format === undefined) return { text: eyebrow!.text!, isDay: /^day\s+\d+$/i.test(eyebrow!.text!) }
  if (format === 'day') return dayNumber === null ? null : { text: `Day ${dayNumber}`, isDay: true }
  const options = dateFormats[format]
  if (!options) return null
  const date = scheduledDate ? new Date(scheduledDate) : now
  return { text: new Intl.DateTimeFormat('en-US', options).format(date), isDay: false }
}

export function Ground({ color, imageUrl, focal, wash }: { color?: string; imageUrl?: string; focal?: { x: number; y: number }; wash?: { color: string; opacity: number } | null }) {
  return (
    <div style={{ position: 'absolute', inset: 0, background: color, overflow: 'hidden' }}>
      {imageUrl ? (
        <div style={{ position: 'absolute', inset: 0, backgroundImage: `url(${imageUrl})`, backgroundSize: 'cover', backgroundPosition: `${(focal?.x ?? 0.5) * 100}% ${(focal?.y ?? 0.5) * 100}%` }} />
      ) : null}
      {wash ? <div style={{ position: 'absolute', inset: 0, background: wash.color, opacity: wash.opacity }} /> : null}
    </div>
  )
}

type Align = 'left' | 'center' | 'right'
const crossAxis: Record<Align, CSSProperties['alignItems']> = { left: 'flex-start', center: 'center', right: 'flex-end' }
const gradient = (...stops: [string, number][]) => `linear-gradient(to bottom, ${stops.map(([c, at]) => `${c} ${at * 100}%`).join(', ')})`
const black = (a: number) => `rgba(0, 0, 0, ${a})`
const clear = 'rgba(0, 0, 0, 0)'
const white = (a: number) => `rgba(255, 255, 255, ${a})`

/** A shape of the design, under the drawings. */
function Shape({ style, children, testId }: { style: CSSProperties; children?: ReactNode; testId?: string }) {
  return <div data-testid={testId} style={{ position: 'absolute', zIndex: SHAPES, pointerEvents: 'none', ...style }}>{children}</div>
}

/**
 * Places texts inside the page: `left`/`right` insets, anchored at `top` or `bottom` (centred vertically when neither),
 * aligned along `align`, above the drawings.
 */
function Pin({ children, left = 0, right = 0, top, bottom, align = 'left', gap, style }: {
  children: ReactNode
  left?: number
  right?: number
  top?: number
  bottom?: number
  align?: Align
  gap?: number
  style?: CSSProperties
}) {
  const centred = top === undefined && bottom === undefined
  return (
    <div
      style={{
        position: 'absolute',
        zIndex: TEXTS,
        left,
        right,
        top: centred ? 0 : top,
        bottom: centred ? 0 : bottom,
        display: 'flex',
        flexDirection: 'column',
        alignItems: crossAxis[align],
        justifyContent: top !== undefined ? 'flex-start' : bottom !== undefined ? 'flex-end' : 'center',
        gap,
        ...style,
      }}
    >
      {children}
    </div>
  )
}

const row = (gap: number): CSSProperties => ({ display: 'flex', alignItems: 'center', gap, width: '100%' })

/** The line-art family's text block: where it sits, its left inset and whether it aligns left. */
const lineArtBlock: Record<string, { top?: number; bottom?: number; left?: number; alignsLeft?: boolean }> = {
  summit: { top: 470 },
  stillwaters: { top: 260 },
  pathway: { bottom: 128, alignsLeft: true },
  doorway: { top: 600 },
  vine: { top: 300, left: 128, alignsLeft: true },
  northstar: { top: 440 },
}

/** D32: where a line-art-family design places its title block: its own `block`, else the per-id table, else undefined. */
export function coverBlock(design: CatalogueEntry): { top?: number; bottom?: number; left?: number; right?: number; alignsLeft?: boolean } | undefined {
  const block = design.block as { top: number; align?: string; right?: number } | undefined
  if (block) return { top: block.top, right: block.right ?? 28, alignsLeft: block.align === 'left' }
  return lineArtBlock[design.id]
}

/** D33: a page's own drawings replace the design's; otherwise the design's `lineArt`, then its `lineArtMore`, in order. */
export function coverDrawings(content: Pick<CoverContent, 'lineArt'>, design: CatalogueEntry): LineArtDrawing[] {
  if (content.lineArt) return content.lineArt.map(drawingFromEntry)
  return [design.lineArt, ...(design.lineArtMore ?? [])].filter(Boolean) as LineArtDrawing[]
}

export function CoverPage({ document, lesson, catalogue, media, width, height }: {
  document: CoverDocument
  lesson: CoverLesson
  catalogue: DesignCatalogue
  media: Record<string, { url: string }>
  width: number
  height: number
}) {
  const { content } = document
  const design: CatalogueEntry = lookupCover(catalogue, content.theme)
  const unit = width / PAGE_WIDTH
  // The page is a canvas page: it fills a viewport taller than the reference screen, and scales down whole in a shorter one (P6).
  const pageHeightPx = Math.max(REFERENCE_HEIGHT * unit, height)
  // The composition is the reference band (T to 956 - B), so a viewport shorter than 956 scales it whole about (W/2, T) (`02` §4).
  const fit = stageScale({ kind: 'canvas', contentHeight: (REFERENCE_HEIGHT - TOP_INSET - END_SPACE) * unit, viewportHeight: height, unit })
  const H = pageHeightPx / unit

  const background = document.background ?? {}
  const image = background.image ? media[background.image.mediaId]?.url : undefined
  const wash = background.wash ?? design.wash ?? null
  const photo = { imageUrl: image, focal: background.image?.focal, wash }
  const shaped = design.family === 'photoShape'
  const groundColor = shaped ? design.baseColor : background.color

  const eyebrow = dateLine(content.eyebrow, lesson.dayNumber, lesson.scheduledDate)
  const titleText = lesson.title ?? ''
  const subtitleText = content.subtitle?.visible === false ? '' : (content.subtitle?.text ?? '')

  /** One slot: the design's recipe, overridden by the page's font, colour and (title, subtitle) size. */
  const slot = (name: 'eyebrow' | 'title' | 'subtitle') => {
    const recipe = design[name]
    const override = content[name] as { font?: string; color?: string; size?: number } | undefined
    const font = override?.font && FAMILY[override.font] ? override.font : (FAMILY[recipe.font] ? recipe.font : 'sans')
    return {
      font,
      size: name === 'eyebrow' ? recipe.size : (override?.size ?? recipe.size),
      color: override?.color ?? recipe.color,
      recipe,
    }
  }

  const textStyle = (name: 'eyebrow' | 'title' | 'subtitle', align: Align, over?: { font?: string; size?: number; color?: string }): CSSProperties => {
    const s = slot(name)
    return {
      fontFamily: `${FAMILY[over?.font ?? s.font]}, sans-serif`,
      fontSize: over?.size ?? s.size,
      fontWeight: drawnWeight(over?.font ?? s.font, s.recipe.weight),
      fontStyle: s.recipe.italic ? 'italic' : 'normal',
      textTransform: s.recipe.uppercase ? 'uppercase' : 'none',
      lineHeight: s.recipe.lineHeight ?? 'normal',
      color: over?.color ?? s.color,
      textAlign: align,
      letterSpacing: 'normal',
      overflowWrap: 'break-word',
      maxWidth: '100%',
    }
  }
  const clamp = (lines: number): CSSProperties => ({ display: '-webkit-box', WebkitBoxOrient: 'vertical', WebkitLineClamp: lines, overflow: 'hidden' })

  const eyebrowText = (align: Align) =>
    eyebrow ? <div data-testid="cover-date-line" style={{ ...textStyle('eyebrow', align), ...clamp(1) }}>{eyebrow.text}</div> : null
  const title = (align: Align) =>
    titleText ? <div data-testid="cover-title" style={{ ...textStyle('title', align), ...clamp(4) }}>{titleText}</div> : null
  const subtitle = (align: Align) =>
    subtitleText ? <div data-testid="cover-subtitle" style={{ ...textStyle('subtitle', align), ...clamp(4) }}>{subtitleText}</div> : null
  /** Title and subtitle stay one stacked block in every design, the subtitle directly below the title. */
  const titleBlock = (align: Align, gap: number) => (
    <div style={{ display: 'flex', flexDirection: 'column', alignItems: crossAxis[align], gap, maxWidth: '100%' }}>
      {title(align)}
      {subtitle(align)}
    </div>
  )
  const stacked = (align: Align, gap: number) => (
    <>
      {eyebrowText(align)}
      {titleBlock(align, gap)}
    </>
  )

  /** A window of the page's own photo, clipped to a shape. */
  const windowShape = (style: CSSProperties, name: string) => (
    <Shape testId={name} style={{ overflow: 'hidden', ...style }}>
      <Ground color={background.color} {...photo} />
    </Shape>
  )

  const eyebrowColor = slot('eyebrow').color
  const dayMark = eyebrow ? { text: eyebrow.isDay && lesson.dayNumber !== null ? String(lesson.dayNumber).padStart(2, '0') : eyebrow.text, isDay: eyebrow.isDay } : null
  const fitted = (text: string, base: number, fitWidth: number) => Math.min(base, fitWidth / (Math.max(Math.ceil(text.length / 2), 1) * 0.62))
  const markStyle = (size: number): CSSProperties => ({ ...textStyle('eyebrow', 'left'), fontSize: size, textTransform: slot('eyebrow').recipe.uppercase ? 'uppercase' : 'none' })

  const layout = (): ReactNode => {
    switch (design.id) {
      case 'center':
        return (
          <>
            <Pin left={24} right={24} align="center">{titleBlock('center', 8)}</Pin>
            <Pin left={24} right={24} bottom={85} align="center">{eyebrowText('center')}</Pin>
          </>
        )
      case 'poster':
        return (
          <>
            <Shape style={{ inset: 0, background: gradient([black(0.35), 0], [clear, 0.3], [clear, 0.45], [black(0.8), 0.85]) }} />
            {eyebrow ? (
              <Pin left={u(24)} right={u(24)} top={u(112)}>
                <div style={row(u(10))}>
                  {eyebrowText('left')}
                  <div style={{ flex: 1, height: u(1), background: white(0.8) }} />
                </div>
              </Pin>
            ) : null}
            <Pin left={u(24)} right={u(24)} bottom={u(118)}>{titleBlock('left', u(12))}</Pin>
          </>
        )
      case 'viewfinder': {
        const corner = (v: 'top' | 'bottom', h: 'left' | 'right'): CSSProperties => ({
          position: 'absolute', [v]: 0, [h]: 0, width: u(26), height: u(26),
          [`border${v === 'top' ? 'Top' : 'Bottom'}`]: `${u(2)}px solid #fff`,
          [`border${h === 'left' ? 'Left' : 'Right'}`]: `${u(2)}px solid #fff`,
        })
        return (
          <>
            <Shape style={{ inset: 0, background: black(0.28) }} />
            <Shape style={{ top: u(108), left: u(22), right: u(22), bottom: u(110) }}>
              {(['top', 'bottom'] as const).flatMap((v) => (['left', 'right'] as const).map((h) => <div key={v + h} style={corner(v, h)} />))}
            </Shape>
            {eyebrow ? (
              <Pin left={u(44)} right={u(44)} top={u(126)} align="right">
                <div style={{ ...row(u(6)), justifyContent: 'flex-end' }}>
                  <div style={{ width: u(8), height: u(8), borderRadius: '50%', background: '#FF5A4E' }} />
                  {eyebrowText('right')}
                </div>
              </Pin>
            ) : null}
            <Pin left={u(44)} right={u(44)} bottom={u(134)} align="right">{titleBlock('right', u(8))}</Pin>
          </>
        )
      }
      case 'whisper':
        return (
          <>
            <Shape style={{ inset: 0, background: gradient([black(0.45), 0], [clear, 0.4], [black(0.35), 1]) }} />
            <Shape style={{ left: '50%', top: u(290), width: u(1), height: Math.max(H - u(290) - u(170), 0), background: white(0.7) }} />
            <Pin left={u(40)} right={u(40)} top={u(130)} align="center" gap={u(10)}>{stacked('center', u(10))}</Pin>
          </>
        )
      case 'band':
        return (
          <>
            <Shape style={{ inset: 0, background: gradient([clear, 0.4], [black(0.25), 1]) }} />
            {eyebrow ? (
              <Pin left={u(24)} top={u(110)}>
                <div style={{ padding: `${u(6)}px ${u(12)}px`, borderRadius: 999, background: '#FFD23F' }}>{eyebrowText('left')}</div>
              </Pin>
            ) : null}
            <Pin bottom={u(120)}>
              <div style={{ position: 'relative', width: '100%', boxSizing: 'border-box', background: '#1D2A6B', padding: `${u(24)}px ${u(24)}px ${u(26)}px` }}>
                <div style={{ position: 'absolute', left: u(24), top: -u(2.5), width: u(48), height: u(5), background: '#FFD23F' }} />
                {titleBlock('left', u(10))}
              </div>
            </Pin>
          </>
        )
      case 'split': {
        const split = H * 0.56
        return (
          <>
            {windowShape({ left: 0, right: 0, top: 0, height: split }, 'cover-photo')}
            <Pin left={u(28)} right={u(28)} top={split + u(30)}>{titleBlock('left', u(10))}</Pin>
            {dayMark ? (
              <div style={{ position: 'absolute', zIndex: TEXTS, right: u(28), top: split - u(32), width: u(64), height: u(64), borderRadius: '50%', background: '#B5442C', display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', gap: u(2) }}>
                {dayMark.isDay && lesson.dayNumber !== null ? (
                  <>
                    <div style={{ ...markStyle(slot('eyebrow').size), textAlign: 'center' }}>DAY</div>
                    <div style={{ ...markStyle(u(24)), fontFamily: `${FAMILY.serif}, serif`, textAlign: 'center', textTransform: 'none' }}>{lesson.dayNumber}</div>
                  </>
                ) : (
                  <div style={{ ...markStyle(fitted(dayMark.text, u(14), u(54))), width: u(54), textAlign: 'center' }}>{dayMark.text}</div>
                )}
              </div>
            ) : null}
          </>
        )
      }
      case 'arch':
        return (
          <>
            {windowShape({ left: u(52), right: u(52), top: u(120), height: u(380), borderRadius: `${u(150)}px ${u(150)}px ${u(6)}px ${u(6)}px` }, 'cover-window')}
            <Pin left={u(30)} right={u(30)} top={u(522)} align="center" gap={u(8)}>{stacked('center', u(8))}</Pin>
          </>
        )
      case 'polaroid':
        return (
          <>
            <Shape style={{ left: u(46), right: u(46), top: u(130), boxSizing: 'border-box', padding: `${u(12)}px ${u(12)}px 0`, background: '#fff', transform: 'rotate(-3deg)', boxShadow: `0 ${u(10)}px ${u(26)}px rgba(60, 40, 20, 0.25)` }} testId="cover-print">
              <div style={{ position: 'relative', height: u(300), overflow: 'hidden' }}><Ground color={background.color} {...photo} /></div>
              <div style={{ height: u(46), display: 'flex', alignItems: 'center', justifyContent: 'center' }}>{eyebrowText('center')}</div>
            </Shape>
            <Pin left={u(30)} right={u(30)} top={u(560)} align="center">{titleBlock('center', u(8))}</Pin>
          </>
        )
      case 'porthole':
        return (
          <>
            <Shape style={{ left: '50%', top: u(150) - u(8.75), width: u(270 + 16 + 1.5), height: u(270 + 16 + 1.5), marginLeft: -u(270 + 16 + 1.5) / 2, boxSizing: 'border-box', borderRadius: '50%', border: `${u(1.5)}px solid #C9A96A`, display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
              <div style={{ position: 'relative', width: u(270), height: u(270), borderRadius: '50%', overflow: 'hidden' }}><Ground color={background.color} {...photo} /></div>
            </Shape>
            <Pin left={u(30)} right={u(30)} top={u(470)} align="center" gap={u(10)}>{stacked('center', u(10))}</Pin>
          </>
        )
      case 'tint':
        return (
          <Pin left={u(24)} right={u(24)} align="center">
            <div style={{ width: '100%', boxSizing: 'border-box', padding: `${u(26)}px 0`, borderTop: `${u(1.5)}px solid ${white(0.7)}`, borderBottom: `${u(1.5)}px solid ${white(0.7)}`, display: 'flex', flexDirection: 'column', alignItems: 'center', gap: u(16) }}>
              {eyebrow ? <div style={{ padding: `${u(5)}px ${u(12)}px`, borderRadius: 999, border: `${u(1.5)}px solid ${white(0.8)}` }}>{eyebrowText('center')}</div> : null}
              {titleBlock('center', u(16))}
            </div>
          </Pin>
        )
      case 'horizon':
        return (
          <>
            <Pin left={0} right={0} top={u(190)} align="center">{eyebrowText('center')}</Pin>
            <Pin left={u(28)} right={u(28)} top={u(520)} align="center">{titleBlock('center', u(10))}</Pin>
          </>
        )
      case 'halo':
        return <Pin left={u(28)} right={u(60)} top={u(420)} gap={u(12)}>{stacked('left', u(12))}</Pin>
      case 'evergreen':
        return <Pin left={u(30)} right={u(30)} top={u(320)} align="center" gap={u(12)}>{stacked('center', u(12))}</Pin>
      case 'frame': {
        const line = `${u(1.5)}px solid #E9DCC0`
        const gapWidth = eyebrow ? u(160) : 0
        const edge: CSSProperties = { position: 'absolute', top: 0, height: u(1.5), background: '#E9DCC0', width: `calc(50% - ${gapWidth / 2}px)` }
        return (
          <>
            <Shape style={{ top: u(110), left: u(22), right: u(22), bottom: u(110), boxSizing: 'border-box', borderLeft: line, borderRight: line, borderBottom: line, ...(gapWidth ? {} : { borderTop: line }) }}>
              {gapWidth ? <><div style={{ ...edge, left: 0 }} /><div style={{ ...edge, right: 0 }} /></> : null}
            </Shape>
            <Pin left={u(44)} right={u(44)} top={u(110)} bottom={u(110)} align="center" gap={u(14)} style={{ justifyContent: 'center' }}>
              {title('center')}
              {titleText && subtitleText ? <div style={{ width: u(36), height: u(1.5), background: '#C9A96A' }} /> : null}
              {subtitle('center')}
            </Pin>
            {eyebrow ? (
              <div style={{ position: 'absolute', zIndex: TEXTS, left: 0, right: 0, top: u(110), transform: 'translateY(-50%)', display: 'flex', alignItems: 'center', justifyContent: 'center', gap: u(8) }}>
                <div style={{ width: u(18), height: u(1.5), background: '#C9A96A' }} />
                {eyebrowText('center')}
                <div style={{ width: u(18), height: u(1.5), background: '#C9A96A' }} />
              </div>
            ) : null}
          </>
        )
      }
      case 'numeral': {
        const size = dayMark ? (dayMark.isDay ? slot('eyebrow').size : fitted(dayMark.text, slot('eyebrow').size, PAGE_WIDTH - u(14) - u(24))) : 0
        return (
          <>
            {dayMark ? (
              <div data-testid="cover-date-line" style={{ ...markStyle(size), position: 'absolute', zIndex: TEXTS, left: u(14), right: u(24), top: u(70), color: background.color, WebkitTextStroke: `${u(2)}px ${eyebrowColor}`, lineHeight: 1 }}>{dayMark.text}</div>
            ) : null}
            {dayMark?.isDay && eyebrow ? (
              <div aria-hidden="true" style={{ position: 'absolute', zIndex: TEXTS, right: u(24), top: u(118), writingMode: 'vertical-rl', fontFamily: `${FAMILY.mono}, monospace`, fontSize: u(12), fontWeight: 400, color: eyebrowColor, whiteSpace: 'nowrap' }}>{eyebrow.text}</div>
            ) : null}
            <Pin left={u(24)} right={u(24)} bottom={u(120)} gap={u(10)}>
              <div style={{ width: u(40), height: u(4), background: eyebrowColor }} />
              {titleBlock('left', u(10))}
            </Pin>
          </>
        )
      }
      case 'stack':
        return (
          <>
            {eyebrow ? (
              <Pin left={u(24)} right={u(24)} top={u(112)}>
                <div style={row(u(10))}>
                  <div style={{ width: u(14), height: u(14), borderRadius: '50%', background: eyebrowColor }} />
                  {eyebrowText('left')}
                </div>
              </Pin>
            ) : null}
            <Pin left={u(20)} right={u(16)} bottom={u(118)} gap={u(8)}>
              {title('left')}
              {subtitleText ? (
                <div style={{ display: 'flex', flexDirection: 'column', gap: u(8), width: 'fit-content', maxWidth: '100%' }}>
                  <div style={{ height: u(2), background: slot('subtitle').color }} />
                  {subtitle('left')}
                </div>
              ) : null}
            </Pin>
          </>
        )
      case 'notebook':
        return (
          <>
            <Shape style={{ inset: 0, backgroundImage: `repeating-linear-gradient(to bottom, rgba(70, 110, 170, 0.28) 0, rgba(70, 110, 170, 0.28) ${u(1)}px, transparent ${u(1)}px, transparent ${u(32)}px)` }} />
            <Shape style={{ top: 0, bottom: 0, left: u(56), width: u(1.5), background: 'rgba(210, 60, 60, 0.55)' }} />
            <Pin left={u(72)} right={u(28)} top={u(128)}>{eyebrowText('left')}</Pin>
            <Pin left={u(72)} right={u(28)} top={u(320)}>{titleBlock('left', u(14))}</Pin>
          </>
        )
      default: {
        // The line-art family's branch for any design `coverBlock` answers for (D32); else `middle`, and any layout this build does not know (D37).
        const block = coverBlock(design)
        if (!block) return <Pin left={24} right={24} gap={8}>{stacked('left', 8)}</Pin>
        const align: Align = block.alignsLeft ? 'left' : 'center'
        return (
          <Pin left={u(block.left ?? 28)} right={u(block.right ?? 28)} top={block.top === undefined ? undefined : u(block.top)} bottom={block.bottom === undefined ? undefined : u(block.bottom)} align={align} gap={u(12)}>
            {stacked(align, u(12))}
          </Pin>
        )
      }
    }
  }

  // The page's own drawings; a page that carries none draws the design's default (D9). An empty list is a page that has none on purpose.
  const drawings = coverDrawings(content, design)

  return (
    <div data-testid="cover-page" data-design={design.id} style={{ position: 'relative', width, height, overflow: 'hidden' }}>
      {shaped ? <Ground color={groundColor} /> : <Ground color={groundColor} {...photo} />}
      <div style={{ position: 'absolute', top: 0, left: 0, width, height: pageHeightPx, transformOrigin: `${width / 2}px ${TOP_INSET * unit}px`, transform: fit < 1 ? `scale(${fit})` : undefined }}>
        <div style={{ position: 'absolute', top: 0, left: 0, width: PAGE_WIDTH, height: H, transformOrigin: 'top left', transform: `scale(${unit})` }}>
          {layout()}
          <div style={{ position: 'absolute', inset: 0, zIndex: ART, pointerEvents: 'none' }}>
            {drawings.map((d, i) => <LineArt key={i} drawing={d} />)}
          </div>
        </div>
      </div>
    </div>
  )
}
