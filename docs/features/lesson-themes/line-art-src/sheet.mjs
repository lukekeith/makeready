import fs from 'node:fs'
const [,, src, out, from = 0, to = 999] = process.argv
let art = JSON.parse(fs.readFileSync(src)); art = (art.art || art).slice(+from, +to)
const cell = (a) => `<div class="c"><svg viewBox="0 0 ${a.w} ${a.h}" fill="none" stroke-linecap="round" stroke-linejoin="round" stroke-width="2.6">${a.strokes.map(s => `<path d="${s.d}" ${s.fill ? 'fill="#E8D9A8" stroke="none"' : 'stroke="#E8D9A8"'}${s.opacity ? ` opacity="${s.opacity}"` : ''}${s.dash ? ` stroke-dasharray="${s.dash.join(' ')}"` : ''}/>`).join('')}</svg><b>${a.id}</b></div>`
fs.writeFileSync(out, `<!doctype html><meta charset=utf8><style>body{margin:0;background:#161a27;font:12px -apple-system;color:#9097ad}.g{display:grid;grid-template-columns:repeat(5,1fr);gap:10px;padding:10px}.c{background:#0d101a;border-radius:10px;height:230px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:8px}svg{width:170px;height:180px}</style><div class="g">${art.map(cell).join('')}</div>`)
