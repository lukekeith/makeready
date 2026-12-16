import { describe, expect, it } from 'vitest'
import vectors from '../../viewer-engine-vectors.json'

describe('viewer-engine-vectors.json', () => {
  it('the copy keeps the 36 shared rows and adds the bounce', () => {
    expect(vectors).toHaveLength(39)
    const names = vectors.map((v: any) => v.name)
    for (const n of ['inner limit overshoots', 'overshoot is capped', 'top overshoots too']) expect(names).toContain(n)
    expect(names).not.toContain('inner limit stops momentum at max')
  })

  it('the bounce rows state their peak and return', () => {
    const byName = Object.fromEntries(vectors.map((v: any) => [v.name, v]))
    expect(byName['inner limit overshoots'].expect).toMatchObject({ peakOvershoot: 24, inner: [900, 0], drag: 0 })
    expect(byName['overshoot is capped'].expect).toMatchObject({ peakOvershoot: 40, inner: [900, 0] })
    expect(byName['top overshoots too'].expect).toMatchObject({ peakOvershoot: -24, inner: [0, 0] })
  })
})
