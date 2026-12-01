import { defineConfig } from '@playwright/test';

/**
 * End-to-end tests of the web app. Each test starts its own `dlm serve` (DLM=/path/to/dlm, default `dlm` on the PATH) with
 * `server.web_dir` pointing at a build of the web app (WEB_DIR, default ../build/web: `flutter build web -t lib/main_web.dart`),
 * then drives the page in a real browser. CHROME=/path/to/chrome uses an installed Chrome instead of Playwright's Chromium.
 */
export default defineConfig({
  testDir: 'tests',
  workers: 1,
  fullyParallel: false,
  retries: process.env.CI ? 1 : 0,
  timeout: 120_000,
  expect: { timeout: 15_000 },
  reporter: process.env.CI ? [['github'], ['list']] : 'list',
  use: {
    trace: 'retain-on-failure',
    screenshot: 'only-on-failure',
    acceptDownloads: true,
    viewport: { width: 1280, height: 800 },
    launchOptions: {
      executablePath: process.env.CHROME || undefined,
      // CanvasKit needs WebGL; without a GPU (CI, headless) a software one.
      args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'],
    },
  },
});
