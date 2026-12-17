import { execFileSync } from 'node:child_process'
import { describe, expect, it } from 'vitest'
import { parseActivityDocument } from '@makeready/document'
import fixtures from '../../render-fixtures.json'

describe('render-fixtures.json', () => {
  it('every fixture is a valid document with three widths measured', () => {
    expect(fixtures.length).toBeGreaterThanOrEqual(10)
    for (const f of fixtures as any[]) {
      expect(() => parseActivityDocument(f.document, f.document.kind)).not.toThrow()
      expect(parseActivityDocument(f.document, f.document.kind).ok, f.name).toBe(true)
      for (const w of ['375', '393', '440']) {
        expect(Number.isInteger(f.expect[w].lines)).toBe(true)
        expect(f.expect[w].height).toBeGreaterThan(0)
      }
    }
  })

  // The script measures with CoreText, which only macOS has: the Mac gates run it; Linux CI (preview-hosting D7) skips it.
  it.skipIf(process.platform !== 'darwin')('the file is what measure-canvas.swift writes', { timeout: 180_000 }, () => {
    const out = execFileSync('swift', ['scripts/measure-canvas.swift', '--check'], { cwd: '../viewer-core' })
    expect(out.toString()).toContain('render-fixtures.json up to date')
  })
})
