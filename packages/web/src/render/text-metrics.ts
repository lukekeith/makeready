// D12 in CSS: how the iPhone editor canvas (C-092) lays text out, which every renderer matches
// (docs/features/activity-viewer/02-content-schema.md §4, "Text metrics").
//
//  - Line spacing lies between lines only. CSS puts half of it above and below every line, so a block
//    pulls half the gap back at its top and at its bottom edge.
//  - No letter-spacing: `tracking` is decoded and never applied.
//  - A stored `lineHeight` counts only on a themed page. An unthemed object sets its lines at the face's
//    natural height, as the native viewer does.
import type { CSSProperties } from 'react'
import { markTone, parseColour, type Tone } from '../viewer/ground'

/** The font keys of `02` §6, each the families `fonts.css` declares. */
export const FAMILY: Record<string, string> = { display: 'MR Display', sans: 'MR Sans', serif: 'MR Serif', mono: 'MR Mono', classic: 'MR Classic' }

/** A poll or write page's resolved theme colours and font key (D43). */
export type PageStyle = { ink: string; accent: string; font: string }

/** The page's root class and variables for a `style`; nothing without one, so the page draws as before (D43). */
export function pageStyle(style?: PageStyle): { className: string; vars: CSSProperties } {
  if (!style) return { className: '', vars: {} }
  return { className: ' is-styled', vars: { '--page-ink': style.ink, '--page-accent': style.accent, '--page-font': FAMILY[style.font] ?? FAMILY.sans } as CSSProperties }
}

/**
 * An unthemed poll or write page's tone on its ground (lesson-cleanup L10): `dark` text on a pale ground, `light` on a dark
 * one or none — as YouTube tones its title (D44). A themed page has no tone: its `style` sets the ink.
 */
export function pageTone(style: PageStyle | undefined, ground: string | undefined): Tone | undefined {
  if (style) return undefined
  const rgb = ground ? parseColour(ground) : null
  return rgb ? markTone(rgb) : 'light'
}

/**
 * A face's natural line height as a multiple of its size: hhea ascent + descent + line gap over
 * unitsPerEm. This is what CoreText gives the canvas (ascent + descent + leading) and what the engine's
 * `line-height: normal` resolves to; it is written out so a themed gap can be computed (`max(1.18 × size − natural, 0)`).
 * Read from the bundled TTFs; every weight and italic of a family shares it.
 */
const NATURAL: Record<string, number> = { display: 1.5, sans: 1.2099609375, serif: 1.371, mono: 1.123046875, classic: 1.333 }

/** The canvas draws three weights: below 450 Regular, below 600 Medium, else Bold. Courier Prime has no Medium, so it draws Regular. */
export const drawnWeight = (font: string, weight: number) => (weight < 450 ? 400 : weight < 600 ? (font === 'mono' ? 400 : 500) : 700)

/** A face's natural line height at `size`, in the unit of `size`. */
export const naturalLineHeight = (font: string, size: number) => (NATURAL[font] ?? NATURAL.sans) * size

export type CanvasTextObject = {
  text: string
  font: string
  weight: number
  size: number
  alignment: string
  color: string
  /** Stored line spacing: read on a themed page only. */
  lineHeight?: number
  /** Decoded and never applied. */
  tracking?: number
  themeOverrides?: string[]
}

/** The part of a catalogue text theme the layout reads (C5's `textThemes[]` entry). */
export type CatalogueTextTheme = { sizes: number[]; italic: boolean; lineHeight: number[]; textCase: string[] }

/** A text theme as drawn on one page: its tier's line height and case, and its italic. */
export type TextThemeStyle = { italic: boolean; lineHeight: number; textCase: string }

/** `TextThemeEngine.tier(forCount:)`: up to 120 characters short, up to 350 medium, more long. */
const tierFor = (count: number) => (count <= 120 ? 0 : count <= 350 ? 1 : 2)

/**
 * `TextThemeEngine.drawTier`: a stored `top` anchor is long; otherwise, from the tier the characters
 * give, down to the first tier whose size is the stored size of the first object that did not override size.
 */
export function drawTier(objects: CanvasTextObject[], verticalAnchor: string, theme: Pick<CatalogueTextTheme, 'sizes'>): number {
  if (verticalAnchor === 'top') return 2
  const counted = tierFor(objects.reduce((n, o) => n + o.text.trim().length, 0))
  const first = objects.find((o) => !o.themeOverrides?.includes('size'))
  if (!first) return counted
  for (let tier = counted; tier <= 2; tier++) if (Math.abs(theme.sizes[tier] - first.size) <= 0.5) return tier
  return counted
}

/** The theme as one page draws it: the tier is set by the page's objects together, so it is resolved once per page. */
export function resolveTextTheme(theme: CatalogueTextTheme, objects: CanvasTextObject[], verticalAnchor: string): TextThemeStyle {
  const tier = drawTier(objects, verticalAnchor, theme)
  return { italic: theme.italic, lineHeight: theme.lineHeight[tier], textCase: theme.textCase[tier] }
}

/**
 * The CSS for one canvas text object: `unit` is CSS pixels per canvas unit (viewport width ÷ 440). The caller sets the width
 * (`transform.width × unit`) and places the block; this is the type and the line box.
 */
export function textBlockStyle(object: CanvasTextObject, theme: TextThemeStyle | undefined, unit = 1): CSSProperties {
  const size = object.size * unit
  const natural = naturalLineHeight(object.font, size)
  const gap = theme ? Math.max(theme.lineHeight * size - natural, 0) : 0
  return {
    fontFamily: `${FAMILY[object.font] ?? FAMILY.sans}, sans-serif`,
    fontSize: `${size}px`,
    fontWeight: drawnWeight(object.font, object.weight),
    fontStyle: theme?.italic ? 'italic' : 'normal',
    textTransform: theme?.textCase === 'upper' ? 'uppercase' : theme?.textCase === 'lower' ? 'lowercase' : 'none',
    textAlign: object.alignment as CSSProperties['textAlign'],
    color: object.color,
    letterSpacing: 'normal',
    lineHeight: `${natural + gap}px`,
    // Half the gap is above every line and below it; the block's first line and last keep none of it.
    marginTop: `${-gap / 2}px`,
    marginBottom: `${-gap / 2}px`,
    overflowWrap: 'break-word',
  }
}
