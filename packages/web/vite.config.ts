import react from '@vitejs/plugin-react'
import { fileURLToPath } from 'node:url'
import { defineConfig } from 'vite'

// D31: the dev server listens on every interface (the phone reaches it by LAN IP) and proxies `/api`, so C3, C4 and C5 are same-origin.
export default defineConfig({
  plugins: [react()],
  // The document package's `main` is its build output; the app reads the source so dev and build need no prior build step.
  resolve: { alias: { '@makeready/document': fileURLToPath(new URL('../document/src/index.ts', import.meta.url)) } },
  server: {
    host: true,
    port: Number(process.env.MEMBER_APP_PORT ?? 5180),
    proxy: { '/api': process.env.MEMBER_API_TARGET ?? 'http://localhost:3010' },
  },
})
