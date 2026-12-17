import react from '@vitejs/plugin-react'
import { fileURLToPath } from 'node:url'
import { defineConfig } from 'vite'

// D31: the dev server listens on every interface (the phone reaches it by LAN IP) and proxies `/api`, so C3, C4 and C5 are same-origin.
// D8, D16: the build is served by the API under `/viewer/`; the dev server keeps the root so `/preview/:token` still resolves on Local (D11).
export default defineConfig(({ command }) => ({
  base: command === 'build' ? '/viewer/' : '/',
  plugins: [react()],
  // The document package's `main` is its build output; the app reads the source so dev and build need no prior build step.
  resolve: { alias: { '@makeready/document': fileURLToPath(new URL('../document/src/index.ts', import.meta.url)) } },
  server: {
    host: true,
    // The phone reaches the dev server by the Mac's Tailscale name (`lukes-macbook-pro`, D31), which Vite's host check refuses unless every host is allowed. Dev-only and local-only (D4).
    allowedHosts: true,
    port: Number(process.env.MEMBER_APP_PORT ?? 5180),
    // D13: `/auth` rides with `/api`, so the sign-in and the dev login (C16, C17) are same-origin too.
    proxy: (() => {
      const target = process.env.MEMBER_API_TARGET ?? 'http://localhost:3010'
      return { '/api': target, '/auth': target }
    })(),
  },
}))
