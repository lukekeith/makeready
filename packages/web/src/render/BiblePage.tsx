import { useEffect, useLayoutEffect, useRef, useState, type CSSProperties, type ReactNode } from 'react'
import type { DesignCatalogue } from '../stores/PreviewStore'
import { lookupTheme } from './catalogue'
import { BAND, Band, Decorations, PAGE_WIDTH, PageGround, Panel, fillColor, normalizeDecorations, wu, type PageBackground } from './decorations'
import { LineArt, drawingFromEntry, type LineArtDrawing } from './LineArt'
import { FAMILY, naturalLineHeight, textBlockStyle } from './text-metrics'

/** `02` §3a: the clear band under the top chrome and the end space, in wu; the gap between flow blocks. */
const TOP_INSET = 107
const END_SPACE = 85
const BLOCK_GAP = 16

/** How verse numbers draw, in em of the block's size (C-092's `flow*` constants). */
const SUPER = 0.6
const LINES = 0.78
const LINES_GAP = 0.45
const MARGIN = 0.62
const MARGIN_GAP = 0.4
const MARGIN_INDENT = 1.6
const PILL = 0.6
const GUTTER = 0.7
const GUTTER_GAP = 8
const DROP_CAP = 3.2

type VerseStyle = 'superscript' | 'lines' | 'margin' | 'pill' | 'none' | 'plain'

interface FlowBlockBase { id: string; kind: string }
interface TextStyleFields { text: string; font: string; weight: number; size: number; color: string; alignment: string; lineHeight?: number }
export type FlowBlock = FlowBlockBase & Partial<TextStyleFields> & {
  role?: string
  height?: number
  startNumber?: number
  verseNumbers?: 'gutter' | 'hidden' | 'inline'
  reference?: { start: { verse: number }; end: { verse: number } }
}

export interface BibleDocument {
  background?: PageBackground
  theme?: { id: string }
  content: {
    type: 'flow'
    verticalAlignment: string
    padding: number
    blocks: FlowBlock[]
    lineArt?: Parameters<typeof drawingFromEntry>[0][]
  }
}

/** `BibleTier`: one verse is short, 2-5 medium, 6-8 long, 9 and more a passage. */
export function bibleTier(blocks: FlowBlock[]): 'short' | 'medium' | 'long' | 'passage' {
  const count = blocks
    .filter((b) => b.kind === 'scripture')
    .reduce((n, b) => n + (b.reference ? Math.max(b.reference.end.verse - b.reference.start.verse + 1, 1) : 1), 0)
  return count < 2 ? 'short' : count <= 5 ? 'medium' : count <= 8 ? 'long' : 'passage'
}

/**
 * `FlowThemeStyle.citationIndexes`: for each scripture block, the unclaimed citation directly before it, else directly after it.
 * The band's own (the first pair's) comes first.
 */
export function citationIndexes(blocks: Pick<FlowBlock, 'kind' | 'role'>[]): number[] {
  const found: number[] = []
  blocks.forEach((block, i) => {
    if (block.kind !== 'scripture') return
    const neighbour = [i - 1, i + 1].find((n) => n >= 0 && n < blocks.length && !found.includes(n) && blocks[n].kind === 'text' && blocks[n].role === 'citation')
    if (neighbour !== undefined) found.push(neighbour)
  })
  return found
}

/** `BibleTier.zone`: where a themed page's content sits, insets from the first band's edges in wu; the proof's values × 440/393. */
export function themeZone(theme: Record<string, any>): { top: number; bottom: number; left: number; right: number } {
  const decorations = normalizeDecorations(theme.decorations).map((d) => d.kind)
  const framed = decorations.includes('frame') || decorations.includes('corners')
  let top = 118
  let bottom = 112
  let left: number = theme.padding ?? 28
  if (theme.split) top = 852 * 0.42 + 30
  if (theme.band) top = 190 + 22
  if (decorations.includes('rule') || decorations.includes('tab')) top = Math.max(top, 140)
  if (decorations.includes('cross')) top = Math.max(top, 160)
  if (framed) {
    top = Math.max(top, 126)
    bottom = 126
    left = Math.max(left, 40)
  }
  return { top: wu(top), bottom: wu(bottom), left: wu(left), right: wu(framed ? 40 : 28) }
}

interface Look {
  verse: VerseStyle
  cite: string
  ink: string
  accent: string
  badgeInk: string
  smallCaps: boolean
  italic: boolean
  quoteMarks: boolean
  dropCap: boolean
}

