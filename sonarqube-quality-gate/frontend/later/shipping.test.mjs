import assert from 'node:assert/strict'
import test from 'node:test'
import { initials } from './initials.mjs'
import { label, parcels, shipping } from './shipping.mjs'

test('shipping', () => {
  assert.equal(shipping({ total: 10000, country: 'CA' }), 0)
  assert.equal(shipping({ total: 100, country: 'CA' }), 900)
  assert.equal(shipping({ total: 100, country: 'US', express: true }), 2400)
  assert.throws(() => shipping({ total: 100, country: 'FR' }), /no rate for FR/)
})

test('label', () => {
  const order = { name: 'Ann', street: '1 Main St', unit: 4, city: 'Austin', zip: '78701', country: 'US' }
  assert.equal(label(order), 'Ann\n1 Main St\nUnit 4\nAustin 78701\nUS')
})

test('parcels', () => {
  assert.deepEqual(parcels([1, 2, 3], 2), [[1, 2], [3]])
})

test('initials', () => {
  assert.equal(initials('Ann Lee'), 'AL')
})
