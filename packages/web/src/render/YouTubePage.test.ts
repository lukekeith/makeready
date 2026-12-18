import { readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { createElement } from 'react'
import { renderToStaticMarkup } from 'react-dom/server'
import { describe, expect, it } from 'vitest'
import { YouTubePage } from './YouTubePage'

const css = readFileSync(join(dirname(fileURLToPath(import.meta.url)), '../viewer/viewer.css'), 'utf8')

function rule(selector: string): string {
  const match = css.match(new RegExp(`(^|\\n)${selector.replace(/[.[\]'=()]/g, '\\$&')}\\s*\\{([^}]*)\\}`))
  if (!match) throw new Error(`no ${selector} rule in viewer.css`)
  return match[2]
}

const page = (color?: string) => renderToStaticMarkup(createElement(YouTubePage, {
  document: { background: color ? { color } : undefined, content: { youtubeVideoId: '' } } as any, youtube: { title: 'A talk', channelTitle: 'A channel' } as any, muted: true }))

describe('the YouTube page', () => {
  it('the YouTube title is toned by its ground', () => {
    expect(page('#DCEEF2')).toContain('data-tone="dark"')
    expect(page('#1F3B2F')).toContain('data-tone="light"')
    expect(page()).toContain('data-tone="light"')
    expect(rule(".youtube-page[data-tone='dark'] .youtube-presenter-name")).toMatch(/color:/)
    expect(rule(".youtube-page[data-tone='dark'] .youtube-presenter-subtitle")).toMatch(/color:/)
  })
})
