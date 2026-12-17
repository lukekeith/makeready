/**
 * lesson-theme-picker D17: writes the generated parts of `data/design-catalogue.json` from this folder's committed
 * inputs — the proof (`lesson-themes-proof.html`, a byte copy of the approved one) and `lesson-theme-tags.json`.
 * Never edit the generated entries by hand; change an input and run `npm run catalogue:generate`
 * (`-- --check` exits 1 when the committed file would change).
 *
 * It generates the ten line-art covers the proof adds after `northstar` (D21) and the hundred lesson themes with their
 * `lt-<id>` text and Bible entries (D8, D34); every other committed entry is kept as it is (D39), so running it on its
 * own output changes nothing.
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

/** The stock id a proof photo names: `m7` → the seventh stock id (D35). */
function photoStockId(photo, owner) {
  const m = /^m(\d)$/.exec(photo)
  const id = m ? STOCK_IDS[Number(m[1]) - 1] : undefined
  if (!id) throw new Error(`proof: ${owner}'s photo ${photo} has no stock id`)
  return id
}

const stockId = (design) => photoStockId(design.bg, `cover ${design.id}`)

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

/* ---------- colour: the proof's helpers (`lesson-themes-proof.html:1365-1379`), line for line ---------- */
const hex2rgb = h => { h = h.replace("#", ""); return [0, 2, 4].map(i => parseInt(h.slice(i, i + 2), 16)); };
const rgb2hex = c => "#" + c.map(v => Math.round(Math.max(0, Math.min(255, v))).toString(16).padStart(2, "0")).join("").toUpperCase();
function rgb2hsl([r, g, b]) {
  r /= 255; g /= 255; b /= 255; const mx = Math.max(r, g, b), mn = Math.min(r, g, b); let h = 0, s = 0; const l = (mx + mn) / 2;
  if (mx !== mn) { const d = mx - mn; s = l > .5 ? d / (2 - mx - mn) : d / (mx + mn); h = mx === r ? (g - b) / d + (g < b ? 6 : 0) : mx === g ? (b - r) / d + 2 : (r - g) / d + 4; h *= 60; }
  return [h, s, l];
}
function hsl2rgb([h, s, l]) {
  h = ((h % 360) + 360) % 360; s = Math.max(0, Math.min(1, s)); l = Math.max(0, Math.min(1, l));
  const c = (1 - Math.abs(2 * l - 1)) * s, x = c * (1 - Math.abs((h / 60) % 2 - 1)), m = l - c / 2;
  const [r, g, b] = h < 60 ? [c, x, 0] : h < 120 ? [x, c, 0] : h < 180 ? [0, c, x] : h < 240 ? [0, x, c] : h < 300 ? [x, 0, c] : [c, 0, x];
  return [(r + m) * 255, (g + m) * 255, (b + m) * 255];
}
const lum = hex => { const c = hex2rgb(hex).map(v => { v /= 255; return v <= .03928 ? v / 12.92 : Math.pow((v + .055) / 1.055, 2.4); }); return .2126 * c[0] + .7152 * c[1] + .0722 * c[2]; };
const contrast = (a, b) => { const x = lum(a), y = lum(b); return (Math.max(x, y) + .05) / (Math.min(x, y) + .05); };

/* ---------- the proof's `shade` and `grounds` (`:1381-1397`), line for line (D8) ---------- */
// One shade: a step in hue and lightness, then nudged away from the ink until the text stays readable.
function shade(base, ink, dh, dl, ds, min) {
  const [h, s, l] = rgb2hsl(hex2rgb(base));
  let L = l + dl, out = rgb2hex(hsl2rgb([h + dh, s + (ds || 0), L]));
  const away = lum(ink) > lum(base) ? -1 : 1;
  for (let i = 0; i < 14 && contrast(out, ink) < min; i++) { L += away * .025; out = rgb2hex(hsl2rgb([h + dh, s + (ds || 0), L])); }
  return out;
}
// The five grounds of a lesson: the cover keeps the base, each page steps away from it a different way.
export function grounds(p) {
  const l = rgb2hsl(hex2rgb(p.base))[2], light = l > .62, min = p.look === "bright" ? 3 : 4.5;
  const steps = light ? [[0, -.045, 0], [-12, -.02, .06], [12, -.075, .04], [0, .03, -.04]]
    : l < .3 ? [[0, .05, 0], [-12, .015, .06], [12, .09, .02], [0, -.035, -.04]]
    : [[0, -.06, 0], [-14, -.02, .06], [14, -.09, .04], [0, .06, -.05]];
  const [text, bible, poll, write] = steps.map(([dh, dl, ds]) => shade(p.base, p.ink, dh, dl, ds, min));
  return { cover: p.base, text, bible, poll, write };
}

