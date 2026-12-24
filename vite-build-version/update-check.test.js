// Runs against update-check.js as Vite builds it for /shop/, with a stand-in for the browser.
import { test } from 'node:test'
import assert from 'node:assert/strict'

let onVisible, answer
const urls = []
globalThis.document = {
  visibilityState: 'visible',
  addEventListener: (_, handler) => (onVisible = handler),
  querySelector: () => ({ content: 'A' }) // this page was built as version A
}
globalThis.fetch = async (url) => (urls.push(url), answer())
const { watchForUpdates } = await import(process.env.BUILT)

const json = (version) => () => ({ ok: true, json: async () => ({ version }) })
async function notices(...answers) {
  const told = []
  watchForUpdates((v) => told.push(v))
  for (answer of answers) await onVisible()
  return told.join()
}

test('asks below the base path', async () => {
  await notices(json('A'))
  assert.equal(urls.at(-1), '/shop/version.json')
})
test('same version: no notice', async () => assert.equal(await notices(json('A'), json('A')), ''))
test('new version: one notice', async () => assert.equal(await notices(json('B'), json('B')), 'B'))
test('two new versions taking turns: one notice each', async () =>
  assert.equal(await notices(json('B'), json('C'), json('B'), json('C')), 'B,C'))
test('new version, rolled back, released again: still one', async () =>
  assert.equal(await notices(json('B'), json('A'), json('B')), 'B'))
test('home page, 404 or offline: no notice', async () => {
  const html = () => ({ ok: true, json: async () => JSON.parse('<!doctype html>') })
  const missing = () => ({ ok: false })
  const offline = () => { throw new TypeError('offline') }
  assert.equal(await notices(html, missing, offline), '')
})
