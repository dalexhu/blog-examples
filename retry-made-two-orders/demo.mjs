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
  const r = await fetch(`http://localhost:3000/${path}`, { method: 'POST', headers: { 'idempotency-key': key, 'x-user': user }, body: JSON.stringify(body), signal: AbortSignal.timeout(5000) })
  return { status: r.status, body: await r.json() }
}
const text = (r) => `${r.status} ${JSON.stringify(r.body)}`

// Ask again only if nobody knows how it ended: no answer, a 5xx, or "the first one is still running".
// The decision uses the status and the code field. The same words in a message or a product name don't count.
const unsure = (r) => !r || r.status >= 500 || (r.status === 409 && r.body.code === 'REQUEST_IN_PROGRESS')
const noAnswer = (e) => { if (e instanceof TypeError || e.name === 'TimeoutError') return null; throw e } // fetch: connection lost, or too slow
const again = async (send, { attempts = 8, pause = 50 } = {}) => {
  for (let i = 1; ; i++) {
    const r = await send().catch(noAnswer)
    if (!unsure(r)) return r
    if (i === attempts) return { status: 'unknown', body: { attempts } } // not "failed": it may have worked
    await sleep(pause * 2 ** (i - 1) * (0.5 + Math.random() / 2))
  }
}
const retry = async (path, newKey) => { const key = newKey(); return text(await again(() => post(path, newKey.again ? newKey() : key))) }
const count = async () => { const n = (await db.query('SELECT count(*)::int n FROM orders')).rows[0].n; await db.query('TRUNCATE orders, requests RESTART IDENTITY'); return n }
const expect = (what, got, wanted) => { if (got !== wanted) { console.error(`${what}: ${got} instead of ${wanted}`); process.exit(1) } }
const row = (label, wanted, n, answer = '') => { expect(label, n, wanted); console.log(label.padEnd(46) + `${n} order${n === 1 ? ' ' : 's'}  ${answer}`.trimEnd()) }
const every = Object.assign(() => randomUUID(), { again: true })
const once = () => randomUUID()

console.log('== the first answer is lost, the client tries again')
loseAnswers = 1; let a = await retry('plain', once); row('no protection', 2, await count(), a)
loseAnswers = 1; a = await retry('together', every); row('a key, but a new one for each attempt', 2, await count(), a)
loseAnswers = 1; a = await retry('together', once); row('the same key for each attempt', 1, await count(), a)
failAfterCommit = 1; a = await retry('together', once); row('a 500 after the commit, the same key', 1, await count(), a)

console.log('== the same request arrives twice at the same moment')
const twice = async (path) => { const k = randomUUID(); return (await Promise.all([post(path, k), post(path, k)])).map(text).sort().join(' and ') }
a = await twice('lookFirst'); row('look for the key first, then insert', 2, await count(), a)
a = await twice('together'); row('unique key', 1, await count(), a)
a = await twice('ignoresTheCount'); row('unique key, but 0 rows inserted is ignored', 2, await count(), a)
{ const k = randomUUID(); slow = 800; const first = post('waitsBriefly', k); await sleep(100)
  const seen = []; const last = await again(async () => { const r = await post('waitsBriefly', k); seen.push(r); return r }); await first
  expect('the second one had to wait', seen[0].status, 409)
  row('the first takes long, the second waits 200 ms', 1, await count(), `${text(seen[0])}, later ${text(last)}`) }

console.log('== the server crashes halfway, the client tries again')
crash = true; a = await retry('keyThenWork', once); row('key stored first, on its own', 0, await count(), a)
crash = true; a = await retry('together', once); row('key and order in one transaction', 1, await count(), a)

console.log('== the same key for a different order')
{ const k = randomUUID(); await post('together', k); a = text(await post('together', k, { item: 'lamp' })); row('second request', 1, await count(), a) }

console.log('== the same key from another user')
for (const [label, path, orders] of [['key alone is unique', 'keyOnly', 1], ['user, operation and key are unique', 'together', 2]]) {
  const k = randomUUID(); await post(path, k); a = text(await post(path, k, { item: 'book' }, 'bob')); row(label, orders, await count(), `bob gets ${a}`)
}
console.log('== which answers make the client ask again?')
for (const [label, wanted, first] of [
  ['409, code REQUEST_IN_PROGRESS', 2, { status: 409, body: { code: 'REQUEST_IN_PROGRESS' } }],
  ['409, code KEY_CONFLICT', 1, { status: 409, body: { code: 'KEY_CONFLICT' } }],
  ['400, the message mentions the code', 1, { status: 400, body: { message: 'REQUEST_IN_PROGRESS is not an item' } }],
  ['201, the item is called like the code', 1, { status: 201, body: { item: 'REQUEST_IN_PROGRESS' } }],
  ['never an answer', 5, null]
]) {
  let sent = 0
  const send = async () => { sent++; if (!first) throw new TypeError('fetch failed'); return sent === 1 ? first : { status: 201, body: { id: 1 } } }
  const r = await again(send, { attempts: 5, pause: 1 }); expect(label, sent, wanted)
  console.log(label.padEnd(46) + `${sent} request${sent === 1 ? ' ' : 's'}  ${r.status}`)
}
server.close(); await db.end()
