import { describe, expect, it } from 'vitest'
import { checkChrome } from './check-chrome-tokens.mjs'

describe('checkChrome', () => {
  it('fails on a raw colour and passes on tokens', () => {
    expect(checkChrome({ 'a.css': '.x{color:#fff}' })).toEqual(['a.css: raw colour #fff'])
    expect(checkChrome({ 'a.css': '.x{color:var(--color-text);border-width:1px}' })).toEqual([])
    expect(checkChrome({ 'a.css': '.x{padding:12px}' })).toEqual(['a.css: raw length 12px'])
  })

  it('fails on rgb() and hsl() colours', () => {
    expect(checkChrome({ 'a.css': '.x{color:rgb(0 0 0)}' })).toEqual(['a.css: raw colour rgb('])
    expect(checkChrome({ 'a.css': '.x{color:hsla(0,0%,0%,.5)}' })).toEqual(['a.css: raw colour hsla('])
  })

  it('allows 0px and 1px, and a px inside a token name or fraction', () => {
    expect(checkChrome({ 'a.css': '.x{margin:0px;border:1px solid var(--color-layout-border)}' })).toEqual([])
    expect(checkChrome({ 'a.css': '.x{padding:var(--space-12px)}' })).toEqual([])
    expect(checkChrome({ 'a.css': '.x{margin:0.5px}' })).toEqual(['a.css: raw length 0.5px'])
    expect(checkChrome({ 'a.css': '.x{margin:11px}' })).toEqual(['a.css: raw length 11px'])
  })

  it('reports each file and each offence', () => {
    expect(checkChrome({ 'a.css': '.x{color:#000;top:5px}', 'b.css': '.y{}' })).toEqual([
      'a.css: raw colour #000',
      'a.css: raw length 5px',
    ])
  })
})
