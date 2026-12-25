import { test as base, expect } from '@playwright/test'

/** `api` answers the requests a test names. Any other request to the backend fails the test. */
export const test = base.extend<{ api: (answers: Record<string, unknown>) => Promise<void> }>({
  api: async ({ page }, use) => {
    const forgotten: string[] = []
    await page.route('**/api/**', (route) => {
      forgotten.push(`${route.request().method()} ${new URL(route.request().url()).pathname}`)
      return route.abort()
    })
    await use(async (answers) => {
      for (const [path, answer] of Object.entries(answers)) {
        await page.route(`**/api/${path}`, (route) =>
          typeof answer === 'number' ? route.fulfill({ status: answer }) : route.fulfill({ json: answer }))
      }
    })
    expect(forgotten, 'requests without an answer').toEqual([])
  },
})
export { expect }
