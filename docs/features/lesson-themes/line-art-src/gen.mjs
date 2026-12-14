// Batch 2 of the MakeReady line art library: 50 drawings authored on a ~100-unit grid,
// normalised to the library's canvas (longer side 200 + a 6-unit margin), written as JSON.
import fs from 'node:fs'

const r1 = (n) => Math.round(n * 10) / 10
const C = (cx, cy, rx, ry = rx) => ({ circle: [cx, cy, rx, ry] })
const o = (d, opacity, extra = {}) => ({ d, opacity, ...extra })
const dot = (cx, cy, r, opacity) => ({ d: C(cx, cy, r), fill: true, ...(opacity ? { opacity } : {}) })

/** A calm wave from x0 to x1 at y, `n` half-waves of height `amp`. */
function wave(x0, x1, y, amp, n) {
  const step = (x1 - x0) / n
  let d = `M${x0},${y}`
  for (let i = 0; i < n; i++) d += ` Q${x0 + step * (i + 0.5)},${y + (i % 2 ? amp : -amp)} ${x0 + step * (i + 1)},${y}`
  return d
}
/** A leaf from (x, y) pointing along `deg` (0 = right, 90 = down), `len` long and `wid` wide. */
function leaf(x, y, deg, len, wid) {
  const a = (deg * Math.PI) / 180
  const ux = Math.cos(a), uy = Math.sin(a), nx = -uy, ny = ux
  const p = (t, s) => `${r1(x + ux * len * t + nx * wid * s)},${r1(y + uy * len * t + ny * wid * s)}`
  return `M${r1(x)},${r1(y)} C${p(0.3, 0.75)} ${p(0.75, 0.6)} ${p(1, 0)} C${p(0.75, -0.6)} ${p(0.3, -0.75)} ${r1(x)},${r1(y)} Z`
}
const bez = (p0, p1, p2, p3, t) => {
  const m = 1 - t
  return [0, 1].map((i) => m * m * m * p0[i] + 3 * m * m * t * p1[i] + 3 * m * t * t * p2[i] + t * t * t * p3[i])
}
/** Mirrors an M/L/C/Q path left-to-right about x = 50. */
const mirror = (d) => d.replace(/(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)/g, (_, x, y) => `${r1(100 - Number(x))},${y}`)
const shift = (d, dx, dy) => d.replace(/(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)/g, (_, x, y) => `${r1(Number(x) + dx)},${r1(Number(y) + dy)}`)
const flame = (x, y, h, w) => `M${x},${y} C${x - w},${y - h * 0.35} ${x - w * 0.6},${y - h * 0.7} ${x},${y - h} C${x + w * 0.6},${y - h * 0.7} ${x + w},${y - h * 0.35} ${x},${y} Z`

const art = []
const add = (id, name, tags, strokes) => art.push({ id, name, tags, strokes: strokes.map((s) => (typeof s === 'string' || s.circle ? { d: s } : s)) })

