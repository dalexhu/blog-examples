// Written by the frontend against its own mock. It never meets the real backend.
import test from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { orderLine } from './view.mjs'

test('the order line shows the total', () => {
  const mock = JSON.parse(readFileSync(new URL('./mock.json', import.meta.url)))
  assert.equal(orderLine(mock), 'Order A-1: $12.50')
})
