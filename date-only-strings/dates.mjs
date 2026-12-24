// What happens to the date-only string "2026-03-15" in the browser's time zone.
const s = '2026-03-15'
const day = (d) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`
const row = (name, value) => console.log(`   ${name.padEnd(44)} ${value}${value === s ? '' : '   <- wrong day'}`)

const [y, m, d] = s.split('-').map(Number)
const picked = new Date(y, m - 1, d) // midnight here, what a date picker returns
console.log(`== ${process.env.TZ}`)
row('new Date("2026-03-15"), shown locally', day(new Date(s)))
row('new Date(y, m - 1, d), shown locally', day(picked))
row('picked date, sent as JSON', JSON.stringify(picked).slice(1, 11))
row('picked date, sent as a local date string', day(picked))
