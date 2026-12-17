import { readFileSync } from 'node:fs'
import type { Page, Route } from '@playwright/test'

const fixture = (name: string) => readFileSync(new URL(`./fixtures/${name}`, import.meta.url), 'utf8')

/** Serves C3 and C5 from the committed fixtures (D40) and records every request that is not a GET. */
export async function serveFixtures(page: Page, previewStatus = 200): Promise<string[]> {
  const nonGet: string[] = []
  page.on('request', (r) => { if (r.method() !== 'GET') nonGet.push(`${r.method()} ${r.url()}`) })
  await page.route('**/api/preview/*', (route) =>
    previewStatus === 200
      ? route.fulfill({ status: 200, contentType: 'application/json', body: fixture('preview-payload.json') })
      : route.fulfill({ status: previewStatus, contentType: 'application/json', body: JSON.stringify({ success: false, code: 'PREVIEW_EXPIRED' }) }),
  )
  await page.route('**/api/design-catalogue', (route) =>
    route.fulfill({ status: 200, contentType: 'application/json', body: fixture('design-catalogue.json') }),
  )
  // The embedded player is YouTube's own page and posts its own telemetry; a preview test never reaches the network.
  await page.route('https://www.youtube-nocookie.com/**', (route) => route.fulfill({ status: 200, contentType: 'text/html', body: '<!doctype html><title>YouTube</title>' }))
  return nonGet
}

/** Serves C12 and C13 (the lesson routes) with the fixture payload on a 200, else the error body the server sends; C5 and YouTube as `serveFixtures`. */
export async function serveLessonPreview(page: Page, { status = 200, code }: { status?: number; code?: string } = {}): Promise<string[]> {
  const nonGet = await serveFixtures(page)
  const reply = (route: Route) =>
    status === 200
      ? route.fulfill({ status, contentType: 'application/json', body: fixture('preview-payload.json') })
      : route.fulfill({ status, contentType: 'application/json', body: JSON.stringify({ success: false, error: 'x', code }) })
  await page.route('**/api/lessons/*/preview', reply)
  await page.route('**/api/scheduled-lessons/*/preview', reply)
  return nonGet
}

/** The fixture pages `gotoPage` opens: the fixture payload cut down to one page of a kind, in a theme that draws what the test checks. */
const variants: Record<string, { kind: string; theme?: string; edit?: (payload: any) => void }> = {
  // Sunday: a tab decoration, and upper case on the short tier.
  'themed-text': { kind: 'text', theme: 'sunday' },
  // Editorial: a drop cap, the reference above a run-on passage.
  'themed-bible': { kind: 'bible', theme: 'editorial' },
  // Video: the fixture video, which has a transcript (C4 serves it below).
  'video-with-captions': { kind: 'video' },
  'video-no-captions': { kind: 'video', edit: (payload) => { delete payload.media['video-1'].captionsUrl } },
  'video-processing': { kind: 'video', edit: (payload) => { Object.assign(payload.media['video-1'], { ready: false }); delete payload.media['video-1'].playbackUrl } },
  youtube: { kind: 'youtube' },
  // A write page on a dark ground with a description, as the owner's lesson has it.
  write: {
    kind: 'write',
    edit: (payload) => {
      const write = payload.activities[0]
      write.document.background = { color: '#174A45' }
      write.document.content.prompt.text = 'What does it mean to you that God came near?'
      write.document.content.description = { text: 'Think about one moment this week.' }
    },
  },
}

/** Opens `/preview/t` with C3 serving only the named page (so it is the active one) and C5 the fixture catalogue. */
export async function gotoPage(page: Page, variant: keyof typeof variants, query = ''): Promise<void> {
  const { kind, theme, edit } = variants[variant]
  const payload = JSON.parse(fixture('preview-payload.json'))
  const target = payload.activities.find((a: { kind: string }) => a.kind === kind)
  if (theme) target.document.theme = { id: theme }
  payload.activities = [target]
  edit?.(payload)
  await serveFixtures(page)
  await page.route('**/api/preview/*', (route) => route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(payload) }))
  await page.route('**/api/preview/*/captions/*', (route) => route.fulfill({ status: 200, contentType: 'text/vtt', body: 'WEBVTT\n\n00:00.000 --> 00:02.000\nHello\n' }))
  await page.goto(`/preview/t${query}`)
  await page.locator('[data-status="ready"]').waitFor()
}
