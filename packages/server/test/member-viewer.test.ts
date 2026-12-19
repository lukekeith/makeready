/**
 * preview-hosting C6/C10 (D8, D9, D10): the API serves the built member viewer at /preview/* and /viewer/*.
 */
import { mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import http, { type IncomingMessage } from 'node:http'
import type { AddressInfo } from 'node:net'
import { describe, expect, it, vi } from 'vitest'
import express from 'express'
import request from 'supertest'

// The viewer folder is checked once at mount, and the request logger reads VERBOSE_LOGGING at import,
// so both are set before `app` loads.
const viewerFolder = await vi.hoisted(async () => {
  const fs = await import('node:fs')
  const os = await import('node:os')
  const p = await import('node:path')
  const dir = fs.mkdtempSync(p.join(os.tmpdir(), 'viewer-build-'))
  fs.mkdirSync(p.join(dir, 'assets'))
  fs.mkdirSync(p.join(dir, 'fonts'))
  fs.writeFileSync(p.join(dir, 'index.html'), '<html><script type="module" src="/viewer/assets/app-abc123.js"></script></html>')
  fs.writeFileSync(p.join(dir, 'assets', 'app-abc123.js'), 'console.log(1)')
  fs.writeFileSync(p.join(dir, 'fonts', 'x.woff2'), 'font')
  process.env.MEMBER_VIEWER_DIR = dir
  process.env.VERBOSE_LOGGING = 'true'
  return dir
})

import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { mountMemberViewer, viewerDir } from '../src/lib/member-viewer.js'

describe('member viewer hosting', () => {
  it('GET /preview/:token serves the viewer page, uncached (C6, D8)', async () => {
    for (const path of ['/preview/tok123', '/preview/tok123?muted=1']) {
      const res = await request(app).get(path).set('User-Agent', 'Mozilla/5.0')
      expect(res.status).toBe(200)
      expect(res.headers['content-type']).toMatch(/^text\/html/)
      expect(res.headers['cache-control']).toBe('no-cache')
      expect(res.text).toContain('/viewer/assets/app-abc123.js')
    }
  })
  it('GET /viewer/assets/* is immutable for a year (C10, D8)', async () => {
    const res = await request(app).get('/viewer/assets/app-abc123.js')
    expect(res.status).toBe(200)
    expect(res.headers['cache-control']).toContain('immutable')
    expect(res.headers['cache-control']).toContain('max-age=31536000')
  })
  it('GET /viewer/fonts/* is served (C10)', async () => {
    expect((await request(app).get('/viewer/fonts/x.woff2')).status).toBe(200)
  })
  it('GET / is still the landing page (D8)', async () => {
    const res = await request(app).get('/')
    expect(res.status).toBe(200)
    expect(res.text).toBe(readFileSync(new URL('../public/index.html', import.meta.url), 'utf8'))
  })
  it('with no viewer build nothing is mounted and /preview/* is 404 (D10)', async () => {
    const bare = express()
    expect(mountMemberViewer(bare, mkdtempSync(join(tmpdir(), 'viewer-empty-')))).toBe(false)
    expect((await request(bare).get('/preview/tok123')).status).toBe(404)
    expect((await request(bare).get('/viewer/assets/app-abc123.js')).status).toBe(404)
  })
  it('viewerDir defaults to <server root>/viewer (D10)', () => {
    vi.stubEnv('MEMBER_VIEWER_DIR', '')
    expect(viewerDir()).toBe(fileURLToPath(new URL('../viewer', import.meta.url)))
    vi.unstubAllEnvs()
  })
  it('viewerDir honours MEMBER_VIEWER_DIR', () => {
    expect(viewerDir()).toBe(viewerFolder)
  })
  it("production CORS admits the viewer's own origin on its files (D15, F6)", async () => {
    vi.stubEnv('NODE_ENV', 'production'); vi.stubEnv('MEMBER_APP_URL', 'https://api.makeready.org')
    const res = await request(app).get('/viewer/assets/app-abc123.js').set('Host', 'api.makeready.org').set('Origin', 'https://api.makeready.org')
    vi.unstubAllEnvs()
    expect(res.status).toBe(200)
    expect(res.headers['access-control-allow-origin']).toBe('https://api.makeready.org')
  })
  it('production CORS still rejects a foreign origin (D15)', async () => {
    vi.stubEnv('NODE_ENV', 'production'); vi.stubEnv('MEMBER_APP_URL', 'https://api.makeready.org')
    const res = await request(app).get('/viewer/assets/app-abc123.js').set('Host', 'api.makeready.org').set('Origin', 'https://evil.example')
    vi.unstubAllEnvs()
    expect(res.status).not.toBe(200)
  })
  it('an unparsable MEMBER_APP_URL is skipped, not thrown (D15)', async () => {
    vi.stubEnv('NODE_ENV', 'production'); vi.stubEnv('MEMBER_APP_URL', 'not a url')
    const res = await request(app).get('/viewer/assets/app-abc123.js').set('Host', 'api.makeready.org').set('Origin', 'https://api.makeready.org')
    vi.unstubAllEnvs()
    expect(res.status).not.toBe(200)
  })
  it('302s a token link to the app host, keeping path and query (C2, D18)', async () => {
    vi.stubEnv('MEMBER_APP_URL', 'https://app.makeready.org')
    const res = await request(app).get('/preview/tok123?muted=1').set('Host', 'api.makeready.org').set('User-Agent', 'Mozilla/5.0')
    vi.unstubAllEnvs()
    expect(res.status).toBe(302)
    expect(res.headers.location).toBe('https://app.makeready.org/preview/tok123?muted=1')
  })
  it("302s desktop links and viewer files to MEMBER_APP_URL's origin only (D2, D18)", async () => {
    vi.stubEnv('MEMBER_APP_URL', 'https://staging.app.makeready.org/ignored/path')
    const a = await request(app).get('/preview/lessons/L1').set('Host', 'staging.api.makeready.org').set('User-Agent', 'Mozilla/5.0')
    const b = await request(app).get('/viewer/assets/app-abc123.js').set('Host', 'staging.api.makeready.org').set('Origin', 'https://staging.api.makeready.org')
    vi.unstubAllEnvs()
    expect(a.status).toBe(302)
    expect(a.headers.location).toBe('https://staging.app.makeready.org/preview/lessons/L1')
    expect(b.status).toBe(302)
    expect(b.headers.location).toBe('https://staging.app.makeready.org/viewer/assets/app-abc123.js')
  })
  it('serves the viewer when the hosts match, or MEMBER_APP_URL is unset or unparsable (D18)', async () => {
    for (const value of ['https://api.makeready.org', '', 'not a url']) {
      vi.stubEnv('MEMBER_APP_URL', value)
      const res = await request(app).get('/preview/tok123').set('Host', 'api.makeready.org').set('User-Agent', 'Mozilla/5.0')
      vi.unstubAllEnvs()
      expect(res.status).toBe(200)
      expect(res.text).toContain('/viewer/assets/app-abc123.js')
    }
  })
  it("an absolute-form target never redirects off MEMBER_APP_URL's origin (D18, F6)", async () => {
    vi.stubEnv('MEMBER_APP_URL', 'https://app.makeready.org')
    const server = app.listen(0, '127.0.0.1')
    await new Promise((r) => server.once('listening', r))
    const { port } = server.address() as AddressInfo
    const res = await new Promise<IncomingMessage>((resolve, reject) => {
      const r = http.request({ host: '127.0.0.1', port, path: 'http://evil.com/preview/x?y=1', headers: { Host: 'api.makeready.org', 'User-Agent': 'Mozilla/5.0' } }, resolve)
      r.on('error', reject); r.end()
    })
    server.close(); vi.unstubAllEnvs()
    expect(res.statusCode).toBe(302)
    expect(res.headers.location).toBe('https://app.makeready.org/preview/x?y=1')
  })
  it('protocol-relative and doubled-slash paths stay on the app origin (D18, F6)', async () => {
    vi.stubEnv('MEMBER_APP_URL', 'https://app.makeready.org')
    for (const path of ['//evil.com/preview/x', '/preview//evil.com/x']) {
      const res = await request(app).get(path).set('Host', 'api.makeready.org').set('User-Agent', 'Mozilla/5.0')
      if (res.status === 302) expect(res.headers.location.startsWith('https://app.makeready.org/')).toBe(true)
    }
    vi.unstubAllEnvs()
  })
  it('a POST to /preview is not redirected (C2)', async () => {
    vi.stubEnv('MEMBER_APP_URL', 'https://app.makeready.org')
    const res = await request(app).post('/preview/tok123').set('Host', 'api.makeready.org').set('User-Agent', 'Mozilla/5.0')
    vi.unstubAllEnvs()
    expect(res.status).not.toBe(302)
  })
  it('a /preview page load writes no activity-log line (D9)', async () => {
    await request(app).get('/api/lessons/x/preview-token') // control: a line the logger does store
    await request(app).get('/preview/tok-log-check').set('User-Agent', 'Mozilla/5.0')
    await new Promise((r) => setTimeout(r, 500))
    expect(await prisma.activityLog.count({ where: { route: { contains: '/preview-token' } } })).toBeGreaterThan(0)
    expect(await prisma.activityLog.count({ where: { route: { startsWith: '/preview/' } } })).toBe(0)
  })
})
