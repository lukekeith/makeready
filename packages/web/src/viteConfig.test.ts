import { describe, expect, it } from 'vitest'
import config from '../vite.config'

const resolve = (command: 'serve' | 'build') =>
  (config as (env: { command: 'serve' | 'build'; mode: string }) => import('vite').UserConfig)(
    { command, mode: command === 'build' ? 'production' : 'development' })

describe('the dev server config', () => {
  it("accepts the phone's non-IP Host (the Mac's Tailscale name, D31)", () => {
    // Vite's host check only lets IPs and localhost through unless `allowedHosts` is true.
    expect(resolve('serve').server?.allowedHosts).toBe(true)
  })

  it('serve keeps the root base; build moves it under /viewer/', () => {
    expect(resolve('serve').base).toBe('/')
    expect(resolve('build').base).toBe('/viewer/')
  })
})
