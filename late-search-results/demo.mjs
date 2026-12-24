// A slow search and a fast one. Which result ends up on the screen?
import http from 'node:http'

const wait = (ms) => new Promise((r) => setTimeout(r, ms))
const server = { finished: 0, saved: 0 }
const api = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://x')
  const q = url.searchParams.get('q')
  if (req.method === 'POST') { await wait(50); server.saved++; await wait(100); return res.end('{}') }
  await wait(q === 'a' ? 300 : 60)           // "a" matches a lot, so it takes longer
  server.finished++                           // like most backends, this one doesn't notice that nobody is waiting
  res.end(JSON.stringify({ rows: `${q} page ${url.searchParams.get('page') ?? 1}` }))
})
await new Promise((r) => api.listen(0, r))
const base = `http://localhost:${api.address().port}/`
const get = (q, { signal, page = 1 } = {}) => fetch(`${base}?q=${q}&page=${page}`, { signal }).then((r) => r.json())

// Search for "a", and for "ab" a moment later. Returns what the page shows in the end.
async function typeTwice(search, gap = 20) {
  const page = { filter: '', rows: '', loading: false, error: '', notes: [] }
  page.filter = 'a'; const first = search(page, 'a')
  await wait(gap)
  page.filter = 'ab'; const second = search(page, 'ab')
  await second
  await Promise.allSettled([first]); await wait(350)
  return page
}
const show = (title, page) => console.log(`${title}: filter "${page.filter}", rows "${page.rows}"${page.error ? `, error "${page.error}"` : ''}`)

console.log('== search for "a", then for "ab"')
show('no protection   ', await typeTwice(async (page, q) => { page.rows = (await get(q)).rows }))
show('200 ms apart    ', await typeTwice(async (page, q) => { page.rows = (await get(q)).rows }, 200))

let latest = 0
show('latest only     ', await typeTwice(async (page, q) => {
  const mine = ++latest
  const data = await get(q)
  if (mine === latest) page.rows = data.rows
}))

let controller
const abortable = (after = async () => {}, check = false) => async (page, q) => {
  controller?.abort()
  const { signal } = (controller = new AbortController())
  try {
    const data = await get(q, { signal })
    await after(q)                            // a second step that knows nothing about the signal
    if (check && signal.aborted) return
    page.rows = data.rows
  } catch (e) {
    if (e.name !== 'AbortError') page.error = e.message
  }
}
server.finished = 0
show('abort           ', await typeTwice(abortable()))
console.log(`                  searches the server finished: ${server.finished} of 2`)
const slowStep = (q) => wait(q === 'a' ? 300 : 10)
show('abort, two steps', await typeTwice(abortable(slowStep), 320))
show('... and a check ', await typeTwice(abortable(slowStep, true), 320))

console.log('== is it still loading when the first search ends?')
for (const guarded of [false, true]) {
  let seq = 0, loading = false
  const run = async (ms) => { const mine = ++seq; loading = true; try { await wait(ms) } finally { if (!guarded || mine === seq) loading = false } }
  run(30); const second = run(120); await wait(60)
  console.log(`${guarded ? 'latest only turns it off' : 'every search turns it off'}: loading = ${loading}, second search still running`)
  await second
}

console.log('== search "a", type "ab" without searching, then click page 2')
const form = { q: 'a' }
const searched = { ...form }
form.q = 'ab'
console.log('reads the form    :', (await get(form.q, { page: 2 })).rows)
console.log('remembers a search:', (await get(searched.q, { page: 2 })).rows)

console.log('== abort a save')
const save = new AbortController()
const saving = fetch(base, { method: 'POST', signal: save.signal }).catch((e) => e.name)
await wait(100); save.abort()
console.log(`browser: ${await saving}, records saved on the server: ${server.saved}`)
api.close(); api.closeAllConnections()