// ---------- biblical ----------
add('ark', 'Ark', ['faith', 'promises', 'trust', 'genesis', 'old testament', 'kids', 'salvation'], [
  'M6,56 L94,56 C90,74 76,84 60,84 L40,84 C24,84 10,74 6,56 Z',
  'M26,56 L26,38 L74,38 L74,56',
  'M20,38 L50,22 L80,38 Z',
  o(C(50, 47, 4), 0.6),
  o('M16,66 L84,66', 0.4),
  o(wave(0, 100, 93, 4, 4), 0.5),
])
add('tablets', 'Stone tablets', ['scripture', 'wisdom', 'teaching', 'exodus', 'old testament', 'bible study'], [
  'M10,90 L10,36 C10,14 46,14 46,36 L46,90 Z',
  'M54,90 L54,36 C54,14 90,14 90,36 L90,90 Z',
  ...[46, 56, 66, 76].flatMap((y) => [o(`M18,${y} L38,${y}`, 0.45), o(`M62,${y} L82,${y}`, 0.45)]),
  o('M2,90 L98,90', 0.5),
])
add('scroll', 'Scroll', ['scripture', 'bible study', 'reading plan', 'wisdom', 'old testament', 'teaching'], [
  'M14,14 L86,14 C91,14 91,24 86,24 L14,24 C9,24 9,14 14,14 Z',
  'M14,78 L86,78 C91,78 91,88 86,88 L14,88 C9,88 9,78 14,78 Z',
  'M20,24 L20,78', 'M80,24 L80,78',
  ...[36, 46, 56].map((y) => o(`M30,${y} L70,${y}`, 0.45)),
  o('M30,66 L54,66', 0.45),
])
add('harp', 'Harp', ['worship', 'psalms', 'joy', 'worship night', 'old testament', 'gratitude'], [
  'M26,92 L26,12',
  'M26,12 C44,2 60,22 80,10',
  'M80,10 C76,50 56,80 26,92',
  ...[[36, 10, 86], [46, 11, 78], [56, 13, 67], [66, 14, 51]].map(([x, a, b]) => o(`M${x},${a} L${x},${b}`, 0.5)),
  'M16,92 L42,92',
])
add('shofar', 'Shofar', ['worship', 'calling', 'announcement', 'old testament', 'courage', 'joy'], [
  'M12,18 C8,64 36,92 80,86',
  'M19,18 C21,54 42,72 72,62',
  'M12,18 L19,18',
  'M72,62 C83,66 87,80 80,86 C71,83 67,69 72,62 Z',
  o('M13,42 L22,40', 0.4), o('M23,64 L31,57', 0.4), o('M43,81 L48,70', 0.4),
])
add('lamb', 'Lamb', ['shepherd', 'psalm 23', 'easter', 'salvation', 'kids', 'the cross', 'trust'], [
  'M28,42 C28,32 42,30 44,36 C48,28 62,28 64,36 C70,30 80,36 76,44 C84,50 78,62 70,60 C66,68 54,68 50,62 C44,68 32,66 32,58 C22,58 20,44 28,42 Z',
  C(86, 42, 7, 9),
  'M81,35 L75,32',
  dot(88, 40, 1.2),
  'M34,64 L34,86', 'M42,66 L42,86', 'M60,66 L60,86', 'M68,62 L68,86',
  o('M8,86 L98,86', 0.5),
])
add('manger', 'Manger', ['christmas', 'advent', 'hope', 'wonder', 'gospels', 'kids'], [
  'M14,44 L86,44 L76,66 L24,66 Z',
  'M32,66 L22,90', 'M68,66 L78,90',
  ...[[24, 44, 19, 33], [37, 44, 35, 31], [50, 44, 50, 29], [63, 44, 65, 31], [76, 44, 81, 33]].map(([a, b, c, d]) => o(`M${a},${b} L${c},${d}`, 0.5)),
  o('M50,2 L52,8 L58,10 L52,12 L50,18 L48,12 L42,10 L48,8 Z', 0.8),
  o('M8,90 L92,90', 0.5),
])
{
  const spikes = []
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * Math.PI * 2 + 0.2
    const x = 50 + Math.cos(a) * 40, y = 50 + Math.sin(a) * 21
    const b = a + (i % 2 ? 0.5 : -0.5)
    spikes.push(`M${r1(x)},${r1(y)} L${r1(x + Math.cos(b) * 9)},${r1(y + Math.sin(b) * 9)}`)
  }
  add('thorns', 'Crown of thorns', ['the cross', 'holy week', 'lent', 'easter', 'salvation', 'grace', 'gospels'], [
    C(50, 47, 40, 20), o(C(50, 54, 40, 20), 0.6), ...spikes,
  ])
}
add('tomb', 'Empty tomb', ['easter', 'hope', 'new beginnings', 'salvation', 'gospels', 'joy'], [
  'M6,86 C6,28 94,28 94,86',
  'M36,86 L36,64 C36,48 60,48 60,64 L60,86',
  C(76, 72, 13),
  o('M0,86 L100,86', 0.5),
  o('M50,22 L50,10', 0.4), o('M30,27 L24,17', 0.4), o('M70,27 L76,17', 0.4),
])
add('basin', 'Basin and towel', ['love', 'discipleship', 'holy week', 'john', 'gospels', 'generosity'], [
  'M12,48 L74,48 C74,72 60,84 43,84 C26,84 12,72 12,48 Z',
  o('M20,58 Q43,65 66,58', 0.5),
  'M32,84 L54,84 L58,92 L28,92 Z',
  'M62,48 L62,42 L88,42 L88,80 L74,80 L74,48',
  o('M74,72 L88,72', 0.5), o('M78,80 L78,85', 0.5), o('M84,80 L84,85', 0.5),
])
add('jar', 'Water jar', ['provision', 'renewal', 'john', 'gospels', 'generosity', 'old testament'], [
  'M38,8 L62,8 L60,22 C84,34 86,70 62,92 L38,92 C14,70 16,34 40,22 Z',
  o('M40,22 L60,22', 0.6),
  'M39,14 C24,14 22,32 32,36', 'M61,14 C76,14 78,32 68,36',
  o('M22,54 Q50,62 78,54', 0.5),
])
add('grapes', 'Grapes', ['fruitfulness', 'abiding', 'communion', 'john', 'gospels', 'autumn', 'provision'], [
  ...[[26, 42], [42, 42], [58, 42], [74, 42], [34, 56], [50, 56], [66, 56], [42, 70], [58, 70], [50, 84]].map(([x, y]) => C(x, y, 7.4)),
  'M50,34 L50,12',
  'M50,20 C60,6 78,8 82,22 C72,28 58,26 50,20 Z',
  o('M50,15 C42,10 34,14 37,22', 0.5),
])
{
  const P = [[8, 88], [34, 78], [64, 52], [92, 12]]
  const leaves = [0.16, 0.3, 0.44, 0.58, 0.72, 0.86].map((t, i) => {
    const [x, y] = bez(...P, t), [x2, y2] = bez(...P, t + 0.02)
    const tan = (Math.atan2(y2 - y, x2 - x) * 180) / Math.PI
    return leaf(x, y, tan + (i % 2 ? 48 : -48), 21 - i * 1.4, 6.5)
  })
  leaves.push(leaf(92, 12, -52, 14, 5))
  const b1 = bez(...P, 0.42), b2 = bez(...P, 0.74)
  add('olivebranch', 'Olive branch', ['peace', 'new beginnings', 'hope', 'genesis', 'holy spirit', 'prayer'], [
    'M8,88 C34,78 64,52 92,12', ...leaves,
    o(C(b1[0] + 9, b1[1] + 9, 3.4), 0.7), o(C(b2[0] - 9, b2[1] - 8, 3.4), 0.7),
  ])
}
{
  const P = [[48, 96], [46, 62], [52, 34], [62, 6]]
  const fronds = []
  for (let i = 0; i < 9; i++) {
    const t = 0.14 + i * 0.095
    const [x, y] = bez(...P, t)
    const len = 34 - i * 3
    fronds.push(o(`M${r1(x)},${r1(y)} Q${r1(x - len * 0.6)},${r1(y - len * 0.2)} ${r1(x - len)},${r1(y - len * 0.75)}`, 0.85))
    fronds.push(o(`M${r1(x)},${r1(y)} Q${r1(x + len * 0.6)},${r1(y - len * 0.2)} ${r1(x + len)},${r1(y - len * 0.75)}`, 0.85))
  }
  add('palm', 'Palm branch', ['holy week', 'easter', 'worship', 'joy', 'gospels', 'glory'], ['M48,96 C46,62 52,34 62,6', ...fronds])
}
add('boat', 'Fishing boat', ['calling', 'discipleship', 'faith', 'trust', 'gospels', 'mission', 'journey'], [
  'M8,62 L92,62 C86,80 72,86 50,86 C28,86 14,80 8,62 Z',
  'M50,62 L50,6',
  'M50,10 L84,54 L50,54 Z',
  o('M50,20 L24,54 L50,54', 0.6),
  o(wave(0, 100, 95, 4, 4), 0.5),
])
add('well', 'Well', ['renewal', 'provision', 'john', 'gospels', 'outreach', 'salvation', 'rest'], [
  'M22,56 L22,90 L78,90 L78,56',
  C(50, 56, 28, 8),
  'M27,53 L27,24', 'M73,53 L73,24',
  'M14,26 L50,6 L86,26 Z',
  'M50,26 L50,40',
  'M44,40 L56,40 L54,50 L46,50 Z',
  o('M22,74 Q50,82 78,74', 0.4),
])
add('sword', 'Sword', ['scripture', 'courage', 'faith', 'epistles', 'new testament', 'men', 'memory verse'], [
  'M50,4 L57,14 L57,66 L43,66 L43,14 Z',
  o('M50,16 L50,62', 0.4),
  'M26,66 L74,66 L74,73 L26,73 Z',
  'M45.5,73 L45.5,88 L54.5,88 L54.5,73',
  C(50, 93, 5),
])
add('shield', 'Shield', ['faith', 'courage', 'trust', 'epistles', 'new testament', 'men', 'psalms'], [
  'M50,6 L86,16 L86,48 C86,72 68,88 50,96 C32,88 14,72 14,48 L14,16 Z',
  o('M50,22 L50,80', 0.6), o('M28,42 L72,42', 0.6),
  o('M50,14 L78,22 L78,48 C78,66 64,80 50,87 C36,80 22,66 22,48 L22,22 Z', 0.3),
])
add('burningbush', 'Burning bush', ['presence of god', 'calling', 'exodus', 'old testament', 'wonder', 'holy spirit'], [
  'M50,62 C36,50 38,32 46,22 C47,32 52,34 54,26 C57,16 54,8 52,2 C68,16 72,38 64,52 C61,58 56,61 50,62 Z',
  o('M24,60 C16,52 18,42 24,34 C26,42 30,42 30,36 C36,46 34,56 24,60 Z', 0.7),
  o('M76,60 C84,52 82,42 76,34 C74,42 70,42 70,36 C64,46 66,56 76,60 Z', 0.7),
  'M50,94 L50,62', 'M50,82 L24,60', 'M50,82 L76,60',
  o('M50,74 L40,64', 0.6), o('M50,74 L60,64', 0.6),
  o('M18,94 L82,94', 0.5),
])
{
  const rungs = [86, 72, 58, 44, 30, 16].map((y) => {
    const t = (96 - y) / 92
    return `M${r1(34 + 8 * t)},${y} L${r1(66 - 8 * t)},${y}`
  })
  add('ladder', "Jacob's ladder", ['presence of god', 'promises', 'wonder', 'genesis', 'old testament', 'prayer'], [
    'M34,96 L42,4', 'M66,96 L58,4', ...rungs,
    dot(20, 14, 1.6, 0.7), dot(82, 22, 1.6, 0.7), dot(76, 6, 1.6, 0.7), dot(14, 34, 1.6, 0.5),
  ])
}
add('menorah', 'Menorah', ['light', 'worship', 'old testament', 'presence of god', 'reverent', 'exodus'], [
  'M50,20 L50,86',
  'M14,20 L14,34 C14,66 86,66 86,34 L86,20',
  'M26,20 L26,34 C26,56 74,56 74,34 L74,20',
  'M38,20 L38,34 C38,46 62,46 62,34 L62,20',
  'M36,94 L50,86 L64,94', 'M30,94 L70,94',
  ...[14, 26, 38, 50, 62, 74, 86].map((x) => o(flame(x, 16, 11, 3.4), 0.8)),
])
add('sandal', 'Sandals', ['journey', 'discipleship', 'calling', 'gospels', 'mission', 'everyday'], [
  'M30,8 C16,8 12,30 18,50 C22,64 20,78 26,90 C30,98 44,98 46,88 C50,72 52,56 54,44 C58,24 46,8 30,8 Z',
  'M17,34 C28,42 42,42 55,32',
  o('M34,39 L32,17', 0.7),
  o('M21,70 C30,63 42,65 49,72', 0.7),
  shift('M30,8 C16,8 12,30 18,50 C22,64 20,78 26,90 C30,98 44,98 46,88 C50,72 52,56 54,44 C58,24 46,8 30,8 Z', 44, 0),
  shift('M17,34 C28,42 42,42 55,32', 44, 0),
  o(shift('M34,39 L32,17', 44, 0), 0.7),
  o(shift('M21,70 C30,63 42,65 49,72', 44, 0), 0.7),
])

