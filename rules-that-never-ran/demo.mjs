import { spawnSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import asyncValidator from 'async-validator'

console.log('== the same package, loaded in two ways')
const show = (value) =>
  typeof value === 'function' ? 'the class' : `an object with ${Object.keys(value).join(', ')}`
console.log('import x from ...'.padEnd(26) + show(asyncValidator))
console.log('require(...).default'.padEnd(26) + show(createRequire(import.meta.url)('async-validator').default))
try { new asyncValidator({}) } catch (error) { console.log('new x()'.padEnd(26) + String(error)) }

for (const [title, config] of [
  ['Vitest, default settings', '{}'],
  ['Vitest, element-plus inlined', "{ server: { deps: { inline: ['element-plus'] } } }"]
]) {
  console.log(`== ${title}`)
  const env = { ...process.env, TEST_OPTIONS: config, NO_COLOR: '1' }
  const run = spawnSync('npx', ['vitest', 'run', '--reporter=json', '--outputFile=result.json'], { env, encoding: 'utf8' })
  let result
  try { result = JSON.parse(readFileSync('result.json')) } catch { console.log(run.stdout + run.stderr); process.exit(1) }
  for (const test of result.testResults[0].assertionResults) console.log(`${test.status.padEnd(8)}${test.title}`)
}
