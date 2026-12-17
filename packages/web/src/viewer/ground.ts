/**
 * What colour is behind the rail on a page, so its marks can contrast with it (owner 2026-12-16: no pill behind them).
 * The page is read as it is drawn: every element under the rail's point, bottom to top — its background colour, a
 * top-to-bottom gradient at that height, or a photo as its stored dominant colour — composited over the stage.
 */

export type RGBA = readonly [number, number, number, number]
export type Tone = 'light' | 'dark'

/** White marks (`light`) or black ones (`dark`): whichever contrasts more with `ground` (WCAG relative luminance). */
export function markTone(ground: readonly number[]): Tone {
  const channel = (c: number) => {
    const s = c / 255
    return s <= 0.03928 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4
  }
  const l = 0.2126 * channel(ground[0]) + 0.7152 * channel(ground[1]) + 0.0722 * channel(ground[2])
  return 1.05 / (l + 0.05) >= (l + 0.05) / 0.05 ? 'light' : 'dark'
}

/** Hex, `rgb()` and `rgba()` as the browser reports them; null for any other syntax (the browser reads those). */
export function parseColour(text: string): RGBA | null {
  const s = text.trim()
  const hex = s.match(/^#([0-9a-f]{3}|[0-9a-f]{6})$/i)
  if (hex) {
    const h = hex[1].length === 3 ? hex[1].split('').map((c) => c + c).join('') : hex[1]
    return [parseInt(h.slice(0, 2), 16), parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16), 1]
  }
  const fn = s.match(/^rgba?\(\s*([\d.]+)[,\s]+([\d.]+)[,\s]+([\d.]+)(?:\s*[,/]\s*([\d.]+%?))?\s*\)$/i)
  if (!fn) return null
  const alpha = fn[4] === undefined ? 1 : fn[4].endsWith('%') ? Number(fn[4].slice(0, -1)) / 100 : Number(fn[4])
  return [Number(fn[1]), Number(fn[2]), Number(fn[3]), alpha]
}

/** Splits on the commas that are not inside parentheses. */
function topLevel(list: string): string[] {
  const parts: string[] = []
  let depth = 0
  let start = 0
  for (let i = 0; i < list.length; i++) {
    if (list[i] === '(') depth++
    else if (list[i] === ')') depth--
    else if (list[i] === ',' && depth === 0) {
      parts.push(list.slice(start, i).trim())
      start = i + 1
    }
  }
  parts.push(list.slice(start).trim())
  return parts
}

/**
 * A top-to-bottom `linear-gradient(...)` as stops with their colour text and position (0...1); null for any other image —
 * another direction, a radial or a repeating gradient, a url. Stops with no position spread evenly between their neighbours.
 */
export function parseLinearGradient(image: string): { colour: string; at: number }[] | null {
  const m = image.trim().match(/^linear-gradient\((.*)\)$/s)
  if (!m) return null
  const parts = topLevel(m[1])
  if (/^(to |[\d.]+(deg|turn|rad))/.test(parts[0])) {
    if (!/^(to bottom|180deg|0\.5turn)$/.test(parts[0])) return null
    parts.shift()
  }
  const stops = parts.map((part) => {
    const pos = part.match(/\s([\d.]+)%$/)
    return { colour: pos ? part.slice(0, pos.index).trim() : part, at: pos ? Number(pos[1]) / 100 : NaN }
  })
  if (stops.length < 2) return null
  if (Number.isNaN(stops[0].at)) stops[0].at = 0
  if (Number.isNaN(stops[stops.length - 1].at)) stops[stops.length - 1].at = 1
  for (let i = 1; i < stops.length - 1; i++) {
    if (!Number.isNaN(stops[i].at)) continue
    let j = i
    while (Number.isNaN(stops[j].at)) j++
    const from = stops[i - 1].at
    stops[i].at = from + (stops[j].at - from) / (j - i + 1)
  }
  return stops
}

/** The colour of a gradient's stops at `t` (0 top, 1 bottom), held at the ends. */
export function gradientAt(stops: { colour: RGBA; at: number }[], t: number): RGBA {
  if (t <= stops[0].at) return stops[0].colour
  for (let i = 1; i < stops.length; i++) {
    const a = stops[i - 1]
    const b = stops[i]
    if (t <= b.at) {
      const f = b.at === a.at ? 1 : (t - a.at) / (b.at - a.at)
      return a.colour.map((c, k) => Math.round((c + (b.colour[k] - c) * f) * 1000) / 1000) as unknown as RGBA
    }
  }
  return stops[stops.length - 1].colour
}

