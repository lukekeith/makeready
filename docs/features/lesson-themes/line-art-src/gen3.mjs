// Batch 3 of the MakeReady line art library: 50 more drawings, same grid and normaliser as batch 2.
import fs from 'node:fs'
import { C, o, dot, wave, leaf, mirror, shift, flame, r1, normalise } from './lib.mjs'

const art = []
const add = (id, name, tags, strokes) => art.push({ id, name, tags, strokes: strokes.map((s) => (typeof s === 'string' || s.circle ? { d: s } : s)) })

/** A nail from its head (x1, y1) to its point (x2, y2), `w` half-wide at the head. */
function nail(x1, y1, x2, y2, w = 3, head = 6.5) {
  const len = Math.hypot(x2 - x1, y2 - y1), nx = -(y2 - y1) / len, ny = (x2 - x1) / len
  const p = (x, y, k) => `${r1(x + nx * k)},${r1(y + ny * k)}`
  return [`M${p(x1, y1, head)} L${p(x1, y1, -head)}`, `M${p(x1, y1, w)} L${r1(x2)},${r1(y2)} L${p(x1, y1, -w)}`]
}
const hex = (cx, cy, r) => 'M' + [0, 1, 2, 3, 4, 5].map((i) => `${r1(cx + r * Math.cos((i * Math.PI) / 3))},${r1(cy + r * Math.sin((i * Math.PI) / 3))}`).join(' L') + ' Z'

