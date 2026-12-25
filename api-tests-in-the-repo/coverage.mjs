// Which endpoints does the API have, and which of them have no request in the collection?
// It only reports. With --strict, a missing one is a failure.
// Having a request says nothing about whether the request checks anything.
import { globSync, readFileSync } from 'node:fs'
const api = readFileSync('api.mjs', 'utf8').match(/paths = \[(.*)\]/)[1].match(/'([^']+)'/g).map((s) => s.slice(1, -1))
const tested = globSync('bruno/**/*.bru').map((file) => {
  const m = readFileSync(file, 'utf8').match(/^(get|post|put|delete) \{\s+url: \{\{baseUrl\}\}([^?\s]*)/m)
  return m && `${m[1].toUpperCase()} ${m[2].replace(/\{\{\w+\}\}/g, '{id}')}`
})
const missing = api.filter((path) => !tested.includes(path))
console.log(`   ${api.length} endpoints, without a request: ${missing.join(', ') || 'none'}`)
if (missing.length && process.argv.includes('--strict')) process.exit(1)
