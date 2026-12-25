// Written by the backend, next to the code, and changed together with the code in release 2.
import test from 'node:test'
import assert from 'node:assert/strict'
import { toResponse } from './server.mjs'

test('an order row becomes a response', () => {
  const body = toResponse({ id: 'A-1', status: 'PAID', cents: 1250 })
  if (process.env.RELEASE === '2') assert.equal(body.amount, '12.50')
  else assert.equal(body.total, 12.5)
})
