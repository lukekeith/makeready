import { readFileSync } from 'node:fs'
import { describe, expect, it } from 'vitest'
import { parseActivityDocument } from '../activity-document.js'
import { canvasBibleToFlow } from '../bible-flow.js'

const cases: { name: string; input: any; expected: any }[] = JSON.parse(
  readFileSync(new URL('../../../test/fixtures/bible-flow-conversion-cases.json', import.meta.url), 'utf8'),
)

describe('canvasBibleToFlow (D18)', () => {
  it.each(cases)('converts: $name', ({ input, expected }) => {
    const before = structuredClone(input)
    expect(canvasBibleToFlow(input)).toEqual(expected)
    expect(input).toEqual(before)
    expect(canvasBibleToFlow(canvasBibleToFlow(input))).toEqual(expected)
  })

  it('every converted Bible case is a valid flow document', () => {
    for (const c of cases.filter((c) => c.expected.kind === 'bible')) {
      expect(parseActivityDocument(c.expected, 'bible'), c.name).toMatchObject({ ok: true })
    }
  })
})
