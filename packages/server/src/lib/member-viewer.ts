/**
 * Serves the built member viewer (packages/web's dist) from the API's own origin
 * (preview-hosting D8, D10): GET /preview/* sends its index.html, GET /viewer/* its files.
 */
import { existsSync } from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import express from 'express'

const serverRoot = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', '..')

/** Where the viewer build lives: MEMBER_VIEWER_DIR when set, else `<server root>/viewer`. */
export function viewerDir(): string {
  return process.env.MEMBER_VIEWER_DIR || path.join(serverRoot, 'viewer')
}

/**
 * Mounts `/viewer` and `/preview/*` when the folder holds an index.html (checked once, here);
 * otherwise registers nothing so both paths fall through to 404. Returns whether it mounted.
 */
export function mountMemberViewer(app: express.Express, dir: string = viewerDir()): boolean {
  const indexPath = path.join(dir, 'index.html')
  if (!existsSync(indexPath)) return false

  app.use('/viewer', express.static(dir, {
    index: false,
    setHeaders: (res, filePath) => {
      if (path.relative(dir, filePath).split(path.sep)[0] === 'assets') {
        res.setHeader('Cache-Control', 'public, max-age=31536000, immutable')
      }
    },
  }))
  app.get('/preview/*', (_req, res) => {
    res.setHeader('Cache-Control', 'no-cache')
    res.sendFile(indexPath)
  })
  return true
}

/**
 * web-app-hosting D18: once MEMBER_APP_URL points at another host, GET /preview/* and /viewer/* on the
 * API answer 302 to that origin, keeping path and query. Reads the env on every request; independent of
 * whether this image has a viewer build. Unset, unparsable or same-host → next(), viewer served as today.
 * Path and query come from `new URL(req.originalUrl, 'http://x')`, so an absolute-form target can never
 * redirect off MEMBER_APP_URL's origin.
 */
export function mountViewerRedirect(app: express.Express): void {
  app.get(['/preview/*', '/viewer/*'], (req, res, next) => {
    let target: URL
    try {
      target = new URL(process.env.MEMBER_APP_URL ?? '')
    } catch {
      return next()
    }
    if (target.host === req.get('host')) return next()
    const u = new URL(req.originalUrl, 'http://x')
    res.redirect(302, target.origin + u.pathname + u.search)
  })
}
