import { useEffect, useLayoutEffect, useRef, useState } from 'react'
import type { DesignCatalogue } from '../stores/PreviewStore'
import { stageScale } from '../viewer/stage'
import { lookupTheme } from './catalogue'
import { BAND, Decorations, Panel, PAGE_WIDTH, PageGround, fillColor, normalizeDecorations, wu, type PageBackground } from './decorations'
import { LineArt, drawingFromEntry, type LineArtDrawing } from './LineArt'
import { drawTier, resolveTextTheme, textBlockStyle, type CanvasTextObject } from './text-metrics'

/** `02` §4: the clear band under the top chrome, and the end space below the content, in wu. */
const TOP_INSET = 107
const END_SPACE = 85

export interface TextObjectDocument extends CanvasTextObject {
  id?: string
  transform: { x: number; y: number; width: number; scale: number; rotation: number }
}

export interface TextDocument {
  background?: PageBackground
  theme?: { id: string }
  content: {
    type: 'canvas'
    verticalAnchor: string
    objects: TextObjectDocument[]
    lineArt?: Parameters<typeof drawingFromEntry>[0][]
  }
}

/**
 * `02` §4's vertical placement, in wu: where the composition sits and how tall the page is. `extent` is the objects' box from the
 * topmost edge to the bottommost; `viewport` the stage's height. A composition that fits the safe band is nudged inside it and
 * the page is the viewport; one that does not starts at the top inset and the page grows to hold it (and scrolls).
 */
export function placeCanvas(input: { extent: { top: number; bottom: number } | null; viewport: number; anchor: string }): { offset: number; pageHeight: number; fits: boolean } {
  const { extent, viewport, anchor } = input
  let offset = anchor === 'center' ? (viewport - BAND) / 2 : 0
  if (!extent) return { offset, pageHeight: viewport, fits: true }
  if (extent.bottom - extent.top <= viewport - TOP_INSET - END_SPACE) {
    if (extent.top + offset < TOP_INSET) offset = TOP_INSET - extent.top
    else if (extent.bottom + offset > viewport - END_SPACE) offset = viewport - END_SPACE - extent.bottom
    return { offset, pageHeight: viewport, fits: true }
  }
  offset = TOP_INSET - extent.top
  return { offset, pageHeight: extent.bottom + offset + END_SPACE, fits: false }
}

/** The vertical half-extent of a box `w` × `h` turned by `rotation` degrees about its centre. */
const verticalHalf = (w: number, h: number, rotation: number) => {
  const r = (rotation * Math.PI) / 180
  return (Math.abs(w * Math.sin(r)) + Math.abs(h * Math.cos(r))) / 2
}

/**
 * A canvas text page (D9): its objects at their transforms, in the theme's italic, case and line height, over the theme's
 * decorations and a line-art layer. `width` and `height` are the stage's, in px; the page lays its text out at `width / 440`
 * px per wu (so lines wrap where the fixtures say) and reports the height it needs through `onPageHeight`.
 */
