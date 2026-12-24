// What an edit form does to the row behind it, and when "unsaved changes" is wrong.
import { reactive, ref, toRaw, isReactive } from 'vue'

const fresh = () => reactive([{ id: 1, name: 'Pump', site: { town: 'Leeds' }, due: new Date('2026-03-01T00:00:00Z'), note: undefined }])
const attempt = (f) => { try { return f() } catch (e) { return `${e.name}: ${e.message}`.slice(0, 90) } }

console.log('== open the form, change name and town, press Cancel')
const copies = {
  'form = row             ': (row) => row,
  '{ ...row }             ': (row) => ({ ...row }),
  'JSON there and back    ': (row) => JSON.parse(JSON.stringify(row)),
  'structuredClone(toRaw) ': (row) => structuredClone(toRaw(row))
}
for (const [title, copy] of Object.entries(copies)) {
  const rows = fresh()
  const form = ref(copy(rows[0]))
  form.value.name = 'Valve'; form.value.site.town = 'York'
  console.log(`${title} the list shows: ${rows[0].name}, ${rows[0].site.town}`)
}

console.log('== what a copy keeps')
const row = fresh()[0]
const json = copies['JSON there and back    '](row), clone = structuredClone(toRaw(row))
console.log(`JSON:            due is a ${json.due.constructor.name}, "note" is ${'note' in json ? 'there' : 'gone'}`)
console.log(`structuredClone: due is a ${clone.due.constructor.name}, "note" is ${'note' in clone ? 'there' : 'gone'}`)
console.log('structuredClone(row) without toRaw:', attempt(() => { structuredClone(row); return 'works' }))
const mixed = { id: 2, site: row.site }
console.log('plain object with a reactive part: ', isReactive(mixed.site), '->', attempt(() => { structuredClone(toRaw(mixed)); return 'works' }))

console.log('== are there unsaved changes?')
const dirty = (a, b) => JSON.stringify(a) !== JSON.stringify(b)
const saved = { name: 'Pump', note: null }
console.log('typed something and deleted it:', dirty(saved, { ...saved, note: '' }))
console.log('same values, other key order:  ', dirty(saved, { note: null, name: 'Pump' }))
const clean = (o) => JSON.stringify(Object.keys(o).sort().map((k) => [k, o[k] === '' || o[k] === undefined ? null : o[k]]))
console.log('normalised first:              ', clean(saved) !== clean({ note: '', name: 'Pump' }))

let baseline = { ...saved }
const form = { ...saved, name: 'Valve' }
console.log('after saving, old baseline:    ', dirty(baseline, form))
baseline = { ...form }
console.log('after saving, new baseline:    ', dirty(baseline, form))
