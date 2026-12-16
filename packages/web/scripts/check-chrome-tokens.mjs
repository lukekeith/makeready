#!/usr/bin/env node
/**
 * D41: the viewer chrome (src/chrome/) styles read only `tokens.css` custom properties. Fails on a hex colour, an
 * `rgb()`/`hsl()` colour, or a `px` length other than 0px and 1px. Lesson content (theme colours, canvas sizes) lives
 * outside src/chrome/ and is not checked.
 */
import { readdirSync, readFileSync, statSync } from 'node:fs'
import { dirname, join, relative } from 'node:path'
import { fileURLToPath } from 'node:url'

const COLOUR = /#[0-9a-fA-F]{3,8}\b|\b(?:rgba?|hsla?)\(/g
// A length is a number followed by px, not part of a longer word, name or number.
const LENGTH = /(?<![\w.])\d+(?:\.\d+)?px\b/g
const ALLOWED_LENGTHS = new Set(['0px', '1px'])

/** `files` maps a path to its CSS text; returns one message per offence, in file then source order (colours before lengths). */
export function checkChrome(files) {
  const problems = []
  for (const [path, source] of Object.entries(files)) {
    // A token name such as `var(--space-12px)` and a comment are not values.
    const css = source.replace(/\/\*[\s\S]*?\*\//g, '').replace(/var\(--[\w-]+/g, 'var(')
    for (const m of css.matchAll(COLOUR)) problems.push(`${path}: raw colour ${m[0]}`)
    for (const m of css.matchAll(LENGTH)) if (!ALLOWED_LENGTHS.has(m[0])) problems.push(`${path}: raw length ${m[0]}`)
  }
  return problems
}

function cssFiles(dir) {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name)
    if (statSync(path).isDirectory()) return cssFiles(path)
    return name.endsWith('.css') ? [path] : []
  })
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const web = join(dirname(fileURLToPath(import.meta.url)), '..')
  const files = Object.fromEntries(cssFiles(join(web, 'src/chrome')).map((p) => [relative(web, p), readFileSync(p, 'utf8')]))
  const problems = checkChrome(files)
  if (problems.length > 0) {
    console.error(problems.join('\n'))
    process.exit(1)
  }
  console.log(`chrome tokens: ${Object.keys(files).length} file(s) read only tokens.css properties`)
}
