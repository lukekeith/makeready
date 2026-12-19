import { fileURLToPath } from 'node:url'
import { defineConfig } from 'vitest/config'

export default defineConfig({
  resolve: {
    // `@makeready/document`'s `main` is its build output; tests read the source so no build step is needed first.
    alias: { '@makeready/document': fileURLToPath(new URL('../document/src/index.ts', import.meta.url)) },
  },
  test: {
    include: ['src/**/*.test.{ts,tsx}', 'scripts/**/*.test.ts', 'server/**/*.test.ts', '../viewer-core/src/**/*.test.ts'],
  },
})
