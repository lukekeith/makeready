// @vitest-environment happy-dom
import { createEngine } from '@makeready/viewer-core'
import { describe, expect, it } from 'vitest'
import { keyDirection, keyGesture, wheelDeltaPx, wheelLiftVelocity } from './desktopInput'

describe('desktop paging helpers', () => {
  it('one 4-line mouse notch is a turn', () => {
    const px = wheelDeltaPx({ deltaX: 0, deltaY: 4, deltaMode: 1, ctrlKey: false }, 900)!
    expect(px).toBe(64)
    expect(wheelLiftVelocity('pager', px, [{ t: 0, delta: px }], 900)).toBe(2700)
    expect(wheelDeltaPx({ deltaX: 0, deltaY: 10, deltaMode: 0, ctrlKey: true }, 900)).toBeNull()
    expect(wheelDeltaPx({ deltaX: 30, deltaY: 10, deltaMode: 0, ctrlKey: false }, 900)).toBeNull()
    expect(wheelDeltaPx({ deltaX: 0, deltaY: -1, deltaMode: 2, ctrlKey: false }, 900)).toBe(-900)
  })

  it('a 40 px trackpad nudge lifts with its measured velocity', () => {
    const samples = [0, 16, 32, 48].map((t) => ({ t, delta: 10 }))
    expect(wheelLiftVelocity('pager', 40, samples, 900)).toBeCloseTo((40 / 48) * 1000, 3)
  })

  it('a wheel notch on a long page scrolls it by the notch and does not fling it or turn the page', () => {
    const engine = createEngine({ viewportHeight: 800, pageHeights: [2400, 800] })
    engine.begin()
    engine.move(64)
    const owner = engine.state().owner
    expect(owner).toBe('inner')
    expect(wheelLiftVelocity(owner, 64, [{ t: 0, delta: 64 }], 800)).toBe(0)
    engine.lift(wheelLiftVelocity(owner, 64, [{ t: 0, delta: 64 }], 800))
    for (let i = 0; i < 120; i++) engine.tick(16)
    const s = engine.state()
    expect(s.inner[0]).toBe(64)
    expect(s.anchor).toBe(0)
  })

  it('keys page forward and back, and are ignored on fields, buttons, videos, modifiers, repeats and composition', () => {
    const k = (key: string, shiftKey = false) => keyDirection({ key, shiftKey, metaKey: false, ctrlKey: false, altKey: false, repeat: false, isComposing: false, target: document.body })
    expect(['ArrowDown', 'ArrowRight', 'PageDown', ' '].map((key) => k(key))).toEqual(['next', 'next', 'next', 'next'])
    expect([k('ArrowUp'), k('ArrowLeft'), k('PageUp'), k(' ', true)]).toEqual(['previous', 'previous', 'previous', 'previous'])
    expect(k('a')).toBeNull()
    const base = { key: 'ArrowDown', shiftKey: false, metaKey: false, ctrlKey: false, altKey: false, repeat: false, isComposing: false, target: document.body as Element }
    for (const tag of ['textarea', 'button', 'video']) expect(keyDirection({ ...base, target: document.createElement(tag) })).toBeNull()
    for (const flag of ['metaKey', 'ctrlKey', 'altKey', 'repeat', 'isComposing'] as const) expect(keyDirection({ ...base, [flag]: true })).toBeNull()
  })

  it('a long page steps by 80% before paging', () => {
    expect(keyGesture('next', 0.4, 900)).toEqual({ move: 720, lift: 0 })
    expect(keyGesture('next', 1, 900)).toEqual({ move: 1, lift: 2700 })
    expect(keyGesture('previous', 0, 900)).toEqual({ move: -1, lift: -2700 })
    expect(keyGesture('previous', null, 900)).toEqual({ move: -1, lift: -2700 })
  })
})
