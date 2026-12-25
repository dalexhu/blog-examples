import { test as base, expect } from '@playwright/test'

/**
 * `api` answers the requests a test names, such as 'GET orders'. Any other request to the backend fails the test.
 * It is an automatic fixture: it also guards tests that only ask for `page`.
 */
export const test = base.extend<{ api: (answers: Record<string, unknown>) => Promise<void> }>({
  api: [async ({ page }, use) => {
    const forgotten: string[] = []
    await page.route('**/api/**', (route) => {
      forgotten.push(`${route.request().method()} ${new URL(route.request().url()).pathname}`)
      return route.abort()
    })
    await use(async (answers) => {
      for (const [name, answer] of Object.entries(answers)) {
        const [method, path] = name.split(' ')
        await page.route(`**/api/${path}`, (route) => {
          if (route.request().method() !== method) return route.fallback()
          return typeof answer === 'number' ? route.fulfill({ status: answer }) : route.fulfill({ json: answer })
        })
      }
    })
    expect(forgotten, 'requests without an answer').toEqual([])
  }, { auto: true }],
})
export { expect }
