import { describe, expect, it } from 'vitest'
import config from '../vite.config'

describe('the dev server config', () => {
  it("accepts the phone's non-IP Host (the Mac's Tailscale name, D31)", () => {
    // Vite's host check only lets IPs and localhost through unless `allowedHosts` is true.
    expect(config.server?.allowedHosts).toBe(true)
  })
})