// ---------- biblical ----------
add('basket', 'Basket of loaves', ['provision', 'generosity', 'gospels', 'gratitude', 'communion', 'thanksgiving', 'kids'], [
  'M14,52 L86,52 L77,90 L23,90 Z',
  'M9,44 L91,44 L91,52 L9,52 Z',
  o('M17,64 L83,64', 0.4), o('M20,77 L80,77', 0.4),
  'M20,44 C20,26 42,26 42,44', 'M39,44 C39,20 61,20 61,44', 'M58,44 C58,26 80,26 80,44',
  o('M46,33 L54,36', 0.5), o('M27,35 L34,38', 0.5), o('M65,35 L72,38', 0.5),
])
add('net', 'Fishing net', ['calling', 'discipleship', 'mission', 'gospels', 'witness', 'outreach'], [
  ...[[10, 70], [26, 82], [42, 88], [58, 88], [74, 82], [90, 70]].map(([x, y]) => `M50,8 L${x},${y}`),
  'M10,70 Q50,104 90,70',
  o('M23,50 Q50,72 77,50', 0.6), o('M36,30 Q50,42 64,30', 0.6),
  ...[[10, 70], [26, 82], [42, 88], [58, 88], [74, 82], [90, 70]].map(([x, y]) => dot(x, y, 2.2)),
  C(50, 6, 3),
])
add('sling', 'Sling and stones', ['courage', 'faith', 'trust', 'old testament', 'kids', 'men'], [
  'M34,54 C34,70 66,70 66,54 Z',
  'M34,54 C28,36 42,20 60,8', 'M66,54 C72,36 58,20 40,8',
  C(50, 52, 6),
  C(38, 6, 3),
  ...[[20, 84, 7, 5], [36, 89, 7, 5], [52, 86, 7, 5], [68, 90, 7, 5], [83, 85, 6, 4.5]].map(([x, y, a, b]) => o(C(x, y, a, b), 0.8)),
])
add('altar', 'Altar', ['worship', 'remembrance', 'prayer', 'old testament', 'genesis', 'reverent', 'gratitude'], [
  'M14,92 L86,92 L86,76 L14,76 Z',
  'M20,76 L80,76 L80,60 L20,60 Z',
  'M12,60 L88,60 L88,52 L12,52 Z',
  flame(50, 50, 34, 13),
  o(flame(34, 50, 18, 7), 0.7), o(flame(66, 50, 18, 7), 0.7),
  o('M38,76 L38,92', 0.4), o('M62,76 L62,92', 0.4), o('M50,60 L50,76', 0.4),
])
add('temple', 'Temple', ['worship', 'presence of god', 'prayer', 'old testament', 'reverent', 'glory'], [
  'M8,34 L50,8 L92,34 Z',
  'M10,34 L90,34 L90,42 L10,42 Z',
  ...[16, 36, 56, 76].map((x) => `M${x},42 L${x},82 L${x + 8},82 L${x + 8},42`),
  'M8,82 L92,82 L92,88 L8,88 Z', 'M3,88 L97,88 L97,94 L3,94 Z',
  o(C(50, 24, 4), 0.6),
])
add('citygate', 'City gate', ['invitation', 'community', 'old testament', 'mission', 'new beginnings', 'psalms'], [
  'M8,92 L8,30 L20,30 L20,38 L32,38 L32,30 L44,30 L44,38 L56,38 L56,30 L68,30 L68,38 L80,38 L80,30 L92,30 L92,92',
  'M36,92 L36,66 C36,48 64,48 64,66 L64,92',
  o('M50,53 L50,92', 0.5),
  o('M2,92 L98,92', 0.5),
  o('M16,56 L26,56', 0.4), o('M74,56 L84,56', 0.4), o('M16,74 L26,74', 0.4), o('M74,74 L84,74', 0.4),
])
add('trumpet', 'Trumpet', ['announcement', 'worship', 'joy', 'calling', 'easter', 'glory', 'christmas'], [
  'M8,46 L62,44 C76,42 86,34 92,24 L92,76 C86,66 76,58 62,56 L8,54 Z',
  'M8,45 L3,43 L3,57 L8,55',
  o('M24,54.5 L24,84 L34,76 L44,84 L44,55.3', 0.7),
  o('M62,44 L62,56', 0.5),
])
add('coin', 'Coin', ['generosity', 'provision', 'gospels', 'wisdom', 'gratitude', 'teaching'], [
  C(50, 50, 44),
  o(C(50, 50, 36), 0.4),
  'M50,28 L55,45 L72,50 L55,55 L50,72 L45,55 L28,50 L45,45 Z',
])
add('pearl', 'Pearl', ['wisdom', 'wonder', 'gospels', 'identity', 'grace', 'teaching'], [
  'M10,56 C14,12 86,12 90,56',
  'M10,56 C10,86 90,86 90,56 Z',
  ...[[26, 30], [38, 22], [50, 19], [62, 22], [74, 30]].map(([x, y]) => o(`M50,54 L${x},${y}`, 0.4)),
  C(50, 66, 8),
  o('M46,63 C47,61 49,60 51,60', 0.5),
])
add('lily', 'Lily', ['easter', 'new beginnings', 'trust', 'sermon on the mount', 'spring', 'creation', 'peace'], [
  leaf(50, 58, -90, 48, 13), leaf(50, 58, -132, 42, 11), leaf(50, 58, -48, 42, 11),
  'M50,58 C47,72 53,84 50,98',
  o(leaf(50, 84, -155, 24, 6), 0.7), o(leaf(50, 90, -25, 24, 6), 0.7),
])
add('roots', 'Rooted tree', ['abiding', 'growth', 'faithfulness', 'psalms', 'endurance', 'identity', 'epistles'], [
  C(50, 30, 26),
  'M45,55 L45,70', 'M55,55 L55,70',
  'M45,70 C40,80 30,82 20,90', 'M55,70 C60,80 70,82 80,90', 'M50,70 L50,96',
  o('M47,74 C44,86 38,90 33,97', 0.7), o('M53,74 C56,86 62,90 67,97', 0.7),
  o('M6,70 L94,70', 0.5),
  o('M38,28 C40,20 46,16 52,16', 0.4),
])
add('pomegranate', 'Pomegranate', ['fruitfulness', 'promises', 'old testament', 'provision', 'autumn', 'gratitude'], [
  C(50, 58, 34),
  'M41,25 L36,8 L45,16 L50,6 L55,16 L64,8 L59,25',
  ...[[40, 54], [53, 48], [61, 60], [46, 68], [57, 74]].map(([x, y]) => dot(x, y, 2.2, 0.6)),
])
add('nails', 'Nails', ['the cross', 'holy week', 'lent', 'salvation', 'grace', 'gospels', 'remembrance'], [
  ...nail(50, 8, 50, 94), ...nail(20, 22, 72, 88), ...nail(80, 22, 28, 88),
])
add('calvary', 'Three crosses', ['the cross', 'holy week', 'easter', 'salvation', 'grace', 'gospels', 'lent'], [
  'M4,94 C24,60 76,60 96,94',
  'M50,69 L50,10', 'M37,26 L63,26',
  o('M24,77 L24,38', 0.7), o('M15,49 L33,49', 0.7),
  o('M76,77 L76,38', 0.7), o('M67,49 L85,49', 0.7),
])
add('bethlehemstar', 'Star of Bethlehem', ['christmas', 'advent', 'guidance', 'hope', 'wonder', 'gospels', 'light'], [
  'M50,2 L55,38 L80,44 L55,50 L50,98 L45,50 L20,44 L45,38 Z',
  ...['M34,28 L43,37', 'M66,28 L57,37', 'M34,60 L43,51', 'M66,60 L57,51'].map((d) => o(d, 0.6)),
  dot(22, 16, 1.6, 0.6), dot(80, 20, 1.6, 0.6), dot(74, 74, 1.4, 0.5), dot(24, 72, 1.4, 0.5),
])
{
  const wing = 'M47,44 C36,22 16,10 2,12 C4,22 8,28 14,32 C10,35 11,41 17,44 C15,49 19,55 26,56 C26,63 34,68 46,64 Z'
  const f1 = 'M14,32 C24,34 34,40 42,48', f2 = 'M17,44 C26,45 34,49 42,55'
  add('wings', 'Wings', ['presence of god', 'psalms', 'trust', 'rest', 'christmas', 'holy spirit', 'wonder'], [
    wing, mirror(wing), o(f1, 0.5), o(mirror(f1), 0.5), o(f2, 0.5), o(mirror(f2), 0.5),
    o(C(50, 26, 11, 3.6), 0.8),
  ])
}
add('yoke', 'Yoke', ['rest', 'discipleship', 'trust', 'gospels', 'endurance', 'teaching'], [
  'M6,32 C20,24 36,24 50,30 C64,24 80,24 94,32 L94,42 C80,34 64,34 50,40 C36,34 20,34 6,42 Z',
  'M16,37 L16,66 C16,86 42,86 42,66 L42,35', mirror('M16,37 L16,66 C16,86 42,86 42,66 L42,35'),
  'M50,40 L50,47', C(50, 52, 5),
])
add('whale', 'Great fish', ['calling', 'grace', 'old testament', 'kids', 'prayer', 'mission', 'renewal'], [
  'M6,52 C8,28 40,22 62,30 C74,34 82,42 86,48 C89,40 94,34 98,30 C99,44 96,54 90,60 C78,78 40,84 20,72 C11,67 6,60 6,52 Z',
  dot(24, 46, 1.6),
  o('M6,56 C14,60 24,60 31,55', 0.7),
  o('M36,22 C36,12 30,8 25,10', 0.6), o('M36,22 C36,12 42,8 47,10', 0.6),
  o('M24,68 C42,76 62,74 78,64', 0.4),
])
add('snake', 'Serpent', ['wisdom', 'genesis', 'old testament', 'teaching', 'lament', 'exodus'], [
  'M14,86 C44,98 82,88 72,66 C64,48 28,58 28,38 C28,20 54,14 70,20',
  C(77, 21, 8, 5.5),
  dot(79, 19, 1.2),
  o('M85,21 L93,18', 0.7), o('M85,21 L93,25', 0.7),
])
add('flame', 'Flame', ['holy spirit', 'pentecost', 'light', 'presence of god', 'worship', 'renewal'], [
  'M50,96 C24,90 16,64 30,44 C34,58 44,58 44,46 C44,28 56,20 54,4 C78,24 90,54 76,78 C70,88 60,94 50,96 Z',
  o('M50,88 C38,82 36,68 44,60 C48,70 56,68 56,58 C66,68 64,82 50,88 Z', 0.6),
])
{
  const pan = ['M14,24 L3,56', 'M14,24 L25,56', 'M1,56 C1,70 27,70 27,56 Z']
  add('scales', 'Scales', ['wisdom', 'teaching', 'old testament', 'discussion', 'faithfulness', 'bible study'], [
    'M50,14 L50,88', 'M30,88 L70,88', 'M14,24 L86,24', C(50, 10, 4),
    ...pan, ...pan.map(mirror),
  ])
}
add('chain', 'Broken chain', ['salvation', 'grace', 'new beginnings', 'testimony', 'hope', 'epistles', 'exodus'], [
  C(15, 50, 13, 8), C(35, 50, 13, 8),
  C(65, 50, 13, 8), C(85, 50, 13, 8),
  ...['M50,36 L50,26', 'M50,64 L50,74', 'M45,41 L40,33', 'M55,59 L60,67', 'M55,41 L60,33', 'M45,59 L40,67'].map((d) => o(d, 0.6)),
])

