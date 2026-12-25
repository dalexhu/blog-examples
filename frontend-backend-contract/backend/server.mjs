// The backend. RELEASE=2 is a harmless-looking rename: total becomes amount, and it is now text.
import { createServer } from 'node:http'

const row = { id: 'A-1', status: 'PAID', cents: 1250 }

export function toResponse({ id, status, cents }) {
  if (process.env.RELEASE === '2') return { id, status, amount: (cents / 100).toFixed(2) }
  return { id, status, total: cents / 100 }
}

// Starts the server, asks for one order over HTTP, stops the server.
export async function getOrder() {
  const server = createServer((req, res) => {
    res.setHeader('content-type', 'application/json')
    res.end(JSON.stringify(toResponse(row)))
  })
  await new Promise(done => server.listen(0, done))
  try {
    const answer = await fetch(`http://localhost:${server.address().port}/orders/A-1`)
    return await answer.json()
  } finally {
    server.closeAllConnections()
    server.close()
  }
}
