import { createElement } from 'react'
import { renderToStaticMarkup } from 'react-dom/server'
import { describe, expect, it } from 'vitest'
import { LeadersOnlyPage, NoAccessPage, NothingToPreviewPage, SignInPage } from './AccessPages'

describe('the access screens', () => {
  it('the sign-in screen sends the path to Google', () => {
    const html = renderToStaticMarkup(createElement(SignInPage, { path: '/preview/lessons/L1', dev: false, onDevSignIn: () => {} }))
    expect(html).toContain('Sign in to preview this lesson')
    expect(html).toContain('Use the Google account you use in the MakeReady app.')
    expect(html).toContain('href="/auth/google?platform=web&amp;return=%2Fpreview%2Flessons%2FL1"')
    expect(html).toMatch(/class="page-action-button"[^>]*>Continue with Google</)
  })

  it('on Local the action signs in as Fixtures', () => {
    const html = renderToStaticMarkup(createElement(SignInPage, { path: '/preview/lessons/L1', dev: true, onDevSignIn: () => {} }))
    expect(html).toMatch(/<button[^>]*class="page-action-button"[^>]*>Sign in as Fixtures \(Local\)<\/button>/)
    expect(html).not.toContain('Continue with Google')
  })

  it('leaders-only offers another account; no-access and nothing-to-preview say only their line', () => {
    const html = renderToStaticMarkup(createElement(LeadersOnlyPage, { path: '/preview/scheduled-lessons/S1', dev: false, onDevSignIn: () => {} }))
    expect(html).toContain('Desktop preview is for MakeReady leaders')
    expect(html).toContain('href="/auth/google?platform=web&amp;return=%2Fpreview%2Fscheduled-lessons%2FS1&amp;account=choose"')
    expect(html).toContain('>Use another Google account<')
    expect(renderToStaticMarkup(createElement(NoAccessPage))).toContain('You don&#x27;t have access to this lesson')
    expect(renderToStaticMarkup(createElement(NothingToPreviewPage))).toContain('This lesson has nothing to preview yet')
  })
})
