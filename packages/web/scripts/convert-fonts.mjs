// Converts the TTFs the iPhone bundles (packages/iphone/MakeReadyUI/Resources/Fonts) to WOFF2 in public/fonts (D43).
//
//   node scripts/convert-fonts.mjs
//
// The conversion is lossless and keeps every name: each sfnt table is stored byte for byte (WOFF2's "null
// transform" for glyf and loca, no transform for the rest) and compressed with Brotli, with no metadata block.
// That is the one shape the OFL FAQ allows without a name change: "the original font data remains unchanged
// except for WOFF compression, and WOFF-specific metadata is either omitted altogether or present and
// includes, unaltered, the contents of all equivalent metadata in the original font."
// Each family's licence file is copied beside its fonts. Re-running gives the same bytes.

import { brotliCompressSync, brotliDecompressSync, constants } from 'node:zlib'
import { copyFileSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { basename, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const source = fileURLToPath(new URL('../../iphone/MakeReadyUI/Resources/Fonts', import.meta.url))
const target = fileURLToPath(new URL('../public/fonts', import.meta.url))

// WOFF2 §5.1: the tags a flags byte can name by index.
const KNOWN_TAGS = ['cmap', 'head', 'hhea', 'hmtx', 'maxp', 'name', 'OS/2', 'post', 'cvt ', 'fpgm', 'glyf', 'loca', 'prep', 'CFF ', 'VORG', 'EBDT', 'EBLC', 'gasp', 'hdmx', 'kern', 'LTSH', 'PCLT', 'VDMX', 'vhea', 'vmtx', 'BASE', 'GDEF', 'GPOS', 'GSUB', 'EBSC', 'JSTF', 'MATH', 'CBDT', 'CBLC', 'COLR', 'CPAL', 'SVG ', 'sbix', 'acnt', 'avar', 'bdat', 'bloc', 'bsln', 'cvar', 'fdsc', 'feat', 'fmtx', 'fvar', 'gvar', 'hsty', 'just', 'lcar', 'mort', 'morx', 'opbd', 'prop', 'trak', 'Zapf', 'Silf', 'Glat', 'Gloc', 'Feat', 'Sill']

const base128 = (n) => {
  const bytes = [n & 0x7f]
  for (n = Math.floor(n / 128); n > 0; n = Math.floor(n / 128)) bytes.unshift((n & 0x7f) | 0x80)
  return Buffer.from(bytes)
}
const pad4 = (n) => (n + 3) & ~3

/** Reads an sfnt's table directory: [{ tag, data }] in file order. */
export function readTables(ttf) {
  const count = ttf.readUInt16BE(4)
  return Array.from({ length: count }, (_, i) => {
    const at = 12 + i * 16
    const offset = ttf.readUInt32BE(at + 8)
    return { tag: ttf.toString('latin1', at, at + 4), data: ttf.subarray(offset, offset + ttf.readUInt32BE(at + 12)) }
  })
}

export function toWoff2(ttf) {
  const tables = readTables(ttf)
  const directory = Buffer.concat(
    tables.map(({ tag, data }) => {
      const index = KNOWN_TAGS.indexOf(tag)
      // Transform version 3 on glyf and loca is the null transform: the table is stored as it is. Others: version 0.
      const version = tag === 'glyf' || tag === 'loca' ? 3 : 0
      const flags = Buffer.from([(version << 6) | (index < 0 ? 63 : index)])
      return Buffer.concat([flags, index < 0 ? Buffer.from(tag, 'latin1') : Buffer.alloc(0), base128(data.length)])
    }),
  )
  const compressed = brotliCompressSync(Buffer.concat(tables.map((t) => t.data)), {
    params: { [constants.BROTLI_PARAM_MODE]: constants.BROTLI_MODE_FONT, [constants.BROTLI_PARAM_QUALITY]: 11, [constants.BROTLI_PARAM_SIZE_HINT]: tables.reduce((n, t) => n + t.data.length, 0) },
  })
  const sfntSize = 12 + 16 * tables.length + tables.reduce((n, t) => n + pad4(t.data.length), 0)
  const length = pad4(48 + directory.length + compressed.length)
  const header = Buffer.alloc(48)
  header.write('wOF2', 0, 'latin1')
  ttf.copy(header, 4, 0, 4) // flavor: the sfnt version
  header.writeUInt32BE(length, 8)
  header.writeUInt16BE(tables.length, 12)
  header.writeUInt32BE(sfntSize, 16)
  header.writeUInt32BE(compressed.length, 20)
  header.writeUInt16BE(1, 24) // the WOFF font's own version: major.minor, not read by browsers
  return Buffer.concat([header, directory, compressed, Buffer.alloc(length - 48 - directory.length - compressed.length)])
}

/** The tables a WOFF2 holds, in order: what a lossless conversion must give back (the self-check below). */
export function woff2Tables(woff2) {
  const count = woff2.readUInt16BE(12)
  let at = 48
  const entries = []
  for (let i = 0; i < count; i++) {
    const flags = woff2[at++]
    const index = flags & 63
    const tag = index === 63 ? woff2.toString('latin1', at, (at += 4)) : KNOWN_TAGS[index]
    let size = 0
    for (let b; ; ) { b = woff2[at++]; size = size * 128 + (b & 0x7f); if (!(b & 0x80)) break }
    entries.push({ tag, size })
  }
  const stream = brotliDecompressSync(woff2.subarray(at, at + woff2.readUInt32BE(20)))
  let cursor = 0
  return entries.map(({ tag, size }) => ({ tag, data: stream.subarray(cursor, (cursor += size)) }))
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  for (const family of readdirSync(source, { withFileTypes: true }).filter((d) => d.isDirectory())) {
    const out = join(target, family.name)
    mkdirSync(out, { recursive: true })
    for (const file of readdirSync(join(source, family.name))) {
      const from = join(source, family.name, file)
      if (file.endsWith('.ttf')) {
        const ttf = readFileSync(from)
        const woff2 = toWoff2(ttf)
        const back = woff2Tables(woff2)
        const same = readTables(ttf).every((t, i) => back[i].tag === t.tag && back[i].data.equals(t.data))
        if (!same) throw new Error(`${file}: the WOFF2 does not hold the TTF's tables byte for byte`)
        writeFileSync(join(out, `${basename(file, '.ttf')}.woff2`), woff2)
      } else if (/^OFL\.(txt|md)$/.test(file)) {
        copyFileSync(from, join(out, 'OFL.txt'))
      }
    }
  }
  console.log(`fonts written to ${target}`)
}