// ---------- nature ----------
add('leaf', 'Leaf', ['growth', 'creation', 'autumn', 'renewal', 'abiding', 'gratitude'], [
  'M50,88 C14,70 14,30 50,6 C86,30 86,70 50,88 Z',
  o('M50,98 L50,22', 0.6),
  ...[[70, 56, 32, 68], [52, 40, 34, 66], [36, 28, 40, 60]].flatMap(([y, y2, a, b]) => [o(`M50,${y} L${a},${y2}`, 0.4), o(`M50,${y} L${b},${y2}`, 0.4)]),
])
{
  const petals = []
  for (let i = 0; i < 6; i++) {
    const deg = i * 60 - 90
    const a = (deg * Math.PI) / 180
    petals.push(leaf(50 + Math.cos(a) * 9, 34 + Math.sin(a) * 9, deg, 19, 8))
  }
  add('flower', 'Flower', ['growth', 'creation', 'spring', 'joy', 'gratitude', 'kids', 'new beginnings'], [
    C(50, 34, 7), ...petals,
    'M50,62 C47,74 53,84 50,98',
    o(leaf(50, 82, -35, 20, 7), 0.7),
  ])
}
add('feather', 'Feather', ['quiet', 'journaling', 'holy spirit', 'peace', 'reflective', 'trust'], [
  'M22,86 C12,56 40,20 82,6 C86,40 60,76 22,86 Z',
  'M10,98 C28,72 54,36 82,6',
  ...['M36,64 L25,58', 'M47,50 L35,41', 'M58,37 L48,27', 'M41,58 L53,66', 'M52,45 L65,51', 'M63,31 L75,35'].map((d) => o(d, 0.4)),
])
add('moon', 'Moon and stars', ['rest', 'quiet', 'wonder', 'creation', 'psalms', 'reflective', 'prayer'], [
  'M60,8 C30,12 14,40 22,66 C30,90 62,98 84,78 C56,84 34,62 40,38 C43,24 50,14 60,8 Z',
  o('M76,22 L78,29 L85,31 L78,33 L76,40 L74,33 L67,31 L74,29 Z', 0.8),
  dot(62, 50, 1.8, 0.7), dot(88, 54, 1.8, 0.7), dot(70, 66, 1.4, 0.5),
])
add('raindrop', 'Raindrop', ['renewal', 'baptism', 'provision', 'creation', 'spring', 'lament'], [
  'M50,4 C36,32 22,50 22,66 C22,84 34,96 50,96 C66,96 78,84 78,66 C78,50 64,32 50,4 Z',
  o('M33,66 C33,77 40,85 49,87', 0.4),
])
add('butterfly', 'Butterfly', ['new beginnings', 'renewal', 'easter', 'spring', 'joy', 'kids', 'creation'], [
  'M50,26 L50,80',
  o('M50,26 C47,17 43,12 38,9', 0.7), o('M50,26 C53,17 57,12 62,9', 0.7),
  'M50,40 C40,12 6,10 6,34 C6,52 30,56 50,50', mirror('M50,40 C40,12 6,10 6,34 C6,52 30,56 50,50'),
  'M50,52 C32,54 14,62 20,78 C24,92 44,88 50,66', mirror('M50,52 C32,54 14,62 20,78 C24,92 44,88 50,66'),
  o(C(25, 33, 5), 0.4), o(C(75, 33, 5), 0.4),
])
{
  const arms = []
  for (let i = 0; i < 6; i++) {
    const a = (i * 60 - 90) * (Math.PI / 180)
    const p = (d, off = 0) => `${r1(50 + Math.cos(a + off) * d)},${r1(50 + Math.sin(a + off) * d)}`
    arms.push(`M50,50 L${p(44)}`)
    const tip = (d, off, len) => {
      const bx = 50 + Math.cos(a) * d, by = 50 + Math.sin(a) * d
      return `${r1(bx + Math.cos(a + off) * len)},${r1(by + Math.sin(a + off) * len)}`
    }
    arms.push(o(`M${tip(28, 0.9, 11)} L${p(28)} L${tip(28, -0.9, 11)}`, 0.7))
    arms.push(o(`M${tip(16, 0.9, 7)} L${p(16)} L${tip(16, -0.9, 7)}`, 0.5))
  }
  add('snowflake', 'Snowflake', ['christmas', 'advent', 'wonder', 'creation', 'quiet', 'kids'], arms)
}
add('acorn', 'Acorn', ['growth', 'faith', 'autumn', 'new beginnings', 'creation', 'kids', 'fruitfulness'], [
  'M20,42 C20,20 80,20 80,42 Z',
  'M26,42 C26,70 40,88 50,96 C60,88 74,70 74,42',
  'M50,25 L50,12 L57,6',
  o('M26,34 Q50,27 74,34', 0.4),
  o('M38,52 C38,64 42,74 48,82', 0.4),
])
{
  const sole = 'M30,32 C20,32 18,50 22,60 C24,68 22,74 26,80 C30,86 40,84 40,76 C40,66 44,58 42,46 C41,38 38,32 30,32 Z'
  const toes = [[41, 25, 2.8], [35, 21, 2.3], [29, 21, 2.1], [24, 24, 1.9], [20, 29, 1.7]]
  add('footprints', 'Footprints', ['journey', 'discipleship', 'guidance', 'trust', 'calling', 'presence of god'], [
    sole, ...toes.map(([x, y, r]) => dot(x, y, r)),
    shift(mirror(sole), 4, -18), ...toes.map(([x, y, r]) => dot(104 - x, y - 18, r)),
  ])
}
add('nest', 'Nest', ['rest', 'provision', 'new beginnings', 'spring', 'creation', 'trust', 'abiding'], [
  'M10,50 C10,80 30,92 50,92 C70,92 90,80 90,50',
  'M10,50 Q50,64 90,50',
  'M28,53 C28,37 44,37 44,56', 'M42,57 C42,33 58,33 58,57', 'M56,56 C56,37 72,37 72,53',
  ...['M18,64 L40,74', 'M60,76 L84,62', 'M30,82 L56,86', 'M10,50 L3,44', 'M90,50 L97,45'].map((d) => o(d, 0.5)),
])

