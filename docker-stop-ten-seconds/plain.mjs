// A server that knows nothing about signals. A request takes 2 seconds.
import { createServer } from 'node:http'
createServer((req, res) => {
  if (req.url === '/ready') return res.end('yes')
  console.log('got a request')
  setTimeout(() => res.end('done'), Number(process.env.WORK_MS ?? 2000))
}).listen(3000)
