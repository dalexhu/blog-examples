import { defineConfig } from '@playwright/test'

export default defineConfig({
  testDir: 'tests',
  reporter: 'line',
  timeout: 10_000,
  expect: { timeout: 3_000 },
  use: { baseURL: 'http://localhost:8080' },
  projects: [
    { name: 'mock', testMatch: '*.mock.spec.ts' },
    { name: 'live', testMatch: '*.live.spec.ts', workers: 1 },
    { name: 'lessons', testMatch: 'lessons.spec.ts' },
  ],
})