// ---------- things group leaders use ----------
add('calendar', 'Calendar', ['reading plan', 'new year', 'announcement', 'everyday', 'small group', 'devotional'], [
  'M12,20 L88,20 L88,92 L12,92 Z',
  'M12,38 L88,38',
  'M30,10 L30,28', 'M70,10 L70,28',
  ...[52, 66, 80].flatMap((y) => [28, 43, 58, 73].map((x) => dot(x, y, 2.2, 0.6))).filter((_, i) => i !== 6),
  C(58, 66, 6.5),
])
add('clock', 'Clock', ['everyday', 'quiet', 'devotional', 'new year', 'reflective', 'announcement'], [
  C(50, 50, 44),
  'M50,50 L50,22', 'M50,50 L68,60',
  dot(50, 50, 2.4),
  ...['M50,10 L50,17', 'M90,50 L83,50', 'M50,90 L50,83', 'M10,50 L17,50'].map((d) => o(d, 0.6)),
])
add('pencil', 'Pencil', ['journaling', 'bible study', 'teaching', 'kids', 'everyday', 'discussion'], [
  'M23.8,67.8 L71.8,19.8 L80.2,28.2 L32.2,76.2 Z',
  'M23.8,67.8 L14,86 L32.2,76.2',
  'M71.8,19.8 L77.5,14.1 L85.9,22.5 L80.2,28.2',
  o('M18.6,77.4 L22.6,81.4', 0.6),
  o('M28,72 L76,24', 0.4),
  o('M44,90 Q52,83 60,90 Q68,97 76,90 Q82,85 88,90', 0.5),
])
add('speechbubble', 'Speech bubble', ['discussion', 'small group', 'community', 'testimony', 'announcement', 'youth'], [
  'M14,12 L86,12 C92,12 94,16 94,22 L94,60 C94,66 92,70 86,70 L46,70 L26,90 L30,70 L14,70 C8,70 6,66 6,60 L6,22 C6,16 8,12 14,12 Z',
  o('M22,30 L78,30', 0.45), o('M22,42 L78,42', 0.45), o('M22,54 L56,54', 0.45),
])
add('envelope', 'Envelope', ['invitation', 'announcement', 'outreach', 'community', 'everyday', 'gratitude'], [
  'M8,22 L92,22 L92,80 L8,80 Z',
  'M8,22 L50,56 L92,22',
  o('M8,80 L38,47', 0.5), o('M92,80 L62,47', 0.5),
])
add('megaphone', 'Megaphone', ['announcement', 'outreach', 'witness', 'youth', 'mission', 'calling'], [
  'M20,40 L68,16 L68,74 L20,52 Z',
  'M10,40 L20,40 L20,52 L10,52 Z',
  'M30,57 L34,78 L45,78 L42,62',
  o('M77,34 C83,40 83,50 77,56', 0.6), o('M84,24 C96,38 96,52 84,66', 0.4),
])
add('microphone', 'Microphone', ['worship', 'worship night', 'testimony', 'teaching', 'announcement', 'youth'], [
  'M38,14 C38,0 62,0 62,14 L62,42 C62,56 38,56 38,42 Z',
  o('M38,22 L62,22', 0.4), o('M38,32 L62,32', 0.4),
  'M27,40 C27,72 73,72 73,40',
  'M50,64 L50,88', 'M34,88 L66,88',
])
add('guitar', 'Guitar', ['worship', 'worship night', 'youth', 'camp', 'joy', 'community'], [
  'M50,96 C24,96 20,80 30,68 C36,60 36,56 34,50 C30,40 40,34 50,34 C60,34 70,40 66,50 C64,56 64,60 70,68 C80,80 76,96 50,96 Z',
  C(50, 62, 7),
  'M46,34 L46,10 L54,10 L54,34',
  'M43,10 L43,2 L57,2 L57,10 Z',
  'M41,82 L59,82',
  o('M50,10 L50,55', 0.4), o('M50,69 L50,82', 0.4),
])
add('musicnote', 'Music notes', ['worship', 'worship night', 'joy', 'psalms', 'gratitude', 'kids'], [
  'M34,76 L34,20 L80,8 L80,64',
  'M34,34 L80,22',
  C(25, 76, 9, 7), C(71, 64, 9, 7),
])
add('lightbulb', 'Light bulb', ['wisdom', 'teaching', 'light', 'discussion', 'modern', 'bible study'], [
  'M50,6 C28,6 16,22 16,38 C16,52 26,60 32,70 L34,78 L66,78 L68,70 C74,60 84,52 84,38 C84,22 72,6 50,6 Z',
  'M37,85 L63,85', 'M41,92 L59,92',
  o('M43,78 L45,52 L50,58 L55,52 L57,78', 0.5),
])
add('backpack', 'Backpack', ['youth', 'camp', 'retreat', 'journey', 'adventure', 'everyday'], [
  'M24,32 C24,12 76,12 76,32 L80,84 C80,90 76,92 70,92 L30,92 C24,92 20,90 20,84 Z',
  'M41,17 C41,4 59,4 59,17',
  'M32,58 L68,58 L68,82 L32,82 Z',
  o('M23,44 L77,44', 0.6), o('M40,66 L60,66', 0.5),
])
add('clipboard', 'Checklist', ['reading plan', 'teaching', 'small group', 'everyday', 'bible study', 'new year'], [
  'M18,14 L82,14 L82,96 L18,96 Z',
  'M38,6 L62,6 L62,20 L38,20 Z',
  ...[38, 56, 74].flatMap((y) => [`M27,${y} L32,${y + 5} L40,${y - 5}`, o(`M48,${y} L72,${y}`, 0.5)]),
])
add('mappin', 'Map pin', ['mission', 'outreach', 'journey', 'guidance', 'announcement', 'retreat'], [
  'M50,94 C30,64 20,50 20,34 C20,16 34,4 50,4 C66,4 80,16 80,34 C80,50 70,64 50,94 Z',
  C(50, 34, 11),
  o(C(50, 94, 17, 3.2), 0.4),
])
add('bell', 'Bell', ['announcement', 'christmas', 'advent', 'joy', 'worship', 'calling'], [
  'M50,10 C30,10 26,34 26,54 C26,66 20,72 13,78 L87,78 C80,72 74,66 74,54 C74,34 70,10 50,10 Z',
  'M50,10 L50,3',
  C(50, 86, 6),
  o('M8,38 C3,48 3,58 8,66', 0.4), o('M92,38 C97,48 97,58 92,66', 0.4),
])
add('gift', 'Gift', ['generosity', 'grace', 'christmas', 'gratitude', 'joy', 'kids', 'love'], [
  'M14,40 L86,40 L86,94 L14,94 Z',
  'M8,26 L92,26 L92,40 L8,40 Z',
  'M50,26 L50,94',
  'M50,26 C36,4 16,12 27,23 C33,28 44,26 50,26', mirror('M50,26 C36,4 16,12 27,23 C33,28 44,26 50,26'),
])
add('hourglass', 'Hourglass', ['endurance', 'reflective', 'new year', 'lent', 'wisdom', 'quiet'], [
  'M20,6 L80,6', 'M20,94 L80,94',
  'M26,6 C26,34 46,42 46,50 C46,58 26,66 26,94', mirror('M26,6 C26,34 46,42 46,50 C46,58 26,66 26,94'),
  o('M33,26 Q50,33 67,26', 0.5),
  o('M34,94 C40,78 60,78 66,94', 0.6),
  o('M50,52 L50,76', 0.5),
])
add('magnifier', 'Magnifying glass', ['bible study', 'wisdom', 'teaching', 'discussion', 'scripture', 'kids'], [
  C(40, 40, 30),
  'M62,62 L92,92',
  o('M22,36 C24,27 30,22 38,21', 0.4),
])
add('paperplane', 'Paper plane', ['mission', 'outreach', 'invitation', 'youth', 'announcement', 'adventure'], [
  'M6,46 L94,8 L62,92 L44,58 Z',
  'M94,8 L44,58',
  o('M44,58 L46,80 L55,70', 0.6),
  o('M4,82 C14,77 22,84 32,76', 0.4, { dash: [3, 6] }),
])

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
fs.writeFileSync(new URL('./batch2.json', import.meta.url), JSON.stringify(out, null, 1))
console.log(out.length, 'drawings;', new Set(out.map((a) => a.id)).size, 'unique ids')
