import { readFileSync } from 'node:fs'

const read = (path) => JSON.parse(readFileSync(path, 'utf8'))
const baseline = read(process.argv[2])
const current = read('eslint-suppressions.json')
for (const [file, rules] of Object.entries(current)) {
  for (const [rule, { count }] of Object.entries(rules)) {
    const limit = baseline[file]?.[rule]?.count ?? 0
    if (!Number.isSafeInteger(count) || count < 0 || count > limit) {
      console.error(`suppression budget exceeded for ${file} ${rule}: ${limit} -> ${count}`)
      process.exitCode = 1
    }
  }
}
