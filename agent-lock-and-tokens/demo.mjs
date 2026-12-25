// Three versions of "charge only once", and what an agent loop sends to the model.
import { createClient } from 'redis'
import pg from 'pg'

const redis = createClient({ url: 'redis://cache' })
await redis.connect()
let db
for (let i = 0; ; i++) {
  db = new pg.Pool({ host: 'db', user: 'postgres', max: 20 })
  try { await db.query('select 1'); break } catch (e) {
    await db.end()
    if (i === 60) throw e
    await sleep(500)
  }
}
function sleep(ms) { return new Promise((r) => setTimeout(r, ms)) }

let charges, chargeMs
async function charge() { await sleep(chargeMs); charges++ }

// 1. Looks like a lock: look first, then write.
async function lookThenSet(id) {
  if (await redis.get('lock:' + id)) return
  await redis.set('lock:' + id, '1', { EX: 30 })
  await charge()
}
// 2. One atomic command, but the lock expires after one second.
async function setNx(id) {
  if (!await redis.set('lock:' + id, '1', { NX: true, EX: 1 })) return
  await charge()
}
// 3. The database keeps the promise: one row per payment, for good.
async function uniqueRow(id) {
  const r = await db.query('insert into payment(id) values ($1) on conflict do nothing', [id])
  if (r.rowCount === 1) await charge()
}

await db.query('create table payment(id text primary key)')
let n = 0
async function run(fn, how, ms = 50) {
  const id = 'p' + ++n
  charges = 0
  chargeMs = ms
  await how(() => fn(id))
  return charges
}
const inTurn = async (f) => { await f(); await f() }
const together = (f) => Promise.all([f(), f()])
const retryLater = async (f) => { const a = f(); await sleep(1500); await Promise.all([a, f()]) }

console.log('== charges for one payment (1 is right)')
console.log(' '.repeat(26) + 'in turn   together   slow, retried after 1.5 s')
for (const [name, fn] of [['look, then set', lookThenSet], ['SET NX, expires in 1 s', setNx], ['unique row', uniqueRow]]) {
  const r = [await run(fn, inTurn), await run(fn, together), await run(fn, retryLater, 2000)]
  console.log(name.padEnd(26) + String(r[0]).padEnd(10) + String(r[1]).padEnd(11) + r[2])
}

console.log('== a MySQL function in a query for PostgreSQL')
try {
  await db.query('select date_sub(now(), interval 7 day)')
} catch (e) { console.log(e.message) }

console.log('== input tokens for one task (start 5000, each step adds 2000)')
for (const steps of [1, 5, 10, 20, 40]) {
  let sum = 0
  for (let i = 0; i < steps; i++) sum += 5000 + 2000 * i
  console.log(String(steps).padStart(2) + ' steps ' + String(sum).padStart(9))
}
await redis.quit()
await db.end()
