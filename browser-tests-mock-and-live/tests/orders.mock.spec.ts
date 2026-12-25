import { test, expect } from './fixtures'

const notice = { text: '' }

test('shows the orders', async ({ page, api }) => {
  await api({ 'GET notice': notice, 'GET orders': [{ id: 'A-1', total: 45 }] })
  await page.goto('/')
  await expect(page.getByRole('listitem').filter({ hasText: 'A-1' })).toContainText('$45.00')
})

test('says so when the orders cannot be loaded', async ({ page, api }) => {
  await api({ 'GET notice': notice, 'GET orders': 500 })
  await page.goto('/')
  await expect(page.getByRole('alert')).toHaveText('The orders could not be loaded.')
})
