// A small order API. Like many real ones, it answers 200 and puts its own code in the body.
// LOOSE=1 has a mistake: it ignores whatever follows the id, so /history answers with the order itself.
import http from 'node:http'
const orders = new Map([['A-1', { id: 'A-1', item: 'Lamp', status: 'OPEN' }]])
const events = new Map([['A-1', ['CREATED', 'PACKED']]])
let next = 100
export const paths = ['POST /login', 'GET /orders', 'GET /orders/{id}', 'POST /orders', 'DELETE /orders/{id}', 'GET /orders/{id}/history']
http.createServer(async (req, res) => {
  let body = ''
  for await (const part of req) body += part
  const url = new URL(req.url, 'http://x')
  const [, what, id, part, ...rest] = url.pathname.split('/').map(decodeURIComponent)
  const send = (code, results, message, status = 200) => {
    res.writeHead(status, { 'content-type': 'application/json' })
    res.end(JSON.stringify({ code, results, message }))
  }
  if (url.pathname === '/count') return send(0, orders.size)
  if (url.pathname === '/login') return send(0, { token: 'secret-token' })
  if (req.headers.authorization !== 'Bearer secret-token') return send(401, null, 'please log in', 401)
  if (what !== 'orders' || rest.length || (part && part !== 'history')) return send(404, null, 'no such address', 404)
  if (part && !process.env.LOOSE) {
    if (req.method !== 'GET') return send(405, null, 'not allowed', 405)
    return orders.has(id) ? send(0, events.get(id).map((type) => ({ order: id, type }))) : send(404, null, `no such order: ${id}`)
  }
  if (req.method === 'POST' && !id) {
    const order = { id: `A-${next++}`, status: 'OPEN', ...JSON.parse(body) }
    orders.set(order.id, order)
    events.set(order.id, ['CREATED'])
    return send(0, order)
  }
  if (req.method === 'DELETE') return orders.delete(id) ? send(0, null) : send(404, null, 'no such order')
  if (id && req.method === 'GET') return orders.has(id) ? send(0, orders.get(id)) : send(404, null, `no such order: ${id}`)
  if (req.method !== 'GET') return send(405, null, 'not allowed', 405)
  const status = url.searchParams.get('status')
  send(0, { filteredBy: status, list: [...orders.values()].filter((o) => !status || o.status === status) })
}).listen(process.env.PORT ?? 8080)
