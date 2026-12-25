import { SignJWT, jwtVerify, decodeJwt } from 'jose'
import jsonwebtoken from 'jsonwebtoken'
import { randomUUID } from 'node:crypto'

const key = new TextEncoder().encode('a-secret-that-is-only-for-this-demo')
let now = 0 // minutes
const date = () => new Date(now * 60000)
const row = (label, ...cells) => console.log(label.padEnd(42) + cells.map((c) => String(c).padEnd(16)).join('').trimEnd())

const users = {}
const reset = () => { now = 0; users.ann = { role: 'admin', active: true, version: 1 } }
const issue = (minutes) =>
  new SignJWT({ role: users.ann.role, ver: users.ann.version }).setProtectedHeader({ alg: 'HS256' })
    .setSubject('ann').setJti(randomUUID()).setIssuedAt(date()).setExpirationTime(new Date((now + minutes) * 60000)).sign(key)

// A server keeps its denylist in its own memory, unless it gets a shared one.
const server = (check = () => true, denied = new Set()) => ({
  denied,
  async get(token) {
    try {
      const { payload } = await jwtVerify(token, key, { currentDate: date() })
      return !denied.has(payload.jti) && check(payload) ? `200 ${payload.role}` : '401'
    } catch { return '401' }
  }
})

console.log('== the token is valid for 8 hours, somebody has a copy of it')
{
  reset()
  const api = server(), copy = await issue(480)
  row('signed in', await api.get(copy))
  row('logged out, the cookie is deleted', await api.get(copy))
  users.ann.role = 'reader'; row('Ann is no longer an admin', await api.get(copy))
  users.ann.active = false; row('the account is disabled', await api.get(copy))
  now = 479; row('after 7 h 59 min', await api.get(copy))
  now = 481; row('after 8 h 1 min', await api.get(copy))
}

console.log('== logged out at minute 0, how long does the copy work?')
const until = async (api, token) => { for (now = 0; now <= 600; now++) if ((await api.get(token)) === '401') return now ? `${now} min` : 'not at all'; return 'for ever' }
{
  reset(); row('8 hours', await until(server(), await issue(480)))
  reset(); row('15 minutes', await until(server(), await issue(15)))
  reset(); { const t = await issue(480), api = server(); api.denied.add(decodeJwt(t).jti); row('8 hours, token on a denylist', await until(api, t)) }
  reset(); { const t = await issue(480), api = server((p) => p.ver === users.ann.version); users.ann.version++; row('8 hours, version in the user table', await until(api, t)) }
}

console.log('== two servers, the denylist is in memory')
{
  reset()
  const [a, b] = [server(), server()], t = await issue(480)
  a.denied.add(decodeJwt(t).jti)
  row('logged out on server A', `A ${await a.get(t)}`, `B ${await b.get(t)}`)
  row('server A restarts', `A ${await server().get(t)}`)
}

console.log('== a token without an expiry date, ten years later')
{
  const t = jsonwebtoken.sign({ sub: 'ann' }, key)
  now = 10 * 365 * 24 * 60 + Math.floor(Date.now() / 60000)
  const ok = async (f) => { try { await f(); return 'accepted' } catch (e) { return `refused: ${e.message}` } }
  row('jsonwebtoken', await ok(() => jsonwebtoken.verify(t, key, { clockTimestamp: now * 60 })))
  row('jsonwebtoken, maxAge 8h', await ok(() => jsonwebtoken.verify(t, key, { clockTimestamp: now * 60, maxAge: '8h' })))
  row('jose', await ok(() => jwtVerify(t, key, { currentDate: date() })))
  row('jose, requiredClaims exp', await ok(() => jwtVerify(t, key, { currentDate: date(), requiredClaims: ['exp'] })))
}

console.log('== refresh tokens that work only once')
{
  const family = { alive: true, current: 'r1', n: 1 }
  const refresh = (token) => {
    if (!family.alive) return '401'
    if (token !== family.current) { family.alive = false; return '401, all ended' }
    family.current = `r${++family.n}`
    return `new ${family.current}`
  }
  row('the thief uses the stolen r1', refresh('r1'))
  row('Ann uses her r1', refresh('r1'))
  row('the thief uses r2', refresh('r2'))
}
