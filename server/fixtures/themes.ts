/**
 * The app's text-page and Bible-page themes, copied for the fixtures (fixtures-covers-and-themes D6). Imported by
 * fixtures only, never by `server/src/`. The values are the Swift catalogues' — `TextTheme.swift`,
 * `BibleThemeCatalog.swift` — and the two writers store what the app stores when a leader picks a theme:
 * `TextThemeDocument.apply` with `TextThemeEngine.resolve` (text), `BibleTheming.apply` with `BibleTier.resolve`
 * (Bible). Blank slate is in neither list. A drift test reads the Swift files and compares the id sets.
 *
 * Deliberate differences from the app: text height is estimated, not measured (D12), and there is no step-down when
 * the stack overflows the zone. Every number written is rounded to one decimal (gradient blob x and y to four).
 */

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

/** The server stores only 400, 500 and 700 (`TextThemeEngine.snapWeight`). */
function snapWeight(w: number): 400 | 500 | 700 {
  if (w === 600 || w === 800) return 700
  return ([400, 500, 700] as const).reduce((best, c) => (Math.abs(c - w) < Math.abs(best - w) ? c : best))
}

type Alignment = 'center' | 'left'
const aligns = (code: string): [Alignment, Alignment, Alignment] =>
  code.split('').map((c) => (c === 'C' ? 'center' : 'left')) as [Alignment, Alignment, Alignment]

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

type Decoration = 'rule' | 'side' | 'frame' | 'quote' | 'ring' | 'dots' | 'ruled' | 'corners' | 'cross' | 'tab' | 'arch' | 'panel' | 'split'

/** `TextTheme.zone(pad:decorations:)`. */
function textZone(pad: number | undefined, decorations: Decoration[]): TextTheme['zone'] {
  let top = 118
  let bottomInset = 112
  let left = pad ?? 28
  let right = 28
  if (decorations.includes('split')) top = 852 * 0.42 + 30
  if (decorations.includes('arch')) top = 384
  for (const d of decorations) {
    if (d === 'rule' || d === 'tab') top = Math.max(top, 140)
    else if (d === 'cross') top = Math.max(top, 160)
    else if (d === 'frame' || d === 'corners') {
      top = Math.max(top, 126)
      bottomInset = 126
      left = Math.max(left, 40)
      right = 40
    }
  }
  const y = wu(top)
  return { x: wu(left), y, width: wu(393 - left - right), height: 956 - wu(bottomInset) - y }
}

function text(
  id: string, font: string, weight: number, ink: string, accent: string,
  sizes: [number, number, number], align: string, background: TextBackground,
  decorations: Decoration[] = [], pad?: number,
): TextTheme {
  return {
    id, font, weight: snapWeight(weight), ink, accent,
    sizes: sizes.map(wu) as unknown as TextTheme['sizes'],
    alignments: aligns(align),
    zone: textZone(pad, decorations),
    panelInset: decorations.includes('panel') ? wu(22) : 0,
    background,
    needsPhoto: ['photo', 'tint', 'window'].includes(background.kind),
  }
}

const solid = (color: string) => ({ kind: 'solid' as const, color })

