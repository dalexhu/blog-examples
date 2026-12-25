// One place that says whether a piece of data keeps the agreement.
import { readFileSync } from 'node:fs'
import Ajv from 'ajv/dist/2020.js'

const schema = JSON.parse(readFileSync(new URL('./order.schema.json', import.meta.url)))
const validate = new Ajv({ allErrors: true }).compile(schema)

export function problems(data) {
  return validate(data) ? [] : validate.errors.map(e => `${e.instancePath || 'the order'} ${e.message}`)
}