/** `BibleTier.style`: the render half of a theme at a tier. The short tier draws no verse numbers and quotes its passage. */
function lookOf(theme: Record<string, any>, tier: ReturnType<typeof bibleTier>): Look {
  const verse = (theme.verse ?? 'none') as VerseStyle
  const solidWhite = theme.background?.kind === 'solid' && String(theme.background.color).toUpperCase() === '#FFFFFF'
  return {
    verse: tier === 'short' ? 'none' : verse,
    cite: theme.cite ?? 'bottom',
    ink: theme.ink,
    accent: theme.accent,
    badgeInk: theme.badgeInk ?? (solidWhite ? theme.ink : verse === 'pill' ? theme.ink : '#111111'),
    smallCaps: theme.citeSmallCaps ?? true,
    italic: theme.italic ?? false,
    quoteMarks: tier === 'short',
    dropCap: theme.dropCap ?? false,
  }
}

const styleOf = (block: TextStyleFields, italic: boolean): CSSProperties =>
  textBlockStyle({ ...block, tracking: 0 }, { italic, lineHeight: block.lineHeight ?? 0, textCase: 'none' }, 1)

/** `lineGap`: the extra leading `lineHeight` adds over the face's own line, between lines only. */
const lineGapOf = (block: TextStyleFields) => (block.lineHeight ? Math.max(block.lineHeight * block.size - naturalLineHeight(block.font, block.size), 0) : 0)

/** A citation: in the block's stored font, size and colour, 700; the theme adds case, tracking and the badge. */
function Citation({ block, look, band }: { block: TextStyleFields; look: Look; band?: boolean }) {
  const caps = look.smallCaps
  const base = styleOf({ ...block, weight: 700 }, false)
  if (band) {
    return (
      <div data-testid="bible-reference" data-placement="band" style={{ ...base, fontFamily: `${FAMILY.sans}, sans-serif`, fontSize: wu(14), fontWeight: 700, color: '#F4EFE3', textAlign: 'center', textTransform: 'uppercase', letterSpacing: '0.3em', lineHeight: 'normal', marginTop: 0, marginBottom: 0 }}>
        {block.text}
      </div>
    )
  }
  if (look.cite === 'badge') {
    const justify = block.alignment === 'center' ? 'center' : block.alignment === 'right' ? 'flex-end' : 'flex-start'
    return (
      <div style={{ display: 'flex', justifyContent: justify }}>
        <span
          data-testid="bible-reference"
          data-placement="badge"
          style={{ ...base, display: 'inline-block', marginTop: 0, marginBottom: 0, padding: `${wu(5)}px ${wu(12)}px`, borderRadius: 999, background: look.accent, color: look.badgeInk, textTransform: caps ? 'uppercase' : 'none', letterSpacing: '0.08em', textAlign: 'center' }}
        >
          {block.text}
        </span>
      </div>
    )
  }
  return (
    <div data-testid="bible-reference" data-placement={look.cite} style={{ ...base, textTransform: caps ? 'uppercase' : 'none', letterSpacing: caps ? '0.14em' : '0.02em' }}>
      {block.text}
    </div>
  )
}

/** One verse number, drawn the theme's way. */
function VerseNumber({ n, style, block, look }: { n: number; style: VerseStyle; block: TextStyleFields; look: Look | undefined }) {
  const accent = look?.accent ?? block.color
  const bold = { fontWeight: 700, fontFamily: `${FAMILY[block.font] ?? FAMILY.sans}, sans-serif` }
  switch (style) {
    case 'superscript':
      return <span data-testid="verse-number" style={{ ...bold, fontSize: `${SUPER * 100}%`, color: accent, lineHeight: 0, verticalAlign: `${block.size * 0.33}px` }}>{n}</span>
    case 'lines':
      return <span data-testid="verse-number" style={{ ...bold, fontSize: `${LINES * 100}%`, color: accent, marginRight: `${LINES_GAP}em` }}>{n}</span>
    case 'margin':
      return <span data-testid="verse-number" style={{ ...bold, flex: 'none', width: `${MARGIN_INDENT * block.size}px`, fontSize: `${MARGIN * block.size}px`, color: accent }}>{n}</span>
    case 'pill': {
      const size = PILL * block.size
      return (
        <span data-testid="verse-number" style={{ ...bold, flex: 'none', fontSize: size, color: look?.ink ?? block.color, background: accent, borderRadius: 999, padding: `${size * 0.3}px ${size * 0.45}px`, marginRight: size * 0.3, lineHeight: 'normal' }}>
          {n}
        </span>
      )
    }
    default:
      return null
  }
}

