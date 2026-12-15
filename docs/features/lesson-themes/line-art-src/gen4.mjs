// Batch 4 of the MakeReady line art library: the five shapes the cover designs and the text and Bible
// themes used to paint themselves (theme-artwork D6, D7) — ring, rings, horizon, quote, plaincross.
// Same normaliser as batches 2 and 3; the output is appended to the end of server/data/line-art.json's
// `art` by hand and checked on the contact sheet (`node sheet.mjs batch4.json <out.html>`).
import fs from 'node:fs'
import { C, o, normalise } from './lib.mjs'

const art = []
const add = (id, name, tags, strokes) => art.push({ id, name, tags, strokes: strokes.map((s) => (typeof s === 'string' || s.circle ? { d: s } : s)) })

// One circle: the text and Bible themes' ring.
add('ring', 'Ring', ['circle', 'eternity', 'wholeness', 'unity', 'covenant', 'simple'], [C(50, 50, 50)])

// Halo's double ring, in the cover's own units: diameters 330 and 282, the inner one at half strength.
add('rings', 'Rings', ['circle', 'halo', 'holiness', 'glory', 'covenant', 'simple'], [C(165, 165, 165), o(C(165, 165, 141), 0.5)])

// Horizon's sun, in the cover's own units: a 230 circle and a line across it. The cover paints a 350-long,
// 2-unit bar whose top edge is at 62 % of the circle, so the line's centre is at 143.6 and its round ends
// are inset 1 (348 long).
add('horizon', 'Horizon', ['sunrise', 'hope', 'new beginnings', 'light', 'morning', 'simple'], [C(174, 115, 115), 'M0,143.6 L348,143.6'])

// The opening double quotation mark of Playfair Display Bold — the face the themes draw it in — one filled
// shape per mark. The paths are quote-glyph.swift's output, verbatim (1000-unit em, y down).
const QUOTE = [
  'M137,-448 Q113,-448 95,-457.5 Q77,-467 66,-483 Q56,-499 50,-521 Q44,-543 44,-567 Q44,-616 69.5,-659 Q95,-702 149,-727 L158,-709 Q130,-696 108.5,-671.5 Q87,-647 83,-620 Q77,-599 82,-579 Q104,-603 141,-603 Q175,-603 197,-582.5 Q219,-562 219,-526 Q219,-491 196,-469.5 Q173,-448 137,-448 Z',
  'M343,-448 Q319,-448 301,-457.5 Q283,-467 272,-483 Q262,-499 256,-521 Q250,-543 250,-567 Q250,-616 275.5,-659 Q301,-702 355,-727 L364,-709 Q336,-696 314.5,-671.5 Q293,-647 289,-620 Q283,-599 288,-579 Q310,-603 347,-603 Q381,-603 403,-582.5 Q425,-562 425,-526 Q425,-491 402,-469.5 Q379,-448 343,-448 Z',
]
add('quote', 'Quote mark', ['quote', 'scripture', 'word', 'testimony', 'verse', 'simple'], QUOTE.map((d) => ({ d, fill: true })))

const out = normalise(art)

// The plain cross is written as it is stored, not normalised: its box is square (212 × 212) so that the
// 28 × 42 cross the themes paint is at least 40 units wide as a placed drawing — the document refuses a
// narrower one. Arms 130 : 200 (28 : 42 less the round ends); the crossbar's centre at 31.5 % of the
// vertical, where the themes' 2-unit bar with its top edge at 30 % of a 42 box has its centre.
out.push({
  id: 'plaincross', name: 'Plain cross', kind: 'object', w: 212, h: 212,
  tags: ['the cross', 'salvation', 'grace', 'easter', 'faith', 'simple'],
  strokes: [{ d: 'M106,6 L106,206' }, { d: 'M41,69 L171,69' }],
})

fs.writeFileSync(new URL('./batch4.json', import.meta.url), JSON.stringify(out, null, 1))
console.log(out.length, 'drawings;', new Set(out.map((a) => a.id)).size, 'unique ids')
