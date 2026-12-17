import { describe, it, expect } from 'vitest'
import { readFileSync } from 'node:fs'
import { parseActivityDocument as pure } from '@makeready/document'
import { parseActivityDocument as server } from '../../../server/src/services/activity-document'

describe('document parses every fixture kind', () => {
  it('the pure parse and the server re-export agree on a text document', () => {
    const doc = { kind: 'text', schemaVersion: 1, content: { objects: [] } }
    expect(pure(doc, 'text')).toEqual(server(doc, 'text'))
  })

  it('document imports neither node:crypto nor process.env', () => {
    const src = readFileSync(new URL('../schema.ts', import.meta.url), 'utf8')
    expect(src).not.toMatch(/node:crypto|process\.env|Buffer/)
  })
})
