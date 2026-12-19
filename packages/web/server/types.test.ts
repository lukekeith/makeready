import { spawnSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'
import { expect, it } from 'vitest'

const webRoot = fileURLToPath(new URL('..', import.meta.url))

it('tsconfig.server.json type-checks (D24)', () => {
  const r = spawnSync('npx', ['--no-install', 'tsc', '--noEmit', '-p', 'tsconfig.server.json'], { cwd: webRoot, encoding: 'utf8' })
  expect(r.status, r.stdout + r.stderr).toBe(0)
}, 120_000)