/** A scripture block: the verses one to a line or run on as one paragraph, per the theme's verse style (C-092's `bibleVerse` list). */
function Scripture({ block, look }: { block: FlowBlock & TextStyleFields; look: Look | undefined }) {
  const verses = block.text.split('\n')
  const start = block.startNumber ?? 1
  const italic = look?.italic ?? false
  const verse: VerseStyle = look?.verse ?? 'plain'
  const stored = block.verseNumbers ?? 'hidden'
  const runsOn = verse === 'superscript' || verse === 'none' ? true : verse === 'plain' ? stored !== 'gutter' : false
  const text = styleOf(block, italic)
  const gap = lineGapOf(block)

  const paragraph = (dropFirst: boolean, quoteOpen: boolean): ReactNode => (
    <div data-testid="scripture" style={text}>
      {quoteOpen && !dropFirst ? '“' : null}
      {verses.map((v, i) => (
        <span key={i}>
          {i > 0 ? ' ' : null}
          {dropFirst && i === 0 ? null : numberFor(i)}
          {dropFirst && i === 0 ? v.slice(1) : v}
        </span>
      ))}
      {look?.quoteMarks ? '”' : null}
    </div>
  )

  /** The run-on number of verse `i`: the theme's superscript, or the stored inline marker (0.5 em raised 0.4 em). */
  const numberFor = (i: number): ReactNode => {
    if (verse === 'superscript') return <><VerseNumber n={start + i} style="superscript" block={block} look={look} />{' '}</>
    if (verse === 'plain' && stored === 'inline') {
      return <><span data-testid="verse-number" style={{ fontSize: '50%', lineHeight: 0, verticalAlign: `${block.size * 0.4}px` }}>{start + i}</span>{' '}</>
    }
    return null
  }

  if (runsOn) {
    const cap = look?.dropCap && verses[0]?.length ? verses[0][0] : null
    if (cap) {
      return (
        <div style={{ display: 'flex', alignItems: 'flex-start', gap: block.size * DROP_CAP * 0.08 }}>
          <span
            data-testid="drop-cap"
            style={{ flex: 'none', fontFamily: `${FAMILY[block.font] ?? FAMILY.sans}, sans-serif`, fontWeight: 700, fontStyle: italic ? 'italic' : 'normal', fontSize: block.size * DROP_CAP, lineHeight: 'normal', color: block.color }}
          >
            {look?.quoteMarks ? '“' : ''}{cap}
          </span>
          <div style={{ flex: 1, minWidth: 0, display: 'flow-root' }}>{paragraph(true, look?.quoteMarks ?? false)}</div>
        </div>
      )
    }
    return paragraph(false, look?.quoteMarks ?? false)
  }

  // One verse to a line. The gutter's numbers share a column as wide as the widest, in the block's colour at 0.6.
  const gutter = verse === 'plain'
  const widest = Math.max(...verses.map((_, i) => String(start + i).length))
  const verseGap = verse === 'lines' ? block.size * LINES_GAP : verse === 'margin' || verse === 'pill' ? block.size * MARGIN_GAP : 0
  return (
    <div data-testid="scripture" style={{ display: 'flex', flexDirection: 'column', gap: gap + verseGap }}>
      {verses.map((v, i) => (
        <div key={i} style={{ display: 'flex', alignItems: 'baseline', gap: gutter ? GUTTER_GAP : 0 }}>
          {gutter ? (
            <span data-testid="verse-number" style={{ flex: 'none', width: `${widest}ch`, textAlign: 'right', fontSize: block.size * GUTTER, opacity: 0.6, color: block.color, fontFamily: text.fontFamily, fontWeight: text.fontWeight }}>
              {start + i}
            </span>
          ) : null}
          {verse === 'margin' || verse === 'pill' ? <VerseNumber n={start + i} style={verse} block={block} look={look} /> : null}
          <div style={{ ...text, flex: 1, minWidth: 0, textAlign: gutter ? 'left' : text.textAlign }}>
            {verse === 'lines' ? <VerseNumber n={start + i} style="lines" block={block} look={look} /> : null}
            {v}
          </div>
        </div>
      ))}
    </div>
  )
}

const isStyled = (b: FlowBlock): b is FlowBlock & TextStyleFields => typeof b.text === 'string' && typeof b.size === 'number'

/**
 * A Bible page, drawn as flow (D29): the blocks in a column that grows with its text, never scaled. `width` and `height` are
 * the stage's, in px; the page lays out in wu (a 440-wide layer scaled by `width / 440`) and reports the height it needs
 * through `onPageHeight`. A themed page sits its blocks in the theme's zone; an unthemed one follows `02` §3a.
 */
