/**
 * lesson-theme-picker D17: writes the generated parts of `data/design-catalogue.json` from this folder's committed
 * inputs — the proof (`lesson-themes-proof.html`, a byte copy of the approved one) and `lesson-theme-tags.json`.
 * Never edit the generated entries by hand; change an input and run `npm run catalogue:generate`
 * (`-- --check` exits 1 when the committed file would change).
 *
 * Today it generates the ten line-art covers the proof adds after `northstar` (D21); every other committed entry is
 * kept as it is (D39), so running it on its own output changes nothing.
 */
import { readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import vm from 'node:vm'
import { STOCK_IDS } from '../../src/services/stock-photos.ts'

const here = (path) => fileURLToPath(new URL(path, import.meta.url))
const PROOF_PATH = here('./lesson-themes-proof.html')
const TAGS_PATH = here('./lesson-theme-tags.json')
const LINE_ART_PATH = here('../../data/line-art.json')
const CATALOGUE_PATH = here('../../data/design-catalogue.json')

/** The covers this generator owns, in the proof's order (D21). Append-only (D39). */
const GENERATED_COVER_IDS = ['lighthouse', 'cairn', 'shepherd', 'livingwater', 'covenant', 'dove', 'lamp', 'harvest', 'cup', 'anchor']

/** The proof draws on a 393-wide page; the catalogue's slots and drawing boxes are on the 440-wide page. */
const TO_CATALOGUE = 440 / 393

/** The proof's CSS font variables → the catalogue's font keys. */
const FONTS = { '--f-ui': 'sans', '--f-serif': 'serif', '--f-classic': 'classic', '--f-display': 'display', '--f-mono': 'mono' }

/** The proof's CSS weights → the catalogue's three (600 is the committed covers' 500). */
const WEIGHTS = { 400: 400, 500: 500, 600: 500, 700: 700 }

/** The proof's eyebrow: `font:700 calc(var(--u)*12) var(--f-ui)` in `TX`. */
const EYEBROW = { font: 'sans', weight: 700, italic: false, size: 12 }

/**
 * Slot fields the proof does not state, from the committed line-art cover with the same `align` (D21):
 * `northstar` for centred blocks, `pathway` for left-aligned ones — both anchored at the bottom.
 */
const UNSTATED = { center: { anchor: 'bottom' }, left: { anchor: 'bottom' } }

const round2 = (n) => Math.round(n * 100) / 100

/** Reads the generator's inputs from disk. */
export function readInputs() {
  return {
    proof: readFileSync(PROOF_PATH, 'utf8'),
    tags: JSON.parse(readFileSync(TAGS_PATH, 'utf8')),
    lineArt: JSON.parse(readFileSync(LINE_ART_PATH, 'utf8')),
    catalogue: JSON.parse(readFileSync(CATALOGUE_PATH, 'utf8')),
  }
}

/** The text between `start` and the first `end` after it, both included. */
function slice(text, start, end) {
  const from = text.indexOf(start)
  if (from < 0) throw new Error(`proof: "${start}" not found`)
  const to = text.indexOf(end, from)
  if (to < 0) throw new Error(`proof: "${end}" not found after "${start}"`)
  return text.slice(from, to + end.length)
}

/** The proof's cover → drawing map (`COVER_ART`). */
function coverArt(proof) {
  const line = slice(proof, 'const COVER_ART = {', '};')
  return JSON.parse(line.slice('const COVER_ART = '.length, -1))
}

/**
 * The proof's `families` list, evaluated with `ART` and `TX` recording their arguments instead of drawing, so each
 * design's `html` yields its drawings and its text block's options.
 */
function proofDesigns(proof) {
  const source = slice(proof, 'const families = [', '\n  ];').slice('const families = '.length, -1)
  let recorded = null
  const context = {
    ART: (list) => { recorded.art.push(list); return '' },
    TX: (_lesson, options) => { recorded.text.push(options); return '' },
    B: () => '',
  }
  const families = vm.runInNewContext(`(${source})`, context)
  /** The design's drawings and its text block's options, as its `html` passes them to `ART` and `TX`. */
  const place = (design) => {
    recorded = { art: [], text: [] }
    design.html({ eyebrow: '', title: '', subtitle: '', day: 1 })
    if (recorded.art.length !== 1 || recorded.text.length !== 1) throw new Error(`proof: cover ${design.id} must call ART and TX once each`)
    return { art: recorded.art[0], text: recorded.text[0] }
  }
  return { designs: families.flatMap((f) => f.designs), place }
}

/** `[italic] <weight> calc(var(--u)*<size>)[/<lineHeight>] var(<font>)` → its parts. */
function parseFont(css) {
  const m = /^(italic )?(\d{3}) calc\(var\(--u\)\*([\d.]+)\)(?:\/([\d.]+))? var\((--f-[a-z]+)\)$/.exec(css)
  if (!m) throw new Error(`proof: unreadable font "${css}"`)
  const font = FONTS[m[5]]
  const weight = WEIGHTS[m[2]]
  if (!font || !weight) throw new Error(`proof: unknown font or weight in "${css}"`)
  return { font, weight, italic: Boolean(m[1]), size: Number(m[3]), lineHeight: m[4] ? Number(m[4]) : null }
}

/** A text slot. The size is `size × 440 / 393` in that order, the exact float the committed covers carry. */
function slot({ font, weight, italic, size, lineHeight }, color, align) {
  return { font, weight, italic, size: (size * 440) / 393, color, uppercase: false, anchor: UNSTATED[align].anchor, lineHeight }
}

function drawing(library, p) {
  const art = library.art.find((a) => a.id === p.id)
  if (!art) throw new Error(`line art "${p.id}" is not in data/line-art.json`)
  const height = (p.w * art.h) / art.w
  return {
    artKey: art.id, kind: art.kind, w: art.w, h: art.h, strokes: art.strokes,
    color: p.c[0], tones: [...p.c.slice(1)],
    x: round2((p.x + p.w / 2) * TO_CATALOGUE), y: round2((p.y + height / 2) * TO_CATALOGUE), width: round2(p.w * TO_CATALOGUE),
    rotation: 0,
  }
}

/** The design's wash from its CSS rule, checked against the percentage its `sets:` line names (D35). */
function wash(proof, design) {
  const m = new RegExp(`\\.${design.id} \\.wash \\{ background: rgba\\((\\d+), (\\d+), (\\d+), ([\\d.]+)\\); \\}`).exec(proof)
  if (!m) throw new Error(`proof: no wash rule for cover ${design.id}`)
  const percent = /wash (\d+)%/.exec(design.sets)
  const opacity = Number(m[4])
  if (!percent || Number(percent[1]) / 100 !== opacity) throw new Error(`proof: cover ${design.id}'s wash and its sets line disagree`)
  const hex = [m[1], m[2], m[3]].map((n) => Number(n).toString(16).padStart(2, '0').toUpperCase()).join('')
  return { color: `#${hex}`, opacity }
}

/** The stock id the proof's `bg` names: `m7` → the seventh stock id (D35). */
function stockId(design) {
  const m = /^m(\d)$/.exec(design.bg)
  const id = m ? STOCK_IDS[Number(m[1]) - 1] : undefined
  if (!id) throw new Error(`proof: cover ${design.id}'s photo ${design.bg} has no stock id`)
  return id
}

/** One line-art cover's catalogue entry, from the proof (D21, D32, D33, D35). */
export function proofCover(proof, id, library = JSON.parse(readFileSync(LINE_ART_PATH, 'utf8'))) {
  const { designs, place } = proofDesigns(proof)
  const design = designs.find((d) => d.id === id)
  if (!design) throw new Error(`proof: no cover ${id}`)
  if (design.kind !== 'lineart') throw new Error(`proof: cover ${id} is not line art`)
  const artKey = coverArt(proof)[id]
  if (!artKey) throw new Error(`proof: COVER_ART has no drawing for cover ${id}`)
  const { art, text } = place(design)
  if (art[0].id !== artKey) throw new Error(`proof: cover ${id} draws ${art[0].id}, COVER_ART says ${artKey}`)
  if (text.blockBottom !== undefined || text.left !== undefined) throw new Error(`proof: cover ${id}'s text block has no catalogue form`)
  const align = text.align
  if (!UNSTATED[align]) throw new Error(`proof: cover ${id} aligns ${align}`)
  const solid = design.solid === true
  let solidColor = null
  if (solid) {
    const hex = /#[0-9A-Fa-f]{6}/.exec(design.sets)
    if (!hex) throw new Error(`proof: solid cover ${id} names no colour`)
    solidColor = hex[0].toUpperCase()
  }
  const entry = {
    id,
    family: 'lineArt',
    solidColor,
    wash: solid ? null : wash(proof, design),
    starterStockId: solid ? null : stockId(design),
    baseColor: null,
    eyebrow: slot({ ...EYEBROW, lineHeight: null }, text.eb, align),
    title: slot(parseFont(text.title), text.color || '#FFFFFF', align),
    subtitle: slot(parseFont(text.sub), text.subColor, align),
    lineArt: drawing(library, { ...art[0], id: artKey }),
    block: { top: text.blockTop || text.top, align, ...(text.right !== undefined ? { right: text.right } : {}) },
  }
  if (art.length > 1) entry.lineArtMore = art.slice(1).map((p) => drawing(library, p))
  return entry
}

/** The whole catalogue: the committed one with every generated entry rebuilt in place or appended (D17, D39). Pure. */
export function buildCatalogue({ proof, lineArt, catalogue }) {
  const covers = GENERATED_COVER_IDS.map((id) => proofCover(proof, id, lineArt))
  const byId = new Map(covers.map((c) => [c.id, c]))
  const coverDesigns = catalogue.coverDesigns.map((d) => byId.get(d.id) ?? d)
  const present = new Set(coverDesigns.map((d) => d.id))
  for (const c of covers) if (!present.has(c.id)) coverDesigns.push(c)
  return { ...catalogue, coverDesigns }
}

/** The file's formatting: one-space indent and a closing newline. */
export const formatCatalogue = (catalogue) => `${JSON.stringify(catalogue, null, 1)}\n`

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  const current = readFileSync(CATALOGUE_PATH, 'utf8')
  const next = formatCatalogue(buildCatalogue(readInputs()))
  if (process.argv.includes('--check')) {
    if (next !== current) {
      console.error('data/design-catalogue.json is out of date: run npm run catalogue:generate')
      process.exit(1)
    }
  } else if (next !== current) {
    writeFileSync(CATALOGUE_PATH, next)
    console.log('data/design-catalogue.json written')
  } else {
    console.log('data/design-catalogue.json is up to date')
  }
}
