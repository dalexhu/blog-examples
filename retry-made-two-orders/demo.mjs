import http from 'node:http'
import { randomUUID, createHash } from 'node:crypto'
import pg from 'pg'

const db = new pg.Pool({ host: 'db', user: 'postgres', max: 20 })
for (;;) { try { await db.query('SELECT 1'); break } catch { await new Promise((r) => setTimeout(r, 300)) } }
await db.query(`CREATE TABLE orders (id SERIAL PRIMARY KEY, item TEXT, request_key TEXT);
  CREATE TABLE requests (user_id TEXT DEFAULT '', operation TEXT DEFAULT '', key TEXT, body_hash TEXT, answer JSONB, PRIMARY KEY (user_id, operation, key))`)
const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
const hash = (body) => createHash('sha256').update(JSON.stringify(body)).digest('hex')
const insert = async (c, body, key) => (await c.query('INSERT INTO orders (item, request_key) VALUES ($1, $2) RETURNING id', [body.item, key])).rows[0]

const inTransaction = async (work) => {
  const c = await db.connect()
  try { await c.query('BEGIN'); const r = await work(c); await c.query('COMMIT'); return r }
  catch (e) { await c.query('ROLLBACK'); throw e } finally { c.release() }
}
let crash = false // the server dies once, right after it has stored the key
let slow = 0 // how long the next order takes

// The key, the order and the answer in one transaction. The options are for the comparisons below.
const together = ({ perUser = true, lookAtTheCount = true, wait } = {}) => (key, body, user) => inTransaction(async (c) => {
  if (wait) await c.query(`SET LOCAL lock_timeout = '${wait}'`)
  const id = [perUser ? user : '', 'create order', key]
  // A second request with the same key waits here until the first one has committed.
  const { rowCount } = await c.query('INSERT INTO requests (user_id, operation, key, body_hash) VALUES ($1, $2, $3, $4) ON CONFLICT DO NOTHING', [...id, hash(body)])
  if (!rowCount && lookAtTheCount) { // seen before: answer from the table, and don't create anything
    const old = (await c.query('SELECT body_hash, answer FROM requests WHERE user_id = $1 AND operation = $2 AND key = $3', id)).rows[0]
    return old.body_hash === hash(body) ? [201, old.answer] : [422, { message: 'this key was used for something else' }]
  }
  if (crash) { crash = false; throw new Error('crash') }
  if (slow) { const ms = slow; slow = 0; await sleep(ms) }
  const answer = await insert(c, body, key)
  await c.query('UPDATE requests SET answer = $4 WHERE user_id = $1 AND operation = $2 AND key = $3', [...id, answer])
  return [201, answer]
}).catch((e) => { if (e.code === '55P03') return [409, { code: 'REQUEST_IN_PROGRESS' }]; throw e })
const handlers = {
  plain: async (key, body) => [201, await insert(db, body, key)],
  async lookFirst(key, body) {
    const old = await db.query('SELECT id FROM orders WHERE request_key = $1', [key])
    if (old.rowCount) return [201, old.rows[0]]
    await sleep(50) // some other work
    return [201, await insert(db, body, key)]
  },
  async keyThenWork(key, body) {
    const { rowCount } = await db.query('INSERT INTO requests (key) VALUES ($1) ON CONFLICT DO NOTHING', [key])
    if (!rowCount) return [200, { message: 'already done' }]
    if (crash) { crash = false; throw new Error('crash') }
    return [201, await insert(db, body, key)]
  },
  together: together(),
  ignoresTheCount: together({ lookAtTheCount: false }),
  keyOnly: together({ perUser: false }),
  waitsBriefly: together({ wait: '200ms' })
}

let failAfterCommit = 0
let loseAnswers = 0
const server = http.createServer(async (req, res) => {
  const body = JSON.parse((await req.toArray()).join(''))
  try {
    const [status, answer] = await handlers[req.url.slice(1)](req.headers['idempotency-key'], body, req.headers['x-user'])
    if (loseAnswers > 0) { loseAnswers--; return res.destroy() } // the work is done, the answer never arrives
    if (failAfterCommit > 0) { failAfterCommit--; return res.writeHead(500).end('{}') } // committed, and then something breaks
    res.writeHead(status, { 'content-type': 'application/json' }).end(JSON.stringify(answer))
  } catch { res.destroy() }
}).listen(3000)

const post = async (path, key, body = { item: 'book' }, user = 'ann') => {
  const r = await fetch(`http://localhost:3000/${path}`, { method: 'POST', headers: { 'idempotency-key': key, 'x-user': user }, body: JSON.stringify(body) })
  return `${r.status} ${JSON.stringify(await r.json())}`
}
const retry = async (path, newKey) => { const key = newKey(); for (;;) try {
  const answer = await post(path, newKey.again ? newKey() : key)
  if (!answer.startsWith('500') && !answer.includes('REQUEST_IN_PROGRESS')) return answer
  await sleep(100)
} catch {} }
const count = async () => { const n = (await db.query('SELECT count(*)::int n FROM orders')).rows[0].n; await db.query('TRUNCATE orders, requests RESTART IDENTITY'); return n }
const row = (label, n, answer = '') => console.log(label.padEnd(46) + `${n} order${n === 1 ? ' ' : 's'}  ${answer}`.trimEnd())
const every = Object.assign(() => randomUUID(), { again: true })
const once = () => randomUUID()

console.log('== the first answer is lost, the client tries again')
loseAnswers = 1; let a = await retry('plain', once); row('no protection', await count(), a)
loseAnswers = 1; a = await retry('together', every); row('a key, but a new one for each attempt', await count(), a)
loseAnswers = 1; a = await retry('together', once); row('the same key for each attempt', await count(), a)
failAfterCommit = 1; a = await retry('together', once); row('a 500 after the commit, the same key', await count(), a)

console.log('== the same request arrives twice at the same moment')
const twice = async (path) => { const k = randomUUID(); return (await Promise.all([post(path, k), post(path, k)])).sort().join(' and ') }
a = await twice('lookFirst'); row('look for the key first, then insert', await count(), a)
a = await twice('together'); row('unique key', await count(), a)
a = await twice('ignoresTheCount'); row('unique key, but 0 rows inserted is ignored', await count(), a)
{ const k = randomUUID(); slow = 800; const first = post('waitsBriefly', k); await sleep(100)
  const second = await post('waitsBriefly', k); await first; const again = await retry('waitsBriefly', () => k)
  row('the first takes long, the second waits 200 ms', await count(), `${second}, later ${again}`) }

console.log('== the server crashes halfway, the client tries again')
crash = true; a = await retry('keyThenWork', once); row('key stored first, on its own', await count(), a)
crash = true; a = await retry('together', once); row('key and order in one transaction', await count(), a)

console.log('== the same key for a different order')
{ const k = randomUUID(); await post('together', k); a = await post('together', k, { item: 'lamp' }); row('second request', await count(), a) }

console.log('== the same key from another user')
for (const [label, path] of [['key alone is unique', 'keyOnly'], ['user, operation and key are unique', 'together']]) {
  const k = randomUUID(); await post(path, k); a = await post(path, k, { item: 'book' }, 'bob'); row(label, await count(), `bob gets ${a}`)
}
server.close(); await db.end()