/* ---------- the hundred lesson themes (D8, D17, D18, D26, D34, D35) ---------- */

/** D18: what the renderers draw, per kind. Anything else fails the generator. */
const TEXT_DECORATIONS = ['rule', 'side', 'frame', 'quote', 'ring', 'dots', 'ruled', 'corners', 'cross', 'tab', 'arch', 'panel', 'split']
const BIBLE_DECORATIONS = ['cross', 'dots', 'frame', 'numeral', 'quote', 'ring', 'rule', 'ruled', 'side']
const VERSES = ['lines', 'margin', 'superscript', 'pill', 'plain', 'none']

/** D34 (b): the proof's weights → the catalogue's three, and its verse names → the catalogue's. */
const THEME_WEIGHTS = { 400: 400, 500: 500, 600: 700, 700: 700, 800: 700 }
const VERSE_NAMES = { super: 'superscript' }

/**
 * D34 (b), by rule (F8): each of the proof's generated styles takes its layout — text: zone, panelInset, lineHeight;
 * Bible: padding, lineHeight — from the committed library theme named here, the one with the same decoration
 * (Bible: the same verse and cite). A text source's drawing (`quote`, `ring`, `plaincross` on blush, coral, forest)
 * is embedded in the theme's accent (D34 c). `badge` has no committed lines + badge theme: `sky` is the badge one.
 */
const GENERATED_FROM = {
  text: { rule: 'paper', side: 'midnight', frame: 'sage', quote: 'blush', ring: 'coral', dots: 'citrus', ruled: 'notebook', tab: 'sunday', corners: 'nightwatch', cross: 'forest', plain: 'dawn' },
  bible: { lines: 'parchment', super: 'editorial', margin: 'psalter', badge: 'sky', dropcap: 'editorial' },
}

/** A value the proof declares as `const <name> = …`, evaluated on its own. */
function proofValue(proof, name, end) {
  const source = slice(proof, `const ${name} = `, end).slice(`const ${name} = `.length, -1)
  return vm.runInNewContext(`(${source})`)
}

/** The proof's ROWS (`:1453`) as its THEMES objects, and the generated styles' inputs. */
function proofLessonThemes(proof) {
  const rows = proofValue(proof, 'ROWS', '\n  ];')
  return {
    themes: rows.map(r => ({ id: r[0], name: r[1], group: r[2], look: r[3], for: r[4], cover: r[5], photo: r[6], coverTone: r[7], text: r[8], bible: r[9], pal: { base: r[10], ink: r[11], accent: r[12], font: r[13], look: r[3] } })),
    styles: { text: proofValue(proof, 'TEXT_STYLES', '\n  };'), bible: proofValue(proof, 'BIBLE_STYLES', '\n  };') },
    sizes: proofValue(proof, 'SIZES', '};'),
  }
}

/** The proof's `generated` (`:1413-1419`): the style's options over the palette's, in the proof's form. */
function generatedOptions(kind, key, L, ground, { styles, sizes: SIZES }) {
  const p = L.pal, style = styles[kind][key];
  if (!style) throw new Error(`proof: ${L.id} names an unknown ${kind} style s:${key}`)
  const sizes = (SIZES[kind][p.font] || SIZES[kind].def).slice();
  const o = Object.assign({ bg: { kind: "solid", color: ground }, ink: p.ink, accent: p.accent, font: p.font, sizes, weight: p.font === "mono" ? 400 : 500 }, style);
  if (kind === "bible") { o.citeFont = p.font === "mono" ? "mono" : "sans"; if (o.cite === "badge") o.badgeInk = ground; o.weight = p.font === "display" ? 600 : 400; }
  return Object.assign({ weight: 500, lh: 1.35, align: ["center", "left", "left"], deco: [], italic: false, caps: false }, o);
}