export function BiblePage({ document, catalogue, media, width, height, onPageHeight }: {
  document: BibleDocument
  catalogue: DesignCatalogue
  media: Record<string, { url: string }>
  width: number
  height: number
  onPageHeight?: (pixels: number) => void
}) {
  const { content } = document
  const unit = width / PAGE_WIDTH
  const entry = lookupTheme(catalogue, 'bible', document.theme?.id)
  const tier = bibleTier(content.blocks)
  const look = entry ? lookOf(entry, tier) : undefined
  const citations = citationIndexes(content.blocks)
  const bandIndex = look?.cite === 'band' ? (citations[0] ?? null) : null

  const stackRef = useRef<HTMLDivElement>(null)
  const [stackHeight, setStackHeight] = useState(0)
  const [fontTick, setFontTick] = useState(0)

  useEffect(() => {
    const fonts = window.document.fonts
    const bump = () => setFontTick((n) => n + 1)
    fonts.addEventListener('loadingdone', bump)
    void fonts.ready.then(bump)
    return () => fonts.removeEventListener('loadingdone', bump)
  }, [])

  useLayoutEffect(() => {
    const stack = stackRef.current
    if (!stack) return
    const next = stack.getBoundingClientRect().height / unit
    setStackHeight((prev) => (Math.abs(prev - next) < 0.01 ? prev : next))
  }, [content, entry, unit, fontTick])

  const viewport = height / unit
  const zone = entry ? themeZone(entry) : null
  const padding = content.padding
  const stackWidth = zone ? PAGE_WIDTH - zone.left - zone.right : PAGE_WIDTH - 2 * padding
  const stackLeft = zone ? zone.left : padding
  let pageHeight: number
  let stackTop: number
  if (zone) {
    const room = BAND - zone.top - zone.bottom
    const centred = tier === 'short' || tier === 'medium'
    stackTop = zone.top + (centred ? Math.max((room - stackHeight) / 2, 0) : 0)
    pageHeight = Math.max(viewport, stackTop + stackHeight + zone.bottom)
  } else {
    const required = TOP_INSET + padding + stackHeight + padding + END_SPACE
    pageHeight = Math.max(viewport, required)
    const slack = pageHeight - required
    stackTop = TOP_INSET + padding + (content.verticalAlignment === 'center' ? slack / 2 : content.verticalAlignment === 'bottom' ? slack : 0)
  }
  const pagePx = pageHeight * unit
  useEffect(() => { onPageHeight?.(pagePx) }, [onPageHeight, pagePx])

  const decorations = [...normalizeDecorations(entry?.decorations), ...(entry?.split ? [{ kind: 'split', color: entry.split as string }] : [])]
  const drawings: LineArtDrawing[] = content.lineArt ? content.lineArt.map(drawingFromEntry) : entry?.lineArt ? [entry.lineArt as LineArtDrawing] : []
  const bandBlock = bandIndex !== null ? content.blocks[bandIndex] : undefined

  const rendered = content.blocks.map((block, i): ReactNode => {
    if (block.kind === 'spacer') return <div key={block.id} style={{ height: block.height ?? 0 }} />
    if (!isStyled(block)) return null
    if (block.kind === 'text' && citations.includes(i) && look) {
      return i === bandIndex ? null : <Citation key={block.id} block={block} look={look} />
    }
    if (block.kind === 'scripture') return <Scripture key={block.id} block={block} look={look} />
    return <div key={block.id} data-testid="flow-text" style={styleOf(block, false)}>{block.text}</div>
  })

  const inset = wu(22)
  return (
    <div data-testid="bible-page" data-theme={entry?.id ?? ''} style={{ position: 'relative', width, height: pagePx, overflow: 'hidden' }}>
      <PageGround background={document.background} media={media} width={width} />
      <div style={{ position: 'absolute', left: 0, top: 0, width: PAGE_WIDTH, height: pageHeight, transformOrigin: 'top left', transform: `scale(${unit})` }}>
        <div aria-hidden="true" style={{ position: 'absolute', inset: 0, pointerEvents: 'none' }}>
          {entry?.band ? <Band color={entry.band} /> : null}
          {entry ? <Decorations decorations={decorations} accent={entry.accent} ink={entry.ink} span={BAND} pageSpan={Math.max(pageHeight, BAND)} /> : null}
          {entry?.panel ? (
            <Panel rect={{ left: stackLeft - inset, top: stackTop - inset, width: stackWidth + 2 * inset, height: stackHeight + 2 * inset }} fill={fillColor(entry.panel)} accent={entry.accent} topBorder={false} />
          ) : null}
          {drawings.map((d, i) => <LineArt key={i} drawing={d} />)}
        </div>
        {bandBlock && isStyled(bandBlock) && look ? (
          <div style={{ position: 'absolute', left: 0, top: wu(110), width: PAGE_WIDTH }}><Citation block={bandBlock} look={look} band /></div>
        ) : null}
        <div ref={stackRef} data-testid="flow-stack" style={{ position: 'absolute', left: stackLeft, top: stackTop, width: stackWidth, display: 'flex', flexDirection: 'column', gap: BLOCK_GAP }}>
          {rendered}
        </div>
      </div>
    </div>
  )
}