/** The url of a `url("…")` background image; null for anything else. */
export function cssUrl(image: string): string | null {
  const m = image.trim().match(/^url\(\s*["']?(.*?)["']?\s*\)$/)
  return m ? m[1] : null
}

/** A 1 × 1 canvas: the browser reads any colour syntax (`oklch`, `color-mix`) and composites the layers. */
function scratch(): CanvasRenderingContext2D | null {
  const canvas = document.createElement('canvas')
  canvas.width = 1
  canvas.height = 1
  return canvas.getContext('2d', { willReadFrequently: true })
}

/** Any CSS colour as RGBA, via the canvas when it isn't hex or `rgb()`. */
function readColour(ctx: CanvasRenderingContext2D, text: string): RGBA | null {
  const parsed = parseColour(text)
  if (parsed) return parsed
  ctx.save()
  ctx.globalCompositeOperation = 'copy'
  ctx.fillStyle = '#00000000'
  ctx.fillStyle = text
  ctx.fillRect(0, 0, 1, 1)
  const [r, g, b, a] = ctx.getImageData(0, 0, 1, 1).data
  ctx.restore()
  return [r, g, b, a / 255]
}

const rgba = (c: RGBA) => `rgba(${c[0]}, ${c[1]}, ${c[2]}, ${c[3]})`

/** The z-index that orders `el` among the page's layers: its own, or the nearest positioned ancestor's below `page`. */
function layerOf(el: Element, page: Element): number {
  for (let node: Element | null = el; node && node !== page; node = node.parentElement) {
    const z = Number.parseInt(getComputedStyle(node).zIndex, 10)
    if (!Number.isNaN(z)) return z
  }
  return 0
}

/** The product of the opacities from `el` up to `page`. */
function opacityOf(el: Element, page: Element): number {
  let o = 1
  for (let node: Element | null = el; node && node !== page.parentElement; node = node.parentElement) o *= Number(getComputedStyle(node).opacity)
  return o
}

/**
 * The ground on `page` at `points` (px from the page's top left, as if it were at rest): every element under each point,
 * in paint order, composited over `base`. A photo is its stored dominant colour (`photoColour`, by url); one with none, a
 * radial or repeating gradient and text are left out — the marks' halo covers those. The points' colours are averaged.
 */
export function sampleGround(page: HTMLElement, points: { x: number; y: number }[], base: string, photoColour: (url: string) => string | undefined): RGBA {
  // Two canvases: one reads colours, the other holds the composite being built.
  const reader = scratch()
  const ctx = scratch()
  if (!reader || !ctx) return [0, 0, 0, 1]
  const box = page.getBoundingClientRect()
  const elements = [page, ...page.querySelectorAll<HTMLElement>('*')].map((el, order) => ({ el, order, rect: el.getBoundingClientRect() }))
  const sum = [0, 0, 0]
  for (const point of points) {
    const x = box.left + point.x
    const y = box.top + point.y
    const under = elements
      .filter(({ rect }) => rect.width > 0 && rect.height > 0 && x >= rect.left && x < rect.right && y >= rect.top && y < rect.bottom)
      .map((u) => ({ ...u, layer: layerOf(u.el, page) }))
      .sort((a, b) => a.layer - b.layer || a.order - b.order)
    ctx.globalCompositeOperation = 'copy'
    ctx.globalAlpha = 1
    ctx.fillStyle = rgba(readColour(reader, base) ?? [0, 0, 0, 1])
    ctx.fillRect(0, 0, 1, 1)
    ctx.globalCompositeOperation = 'source-over'
    for (const { el, rect } of under) {
      const style = getComputedStyle(el)
      const opacity = opacityOf(el, page)
      if (opacity <= 0) continue
      const fill = (c: RGBA | null) => {
        if (!c || c[3] <= 0) return
        ctx.globalAlpha = opacity
        ctx.fillStyle = rgba(c)
        ctx.fillRect(0, 0, 1, 1)
      }
      fill(readColour(reader, style.backgroundColor))
      for (const image of topLevel(style.backgroundImage).reverse()) {
        const url = cssUrl(image)
        if (url) {
          const dominant = photoColour(url)
          if (dominant) fill(readColour(reader, dominant))
          continue
        }
        const stops = parseLinearGradient(image)
        if (stops) {
          const read = stops.map((s) => ({ colour: readColour(reader, s.colour) ?? ([0, 0, 0, 0] as RGBA), at: s.at }))
          fill(gradientAt(read, (y - rect.top) / rect.height))
        }
      }
      if (el instanceof HTMLImageElement) {
        const dominant = photoColour(el.currentSrc || el.src)
        if (dominant) fill(readColour(reader, dominant))
      }
    }
    const [r, g, b] = ctx.getImageData(0, 0, 1, 1).data
    sum[0] += r
    sum[1] += g
    sum[2] += b
  }
  const n = Math.max(points.length, 1)
  return [sum[0] / n, sum[1] / n, sum[2] / n, 1]
}
