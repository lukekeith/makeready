/**
 * The app's text-page and Bible-page themes for the fixtures (fixtures-covers-and-themes D6). Imported by
 * fixtures only, never by `server/src/`. The values are read from `data/design-catalogue.json` (member-preview D19),
 * itself ported from the Swift catalogues — `TextTheme.swift`, `BibleThemeCatalog.swift` — and the two writers store what the app stores when a leader picks a theme:
 * `TextThemeDocument.apply` with `TextThemeEngine.resolve` (text), `BibleTheming.apply` with `BibleTier.resolve`
 * (Bible). Blank slate is in neither list. A drift test reads the Swift files and compares the file's id sets.
 *
 * Deliberate differences from the app: text height is estimated, not measured (D12), and there is no step-down when
 * the stack overflows the zone. Every number written is rounded to one decimal (gradient blob x and y to four).
 */

import { getDesignCatalogue } from '../src/services/design-catalogue.service.js'

type Doc = Record<string, any>

// ---------------------------------------------------------------------------------------------------------------------
// Shared helpers

/** A proof value (393 wide) in canvas units (440 wide). */
const wu = (proof: number) => (proof * 440) / 393
const round1 = (n: number) => Math.round(n * 10) / 10
const round4 = (n: number) => Math.round(n * 10000) / 10000
const BLACK = '#000000'
const TINT_WASH_OPACITY = 0.8
const clone = <T>(doc: T): T => structuredClone(doc)

type Alignment = 'center' | 'left'

const imageFor = (mediaId: string | null) =>
  mediaId ? { image: { mediaId, focal: { x: 0.5, y: 0.5 } } } : {}

// ---------------------------------------------------------------------------------------------------------------------
// Text themes

export type TextBackground =
  | { kind: 'solid'; color: string }
  | { kind: 'photo'; wash: number | null }
  | { kind: 'tint'; wash: string }
  | { kind: 'gradient'; base: string; blobs: Array<{ x: number; y: number; r: number; color: string }> }
  | { kind: 'window'; color: string }

export interface TextTheme {
  readonly id: string
  readonly font: string
  /** Stored weight: 400, 500 or 700. */
  readonly weight: number
  readonly ink: string
  readonly accent: string
  /** Size at short, medium, long, in 440-wide units. */
  readonly sizes: readonly [number, number, number]
  readonly alignments: readonly [Alignment, Alignment, Alignment]
  /** The layout zone, 440 × 956 units. */
  readonly zone: { readonly x: number; readonly y: number; readonly width: number; readonly height: number }
  readonly panelInset: number
  readonly background: TextBackground
  /** True when the theme's background is a photo, a tint or a window — it wants a picture. */
  readonly needsPhoto: boolean
}

/** The 24 text themes, read from the design catalogue file (D19) — `data/design-catalogue.json` is the one definition. */
export const TEXT_THEMES: readonly TextTheme[] = getDesignCatalogue().body.textThemes

type TextTier = 'short' | 'medium' | 'long'

/** `TextThemeEngine.tier(forCount:)` over the objects' summed trimmed character counts. */
function textTier(texts: string[]): TextTier {
  const count = texts.reduce((sum, t) => sum + Array.from(t.trim()).length, 0)
  if (count <= 120) return 'short'
  if (count <= 350) return 'medium'
  return 'long'
}

/** D12's estimate: per paragraph, lines = ceil(characters × size × 0.5 ÷ width); height = lines × size × line height. */
function estimateHeight(textValue: string, size: number, lineHeight: number, width: number): number {
  const lines = textValue
    .split('\n')
    .reduce((sum, p) => sum + Math.max(1, Math.ceil((Array.from(p).length * size * 0.5) / width)), 0)
  return lines * size * lineHeight
}

function textBackground(theme: TextTheme, mediaId: string | null): Doc {
  const b = theme.background
  const wash = (color: string, opacity: number) => ({ wash: { color, opacity } })
  switch (b.kind) {
    case 'solid':
      return { color: b.color }
    case 'photo':
      return {
        color: b.wash === null ? '#13261A' : BLACK,
        ...imageFor(mediaId),
        ...(b.wash === null ? {} : wash(BLACK, b.wash)),
      }
    case 'tint':
      return { color: BLACK, ...wash(b.wash, TINT_WASH_OPACITY), ...imageFor(mediaId) }
    case 'gradient':
      return {
        color: b.base,
        gradient: {
          style: 'blobs',
          base: b.base,
          blobs: b.blobs.map((blob) => ({ ...blob, x: round4(blob.x), y: round4(blob.y) })),
        },
      }
    case 'window':
      return { color: b.color, ...imageFor(mediaId) }
  }
}

/** Themes a lesson may use: all of them when pictures are available, else the ones that need none. */
export const eligibleTextThemes = (picturesAvailable: boolean): readonly TextTheme[] =>
  picturesAvailable ? TEXT_THEMES : TEXT_THEMES.filter((t) => !t.needsPhoto)

