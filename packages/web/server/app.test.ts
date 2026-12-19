import { mkdtempSync, mkdirSync, writeFileSync } from 'node:fs'
import http from 'node:http'
import type { AddressInfo } from 'node:net'
import { tmpdir } from 'node:os'
import path from 'node:path'
import request from 'supertest'
import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest'
import { createApp } from './app.js'
import { BAD_GATEWAY_HTML } from './proxy.js'

function fakeUpstream(name: string): Promise<http.Server> {
  const server = http.createServer((req, res) => {
    const chunks: Buffer[] = []
    req.on('data', (c) => chunks.push(c))
    req.on('end', () => {
      res.setHeader('Content-Type', 'application/json')
      res.setHeader('Set-Cookie', 'connect.sid=s%3Aabc.sig; Path=/; HttpOnly; SameSite=Lax')
      res.end(JSON.stringify({
        upstream: name, method: req.method, url: req.url, headers: req.headers, body: Buffer.concat(chunks).toString(),
      }))
    })
  })
  return new Promise((resolve) => server.listen(0, '127.0.0.1', () => resolve(server)))
}

const portOf = (s: http.Server) => (s.address() as AddressInfo).port

describe('web app', () => {
  let apiServer: http.Server
  let legacyServer: http.Server
  let web: http.Server
  let viewerDir: string
  let closedPort: number

  beforeAll(async () => {
    apiServer = await fakeUpstream('api')
    legacyServer = await fakeUpstream('legacy')
    viewerDir = mkdtempSync(path.join(tmpdir(), 'web-viewer-'))
    mkdirSync(path.join(viewerDir, 'assets'))
    writeFileSync(path.join(viewerDir, 'index.html'), '<script src="/viewer/assets/app-abc123.js"></script>')
    writeFileSync(path.join(viewerDir, 'assets', 'app-abc123.js'), 'console.log(1)')
    const probe = http.createServer()
    await new Promise<void>((resolve) => probe.listen(0, '127.0.0.1', resolve))
    closedPort = portOf(probe)
    await new Promise((resolve) => probe.close(resolve))
    web = createApp({
      apiUpstream: `http://127.0.0.1:${portOf(apiServer)}`,
      legacyUpstream: `http://127.0.0.1:${portOf(legacyServer)}`,
      viewerDir,
    }).listen(0, '127.0.0.1')
  })

  beforeEach(() => {
    vi.spyOn(console, 'log').mockImplementation(() => {})
  })

  afterEach(() => {
    vi.restoreAllMocks()
  })

  afterAll(() => {
    for (const s of [web, apiServer, legacyServer]) s.close()
  })

  it("the API proxy sets D20's headers and replaces X-Forwarded-For (D20)", async () => {
    const res = await request(web).get('/api/lessons/1?x=1')
      .set('Host', 'app.makeready.org').set('X-Forwarded-For', '9.9.9.9, 203.0.113.7').set('X-Forwarded-Port', '80')
    expect(res.body.upstream).toBe('api')
    expect(res.body.url).toBe('/api/lessons/1?x=1')
    expect(res.body.headers.host).toBe('app.makeready.org')
    expect(res.body.headers['x-forwarded-host']).toBe('app.makeready.org')
    expect(res.body.headers['x-forwarded-proto']).toBe('https')
    expect(res.body.headers['x-forwarded-port']).toBe('443')
    expect(res.body.headers['x-forwarded-for']).toBe('203.0.113.7')
  })

  it('legacy gets the same headers, the full path and the request body (D7, D20)', async () => {
    const res = await request(web).post('/join-beta/application').set('Host', 'app.makeready.org')
      .type('form').send('name=Ann&phone=555')
    expect(res.body.upstream).toBe('legacy')
    expect(res.body.url).toBe('/join-beta/application')
    expect(res.body.method).toBe('POST')
    expect(res.body.body).toBe('name=Ann&phone=555')
    expect(res.body.headers.host).toBe('app.makeready.org')
    expect(res.body.headers['x-forwarded-port']).toBe('443')
  })

  it("D14's exceptions reach legacy (D14)", async () => {
    for (const p of ['/api/bible/kjv/john/3', '/api/member-session', '/preview/lesson/1', '/login']) {
      expect((await request(web).get(p).set('Host', 'app.makeready.org')).body.upstream).toBe('legacy')
    }
  })

  it('upstream Set-Cookie passes through unchanged (D20)', async () => {
    const res = await request(web).get('/auth/me').set('Host', 'app.makeready.org')
    expect(res.headers['set-cookie']).toEqual(['connect.sid=s%3Aabc.sig; Path=/; HttpOnly; SameSite=Lax'])
  })

  it('a dead upstream answers the 502 page (D20)', async () => {
    const dead = createApp({ apiUpstream: `http://127.0.0.1:${closedPort}`, legacyUpstream: `http://127.0.0.1:${closedPort}`, viewerDir })
    const server = dead.listen(0, '127.0.0.1')
    const res = await request(server).get('/login')
    server.close()
    expect(res.status).toBe(502)
    expect(res.headers['content-type']).toMatch(/^text\/html/)
    expect(res.text).toBe(BAD_GATEWAY_HTML)
  })

  it('/_web/health answers ok (C4)', async () => {
    const res = await request(web).get('/_web/health')
    expect(res.status).toBe(200)
    expect(res.body).toEqual({ ok: true })
  })

  it('Web-served responses carry the security headers and no X-Powered-By', async () => {
    for (const p of ['/_web/health', '/preview/tok123', '/viewer/assets/app-abc123.js', '/about']) {
      const res = await request(web).get(p)
      expect(res.headers['x-content-type-options'], p).toBe('nosniff')
      expect(res.headers['x-frame-options'], p).toBe('SAMEORIGIN')
      expect(res.headers['referrer-policy'], p).toBe('strict-origin-when-cross-origin')
      expect(res.headers['strict-transport-security'], p).toBe('max-age=31536000; includeSubDomains')
      expect(res.headers['x-powered-by'], p).toBeUndefined()
    }
  })

  it('a proxied response keeps its upstream headers and gains none from Web (C3)', async () => {
    for (const p of ['/api/lessons/1', '/login']) {
      const res = await request(web).get(p).set('Host', 'app.makeready.org')
      expect(res.headers['x-frame-options'], p).toBeUndefined()
      expect(res.headers['x-content-type-options'], p).toBeUndefined()
      expect(res.headers['strict-transport-security'], p).toBeUndefined()
      expect(res.headers['x-powered-by'], p).toBeUndefined()
    }
  })

  it('the viewer is served as the API serves it today (D14, D16)', async () => {
    for (const p of ['/preview/tok123', '/preview/lessons/L1', '/preview/scheduled-lessons/S1']) {
      const res = await request(web).get(p)
      expect(res.status).toBe(200)
      expect(res.headers['cache-control']).toBe('no-cache')
      expect(res.text).toContain('/viewer/assets/app-abc123.js')
    }
    const asset = await request(web).get('/viewer/assets/app-abc123.js')
    expect(asset.headers['cache-control']).toBe('public, max-age=31536000, immutable')
  })

  it('a non-GET to an owned page answers 405 (D14, C3)', async () => {
    for (const p of ['/about', '/pages/privacy', '/']) {
      const res = await request(web).post(p)
      expect(res.status).toBe(405)
      expect(res.headers.allow).toBe('GET, HEAD')
    }
  })

  it('an owned page with no renderer answers 404 (D14)', async () => {
    expect((await request(web).get('/about')).status).toBe(404)
  })

  it('the request log never writes a /preview path (D20)', async () => {
    const log = vi.mocked(console.log)
    await request(web).get('/preview/tok-secret-42')
    await request(web).get('/foo').set('Host', 'app.makeready.org')
    const lines = log.mock.calls.map((c) => c.join(' '))
    expect(lines.some((l) => l.includes('tok-secret-42'))).toBe(false)
    expect(lines.some((l) => l.startsWith('GET /foo '))).toBe(true)
  })
})
