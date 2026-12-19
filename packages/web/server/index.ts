import { readFileSync } from 'node:fs'
import path from 'node:path'
import { createApp } from './app.js'
import { webRoot } from './paths.js'
import { createRenderer } from './render.js'

const apiUpstream = process.env.API_UPSTREAM
const legacyUpstream = process.env.LEGACY_UPSTREAM
const missing = [['API_UPSTREAM', apiUpstream], ['LEGACY_UPSTREAM', legacyUpstream]].filter(([, v]) => !v).map(([k]) => k)
if (!apiUpstream || !legacyUpstream) {
  console.error(`Missing required environment variable(s): ${missing.join(', ')}`)
  process.exit(1)
}

const port = Number(process.env.PORT ?? 8080)
const siteDir = path.join(webRoot, 'site')
const cssDir = path.join(webRoot, 'dist-site')
const cssManifest = JSON.parse(readFileSync(path.join(cssDir, 'manifest.json'), 'utf8'))
const { renderPage } = createRenderer({ siteDir, cssManifest, apiUpstream })
const app = createApp({
  apiUpstream,
  legacyUpstream,
  viewerDir: path.join(webRoot, 'dist'),
  renderPage,
  siteDirs: { public: path.join(siteDir, 'public'), css: cssDir },
})
app.listen(port, () => {
  console.log(`upstreams: api=${apiUpstream} legacy=${legacyUpstream}`)
  console.log(`web listening on ${port}`)
})
