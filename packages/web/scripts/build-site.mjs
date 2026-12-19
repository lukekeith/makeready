// Compiles the marketing site's stylesheet: site/scss/app.scss -> dist-site/site-<hash>.css,
// plus dist-site/manifest.json mapping "site.css" to the hashed name (the server reads it).
import { createHash } from 'node:crypto'
import { mkdirSync, rmSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import * as sass from 'sass'

export async function buildSite({ siteDir, outDir }) {
  // Same load paths as legacy's vite.config.js (resources/css, resources).
  const { css } = sass.compile(join(siteDir, 'scss/app.scss'), {
    style: 'compressed',
    loadPaths: [join(siteDir, 'scss'), siteDir],
    quietDeps: true,
    silenceDeprecations: ['import', 'global-builtin', 'color-functions', 'slash-div'],
  })
  const hash = createHash('sha256').update(css).digest('hex').slice(0, 10)
  const file = `site-${hash}.css`
  rmSync(outDir, { recursive: true, force: true })
  mkdirSync(outDir, { recursive: true })
  writeFileSync(join(outDir, file), css)
  writeFileSync(join(outDir, 'manifest.json'), JSON.stringify({ 'site.css': file }))
  return { file, hash }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const webRoot = join(dirname(fileURLToPath(import.meta.url)), '..')
  const { file } = await buildSite({ siteDir: join(webRoot, 'site'), outDir: join(webRoot, 'dist-site') })
  console.log(`built dist-site/${file}`)
}