function sourceOf(kind, key, library) {
  const from = GENERATED_FROM[kind][key]
  const source = from && library.find((t) => t.id === from)
  if (!source) throw new Error(`generator: no committed ${kind} theme for style s:${key}`)
  return source
}

/** A generated text entry in the catalogue's shape (D34 b, c). */
function generatedText(L, key, ground, proofInputs, library) {
  const o = generatedOptions('text', key, L, ground, proofInputs)
  const source = sourceOf('text', key, library)
  const sourceKinds = source.decorations.map((d) => d.kind)
  if (sourceKinds.join() !== o.deco.join()) throw new Error(`generator: text s:${key} draws ${o.deco}, its source ${source.id} ${sourceKinds}`)
  const weight = THEME_WEIGHTS[o.weight]
  if (!weight) throw new Error(`generator: text s:${key} weight ${o.weight}`)
  return {
    id: `lt-${L.id}`, name: L.name, font: o.font, weight, italic: o.italic, ink: o.ink, accent: o.accent,
    sizes: o.sizes.map((size) => (size * 440) / 393),
    alignments: [...o.align],
    zone: { ...source.zone },
    panelInset: source.panelInset,
    background: { kind: 'solid', color: ground },
    decorations: o.deco.map((kind) => ({ kind })),
    textCase: [o.lower ? 'lower' : o.caps ? 'upper' : 'none', 'none', 'none'],
    lineHeight: [...source.lineHeight],
    needsPhoto: false,
    lineArt: source.lineArt ? { ...source.lineArt, color: o.accent } : null,
  }
}

/** A generated Bible entry in the catalogue's shape (D34 b). */
function generatedBible(L, key, ground, proofInputs, library) {
  const o = generatedOptions('bible', key, L, ground, proofInputs)
  const source = sourceOf('bible', key, library)
  if (source.cite !== o.cite) throw new Error(`generator: Bible s:${key} cites ${o.cite}, its source ${source.id} ${source.cite}`)
  const weight = THEME_WEIGHTS[o.weight]
  if (!weight) throw new Error(`generator: Bible s:${key} weight ${o.weight}`)
  return {
    id: `lt-${L.id}`, name: L.name, family: 'Solid', font: o.font, weight, italic: o.italic, ink: o.ink, accent: o.accent,
    sizes: [...o.sizes], alignments: [...o.align],
    verse: VERSE_NAMES[o.verse] ?? o.verse, cite: o.cite, citeFont: o.citeFont,
    citeSmallCaps: o.citeCase !== 'none', dropCap: o.dropcap === true,
    padding: source.padding, lineHeight: source.lineHeight,
    background: { kind: 'solid', color: ground },
    decorations: [...o.deco],
    badgeInk: o.badgeInk ?? null, panel: null, split: null, band: null,
    needsPhoto: false, lineArt: null,
  }
}

const usesPhoto = (entry) => ['photo', 'tint', 'window'].includes(entry.background.kind)

/**
 * The proof's `recolour` and `withPhoto` on the committed entry (D34 a): a solid ground (the proof's Window is solid
 * under its arch) takes the page's ground and a badge its ink; a photo takes the theme's. Nothing else changes.
 */
function libraryEntry(kind, spec, L, ground, library) {
  const base = library.find((t) => t.id === spec)
  if (!base) throw new Error(`proof: ${L.id} names ${kind} theme ${spec}, not in the catalogue`)
  const entry = { ...base, id: `lt-${L.id}`, name: L.name }
  if (base.background.kind === 'solid') entry.background = { kind: 'solid', color: ground }
  if (base.background.kind === 'window') entry.background = { ...base.background, color: ground }
  if (kind === 'bible' && entry.background.kind === 'solid' && base.cite === 'badge' && base.badgeInk) entry.badgeInk = ground
  if (L.photo && usesPhoto(base)) entry.background = { ...entry.background, stockId: photoStockId(L.photo, `lesson ${L.id}`) }
  return entry
}

