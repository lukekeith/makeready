import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { describe, expect, it } from 'vitest'
import { parse } from 'yaml'

const workflows = join(fileURLToPath(new URL('.', import.meta.url)), '../../../.github/workflows')
const raw = (name: string): string => readFileSync(join(workflows, name), 'utf8')
const load = (name: string): any => parse(raw(name))

describe('the workflows', () => {
  it("build-web-image runs on D26's paths, builds makeready-webapp and guards the service id (D11, D25, D26)", () => {
    const wf = load('build-web-image.yml')
    expect(wf.on.push.branches).toEqual(['main'])
    expect(wf.on.push.paths).toEqual(['packages/web/**', 'packages/document/**', 'packages/viewer-core/**', 'package-lock.json',
      '.dockerignore', 'scripts/restore-workspace-deps.mjs', '.github/workflows/build-web-image.yml'])
    expect(wf.env.IMAGE).toBe('ghcr.io/${{ github.repository_owner }}/makeready-webapp')
    expect(wf.env.WEBAPP_SERVICE_ID).toBe('')
    const text = raw('build-web-image.yml')
    expect(text).toContain('file: packages/web/Dockerfile')
    expect(text).toContain('6cb4987b-0344-4e4c-85bd-7490eb0e22d1')
    expect(text).not.toMatch(/makeready-web[:"'\s]/)
  })

  it('promote offers the Web option with the same guards (D11, D25)', () => {
    const wf = load('promote.yml')
    expect(wf.on.workflow_dispatch.inputs.service.options).toEqual(['API (api.makeready.org)', 'Web (app.makeready.org)'])
    const step = wf.jobs.promote.steps.find((s: any) => String(s.if).includes("'Web'"))
    expect(step.run).toContain('WEBAPP_SERVICE_ID')
    expect(step.run).toContain('6cb4987b-0344-4e4c-85bd-7490eb0e22d1')
  })

  it('the API image ignores site and web-server edits (D26)', () => {
    const paths = load('build-api-image.yml').on.push.paths
    for (const p of ['!packages/web/site/**', '!packages/web/server/**', '!packages/web/Dockerfile', '!packages/web/tsconfig.server.json']) expect(paths).toContain(p)
    expect(paths.indexOf('!packages/web/site/**')).toBeGreaterThan(paths.indexOf('packages/web/**'))
  })

  it("CI's web job builds the site and the server (D24)", () => {
    const runs = load('ci.yml').jobs['web-build-test'].steps.map((s: any) => s.run)
    expect(runs).toContain('npm run build:site')
    expect(runs).toContain('npm run build:server')
  })
})
