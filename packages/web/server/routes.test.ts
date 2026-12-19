import { describe, expect, it } from 'vitest'
import { PAGE_PATHS, pagePath, routeFor, type Upstream } from './routes.js'

describe('web routing table', () => {
  const cases: [string, Upstream][] = [
    ['/', 'web'], ['/for-leaders', 'web'], ['/for-members', 'web'], ['/about', 'web'], ['/privacy', 'web'], ['/terms', 'web'],
    ['/sms-terms', 'web'], ['/contact', 'web'], ['/pages/privacy', 'web'], ['/pages/terms', 'web'], ['/pages/sms-opt-in', 'web'],
    ['/pages/contact', 'web'], ['/about/', 'web'], ['/logo-mark.svg', 'web'], ['/social-share.png', 'web'], ['/favicon.ico', 'web'],
    ['/robots.txt', 'web'], ['/iphone-17-pro-max.png', 'web'], ['/screenshots/hero/a.png', 'web'], ['/images/image-01.png', 'web'],
    ['/site/site-abc123.css', 'web'], ['/viewer/assets/app.js', 'web'], ['/preview/lessons/1', 'web'],
    ['/preview/scheduled-lessons/1', 'web'], ['/preview/abc123token', 'web'], ['/_web/health', 'web'],
    ['/preview/lesson/1', 'legacy'], ['/preview/lesson/1/2', 'legacy'], ['/preview/study/1', 'legacy'], ['/preview/activity/1', 'legacy'],
    ['/preview/a/b', 'legacy'], ['/api/bible/kjv/john/3', 'legacy'], ['/api/member-session', 'legacy'],
    ['/api/bible/search', 'api'], ['/api/bible/kjv/john/3/16', 'api'], ['/api/lessons/1', 'api'], ['/api', 'api'],
    ['/auth/google/callback', 'api'], ['/auth/me', 'api'], ['/authx', 'legacy'],
    ['/join/group/ABC/optin', 'legacy'], ['/join-beta/auth/google/callback', 'legacy'], ['/admin/auth/google/callback', 'legacy'],
    ['/admin/api/x', 'legacy'], ['/admin-legacy/x', 'legacy'], ['/member/home', 'legacy'], ['/login', 'legacy'], ['/investor', 'legacy'],
    ['/build/assets/app.js', 'legacy'], ['/sw.js', 'legacy'], ['/up', 'legacy'], ['/foo', 'legacy'], ['/about//', 'legacy'],
    ['/pages/investor', 'legacy'],
  ]
  it.each(cases)('routeFor(%s) is %s (D14)', (path, upstream) => {
    expect(routeFor(path)).toBe(upstream)
  })

  it("PAGE_PATHS is D14's closed list (D14)", () => {
    expect(PAGE_PATHS).toEqual(['/', '/for-leaders', '/for-members', '/about', '/privacy', '/terms', '/sms-terms', '/contact',
      '/pages/privacy', '/pages/terms', '/pages/sms-opt-in', '/pages/contact'])
  })

  it('pagePath trims one trailing slash only (D14)', () => {
    expect(pagePath('/about/')).toBe('/about')
    expect(pagePath('/')).toBe('/')
    expect(pagePath('/about//')).toBeNull()
    expect(pagePath('/join')).toBeNull()
  })
})
