import { test, expect, type APIRequestContext, type Page } from '@playwright/test'
import { test as strict } from './fixtures'

const row = (page: Page, id: string) => page.getByRole('listitem').filter({ hasText: id })

// A-2 is on the page. Both tests say that it isn't, so both should be red.
test('gone, checked at once', async ({ page }) => {
  await page.goto('/')
  await expect(row(page, 'A-2')).toHaveCount(0)
})
test('gone, checked after the list is there', async ({ page }) => {
  await page.goto('/')
  await expect(row(page, 'A-1')).toBeVisible()
  await expect(row(page, 'A-2')).toHaveCount(0)
})

// Nobody told these two tests about /api/notice.
test('forgotten request, no guard', async ({ page }) => {
  await page.route('**/api/orders', (route) => route.fulfill({ json: [{ id: 'A-1', total: 45 }] }))
  await page.goto('/')
  await expect(row(page, 'A-1')).toBeVisible()
})
strict('forgotten request, with a guard', async ({ page, api }) => {
  await api({ 'GET orders': [{ id: 'A-1', total: 45 }] })
  await page.goto('/')
  await expect(row(page, 'A-1')).toBeVisible()
})
strict('only asks for the page', async ({ page }) => {
  await page.goto('/')
  await expect(page.getByRole('heading')).toBeVisible()
})
strict('same address, another method', async ({ page, api }) => {
  await api({ 'GET notice': { text: '' }, 'GET orders': [{ id: 'A-1', total: 45 }] })
  await page.goto('/')
  await expect(row(page, 'A-1')).toBeVisible()
  await page.evaluate(() => fetch('/api/orders', { method: 'POST' }).catch(() => {}))
})

test('waiting half a second', async ({ page }) => {
  await page.goto('/')
  await page.waitForTimeout(500)
  expect(await row(page, 'A-1').count()).toBe(1)
})
test('waiting for the row', async ({ page }) => {
  await page.goto('/')
  await expect(row(page, 'A-1')).toBeVisible()
})

test('found by class', async ({ page }) => {
  await page.goto('/')
  await expect(page.locator('.btn-cancel').first()).toBeVisible()
})
test('found by role and name', async ({ page }) => {
  await page.goto('/')
  await expect(page.getByRole('button', { name: 'Cancel' }).first()).toBeVisible()
})

test('fails the first time', async ({}, info) => {
  expect(info.retry).toBeGreaterThan(0)
})

const add = (request: APIRequestContext, id: string) => request.post('/api/orders', { data: { id, total: 1 } })
const cancel = (request: APIRequestContext, id: string) => request.post(`/api/orders/${id}/cancel`)

test('cleans up on its last line', async ({ request }) => {
  await add(request, 'E2E-last-line')
  expect('something').toBe('wrong')
  await cancel(request, 'E2E-last-line')
})
test.describe(() => {
  test.afterEach(async ({ request }) => { await cancel(request, 'E2E-after-each') })
  test('cleans up in afterEach', async ({ request }) => {
    await add(request, 'E2E-after-each')
    expect('something').toBe('wrong')
  })
})
