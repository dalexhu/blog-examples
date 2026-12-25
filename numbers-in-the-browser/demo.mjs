// Long IDs, decimals and text from an input: where numbers go wrong in JavaScript.
const attempt = (f) => { try { return f() } catch (e) { return `${e.name}: ${e.message}` } }

console.log('== two orders with long IDs')
const reply = '[{"id":1234567890123456788},{"id":1234567890123456789}]'
const [a, b] = JSON.parse(reply)
console.log('sent by the server:', reply)
console.log('after JSON.parse:  ', a.id, b.id, '- the same?', a.id === b.id)
console.log('largest safe number:', Number.MAX_SAFE_INTEGER)
const text = JSON.parse('[{"id":"1234567890123456788"},{"id":"1234567890123456789"}]')
console.log('sent as text:      ', text[0].id, text[1].id, '- the same?', text[0].id === text[1].id)
const exact = JSON.parse(reply, (key, value, { source } = {}) => (key === 'id' ? source : value))
console.log('read from the source:', exact[1].id)
console.log('BigInt back to JSON:', attempt(() => JSON.stringify({ id: 1n })))

console.log('== decimals')
console.log('0.1 + 0.2 =', 0.1 + 0.2)
console.log('1.005 to two places:', (1.005).toFixed(2), '- 1.255:', (1.255).toFixed(2), '- 1.375:', (1.375).toFixed(2))
console.log('Intl.NumberFormat:  ', new Intl.NumberFormat('en', { maximumFractionDigits: 2 }).format(1.005))
console.log('what 1.005 really is:', (1.005).toFixed(20))
console.log('19.99 * 100 =', 19.99 * 100, '- cut off:', Math.trunc(19.99 * 100), '- rounded:', Math.round(19.99 * 100))
const prices = Array(3).fill(0.335)
const round = (x) => Math.round(x * 100) / 100
console.log('three times 0.335, each rounded:', round(prices.map(round).reduce((x, y) => x + y)), '- rounded at the end:', round(prices.reduce((x, y) => x + y)))

console.log('== text from an input')
for (const s of ['', ' ', '1,234', '1,5', '12abc', '1e3']) {
  console.log(JSON.stringify(s).padEnd(8), 'Number:', String(Number(s)).padEnd(5), 'parseFloat:', parseFloat(s))
}
const toNumber = (s) => {
  const t = s.trim()
  if (t === '') return null
  if (!/^-?\d+(\.\d+)?$/.test(t)) throw new Error(`not a number: ${t}`)
  const n = Number(t)
  if (!Number.isFinite(n)) throw new Error('too large')
  return n
}
console.log('strict:', ['', '12.5', '1,5', '9'.repeat(400)].map((s) => attempt(() => toNumber(s))).join(' | '))

console.log('== sorting')
console.log('sort():               ', [10, 9, 1, 100].sort().join(' '))
console.log('sort((a, b) => a - b):', [10, 9, 1, 100].sort((x, y) => x - y).join(' '))
