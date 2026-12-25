const sum = (list) => list.reduce((a, b) => a + b, 0)
const mean = (list) => sum(list) / list.length
// The smallest value that at least p percent of the requests stay below or equal to.
const pct = (list, p) => [...list].sort((a, b) => a - b)[Math.ceil((p / 100) * list.length) - 1]
const many = (n, ms) => Array(n).fill(ms)
const row = (label, ...cells) => console.log(label.padEnd(30) + cells.map((c) => String(c).padEnd(12)).join('').trimEnd())
const ms = (n) => `${Math.round(n)} ms`

console.log('== 1000 requests')
row('', 'average', 'p50', 'p95', 'p99', 'slowest')
const show = (label, list) => row(label, ms(mean(list)), ms(pct(list, 50)), ms(pct(list, 95)), ms(pct(list, 99)), ms(Math.max(...list)))
show('all take 150 ms', many(1000, 150))
show('98% 50 ms, 2% 5 s', [...many(980, 50), ...many(20, 5000)])
show('nine in ten 60 ms, rest 960', [...many(900, 60), ...many(100, 960)])

console.log('== two servers, one of them is slow and gets less traffic')
const a = many(9900, 50)
const b = [...many(50, 100), ...many(50, 4000)]
row('', 'requests', 'p95')
row('server A', a.length, ms(pct(a, 95)))
row('server B', b.length, ms(pct(b, 95)))
row('average of the two p95', '', ms(mean([pct(a, 95), pct(b, 95)])))
row('p95 of all requests', '', ms(pct([...a, ...b], 95)))

console.log('== a page makes several requests, each has a 1% chance to be slow')
for (const n of [1, 10, 50, 100]) row(`${n} requests`, `${Math.round((1 - 0.99 ** n) * 100)}% of the pages are slow`)

console.log('== the server hangs for 10 s, one client asks every 100 ms for 60 s')
// The client waits for each answer before it asks again, or it keeps to its timetable.
const waits = [], planned = []
for (let t = 0; t < 60000; ) { const took = t < 10000 ? 10000 - t : 10; waits.push(took); t += Math.max(100, took) }
for (let t = 0; t < 60000; t += 100) planned.push(t < 10000 ? 10000 - t : 10)
row('', 'requests', 'p95', 'p99')
row('waits for the answer', waits.length, ms(pct(waits, 95)), ms(pct(waits, 99)))
row('keeps to its timetable', planned.length, ms(pct(planned, 95)), ms(pct(planned, 99)))
