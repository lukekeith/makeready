import type { Request, RequestHandler, Response } from 'express'
import { createProxyMiddleware } from 'http-proxy-middleware'

export const BAD_GATEWAY_HTML =
  '<!doctype html><html lang="en"><head><meta charset="utf-8"><title>502 Bad Gateway</title></head><body><h1>502 Bad Gateway</h1><p>MakeReady is unavailable for a moment. Please try again shortly.</p></body></html>'

/**
 * A proxy to one upstream with D20's headers: the incoming Host kept, X-Forwarded-Host/Proto/Port set,
 * X-Forwarded-For replaced by `req.ip`. Never mounted under a path prefix, so the URL arrives whole.
 */
export function createUpstreamProxy(upstream: string): RequestHandler {
  return createProxyMiddleware<Request, Response>({
    target: upstream,
    changeOrigin: false,
    xfwd: false,
    on: {
      proxyReq: (proxyReq, req) => {
        const host = req.headers.host ?? ''
        proxyReq.setHeader('host', host)
        proxyReq.setHeader('x-forwarded-host', host)
        proxyReq.setHeader('x-forwarded-proto', 'https')
        proxyReq.setHeader('x-forwarded-port', '443')
        proxyReq.setHeader('x-forwarded-for', req.ip ?? '')
      },
      error: (_err, _req, res) => {
        if (!('writeHead' in res) || res.headersSent) return
        res.writeHead(502, { 'Content-Type': 'text/html; charset=utf-8' })
        res.end(BAD_GATEWAY_HTML)
      },
    },
  })
}