/**
 * A text page with the theme applied, as `TextThemeDocument.apply` stores it. `pictureMediaId` is the media the
 * theme's photo, tint or window shows (null: none). A page that already has its own image keeps its whole
 * background (D5, D17). Returns a new document; the input is not touched.
 */
export function applyTextTheme(doc: Doc, theme: TextTheme, pictureMediaId: string | null): Doc {
  const out = clone(doc)
  const objects: Doc[] = out.content.objects
  const tier = textTier(objects.map((o) => o.text ?? ''))
  const tierIndex = { short: 0, medium: 1, long: 2 }[tier]
  const size = theme.sizes[tierIndex]
  const lineHeight = tier === 'short' ? 1.18 : 1.35
  const width = theme.zone.width - 2 * theme.panelInset
  const gap = wu(12)
  const heights = objects.map((o) => estimateHeight(o.text ?? '', size, lineHeight, width))
  const total = heights.reduce((a, b) => a + b, 0) + gap * Math.max(0, heights.length - 1)
  let top = tier === 'long' ? theme.zone.y + theme.panelInset : theme.zone.y + theme.zone.height / 2 - total / 2

  out.theme = { ...out.theme, id: theme.id }
  if (!out.background?.image) out.background = textBackground(theme, pictureMediaId)
  out.content.verticalAnchor = tier === 'long' ? 'top' : 'center'
  objects.forEach((o, i) => {
    o.font = theme.font
    o.weight = theme.weight
    o.size = round1(size)
    o.color = theme.ink
    o.alignment = theme.alignments[tierIndex]
    o.transform = {
      ...o.transform,
      x: round1(theme.zone.x + theme.zone.width / 2),
      y: round1(top + heights[i] / 2),
      width: round1(width),
      scale: 1,
      rotation: 0,
    }
    delete o.themeOverrides
    delete o.effect
    delete o.animation
    top += heights[i] + gap
  })
  return out
}

// ---------------------------------------------------------------------------------------------------------------------
// Bible themes

export type BibleBackground =
  | { kind: 'solid'; color: string }
  | { kind: 'photo'; wash: number }
  | { kind: 'tint'; rgb: string }
  | { kind: 'gradient'; css: string }

type VerseStyle = 'lines' | 'margin' | 'superscript' | 'pill' | 'none' | 'plain'
type CitePlacement = 'top' | 'bottom' | 'badge' | 'band'

export interface BibleTheme {
  readonly id: string
  readonly font: string
  readonly weight: number
  readonly ink: string
  readonly accent: string
  /** Scripture size at short, medium, long. */
  readonly sizes: readonly [number, number, number]
  readonly alignments: readonly [Alignment, Alignment, Alignment]
  readonly verse: VerseStyle
  readonly cite: CitePlacement
  readonly citeFont: string
  readonly padding: number
  readonly lineHeight: number
  readonly background: BibleBackground
  /** True when the theme's background is a photo or a tint. */
  readonly needsPhoto: boolean
}

/** The 24 Bible themes, read from the design catalogue file (D19). */
export const BIBLE_THEMES: readonly BibleTheme[] = getDesignCatalogue().body.bibleThemes

export const eligibleBibleThemes = (picturesAvailable: boolean): readonly BibleTheme[] =>
  picturesAvailable ? BIBLE_THEMES : BIBLE_THEMES.filter((t) => !t.needsPhoto)

type BibleTier = 'short' | 'medium' | 'long' | 'passage'

/** `BibleTier.of(verseCount:)`. */
function bibleTierOf(verseCount: number): BibleTier {
  if (verseCount < 2) return 'short'
  if (verseCount <= 5) return 'medium'
  if (verseCount <= 8) return 'long'
  return 'passage'
}

/** `BibleTier.verseCount(in:)`: each scripture block counts its paired passage's verses, or 1 when it has none. */
function verseCount(content: Doc): number {
  const passages: Doc[] = content.passages ?? []
  const claimed = new Set<number>()
  let total = 0
  for (const block of content.blocks as Doc[]) {
    if (block.kind !== 'scripture') continue
    const r = block.reference
    const at = r
      ? passages.findIndex(
          (p, i) =>
            !claimed.has(i) && p.bookNumber === r.start.book && p.bookNumber === r.end.book &&
            p.chapterStart === r.start.chapter && p.chapterEnd === r.end.chapter &&
            p.verseStart === r.start.verse && p.verseEnd === r.end.verse,
        )
      : -1
    if (at < 0) {
      total += 1
      continue
    }
    claimed.add(at)
    total += Math.max(passages[at].verseEnd - passages[at].verseStart + 1, 1)
  }
  return total
}