// ---------- nature ----------
add('pinetree', 'Pine tree', ['creation', 'christmas', 'camp', 'retreat', 'adventure', 'endurance'], [
  'M50,4 L70,32 L60,32 L78,58 L64,58 L84,86 L16,86 L36,58 L22,58 L40,32 L30,32 Z',
  'M44,86 L44,97 L56,97 L56,86',
])
add('apple', 'Apple', ['fruitfulness', 'teaching', 'genesis', 'autumn', 'kids', 'provision', 'creation'], [
  'M50,30 C40,18 14,22 14,50 C14,74 30,95 42,95 C46,95 48,93 50,93 C52,93 54,95 58,95 C70,95 86,74 86,50 C86,22 60,18 50,30 Z',
  'M50,30 C50,20 52,12 56,6',
  leaf(53, 18, -18, 24, 7),
  o('M24,50 C24,40 30,33 37,31', 0.4),
])
add('bee', 'Bee', ['community', 'fruitfulness', 'creation', 'kids', 'spring', 'joy', 'summer'], [
  C(52, 58, 22, 16),
  C(24, 58, 8),
  o('M44,43 L44,73', 0.6), o('M56,42.4 L56,73.6', 0.6), o('M66,46 L66,70', 0.6),
  o(leaf(46, 43, -112, 28, 9), 0.7), o(leaf(58, 43, -62, 28, 9), 0.7),
  'M74,58 L82,58',
  o('M20,51 C17,44 13,41 8,40', 0.7), o('M26,50 C26,43 23,38 19,35', 0.7),
])
{
  const cells = [[50, 50], [50, 25.8], [50, 74.2], [29, 37.9], [71, 37.9], [29, 62.1], [71, 62.1]]
  add('honeycomb', 'Honeycomb', ['provision', 'promises', 'community', 'psalms', 'old testament', 'gratitude', 'creation'], [
    ...cells.map(([x, y], i) => (i === 0 ? hex(x, y, 14) : o(hex(x, y, 14), i % 2 ? 1 : 0.6))),
    o(hex(50, 50, 8), 0.4),
  ])
}
add('seashell', 'Seashell', ['creation', 'baptism', 'summer', 'wonder', 'retreat', 'rest', 'journey'], [
  'M50,86 C20,80 4,54 12,34 C20,10 80,10 88,34 C96,54 80,80 50,86 Z',
  ...[[20, 38], [33, 24], [50, 19], [67, 24], [80, 38]].map(([x, y]) => o(`M50,86 L${x},${y}`, 0.5)),
  'M41,84 L36,96 L64,96 L59,84',
])
add('bird', 'Songbird', ['trust', 'provision', 'sermon on the mount', 'joy', 'creation', 'spring', 'worship'], [
  'M30,58 C30,40 48,32 62,38 C64,28 78,26 82,36 L93,40 L82,45 C82,62 68,72 52,72 C44,72 38,70 34,66 L12,76 L26,62 Z',
  dot(76, 36, 1.4),
  o('M44,52 C52,45 63,49 65,60 C56,64 48,60 44,52 Z', 0.6),
  'M52,72 L52,84', 'M61,71 L61,84',
  'M8,84 L92,84', o('M72,84 L82,75', 0.6),
])
add('pawprint', 'Paw print', ['kids', 'creation', 'journey', 'everyday', 'joy', 'community'], [
  'M50,54 C36,54 27,70 31,80 C35,91 46,85 50,85 C54,85 65,91 69,80 C73,70 64,54 50,54 Z',
  C(22, 48, 7, 9), C(39, 32, 7, 9), C(61, 32, 7, 9), C(78, 48, 7, 9),
])
add('raincloud', 'Rain cloud', ['renewal', 'lament', 'provision', 'creation', 'spring', 'reflective', 'quiet'], [
  'M24,58 C6,58 6,38 24,36 C24,14 50,10 57,28 C71,20 90,30 83,44 C96,46 96,58 83,58 Z',
  ...['M30,68 L26,80', 'M46,68 L42,80', 'M62,68 L58,80', 'M78,68 L74,80'].map((d) => o(d, 0.75)),
  ...['M36,84 L32,96', 'M52,84 L48,96', 'M68,84 L64,96'].map((d) => o(d, 0.4)),
])
{
  const rays = []
  for (let i = 0; i <= 6; i++) {
    const a = Math.PI + (i * Math.PI) / 6
    rays.push(o(`M${r1(50 + Math.cos(a) * 36)},${r1(70 + Math.sin(a) * 36)} L${r1(50 + Math.cos(a) * 46)},${r1(70 + Math.sin(a) * 46)}`, 0.7))
  }
  add('sunrise', 'Sunrise', ['hope', 'new beginnings', 'easter', 'renewal', 'light', 'psalms', 'devotional'], [
    'M22,70 C22,34 78,34 78,70', 'M2,70 L98,70', ...rays.slice(1, 6),
    o('M18,80 L82,80', 0.5), o('M32,90 L68,90', 0.35),
  ])
}
add('wind', 'Wind', ['holy spirit', 'pentecost', 'renewal', 'creation', 'peace', 'autumn', 'quiet'], [
  'M4,34 L60,34 C76,34 76,14 62,14 C55,14 51,19 51,24',
  'M4,52 L78,52 C96,52 96,74 80,74 C73,74 69,69 69,64',
  o('M4,70 L46,70 C59,70 59,88 48,88 C43,88 40,84 40,80', 0.7),
])
add('cactus', 'Cactus', ['endurance', 'faithfulness', 'provision', 'exodus', 'summer', 'creation', 'journey'], [
  'M40,92 L40,22 C40,8 60,8 60,22 L60,92',
  'M40,68 L28,68 C18,68 16,60 16,52 L16,42 C16,33 28,33 28,42 L28,52 C28,55 31,57 40,57',
  'M60,58 L72,58 C82,58 84,50 84,42 L84,32 C84,23 72,23 72,32 L72,42 C72,45 69,47 60,47',
  o('M18,92 L82,92', 0.5),
  ...['M50,28 L50,36', 'M50,50 L50,58', 'M50,72 L50,80'].map((d) => o(d, 0.4)),
])
add('mushroom', 'Mushroom', ['creation', 'growth', 'autumn', 'kids', 'wonder', 'quiet'], [
  'M8,54 C8,18 92,18 92,54 Z',
  'M40,54 C40,72 36,82 33,92 L67,92 C64,82 60,72 60,54',
  o(C(32, 40, 5), 0.5), o(C(54, 32, 6.5), 0.5), o(C(74, 43, 4), 0.5),
  o('M16,92 L84,92', 0.5),
])

