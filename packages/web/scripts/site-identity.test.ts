import { describe, expect, it } from 'vitest'
import { normalizeHead } from './site-identity.mjs'

describe('site identity head', () => {
  it("normalizeHead removes only D17's allowed differences (D17)", () => {
    const legacy = ['<meta charset="UTF-8">', '<meta name="csrf-token" content="abc">', '<title>About — MakeReady</title>',
      '<meta property="og:url" content="https://app.makeready.org/about">', '<meta property="og:image" content="https://app.makeready.org/social-share.png">',
      '<link rel="preload" as="style" href="https://app.makeready.org/build/assets/app-1.css">', '<link rel="stylesheet" href="https://app.makeready.org/build/assets/app-1.css">',
      '<script type="module" src="https://app.makeready.org/build/assets/app-2.js"></script>', '<link href="https://fonts.googleapis.com/css2?family=Inter" rel="stylesheet">']
    const ours = ['<meta charset="UTF-8">', '<title>About — MakeReady</title>',
      '<meta property="og:url" content="https://127.0.0.1:5191/about">', '<meta property="og:image" content="https://127.0.0.1:5191/social-share.png">',
      '<link rel="stylesheet" href="/site/site-0123456789.css">', '<link href="https://fonts.googleapis.com/css2?family=Inter" rel="stylesheet">']
    expect(normalizeHead(ours)).toEqual(normalizeHead(legacy))
    expect(normalizeHead(['<title>Other</title>'])).not.toEqual(normalizeHead(['<title>About — MakeReady</title>']))
    expect(normalizeHead(['<link rel="icon" href="/logo-mark.svg">'])).toEqual(['<link rel="icon" href="/logo-mark.svg">'])
  })

  it('normalizeHead treats an escaped apostrophe like a plain one', () => {
    expect(normalizeHead(['<meta property="og:title" content="It&#039;s">'])).toEqual(normalizeHead(['<meta property="og:title" content="It&#39;s">']))
  })
})
