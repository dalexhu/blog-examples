// The real frontend code on the real response.
import test from 'node:test'
import assert from 'node:assert/strict'
import { getOrder } from '../backend/server.mjs'
import { orderLine } from '../frontend/view.mjs'

test('the page shows the price', async () => {
  assert.equal(orderLine(await getOrder()), 'Order A-1: $12.50')
})