/** `BibleTier.storedVerseNumbers`. */
function storedVerseNumbers(theme: BibleTheme, tier: BibleTier): 'gutter' | 'hidden' | 'inline' {
  if (tier === 'short' && theme.verse !== 'plain') return 'hidden'
  if (theme.verse === 'margin') return 'gutter'
  if (theme.verse === 'none') return 'hidden'
  return 'inline'
}

const isCitation = (b: Doc) => b.kind === 'text' && b.role === 'citation'

/** `BibleTheming.ordered`: each citation sits next to the scripture block it is paired with. */
function orderBlocks(blocks: Doc[], placement: CitePlacement): Doc[] {
  const claimed = new Set<number>()
  const pairs = new Map<number, number>()
  blocks.forEach((b, i) => {
    if (b.kind !== 'scripture') return
    const found = [i - 1, i + 1].filter((n) => n >= 0 && n < blocks.length && !claimed.has(n)).find((n) => isCitation(blocks[n]))
    if (found !== undefined) {
      claimed.add(found)
      pairs.set(i, found)
    }
  })
  const result: Doc[] = []
  blocks.forEach((b, i) => {
    if (claimed.has(i)) return
    const cite = pairs.get(i)
    if (cite === undefined) result.push(b)
    else result.push(...(placement === 'bottom' ? [b, blocks[cite]] : [blocks[cite], b]))
  })
  return result
}

/** `BibleTheming.blobGradient(fromLinear:)`: every stop is a blob along the gradient's axis; the first is the base. */
function blobGradient(css: string): Doc {
  const inner = css.slice(css.indexOf('(') + 1, css.lastIndexOf(')'))
  const parts = inner.split(',').map((s) => s.trim())
  const degrees = Number.parseFloat(parts.shift()!.replace('deg', ''))
  const stops = parts.map((part, index) => {
    const [color, percent] = part.split(' ')
    const position = (percent === undefined ? (index / (parts.length - 1)) * 100 : Number.parseFloat(percent)) / 100
    return { color, position }
  })
  const angle = (degrees * Math.PI) / 180
  return {
    style: 'blobs',
    base: stops[0].color,
    blobs: stops.map((s) => ({
      x: round4(0.5 + Math.sin(angle) * (s.position - 0.5)),
      y: round4(0.5 - Math.cos(angle) * (s.position - 0.5)),
      r: 0.9,
      color: s.color,
    })),
  }
}

function bibleBackground(theme: BibleTheme, mediaId: string | null): Doc {
  const b = theme.background
  switch (b.kind) {
    case 'solid':
      return { color: b.color }
    case 'photo':
      return { color: BLACK, ...imageFor(mediaId), ...(b.wash > 0 ? { wash: { color: BLACK, opacity: b.wash } } : {}) }
    case 'tint': {
      const hex = `#${b.rgb.split(',').map((n) => Number(n).toString(16).toUpperCase().padStart(2, '0')).join('')}`
      return { color: BLACK, wash: { color: hex, opacity: TINT_WASH_OPACITY }, ...imageFor(mediaId) }
    }
    case 'gradient': {
      const gradient = blobGradient(b.css)
      return { color: gradient.base, gradient }
    }
  }
}

/**
 * A Bible flow page with the theme applied, as `BibleTheming.apply` stores it: id, background, block styles,
 * padding, vertical alignment and citation order. A page that already has its own image keeps its whole
 * background (D5, D17). Returns a new document; the input is not touched.
 */
export function applyBibleTheme(doc: Doc, theme: BibleTheme, pictureMediaId: string | null): Doc {
  const out = clone(doc)
  const content: Doc = out.content
  const tier = bibleTierOf(verseCount(content))
  const sizeIndex = tier === 'short' ? 0 : tier === 'medium' ? 1 : 2
  const scriptureSize = tier === 'passage' ? Math.max(theme.sizes[2] - 1, 14) : theme.sizes[sizeIndex]
  const alignment = theme.alignments[sizeIndex]
  const lineHeight = tier === 'short' ? 1.18 : theme.lineHeight

  content.blocks = orderBlocks(content.blocks, theme.cite).map((block: Doc) => {
    if (block.kind === 'spacer') return block
    if (isCitation(block)) {
      return {
        ...block,
        font: theme.citeFont,
        weight: 700,
        size: 13,
        color: theme.cite === 'badge' ? theme.ink : theme.accent,
        alignment,
      }
    }
    return {
      ...block,
      font: theme.font,
      weight: theme.weight,
      size: scriptureSize,
      color: theme.ink,
      alignment,
      lineHeight,
      ...(block.kind === 'scripture' ? { verseNumbers: storedVerseNumbers(theme, tier) } : {}),
    }
  })
  content.padding = theme.padding
  content.verticalAlignment = tier === 'short' || tier === 'medium' ? 'center' : 'top'
  out.theme = { ...out.theme, id: theme.id }
  if (!out.background?.image) out.background = bibleBackground(theme, pictureMediaId)
  return out
}
