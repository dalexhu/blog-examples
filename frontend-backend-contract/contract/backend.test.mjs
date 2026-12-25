// Run by the backend: does the real response keep the agreement?
import test from 'node:test'
import assert from 'node:assert/strict'
import { getOrder } from '../backend/server.mjs'
import { problems } from './check.mjs'

test('the backend keeps the contract', async () => {
  assert.equal(problems(await getOrder()).join('; '), '')
})
