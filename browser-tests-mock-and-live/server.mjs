// The page and its real backend. SLOW=1500 delays the order list, RENAMED=1 is the next release of the backend.
import http from 'node:http'
import { readFileSync } from 'node:fs'

const orders = new Map([['A-1', { id: 'A-1', total: 45 }], ['A-2', { id: 'A-2', total: 12.5 }]])

http.createServer(async (req, res) => {
  let body = ''
  for await (const part of req) body += part
  const json = (value) => {
    res.writeHead(200, { 'content-type': 'application/json' })
    res.end(JSON.stringify(value))
  }
  const [, api, what, id, action] = req.url.split('/')
  if (api !== 'api') {
    res.writeHead(200, { 'content-type': 'text/html' })
    return res.end(readFileSync('page.html'))
  }
  if (what === 'notice') return json({ text: 'Closed on Monday' })
  if (action === 'cancel') return json({ cancelled: orders.delete(id) })
  if (id || what !== 'orders') { res.writeHead(404); return res.end() }
  if (req.method === 'POST') {
    const order = JSON.parse(body)
    orders.set(order.id, order)
    return json(order)
  }
  await new Promise((r) => setTimeout(r, Number(process.env.SLOW ?? 50)))
  json([...orders.values()].map(({ id, total }) => (process.env.RENAMED ? { id, amount: total } : { id, total })))
}).listen(8080)
