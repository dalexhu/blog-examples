// What happens to the date-only string "2026-03-15" in the browser's time zone.
const s = '2026-03-15'
const day = (d) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`
const row = (name, value) => console.log(`   ${name.padEnd(44)} ${value}${value === s ? '' : '   <- wrong day'}`)

const [y, m, d] = s.split('-').map(Number)
const picked = new Date(y, m - 1, d) // midnight here, what a date picker returns
console.log(`== ${process.env.TZ}`)
row('new Date("2026-03-15"), shown locally', day(new Date(s)))
row('new Date(y, m - 1, d), shown locally', day(picked))
row('new Date(s + "T00:00:00"), shown locally', day(new Date(s + 'T00:00:00')))
row('picked date, sent as JSON', JSON.stringify(picked).slice(1, 11))
row('picked date, sent as a local date string', day(picked))

// Two ways to read a date as local time, given a date that does not exist.
const show = (d) => (Number.isNaN(d.getTime()) ? 'Invalid Date' : day(d))
const bad = '2026-13-45'
const [by, bm, bd] = bad.split('-').map(Number)
console.log(`   "${bad}", split into numbers`.padEnd(47), show(new Date(by, bm - 1, bd)))
console.log(`   "${bad}", with T00:00:00 added`.padEnd(47), show(new Date(bad + 'T00:00:00')))
