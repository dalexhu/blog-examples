// Run by the frontend: is the mock still something the backend could send?
import test from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { problems } from './check.mjs'

const file = process.env.MOCK ?? '../frontend/mock.json'

test('the mock keeps the contract', () => {
  const mock = JSON.parse(readFileSync(new URL(file, import.meta.url)))
  assert.equal(problems(mock).join('; '), '')
})
