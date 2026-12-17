import { defineConfig, devices } from '@playwright/test'

const port = Number(process.env.MEMBER_E2E_PORT ?? 5189)

// D40: WebKit with iPhone emulation is the render engine under test (iOS's); Chromium with a Pixel is the Android smoke.
// C3 and C5 are served from e2e/fixtures by `page.route` (e2e/routes.ts), so no API or database is needed.
export default defineConfig({
  testDir: 'e2e',
  outputDir: 'test-results',
  reporter: [['list'], ['html', { open: 'never', outputFolder: 'playwright-report' }]],
  use: { baseURL: `http://localhost:${port}` },
  // Its own port, never reusing a server already on 5180: that may be another checkout's app.
  webServer: { command: 'npm run dev', url: `http://localhost:${port}/preview/t`, env: { MEMBER_APP_PORT: String(port) }, reuseExistingServer: false },
  projects: [
    { name: 'webkit', testIgnore: /desktop\.spec\.ts$/, use: { ...devices['iPhone 14'] } },
    { name: 'chromium', testIgnore: /desktop\.spec\.ts$/, use: { ...devices['Pixel 7'] } },
    // Wheel and key paging (D9): a desktop browser, for this file only.
    { name: 'desktop', testMatch: /desktop\.spec\.ts$/, use: { ...devices['Desktop Chrome'] } },
  ],
})
