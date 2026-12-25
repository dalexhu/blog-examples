// Runs the same five tests against two releases of the backend and prints who noticed.
import { spawnSync } from 'node:child_process'

function run(label, file, env) {
  const result = spawnSync('node', ['--test', '--test-reporter=tap', file], { env: { ...process.env, ...env }, encoding: 'utf8' })
  console.log(`  ${result.status === 0 ? 'pass' : 'FAIL'}  ${label}`)
  if (result.status !== 0) {
    const got = result.stdout.match(/^\s*actual: (.*)$/m)
    console.log(`          ${got ? got[1] : result.stdout}`)
  }
}

for (const RELEASE of ['1', '2']) {
  console.log(`backend release ${RELEASE}`)
  run('backend unit test', 'backend/unit.test.mjs', { RELEASE })
  run('frontend unit test, on the mock', 'frontend/unit.test.mjs', { RELEASE })
  run('contract: the backend response', 'contract/backend.test.mjs', { RELEASE })
  run('contract: the frontend mock', 'contract/frontend.test.mjs', { RELEASE })
  run('smoke: both together', 'smoke/smoke.test.mjs', { RELEASE })
}
console.log('a mock nobody updated')
run('contract: the frontend mock', 'contract/frontend.test.mjs', { MOCK: './stale-mock.json' })
