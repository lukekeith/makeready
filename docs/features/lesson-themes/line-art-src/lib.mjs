// Batch 2 of the MakeReady line art library: 50 drawings authored on a ~100-unit grid,
// normalised to the library's canvas (longer side 200 + a 6-unit margin), written as JSON.
import fs from 'node:fs'

export const r1 = (n) => Math.round(n * 10) / 10
export const C = (cx, cy, rx, ry = rx) => ({ circle: [cx, cy, rx, ry] })
export const o = (d, opacity, extra = {}) => ({ d, opacity, ...extra })
export const dot = (cx, cy, r, opacity) => ({ d: C(cx, cy, r), fill: true, ...(opacity ? { opacity } : {}) })

/** A calm wave from x0 to x1 at y, `n` half-waves of height `amp`. */
export function wave(x0, x1, y, amp, n) {
  const step = (x1 - x0) / n
  let d = `M${x0},${y}`
  for (let i = 0; i < n; i++) d += ` Q${x0 + step * (i + 0.5)},${y + (i % 2 ? amp : -amp)} ${x0 + step * (i + 1)},${y}`
  return d
}
/** A leaf from (x, y) pointing along `deg` (0 = right, 90 = down), `len` long and `wid` wide. */
export function leaf(x, y, deg, len, wid) {
  const a = (deg * Math.PI) / 180
  const ux = Math.cos(a), uy = Math.sin(a), nx = -uy, ny = ux
  const p = (t, s) => `${r1(x + ux * len * t + nx * wid * s)},${r1(y + uy * len * t + ny * wid * s)}`
  return `M${r1(x)},${r1(y)} C${p(0.3, 0.75)} ${p(0.75, 0.6)} ${p(1, 0)} C${p(0.75, -0.6)} ${p(0.3, -0.75)} ${r1(x)},${r1(y)} Z`
}
export const bez = (p0, p1, p2, p3, t) => {
  const m = 1 - t
  return [0, 1].map((i) => m * m * m * p0[i] + 3 * m * m * t * p1[i] + 3 * m * t * t * p2[i] + t * t * t * p3[i])
}
/** Mirrors an M/L/C/Q path left-to-right about x = 50. */
export const mirror = (d) => d.replace(/(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)/g, (_, x, y) => `${r1(100 - Number(x))},${y}`)
export const shift = (d, dx, dy) => d.replace(/(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)/g, (_, x, y) => `${r1(Number(x) + dx)},${r1(Number(y) + dy)}`)
export const flame = (x, y, h, w) => `M${x},${y} C${x - w},${y - h * 0.35} ${x - w * 0.6},${y - h * 0.7} ${x},${y - h} C${x + w * 0.6},${y - h * 0.7} ${x + w},${y - h * 0.35} ${x},${y} Z`


export function normalise(art) {
// ---------- normalise to the library canvas ----------
const NUM = /-?\d+(?:\.\d+)?/g
function pointsOf(d) {
  const pts = []
  const re = /([MLCQZ])([^MLCQZ]*)/g
  let m, cur = [0, 0]
  while ((m = re.exec(d))) {
    const n = (m[2].match(NUM) || []).map(Number)
    if (m[1] === 'M' || m[1] === 'L') for (let i = 0; i < n.length; i += 2) { cur = [n[i], n[i + 1]]; pts.push(cur) }
    if (m[1] === 'C') for (let i = 0; i < n.length; i += 6) {
      const p = [cur, [n[i], n[i + 1]], [n[i + 2], n[i + 3]], [n[i + 4], n[i + 5]]]
      for (let t = 0; t <= 1.0001; t += 0.05) pts.push(bez(...p, t))
      cur = p[3]
    }
    if (m[1] === 'Q') for (let i = 0; i < n.length; i += 4) {
      const q0 = cur, q1 = [n[i], n[i + 1]], q2 = [n[i + 2], n[i + 3]]
      for (let t = 0; t <= 1.0001; t += 0.05) pts.push([0, 1].map((k) => (1 - t) ** 2 * q0[k] + 2 * (1 - t) * t * q1[k] + t * t * q2[k]))
      cur = q2
    }
  }
  return pts
}
const out = art.map((a) => {
  let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity
  const grow = (x, y) => { x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x); y1 = Math.max(y1, y) }
  for (const s of a.strokes) {
    if (s.d.circle) { const [cx, cy, rx, ry] = s.d.circle; grow(cx - rx, cy - ry); grow(cx + rx, cy + ry) } else pointsOf(s.d).forEach(([x, y]) => grow(x, y))
  }
  const k = 200 / Math.max(x1 - x0, y1 - y0)
  const X = (x) => r1((x - x0) * k + 6), Y = (y) => r1((y - y0) * k + 6)
  const strokes = a.strokes.map((s) => {
    let d
    if (s.d.circle) {
      const [cx, cy, rx, ry] = s.d.circle
      const R = `${r1(rx * k)},${r1(ry * k)}`
      d = `M${X(cx + rx)},${Y(cy)} A${R} 0 1 0 ${X(cx - rx)},${Y(cy)} A${R} 0 1 0 ${X(cx + rx)},${Y(cy)} Z`
    } else d = s.d.replace(/(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)/g, (_, x, y) => `${X(Number(x))},${Y(Number(y))}`)
    const stroke = { d }
    if (s.opacity) stroke.opacity = s.opacity
    if (s.fill) stroke.fill = true
    if (s.dash) stroke.dash = s.dash.map((n) => r1(n * k))
    return stroke
  })
  return { id: a.id, name: a.name, kind: 'object', w: r1((x1 - x0) * k + 12), h: r1((y1 - y0) * k + 12), tags: a.tags, strokes }
})
  return out
}