export const TEXT_THEMES: readonly TextTheme[] = [
  text('paper', 'serif', 600, '#2A2620', '#B5442C', [32, 21, 17], 'CLL', solid('#F4EFE3'), ['rule']),
  text('midnight', 'display', 700, '#E9ECF5', '#7C9CFF', [34, 22, 17], 'LLL', solid('#0F1424'), ['side']),
  text('sage', 'classic', 600, '#1F3326', '#6F8F72', [36, 23, 17], 'CLL', solid('#DFE7DC'), ['frame']),
  text('citrus', 'display', 800, '#1A1712', '#1A1712', [44, 24, 17], 'LLL', solid('#FFD84D'), ['dots']),
  text('coral', 'display', 700, '#FFFFFF', '#FFE3D6', [36, 22, 17], 'CLL', solid('#FF7A5C'), ['ring']),
  text('notebook', 'mono', 700, '#1F2A44', '#C0392B', [28, 19, 16], 'LLL', solid('#F4EFE3'), ['ruled'], 44),
  text('chalkboard', 'mono', 400, '#F1F1E8', '#E8D9A8', [30, 20, 16], 'CLL', solid('#23302B'), ['rule']),
  text('blush', 'classic', 600, '#5A1A2C', '#5A1A2C', [34, 22, 17], 'CLL', solid('#F6DCD6'), ['quote']),
  text('slate', 'sans', 600, '#FFFFFF', '#9FB4FF', [30, 20, 16], 'LLL', solid('#2B3038'), ['panel']),
  text('gallery', 'serif', 400, '#111111', '#111111', [32, 21, 17], 'CLL', solid('#FFFFFF'), ['frame']),
  text('sunday', 'display', 800, '#FFFFFF', '#FFD23F', [34, 21, 16], 'LLL', solid('#1D2A6B'), ['tab']),
  text('indexcard', 'mono', 400, '#1F2A44', '#D64545', [26, 18, 15], 'LLL', solid('#D9E2EC'), ['panel']),
  text('summit', 'display', 700, '#FFFFFF', '#FFFFFF', [36, 22, 17], 'CLL', { kind: 'photo', wash: 0.45 }),
  text('nightwatch', 'serif', 400, '#FFFFFF', '#FFFFFF', [32, 21, 17], 'CLL', { kind: 'photo', wash: 0.5 }, ['corners']),
  text('stillwater', 'classic', 600, '#FFFFFF', '#CFE0FF', [36, 23, 17], 'CLL', { kind: 'photo', wash: 0.55 }),
  text('glass', 'sans', 600, '#1A1D29', '#3B5BDB', [28, 19, 15], 'LLL', { kind: 'photo', wash: 0.1 }, ['panel']),
  text('meadow', 'serif', 600, '#F3EAD6', '#C9A96A', [28, 19, 15], 'LLL', { kind: 'photo', wash: null }, ['split']),
  text('window', 'classic', 600, '#2A2620', '#8A6D3B', [28, 18, 15], 'CLL', { kind: 'window', color: '#EFE7DA' }, ['arch']),
  text('violethour', 'display', 700, '#FFFFFF', '#D9D2FF', [36, 22, 17], 'CLL', { kind: 'tint', wash: '#34228C' }, ['rule']),
  text('deepteal', 'serif', 600, '#FFFFFF', '#FFCF8B', [34, 22, 17], 'CLL', { kind: 'tint', wash: '#0A4654' }, ['ring']),
  text('wine', 'classic', 600, '#FFFFFF', '#D9B26F', [36, 23, 17], 'CLL', { kind: 'tint', wash: '#5C162C' }, ['quote']),
  text('forest', 'serif', 600, '#FFFFFF', '#E8D9A8', [34, 22, 17], 'CLL', { kind: 'tint', wash: '#16402C' }, ['cross']),
  text('dawn', 'display', 700, '#3A1420', '#3A1420', [36, 22, 17], 'CLL', {
    kind: 'gradient', base: '#FDA4AF',
    blobs: [
      { x: 0.35, y: 0.15, r: 1.0, color: '#FFD6A5' },
      { x: 0.55, y: 1.19, r: 0.9, color: '#FDA4AF' },
      { x: 0.65, y: 2.17, r: 1.0, color: '#C084FC' },
    ],
  }),
  text('aurora', 'sans', 600, '#FFFFFF', '#A7F3D0', [32, 21, 16], 'LLL', {
    kind: 'gradient', base: '#0B1026',
    blobs: [
      { x: 0.2, y: 0.43, r: 0.86, color: '#2DD4BF' },
      { x: 0.85, y: 1.52, r: 0.87, color: '#7C3AED' },
    ],
  }, ['side']),
]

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

interface BibleOptions {
  weight?: number
  align?: string
  citeFont?: string
  pad?: number
  lineHeight?: number
}

function bibleTheme(
  id: string, font: string, ink: string, accent: string, sizes: [number, number, number],
  verse: VerseStyle, cite: CitePlacement, background: BibleBackground, o: BibleOptions = {},
): BibleTheme {
  return {
    id, font, weight: snapWeight(o.weight ?? 500), ink, accent, sizes,
    alignments: aligns(o.align ?? 'CLL'),
    verse, cite,
    citeFont: o.citeFont ?? 'sans',
    padding: Math.min(Math.max(o.pad ?? 28, 16), 64),
    lineHeight: o.lineHeight ?? 1.35,
    background,
    needsPhoto: background.kind === 'photo' || background.kind === 'tint',
  }
}

const LLL = { align: 'LLL' }

