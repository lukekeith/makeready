import express, { type Express, type Request } from 'express'
import path from 'node:path'
import { createUpstreamProxy } from './proxy.js'
import { pagePath, routeFor } from './routes.js'

export interface AppOptions {
  apiUpstream: string
  legacyUpstream: string
  viewerDir: string
  renderPage?: (page: string, req: Request) => Promise<string>
  siteDirs?: { public: string; css: string }
}

export function createApp(options: AppOptions): Express {
  const { apiUpstream, legacyUpstream, viewerDir, renderPage, siteDirs } = options
  const app = express()
  app.set('trust proxy', 1)
  app.disable('x-powered-by')

  app.use((req, res, next) => {
    const started = Date.now()
    res.on('finish', () => {
      if (req.path.startsWith('/preview/')) return
      console.log(`${req.method} ${req.path} ${res.statusCode} ${Date.now() - started}ms`)
    })
    next()
  })

  const apiProxy = createUpstreamProxy(apiUpstream)
  const legacyProxy = createUpstreamProxy(legacyUpstream)
  app.use((req, res, next) => {
    const target = routeFor(req.path)
    if (target === 'api') return apiProxy(req, res, next)
    if (target === 'legacy') return legacyProxy(req, res, next)
    next()
  })

  // Reached only by responses Web serves itself; proxied ones keep their upstream's headers (C3).
  app.use((_req, res, next) => {
    res.setHeader('X-Content-Type-Options', 'nosniff')
    res.setHeader('X-Frame-Options', 'SAMEORIGIN')
    res.setHeader('Referrer-Policy', 'strict-origin-when-cross-origin')
    res.setHeader('Strict-Transport-Security', 'max-age=31536000; includeSubDomains')
    next()
  })

  app.get('/_web/health', (_req, res) => {
    res.json({ ok: true })
  })

  const indexPath = path.join(viewerDir, 'index.html')
  app.use('/viewer', express.static(viewerDir, {
    index: false,
    setHeaders: (res, filePath) => {
      if (path.relative(viewerDir, filePath).split(path.sep)[0] === 'assets') {
        res.setHeader('Cache-Control', 'public, max-age=31536000, immutable')
      }
    },
  }))
  app.get(['/preview/lessons/:id', '/preview/scheduled-lessons/:id', '/preview/:token'], (_req, res) => {
    res.setHeader('Cache-Control', 'no-cache')
    res.sendFile(indexPath)
  })

  if (siteDirs) {
    app.use('/site', express.static(siteDirs.css, {
      setHeaders: (res) => { res.setHeader('Cache-Control', 'public, max-age=31536000, immutable') },
    }))
    app.use(express.static(siteDirs.public))
  }

  app.use((req, res, next) => {
    const page = pagePath(req.path)
    if (page === null) return next()
    if (req.method !== 'GET' && req.method !== 'HEAD') {
      res.set('Allow', 'GET, HEAD').status(405).end()
      return
    }
    if (!renderPage) return next()
    renderPage(page, req)
      .then((html) => {
        res.status(200).type('text/html; charset=utf-8').send(html)
      })
      .catch(next)
  })

  app.use((_req, res) => {
    res.status(404).type('text/plain').send('Not found')
  })

  return app
}