// ---------- things group leaders use ----------
add('books', 'Stack of books', ['bible study', 'teaching', 'reading plan', 'wisdom', 'small group', 'discussion'], [
  'M14,76 L86,76 L86,92 L14,92 Z',
  'M20,60 L82,60 L82,76 L20,76 Z',
  'M10,44 L78,44 L78,60 L10,60 Z',
  o('M24,76 L24,92', 0.5), o('M30,60 L30,76', 0.5), o('M20,44 L20,60', 0.5),
  o('M62,60 L62,71 L66,67 L70,71 L70,60', 0.7),
])
add('bookmark', 'Bookmark', ['reading plan', 'memory verse', 'scripture', 'devotional', 'bible study', 'everyday'], [
  'M26,4 L74,4 L74,96 L50,76 L26,96 Z',
  o('M50,20 L50,50', 0.6), o('M39,31 L61,31', 0.6),
])
add('chair', 'Chair', ['small group', 'invitation', 'community', 'discussion', 'everyday', 'rest'], [
  'M30,8 L30,56', 'M70,8 L70,56', 'M30,14 L70,14', 'M30,30 L70,30',
  'M23,56 L77,56 L77,64 L23,64 Z',
  'M28,64 L23,96', 'M72,64 L77,96',
  o('M26,80 L74,80', 0.5),
])
add('pizza', 'Pizza', ['youth', 'community', 'small group', 'everyday', 'joy', 'kids', 'invitation'], [
  'M50,96 L12,22 C36,6 64,6 88,22 Z',
  o('M17,31 C38,18 62,18 83,31', 0.6),
  C(42, 42, 6), C(58, 54, 6), C(48, 70, 5),
])
add('cake', 'Celebration cake', ['joy', 'community', 'gratitude', 'kids', 'new beginnings', 'invitation'], [
  'M16,90 L16,54 L84,54 L84,90',
  'M6,90 L94,90',
  o('M16,68 Q24.5,77 33,68 Q41.5,59 50,68 Q58.5,77 67,68 Q75.5,59 84,68', 0.6),
  'M34,54 L34,38', 'M50,54 L50,38', 'M66,54 L66,38',
  ...[34, 50, 66].map((x) => o(flame(x, 35, 11, 3.4), 0.85)),
])
add('balloon', 'Balloon', ['joy', 'kids', 'community', 'invitation', 'new beginnings', 'gratitude'], [
  'M50,4 C28,4 16,22 16,40 C16,60 36,76 50,78 C64,76 84,60 84,40 C84,22 72,4 50,4 Z',
  'M50,78 L45,85 L55,85 Z',
  'M50,85 C43,90 57,94 50,100',
  o('M28,38 C28,25 36,16 46,13', 0.4),
])
add('trophy', 'Trophy', ['endurance', 'joy', 'youth', 'kids', 'epistles', 'courage', 'gratitude'], [
  'M28,8 L72,8 L72,36 C72,52 62,60 50,60 C38,60 28,52 28,36 Z',
  'M28,16 C8,16 8,42 31,45', mirror('M28,16 C8,16 8,42 31,45'),
  'M50,60 L50,78',
  'M36,78 L64,78 L64,85 L36,85 Z', 'M27,85 L73,85 L73,94 L27,94 Z',
  o('M50,18 L53,27 L62,28 L55,34 L57,43 L50,38 L43,43 L45,34 L38,28 L47,27 Z', 0.7),
])
add('flag', 'Flag', ['mission', 'courage', 'announcement', 'camp', 'identity', 'calling', 'youth'], [
  'M20,4 L20,97',
  'M20,10 C36,2 50,20 66,12 C74,8 80,8 88,10 L88,50 C80,48 74,48 66,52 C50,60 36,42 20,50',
  'M8,97 L32,97',
])
add('nametag', 'Name tag', ['invitation', 'community', 'small group', 'identity', 'youth', 'announcement'], [
  'M10,24 L90,24 C94,24 96,26 96,30 L96,82 C96,86 94,88 90,88 L10,88 C6,88 4,86 4,82 L4,30 C4,26 6,24 10,24 Z',
  'M4,44 L96,44',
  'M40,24 L40,12 L60,12 L60,24',
  o('M32,34 L68,34', 0.5),
  'M18,66 Q26,54 34,66 Q42,78 50,66 Q58,54 66,66 Q74,76 82,66',
])
add('people', 'Small group', ['small group', 'community', 'discussion', 'discipleship', 'invitation', 'youth'], [
  C(50, 28, 11),
  'M28,82 C28,54 72,54 72,82',
  o(C(21, 40, 8), 0.7), o('M4,82 C4,62 26,58 32,66', 0.7),
  o(C(79, 40, 8), 0.7), o('M96,82 C96,62 74,58 68,66', 0.7),
  o('M2,82 L98,82', 0.5),
])
add('question', 'Question', ['discussion', 'wisdom', 'teaching', 'small group', 'bible study', 'youth'], [
  'M33,34 C33,10 67,10 67,34 C67,48 50,50 50,64',
  dot(50, 78, 3.4),
  o(C(50, 48, 46), 0.4),
])
add('camera', 'Camera', ['testimony', 'remembrance', 'announcement', 'youth', 'modern', 'everyday'], [
  'M10,30 L32,30 L38,20 L62,20 L68,30 L90,30 L90,84 L10,84 Z',
  C(50, 57, 16),
  o(C(50, 57, 8), 0.5),
  dot(79, 41, 2.4, 0.8),
])
add('play', 'Video', ['teaching', 'modern', 'announcement', 'youth', 'worship night', 'testimony'], [
  'M12,16 L88,16 C92,16 94,18 94,22 L94,70 C94,74 92,76 88,76 L12,76 C8,76 6,74 6,70 L6,22 C6,18 8,16 12,16 Z',
  'M42,33 L64,46 L42,59 Z',
  o('M12,88 L88,88', 0.5),
  dot(38, 88, 3.2),
])
add('puzzle', 'Puzzle piece', ['community', 'identity', 'discussion', 'kids', 'calling', 'small group'], [
  'M18,30 L40,30 C35,18 43,10 50,10 C57,10 65,18 60,30 L82,30 L82,50 C93,45 99,53 99,60 C99,67 93,75 82,70 L82,92 L18,92 Z',
])
add('lock', 'Lock', ['trust', 'promises', 'faithfulness', 'identity', 'salvation', 'everyday'], [
  'M20,46 L80,46 L80,94 L20,94 Z',
  'M32,46 L32,30 C32,4 68,4 68,30 L68,46',
  C(50, 64, 5.5), 'M50,69.5 L50,82',
])
add('lantern', 'Lantern', ['light', 'guidance', 'camp', 'psalms', 'advent', 'retreat', 'journey'], [
  'M40,14 C40,0 60,0 60,14',
  'M34,14 L66,14 L73,26 L27,26 Z',
  'M30,26 L30,80', 'M70,26 L70,80',
  'M25,80 L75,80 L75,90 L25,90 Z',
  o(flame(50, 72, 26, 8), 0.85),
  o('M39,26 L39,80', 0.35), o('M61,26 L61,80', 0.35),
])

const out = normalise(art)
fs.writeFileSync(new URL('./batch3.json', import.meta.url), JSON.stringify(out, null, 1))
console.log(out.length, 'drawings;', new Set(out.map((a) => a.id)).size, 'unique ids')
