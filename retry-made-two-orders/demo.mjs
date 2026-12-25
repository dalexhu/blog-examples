import http from 'node:http'
import { randomUUID, createHash } from 'node:crypto'
import pg from 'pg'

const db = new pg.Pool({ host: 'db', user: 'postgres', max: 20 })
for (;;) { try { await db.query('SELECT 1'); break } catch { await new Promise((r) => setTimeout(r, 300)) } }
await db.query(`CREATE TABLE orders (id SERIAL PRIMARY KEY, item TEXT, request_key TEXT);
  CREATE TABLE requests (key TEXT PRIMARY KEY, body_hash TEXT, answer JSONB)`)
const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
const hash = (body) => createHash('sha256').update(JSON.stringify(body)).digest('hex')
const insert = async (c, body, key) => (await c.query('INSERT INTO orders (item, request_key) VALUES ($1, $2) RETURNING id', [body.item, key])).rows[0]

const inTransaction = async (work) => {
  const c = await db.connect()
  try { await c.query('BEGIN'); const r = await work(c); await c.query('COMMIT'); return r }
  catch (e) { await c.query('ROLLBACK'); throw e } finally { c.release() }
}
let crash = false // the server dies once, right after it has stored the key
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
  together: (key, body) => inTransaction(async (c) => {
    // A second request with the same key waits here until the first one has committed.
    const { rowCount } = await c.query('INSERT INTO requests (key, body_hash) VALUES ($1, $2) ON CONFLICT DO NOTHING', [key, hash(body)])
    if (!rowCount) {
      const old = (await c.query('SELECT body_hash, answer FROM requests WHERE key = $1', [key])).rows[0]
      return old.body_hash === hash(body) ? [201, old.answer] : [422, { message: 'this key was used for something else' }]
    }
    if (crash) { crash = false; throw new Error('crash') }
    const answer = await insert(c, body, key)
    await c.query('UPDATE requests SET answer = $2 WHERE key = $1', [key, answer])
    return [201, answer]
  })
}

let loseAnswers = 0
const server = http.createServer(async (req, res) => {
  const body = JSON.parse((await req.toArray()).join(''))
  try {
    const [status, answer] = await handlers[req.url.slice(1)](req.headers['idempotency-key'], body)
    if (loseAnswers > 0) { loseAnswers--; return res.destroy() } // the work is done, the answer never arrives
    res.writeHead(status, { 'content-type': 'application/json' }).end(JSON.stringify(answer))
  } catch { res.destroy() }
}).listen(3000)

const post = async (path, key, body = { item: 'book' }) => {
  const r = await fetch(`http://localhost:3000/${path}`, { method: 'POST', headers: { 'idempotency-key': key }, body: JSON.stringify(body) })
  return `${r.status} ${JSON.stringify(await r.json())}`
}
const retry = async (path, newKey) => { const key = newKey(); for (;;) try { return await post(path, newKey.again ? newKey() : key) } catch {} }
const count = async () => { const n = (await db.query('SELECT count(*)::int n FROM orders')).rows[0].n; await db.query('TRUNCATE orders, requests RESTART IDENTITY'); return n }
const row = (label, n, answer = '') => console.log(label.padEnd(46) + `${n} order${n === 1 ? ' ' : 's'}  ${answer}`.trimEnd())
const every = Object.assign(() => randomUUID(), { again: true })
const once = () => randomUUID()

console.log('== the first answer is lost, the client tries again')
loseAnswers = 1; let a = await retry('plain', once); row('no protection', await count(), a)
loseAnswers = 1; a = await retry('together', every); row('a key, but a new one for each attempt', await count(), a)
loseAnswers = 1; a = await retry('together', once); row('the same key for each attempt', await count(), a)

console.log('== the same request arrives twice at the same moment')
const twice = async (path) => { const k = randomUUID(); return (await Promise.all([post(path, k), post(path, k)])).sort().join(' and ') }
a = await twice('lookFirst'); row('look for the key first, then insert', await count(), a)
a = await twice('together'); row('unique key', await count(), a)

console.log('== the server crashes halfway, the client tries again')
crash = true; a = await retry('keyThenWork', once); row('key stored first, on its own', await count(), a)
crash = true; a = await retry('together', once); row('key and order in one transaction', await count(), a)

console.log('== the same key for a different order')
{ const k = randomUUID(); await post('together', k); a = await post('together', k, { item: 'lamp' }); row('second request', await count(), a) }
server.close(); await db.end()
