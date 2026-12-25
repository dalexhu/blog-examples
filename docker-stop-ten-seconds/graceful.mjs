// The same server. On SIGTERM it takes no new requests, finishes the open ones, and exits.
import { createServer } from 'node:http'
const server = createServer((req, res) => {
  if (req.url === '/ready') return res.end('yes')
  console.log('got a request')
  setTimeout(() => res.setHeader('Connection', 'close').end('done'), Number(process.env.WORK_MS ?? 2000))
}).listen(3000)
process.on('SIGTERM', () => server.close(() => process.exit(0)))