export function TextPage({ document, catalogue, media, width, height, onPageHeight }: {
  document: TextDocument
  catalogue: DesignCatalogue
  media: Record<string, { url: string }>
  width: number
  height: number
  onPageHeight?: (pixels: number) => void
}) {
  const { content } = document
  const unit = width / PAGE_WIDTH
  const entry = lookupTheme(catalogue, 'text', document.theme?.id)
  const theme = entry ? resolveTextTheme(entry as never, content.objects, content.verticalAnchor) : undefined
  const tier = entry ? drawTier(content.objects, content.verticalAnchor, entry as never) : 0

  // Each object's laid-out height, in px at scale 1: what its box measures with its transform and the stage's scale taken off.
  const stageRef = useRef<HTMLDivElement>(null)
  const boxes = useRef<(HTMLDivElement | null)[]>([])
  const [heights, setHeights] = useState<number[]>([])
  const [fontTick, setFontTick] = useState(0)

  useEffect(() => {
    const fonts = window.document.fonts
    const bump = () => setFontTick((n) => n + 1)
    fonts.addEventListener('loadingdone', bump)
    void fonts.ready.then(bump)
    return () => fonts.removeEventListener('loadingdone', bump)
  }, [])

  useLayoutEffect(() => {
    const stage = stageRef.current
    if (!stage) return
    const els = boxes.current.slice(0, content.objects.length)
    const kept = els.map((el) => el?.style.transform ?? '')
    const stageKept = stage.style.transform
    stage.style.transform = 'none'
    els.forEach((el) => { if (el) el.style.transform = 'none' })
    const next = els.map((el) => el?.getBoundingClientRect().height ?? 0)
    els.forEach((el, i) => { if (el) el.style.transform = kept[i] })
    stage.style.transform = stageKept
    setHeights((prev) => (prev.length === next.length && prev.every((h, i) => Math.abs(h - next[i]) < 0.01) ? prev : next))
  }, [content.objects, unit, theme?.lineHeight, theme?.italic, fontTick])

  const measured = heights.length === content.objects.length && content.objects.length > 0
  const extent = measured
    ? content.objects.reduce(
        (box, o, i) => {
          const half = verticalHalf(o.transform.width * unit * o.transform.scale, heights[i] * o.transform.scale, o.transform.rotation)
          return { top: Math.min(box.top, (o.transform.y * unit - half) / unit), bottom: Math.max(box.bottom, (o.transform.y * unit + half) / unit) }
        },
        { top: Infinity, bottom: -Infinity },
      )
    : null
  const viewport = height / unit
  const placed = placeCanvas({ extent, viewport, anchor: content.verticalAnchor })
  // P6: a composition that fits the reference band but not this viewport scales down whole; only a taller one scrolls.
  const fitsReference = extent !== null && extent.bottom - extent.top <= BAND - TOP_INSET - END_SPACE
  const scaled = !placed.fits && fitsReference
  const scale = scaled ? stageScale({ pageHeight: BAND * unit, viewportHeight: height, kind: 'canvas' }) : 1
  const offset = scaled ? 0 : placed.offset
  const pageHeight = scaled ? height : placed.pageHeight * unit
  const span = scaled ? BAND : Math.max(pageHeight / unit - offset, BAND)

  useEffect(() => { onPageHeight?.(pageHeight) }, [onPageHeight, pageHeight])

  const decorations = normalizeDecorations(entry?.decorations)
  const panel = decorations.find((d) => d.kind === 'panel')
  const zone = entry?.zone as { x: number; y: number; width: number; height: number } | undefined
  const contentHeight = extent ? extent.bottom - extent.top : 0
  const panelRect = (() => {
    if (!panel || !zone || !panel.color) return null
    const band = panel.topBorder ? wu(6) : 0
    const h = contentHeight + 2 * wu(22) + band
    return { left: zone.x, top: tier === 2 ? zone.y : zone.y + zone.height / 2 - h / 2, width: zone.width, height: h }
  })()
  const windowBase = entry?.background?.kind === 'window' ? (entry.background.color as string) : undefined

  // The page's own drawings; a page that carries none draws the theme's default (D9). An empty list is a page that has none on purpose.
  const drawings: LineArtDrawing[] = content.lineArt ? content.lineArt.map(drawingFromEntry) : entry?.lineArt ? [entry.lineArt as LineArtDrawing] : []

  return (
    <div data-testid="text-page" data-theme={entry?.id ?? ''} style={{ position: 'relative', width, height: pageHeight, overflow: 'hidden' }}>
      <PageGround background={document.background} media={media} width={width} />
      <div ref={stageRef} style={{ position: 'absolute', top: 0, left: (width - width * scale) / 2, width, transformOrigin: 'top left', transform: scale < 1 ? `scale(${scale})` : undefined }}>
        <div style={{ position: 'absolute', left: 0, top: offset * unit, width }}>
          <div aria-hidden="true" style={{ position: 'absolute', left: 0, top: 0, width: PAGE_WIDTH, height: span, transformOrigin: 'top left', transform: `scale(${unit})`, pointerEvents: 'none' }}>
            {entry ? <Decorations decorations={decorations} accent={entry.accent} ink={entry.ink} span={span} windowBase={windowBase} /> : null}
            {panel && panelRect ? <Panel rect={panelRect} fill={fillColor(panel.color!, panel.opacity ?? 1)} accent={entry!.accent} topBorder={panel.topBorder ?? false} /> : null}
            {drawings.map((d, i) => <LineArt key={i} drawing={d} />)}
          </div>
          {content.objects.map((o, i) => (
            <div
              key={o.id ?? i}
              ref={(el) => { boxes.current[i] = el }}
              data-testid="text-object"
              style={{
                position: 'absolute',
                left: o.transform.x * unit,
                top: o.transform.y * unit,
                width: o.transform.width * unit,
                // Contains the block's negative edge margins, so the box is exactly the lines plus the gaps between them (D12).
                display: 'flow-root',
                transform: `translate(-50%, -50%) rotate(${o.transform.rotation}deg) scale(${o.transform.scale})`,
              }}
            >
              <div data-testid="text-block" style={{ ...textBlockStyle(o, theme, unit), whiteSpace: 'pre-line' }}>{o.text}</div>
            </div>
          ))}
        </div>
      </div>
    </div>
  )
}
