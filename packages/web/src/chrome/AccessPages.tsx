import type { ReactNode } from 'react'

interface SignInProps {
  /** `location.pathname`, never the query (D4). */
  path: string
  /** `import.meta.env.DEV`: on Local the action signs in as Fixtures (D13). */
  dev: boolean
  onDevSignIn: () => void
}

const googleHref = (path: string, extra = '') => `/auth/google?platform=web&return=${encodeURIComponent(path)}${extra}`

function AccessPage({ status, title, children }: { status: string; title: string; children?: ReactNode }) {
  return (
    <main className="chrome-stage access-page" data-status={status}>
      <h1 className="chrome-title">{title}</h1>
      {children}
    </main>
  )
}

function DevSignInButton({ onDevSignIn }: { onDevSignIn: () => void }) {
  return <button className="page-action-button" onClick={onDevSignIn}>Sign in as Fixtures (Local)</button>
}

/** D4: a signed-out visitor. */
export function SignInPage({ path, dev, onDevSignIn }: SignInProps) {
  return (
    <AccessPage status="signIn" title="Sign in to preview this lesson">
      <p className="chrome-message">Use the Google account you use in the MakeReady app.</p>
      {dev
        ? <DevSignInButton onDevSignIn={onDevSignIn} />
        : <a className="page-action-button" href={googleHref(path)}>Continue with Google</a>}
    </AccessPage>
  )
}

/** D5, D19: signed in, but no leader. */
export function LeadersOnlyPage({ path, dev, onDevSignIn }: SignInProps) {
  return (
    <AccessPage status="leadersOnly" title="Desktop preview is for MakeReady leaders">
      {dev
        ? <DevSignInButton onDevSignIn={onDevSignIn} />
        : <a className="page-action-button" href={googleHref(path, '&account=choose')}>Use another Google account</a>}
    </AccessPage>
  )
}

/** D6: names nothing about the lesson. */
export function NoAccessPage() {
  return <AccessPage status="noAccess" title="You don't have access to this lesson" />
}

/** D18: reached only after the access check, so it leaks nothing. */
export function NothingToPreviewPage() {
  return <AccessPage status="nothingToPreview" title="This lesson has nothing to preview yet" />
}