/** D18: an entry drawing anything a renderer lacks stops the generator. */
function checkDraws(kind, entry) {
  const decorations = kind === 'text' ? entry.decorations.map((d) => d.kind) : entry.decorations
  const allowed = kind === 'text' ? TEXT_DECORATIONS : BIBLE_DECORATIONS
  const bad = decorations.find((d) => !allowed.includes(d))
  if (bad) throw new Error(`generator: ${kind} ${entry.id} draws ${bad}, which the renderers lack (D18)`)
  if (kind === 'bible' && !VERSES.includes(entry.verse)) throw new Error(`generator: Bible ${entry.id} verse ${entry.verse} (D18)`)
  return entry
}

/** The three lesson lists, in the proof's ROWS order (D26). Pure. */
export function lessonThemeLists({ proof, tags, catalogue }) {
  const proofInputs = proofLessonThemes(proof)
  const covers = new Set(catalogue.coverDesigns.map((d) => d.id))
  const lessonThemes = [], lessonTextThemes = [], lessonBibleThemes = []
  for (const L of proofInputs.themes) {
    const g = grounds(L.pal)
    // The proof's `resolve` (`:1564-1576`): a library id or `s:<style>`, and one photo page at most (D34 d).
    const one = (kind, spec, library, ground) => spec.startsWith('s:')
      ? (kind === 'text' ? generatedText : generatedBible)(L, spec.slice(2), ground, proofInputs, library)
      : libraryEntry(kind, spec, L, ground, library)
    const text = one('text', L.text, catalogue.textThemes, g.text)
    let bible = one('bible', L.bible, catalogue.bibleThemes, g.bible)
    if (usesPhoto(text) && usesPhoto(bible)) bible = generatedBible(L, 'super', g.bible, proofInputs, catalogue.bibleThemes)
    if (!covers.has(L.cover)) throw new Error(`proof: ${L.id}'s cover ${L.cover} is not in the catalogue`)
    const tagged = tags.themes[`lesson/${L.id}`]
    if (!tagged) throw new Error(`tags: no entry lesson/${L.id}`)
    lessonThemes.push({
      id: L.id, name: L.name, group: L.group, look: L.look, for: L.for,
      tags: { topic: tagged.topic, season: tagged.season, use: tagged.use },
      palette: { base: L.pal.base, ink: L.pal.ink, accent: L.pal.accent, font: L.pal.font },
      cover: { design: L.cover, stockId: L.photo ? photoStockId(L.photo, `lesson ${L.id}`) : null, tone: L.coverTone },
      text: text.id, bible: bible.id,
      poll: { ground: g.poll }, write: { ground: g.write }, youtube: { ground: L.pal.base },
    })
    lessonTextThemes.push(checkDraws('text', text))
    lessonBibleThemes.push(checkDraws('bible', bible))
  }
  return { lessonThemes, lessonTextThemes, lessonBibleThemes }
}

/** The committed list with each generated entry rebuilt in place or appended: a committed id is never dropped (D39). */
function merge(committed = [], generated) {
  const byId = new Map(generated.map((e) => [e.id, e]))
  const out = committed.map((e) => byId.get(e.id) ?? e)
  const present = new Set(out.map((e) => e.id))
  for (const e of generated) if (!present.has(e.id)) out.push(e)
  return out
}

/** The whole catalogue: the committed one with every generated entry rebuilt in place or appended (D17, D39). Pure. */
export function buildCatalogue({ proof, tags, lineArt, catalogue }) {
  const covers = GENERATED_COVER_IDS.map((id) => proofCover(proof, id, lineArt))
  const coverDesigns = merge(catalogue.coverDesigns, covers)
  const lists = lessonThemeLists({ proof, tags, catalogue: { ...catalogue, coverDesigns } })
  return {
    ...catalogue,
    coverDesigns,
    lessonThemes: merge(catalogue.lessonThemes, lists.lessonThemes),
    lessonTextThemes: merge(catalogue.lessonTextThemes, lists.lessonTextThemes),
    lessonBibleThemes: merge(catalogue.lessonBibleThemes, lists.lessonBibleThemes),
  }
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