export const BIBLE_THEMES: readonly BibleTheme[] = [
  bibleTheme('parchment', 'serif', '#2A2620', '#B5442C', [30, 20, 17], 'lines', 'top', solid('#F4EFE3'), { weight: 400 }),
  bibleTheme('psalter', 'classic', '#1B1A17', '#8A6D3B', [32, 21, 17], 'margin', 'top', solid('#FFFFFF'), { weight: 400 }),
  bibleTheme('redletter', 'serif', '#1B1A17', '#B91C1C', [30, 20, 17], 'superscript', 'bottom', solid('#FBF8F1'), { weight: 400 }),
  bibleTheme('chapel', 'classic', '#F3EAD6', '#C9A96A', [32, 21, 17], 'margin', 'top', solid('#1F3B2F'), { weight: 400 }),
  bibleTheme('lamp', 'serif', '#F3E9D2', '#E7B75F', [30, 20, 17], 'superscript', 'bottom', solid('#0F1424'), { weight: 400 }),
  bibleTheme('stone', 'sans', '#2B2B2B', '#2B2B2B', [28, 19, 16], 'lines', 'top', solid('#E4E2DC'), LLL),
  bibleTheme('indigo', 'display', '#FFFFFF', '#FF9F7A', [30, 19, 16], 'lines', 'top', solid('#221D4F'), { ...LLL, weight: 600 }),
  bibleTheme('monostudy', 'mono', '#1F2A44', '#C0392B', [24, 17, 15], 'lines', 'top', solid('#F4EFE3'),
    { ...LLL, weight: 400, citeFont: 'mono', pad: 44 }),
  bibleTheme('highlighter', 'sans', '#16181D', '#FFE066', [28, 19, 16], 'pill', 'badge', solid('#FFFFFF'), LLL),
  bibleTheme('blueprint', 'mono', '#EAF2FF', '#7FB8FF', [24, 17, 15], 'lines', 'top', solid('#12355B'),
    { ...LLL, weight: 400, citeFont: 'mono' }),
  bibleTheme('editorial', 'classic', '#111111', '#111111', [30, 20, 17], 'superscript', 'top', solid('#FFFFFF'), { ...LLL, weight: 400 }),
  bibleTheme('ember', 'serif', '#FFD9B8', '#FF8A4C', [30, 20, 17], 'lines', 'top', solid('#2A1410'), { weight: 400 }),
  bibleTheme('sky', 'sans', '#14324A', '#14324A', [28, 19, 16], 'superscript', 'badge', solid('#DCECF7'), LLL),
  bibleTheme('scroll', 'serif', '#2A2620', '#6B2D1F', [30, 20, 17], 'superscript', 'band', solid('#F4EFE3'), { weight: 400 }),
  bibleTheme('nightpsalm', 'serif', '#FFFFFF', '#FFFFFF', [30, 20, 17], 'superscript', 'badge', { kind: 'photo', wash: 0.55 }, { weight: 400 }),
  bibleTheme('stillwaters', 'classic', '#FFFFFF', '#CFE0FF', [32, 21, 17], 'margin', 'bottom', { kind: 'photo', wash: 0.55 }, { weight: 400 }),
  bibleTheme('hillside', 'serif', '#1A1D29', '#2F6B3A', [26, 18, 15], 'superscript', 'top', { kind: 'photo', wash: 0.05 }, { ...LLL, weight: 400 }),
  bibleTheme('summitpanel', 'serif', '#F3EAD6', '#C9A96A', [26, 18, 15], 'lines', 'top', { kind: 'photo', wash: 0 }, { ...LLL, weight: 400 }),
  bibleTheme('tintviolet', 'display', '#FFFFFF', '#D9D2FF', [30, 19, 16], 'lines', 'top', { kind: 'tint', rgb: '52,34,140' }, { weight: 600 }),
  bibleTheme('tintteal', 'serif', '#FFFFFF', '#FFCF8B', [30, 20, 17], 'superscript', 'top', { kind: 'tint', rgb: '10,70,84' }, { weight: 400 }),
  bibleTheme('tintwine', 'classic', '#FFFFFF', '#D9B26F', [32, 21, 17], 'margin', 'top', { kind: 'tint', rgb: '92,22,44' }, { weight: 400 }),
  bibleTheme('tintforest', 'serif', '#FFFFFF', '#E8D9A8', [30, 20, 17], 'superscript', 'bottom', { kind: 'tint', rgb: '22,64,44' }, { weight: 400 }),
  bibleTheme('morning', 'serif', '#3A1420', '#A13A4F', [30, 20, 17], 'lines', 'top',
    { kind: 'gradient', css: 'linear-gradient(170deg,#FFF1D6 0%,#FFD6C2 60%,#F9B4C8 100%)' }, { weight: 400 }),
  bibleTheme('minimal', 'sans', '#1A1D29', '#8A90A6', [28, 19, 16], 'none', 'bottom',
    { kind: 'gradient', css: 'linear-gradient(180deg,#FFFFFF,#F1F3F7)' }, { ...LLL, weight: 400 }),
]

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
