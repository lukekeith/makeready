/**
 * desktop-preview C16 (D7, D8, D16, D17, D19): /auth/google's return path and the callback's desktop branch.
 */
import { randomBytes } from 'node:crypto'
import { afterAll, afterEach, beforeAll, describe, expect, it, vi } from 'vitest'
import request from 'supertest'
import { passport } from '../src/config/passport.js'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { createContentWorld, destroyContentWorld, type ContentWorld } from './helpers/content-world.js'
import { installLegacyAuthHelpers } from './helpers/invitations-legacy-fixtures.js'

installLegacyAuthHelpers(app, prisma)

const L = 'desktop:/preview/lessons/abc'
const stamp = randomBytes(4).toString('hex')
let w: ContentWorld
let leaderUser: any
let nonLeader: any

/** Replaces `passport.authenticate` with a middleware that runs the route's custom callback with `(err, user)`. */
const stubAuthenticate = (err: Error | null, user: any) =>
  vi.spyOn(passport, 'authenticate').mockImplementation(((_strategy: string, _options: unknown, callback: any) =>
    (req: any, res: any, next: any) => callback(err, user, { message: 'no account' })) as any)

const cb = (state: string, query = '&code=x', agent: { get: (url: string) => request.Test } = request(app)) =>
  agent.get(`/auth/google/callback?state=${state}${query}`).redirects(0)

beforeAll(async () => {
  w = await createContentWorld()
  leaderUser = await prisma.user.findUniqueOrThrow({ where: { id: w.leader.userId } })
  nonLeader = await prisma.user.create({ data: { googleId: `g-${stamp}-nl`, email: `nl-${stamp}@g.test`, name: 'Not a leader' } })
})

afterEach(() => {
  vi.restoreAllMocks()
  vi.unstubAllEnvs()
})

afterAll(async () => {
  await prisma.user.deleteMany({ where: { id: nonLeader.id } })
  await destroyContentWorld(w)
})

describe('GET /auth/google', () => {
  it('a valid return sends a desktop state and the viewer-host callback to Google', async () => {
    vi.stubEnv('MEMBER_APP_URL', 'https://api.makeready.org')
    const res = await request(app).get('/auth/google?platform=web&return=%2Fpreview%2Flessons%2Fabc').redirects(0)
    const google = new URL(res.headers.location)
    expect(google.searchParams.get('state')).toBe('desktop:/preview/lessons/abc')
    expect(google.searchParams.get('redirect_uri')).toBe('https://api.makeready.org/auth/google/callback')
    expect(google.searchParams.get('prompt')).toBeNull()
    vi.unstubAllEnvs()
  })

  it('account=choose adds select_account; an invalid return is plain web', async () => {
    const choose = new URL((await request(app).get('/auth/google?platform=web&return=%2Fpreview%2Flessons%2Fabc&account=choose').redirects(0)).headers.location)
    expect(choose.searchParams.get('prompt')).toBe('select_account')
    const evil = new URL((await request(app).get('/auth/google?platform=web&return=%2F%2Fevil.com&account=choose').redirects(0)).headers.location)
    expect(evil.searchParams.get('state')).toBe('platform:web')
    expect(evil.searchParams.get('prompt')).toBeNull()
    expect(evil.searchParams.get('redirect_uri')).toBe(process.env.GOOGLE_CALLBACK_URL)
  })

  it('platform=ios ignores a return path', async () => {
    const ios = new URL((await request(app).get('/auth/google?platform=ios&return=%2Fpreview%2Flessons%2Fabc').redirects(0)).headers.location)
    expect(ios.searchParams.get('state')).toBe('platform:ios')
  })
})

describe('GET /auth/google/callback with a desktop state', () => {
  it('a leader lands back on the path, in production on MEMBER_APP_URL whatever the Host', async () => {
    stubAuthenticate(null, leaderUser)
    expect((await cb(L)).headers.location).toBe('/preview/lessons/abc')
    vi.stubEnv('NODE_ENV', 'production'); vi.stubEnv('MEMBER_APP_URL', 'https://api.makeready.org')
    expect((await cb(L).set('Host', 'evil.com')).headers.location).toBe('https://api.makeready.org/preview/lessons/abc')
    vi.unstubAllEnvs()
  })

  it('in production without MEMBER_APP_URL the redirect is the bare path, never a request host', async () => {
    stubAuthenticate(null, leaderUser)
    vi.stubEnv('NODE_ENV', 'production'); vi.stubEnv('MEMBER_APP_URL', '')
    expect((await cb(L).set('Host', 'evil.com')).headers.location).toBe('/preview/lessons/abc')
  })

  it('a non-leader is logged out and sent to leaders-only', async () => {
    stubAuthenticate(null, nonLeader)
    const agent = request.agent(app)
    const res = await cb(L, '&code=x', agent)
    expect(res.headers.location).toBe('/preview/lessons/abc?signin=leaders-only')
    expect((await agent.get(`/api/lessons/abc/preview`)).body.code).toBe('SIGN_IN_REQUIRED')
  })

  it('an unknown account and a strategy error both go to leaders-only', async () => {
    stubAuthenticate(null, false)
    expect((await cb(L)).headers.location).toBe('/preview/lessons/abc?signin=leaders-only')
    stubAuthenticate(new Error('boom'), false)
    expect((await cb(L)).headers.location).toBe('/preview/lessons/abc?signin=leaders-only')
  })

  it('a cancelled consent returns to the bare path without authenticating', async () => {
    const spy = stubAuthenticate(null, leaderUser)
    const res = await cb(L, '&error=access_denied')
    expect(res.headers.location).toBe('/preview/lessons/abc')
    expect(spy).not.toHaveBeenCalled()
  })

  it('a forged desktop state behaves as plain web', async () => {
    stubAuthenticate(null, leaderUser)
    const res = await cb('desktop://evil.com')
    expect(res.headers.location).toBe(`${process.env.CLIENT_URL}/member/groups`)
  })

  it('the callback passes the viewer-host callbackURL to authenticate for a desktop state only', async () => {
    vi.stubEnv('MEMBER_APP_URL', 'https://api.makeready.org')
    const spy = stubAuthenticate(null, leaderUser)
    await cb(L)
    expect(spy.mock.calls[0][1]).toMatchObject({ callbackURL: 'https://api.makeready.org/auth/google/callback' })
    await cb('platform:web')
    expect(spy.mock.calls[1][1]).not.toHaveProperty('callbackURL')
  })
})

describe('the real strategy on the callback', () => {
  it('delivers the desktop state to the strategy: an unknown Google account creates nothing and goes to leaders-only', async () => {
    const strategy: any = (passport as any)._strategy('google')
    vi.spyOn(strategy._oauth2, 'getOAuthAccessToken').mockImplementation(((_c: string, _p: unknown, done: any) => done(null, 'at', 'rt', {})) as any)
    vi.spyOn(strategy, 'userProfile').mockImplementation(((_t: string, done: any) =>
      done(null, { id: `g-${stamp}-unknown`, displayName: 'U', emails: [{ value: `u-${stamp}@g.test` }], photos: [] })) as any)
    const users = await prisma.user.count()
    const res = await cb(L)
    expect(res.headers.location).toBe('/preview/lessons/abc?signin=leaders-only')
    expect(await prisma.user.count()).toBe(users)
    expect(await prisma.user.findUnique({ where: { googleId: `g-${stamp}-unknown` } })).toBeNull()
  })
})
