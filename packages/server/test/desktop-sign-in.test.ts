/**
 * desktop-preview D7, D8, D16: the desktop sign-in rules and the Google strategy's no-create branch.
 */
import { randomBytes } from 'node:crypto'
import { afterAll, beforeEach, describe, expect, it, vi } from 'vitest'

vi.mock('../src/services/twilio.js', () => ({
  createVerifyService: vi.fn(async () => ({ success: true, serviceSid: 'VA-test' })),
}))

const { prisma } = await import('../src/lib/prisma.js')
const { createVerifyService } = await import('../src/services/twilio.js')
const { desktopCallbackUrl, desktopPathFromState, desktopRedirect, validReturnPath } = await import('../src/services/desktop-sign-in.js')
const { verifyGoogleSignIn } = await import('../src/services/google-sign-in.js')

const stamp = randomBytes(4).toString('hex')
const profile = (id: string) => ({ id, displayName: 'T', emails: [{ value: `${id}@g.test` }], photos: [] }) as any
const req = (state: string) => ({ query: { state } }) as any

beforeEach(() => vi.mocked(createVerifyService).mockClear())

afterAll(async () => {
  const users = await prisma.user.findMany({ where: { googleId: { contains: stamp } }, select: { id: true } })
  const ids = users.map((u) => u.id)
  await prisma.user.updateMany({ where: { id: { in: ids } }, data: { organizationId: null } })
  await prisma.organization.deleteMany({ where: { ownerId: { in: ids } } })
  await prisma.user.deleteMany({ where: { id: { in: ids } } })
})

describe('desktop sign-in rules', () => {
  it('the return path and the state path accept only the two viewer routes', () => {
    expect(validReturnPath('/preview/lessons/abc')).toBe('/preview/lessons/abc')
    expect(validReturnPath('/preview/scheduled-lessons/A_b-9')).toBe('/preview/scheduled-lessons/A_b-9')
    for (const bad of ['//evil.com', 'https://evil.com/x', '/preview/../auth', '/preview/lessons/a?b', `/preview/lessons/${'a'.repeat(66)}`, '/preview/t', undefined, ['/preview/lessons/a']]) {
      expect(validReturnPath(bad)).toBeNull()
    }
    expect(desktopPathFromState('desktop:/preview/lessons/abc')).toBe('/preview/lessons/abc')
    for (const forged of ['desktop://evil.com', 'desktop:/auth/x', 'platform:web']) expect(desktopPathFromState(forged)).toBeNull()
  })

  it('the redirect is the bare path in development and MEMBER_APP_URL in production', () => {
    expect(desktopRedirect('/preview/lessons/abc')).toBe('/preview/lessons/abc')
    expect(desktopRedirect('/preview/lessons/abc', { leadersOnly: true })).toBe('/preview/lessons/abc?signin=leaders-only')
    vi.stubEnv('NODE_ENV', 'production'); vi.stubEnv('MEMBER_APP_URL', 'https://api.makeready.org/')
    expect(desktopRedirect('/preview/lessons/abc')).toBe('https://api.makeready.org/preview/lessons/abc')
    expect(desktopCallbackUrl()).toBe('https://api.makeready.org/auth/google/callback')
    vi.unstubAllEnvs()
  })
})

describe('verifyGoogleSignIn', () => {
  it('a desktop sign-in finds a known account and creates nothing for an unknown one', async () => {
    const [users, orgs] = [await prisma.user.count(), await prisma.organization.count()]
    const result = await verifyGoogleSignIn(req('desktop:/preview/lessons/abc'), profile(`g-${stamp}-new`))
    expect(result.user).toBe(false)
    expect([await prisma.user.count(), await prisma.organization.count()]).toEqual([users, orgs])
    expect(createVerifyService).not.toHaveBeenCalled()
    const known = await prisma.user.create({ data: { googleId: `g-${stamp}-known`, email: `k-${stamp}@g.test`, name: 'K' } })
    const again = await verifyGoogleSignIn(req('desktop:/preview/lessons/abc'), profile(`g-${stamp}-known`))
    expect(again.user && again.user.id).toBe(known.id)
  })

  it.each(['platform:ios', 'platform:web', 'desktop:/auth/x'])('%s still creates an unknown user with an organisation', async (state) => {
    const id = `g-${stamp}-${state.replace(/\W/g, '')}`
    const result = await verifyGoogleSignIn(req(state), profile(id))
    expect(result.user).not.toBe(false)
    const user = await prisma.user.findUniqueOrThrow({ where: { googleId: id } })
    expect(await prisma.organization.count({ where: { ownerId: user.id } })).toBe(1)
    expect(createVerifyService).toHaveBeenCalled()
  })
})
