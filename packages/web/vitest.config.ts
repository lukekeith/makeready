import { defineConfig } from 'vitest/config'

export default defineConfig({
  test: {
    include: ['src/**/*.test.{ts,tsx}', '../viewer-core/src/**/*.test.ts'],
  },
})
