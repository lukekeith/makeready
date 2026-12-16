import { describe, expect, it } from 'vitest'
import vectors from '../../viewer-engine-vectors.json'
import { createEngine, type Engine } from '../engine'
import { railWindow } from '../rail'

const rounded = (x: number) => Math.round(x * 10_000) / 10_000

/** Drives the engine the way `viewer-engine-vectors.json` describes: each input kind maps to move/lift/tick calls. */
function runVector(e: Engine, input: any): string[] {
  const outputs: string[] = []
  const ticks = () => {
    for (let i = 0; i < (input.ticks ?? 0); i++) outputs.push(...e.tick((input.dt ?? 1 / 60) * 1000))
  }
  switch (input.kind) {
    case 'lift':
      outputs.push(...e.lift(input.velocity ?? 0))
      ticks()
      if (input.interrupt) e.begin()
      break
    case 'move':
      for (const dy of input.dy ?? []) outputs.push(...e.move(dy))
      break
    case 'tick':
      ticks()
      break
  }
  return outputs
}

describe.each(vectors as any[])('$name', (v) => {
  it('matches its expectation', () => {
    if (v.input.kind === 'rail') {
      const { start, slots } = railWindow(v.input)
      expect({ railStart: start, railSlots: slots }).toEqual(v.expect)
      return
    }
    const e = createEngine(v.start)
    const outputs = runVector(e, v.input)
    const { peakOvershoot, outputs: wantOut, thumb, noThumb, active, ...want } = v.expect
    const s = e.state()
    const seen: Record<string, unknown> = { ...s, drag: rounded(s.drag), inner: s.inner.map(rounded), active: s.activeIndex }
    expect(seen).toMatchObject({ ...want, ...(active !== undefined && { active }) })
    if (wantOut) expect(outputs).toEqual(wantOut)
    if (peakOvershoot !== undefined) expect(s.peakOvershoot).toBeCloseTo(peakOvershoot, 0)
    if (thumb !== undefined) expect(rounded(e.thumb(v.input.page)!)).toBe(thumb)
    if (noThumb) expect(e.thumb(v.input.page)).toBeNull()
  })
})
