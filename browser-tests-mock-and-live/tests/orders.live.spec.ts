import { test, expect } from '@playwright/test'

test('cancels an order', async ({ page, request }) => {
  const id = `E2E-${Date.now()}`
  await request.post('/api/orders', { data: { id, total: 7 } })
  await page.goto('/')
  const row = page.getByRole('listitem').filter({ hasText: id })
  await expect(row).toContainText('$7.00')
  await row.getByRole('button', { name: 'Cancel' }).click()
  await expect(row).toHaveCount(0)
  // Ask the backend too: the page could have hidden the row on its own.
  const left = await (await request.get('/api/orders')).json()
  expect(left.map((order: { id: string }) => order.id)).not.toContain(id)
})
