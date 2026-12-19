import { defineConfig, devices } from '@playwright/test'

const port = Number(process.env.MEMBER_E2E_PORT ?? 5189)
const sitePort = 5191

// D40: WebKit with iPhone emulation is the render engine under test (iOS's); Chromium with a Pixel is the Android smoke.
// C3 and C5 are served from e2e/fixtures by `page.route` (e2e/routes.ts), so no API or database is needed.
export default defineConfig({
  testDir: 'e2e',
  outputDir: 'test-results',
  reporter: [['list'], ['html', { open: 'never', outputFolder: 'playwright-report' }]],
  use: { baseURL: `http://localhost:${port}` },
  // Its own port, never reusing a server already on 5180: that may be another checkout's app.
  webServer: [
    { command: 'npm run dev', url: `http://localhost:${port}/preview/t`, env: { MEMBER_APP_PORT: String(port) }, reuseExistingServer: false },
    // D24: the built Web server, its upstreams unreachable; only the marketing pages are served from it.
    {
      command: 'npm run build:site && npm run build:server && node server-dist/index.js',
      url: `http://127.0.0.1:${sitePort}/_web/health`,
      env: { PORT: String(sitePort), API_UPSTREAM: 'http://127.0.0.1:9', LEGACY_UPSTREAM: 'http://127.0.0.1:9' },
      reuseExistingServer: false,
    },
  ],
  projects: [
    { name: 'webkit', testIgnore: /(desktop|site-identity)\.spec\.ts$/, use: { ...devices['iPhone 14'] } },
    { name: 'chromium', testIgnore: /(desktop|site-identity)\.spec\.ts$/, use: { ...devices['Pixel 7'] } },
    // Wheel and key paging (D9): a desktop browser, for this file only.
    { name: 'desktop', testMatch: /desktop\.spec\.ts$/, use: { ...devices['Desktop Chrome'] } },
    // D17: the marketing pages against the references captured from today's app.makeready.org.
    {
      name: 'site-identity',
      testMatch: /site-identity\.spec\.ts$/,
      snapshotPathTemplate: 'site/reference/{arg}{ext}',
      use: { ...devices['Desktop Chrome'], baseURL: `http://127.0.0.1:${sitePort}` },
    },
  ],
})
