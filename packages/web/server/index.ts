import path from 'node:path'
import { createApp } from './app.js'
import { webRoot } from './paths.js'

const apiUpstream = process.env.API_UPSTREAM
const legacyUpstream = process.env.LEGACY_UPSTREAM
const missing = [['API_UPSTREAM', apiUpstream], ['LEGACY_UPSTREAM', legacyUpstream]].filter(([, v]) => !v).map(([k]) => k)
if (!apiUpstream || !legacyUpstream) {
  console.error(`Missing required environment variable(s): ${missing.join(', ')}`)
  process.exit(1)
}

const port = Number(process.env.PORT ?? 8080)
const app = createApp({ apiUpstream, legacyUpstream, viewerDir: path.join(webRoot, 'dist') })
app.listen(port, () => {
  console.log(`web listening on ${port}`)
})
