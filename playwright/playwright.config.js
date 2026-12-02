import { defineConfig, devices } from '@playwright/test';

// Read-only checks against a deployed site. Nothing here signs in or writes.
export default defineConfig({
  testDir: './tests',
  timeout: 60_000,
  expect: { timeout: 15_000 },
  fullyParallel: true,
  workers: process.env.CI ? 4 : undefined,
  retries: process.env.CI ? 1 : 0,
  reporter: process.env.CI
    ? [['list'], ['html', { open: 'never' }], ['./reporters/job-summary.mjs']]
    : [['list']],
  use: {
    ...devices['Desktop Chrome'],
    screenshot: 'only-on-failure',
    trace: 'retain-on-failure',
    ignoreHTTPSErrors: process.env.SMOKE_IGNORE_HTTPS_ERRORS === 'true',
  },
});
