// What :key does to the state inside each row.
import { Window } from 'happy-dom'
const window = new Window()
for (const k of ['document', 'Node', 'Element', 'HTMLElement', 'SVGElement', 'Event', 'ShadowRoot', 'MathMLElement']) globalThis[k] = window[k]
globalThis.window = window
const { createApp, ref, nextTick } = await import('vue')

let mounted = 0
const Row = {
  props: ['name'],
  data: () => ({ note: '' }),                       // lives in the row, not in the list
  mounted() { mounted++ },
  template: '<li>{{ name }}: <input v-model="note"></li>'
}

async function page(template, state, props = {}) {
  const root = document.createElement('div')
  document.body.append(root)
  const warnings = new Set()
  mounted = 0
  const app = createApp({ components: { Row }, setup: () => state, template })
  app.config.warnHandler = (m) => warnings.add(m)
  app.mount(root)
  const rows = () => [...root.querySelectorAll('li')].map((li) => `${li.textContent.replace(': ', '')}="${li.querySelector('input').value}"`).join('  ')
  const type = async () => {
    for (const li of root.querySelectorAll('li')) { const i = li.querySelector('input'); i.value = 'note for ' + li.textContent[0]; i.dispatchEvent(new window.Event('input')) }
    await nextTick()
  }
  await type()
  return { root, rows, warnings, stop: () => { app.unmount(); root.remove() } }
}
const people = () => ref([{ id: 1, name: 'Ann' }, { id: 2, name: 'Bob' }, { id: 3, name: 'Cy' }])

console.log('== type a note for everybody, then remove Ann')
for (const key of ['index', 'p.id']) {
  const list = people()
  const p = await page(`<ul><Row v-for="(p, index) in list" :key="${key}" :name="p.name" /></ul>`, { list })
  list.value.shift(); await nextTick()
  console.log(`:key="${key}"`.padEnd(14), p.rows()); p.stop()
}

console.log('== change something else on the page')
for (const key of ['p.id', 'random()']) {
  const list = people(), clicks = ref(0)
  const p = await page(`<p>{{ clicks }}</p><ul><Row v-for="p in list" :key="${key}" :name="p.name" /></ul>`, { list, clicks, random: Math.random })
  const before = mounted, first = p.root.querySelector('input')
  clicks.value++; await nextTick()
  console.log(`:key="${key}"`.padEnd(18), `rows created again: ${mounted - before}, notes: ${p.rows()}, same input: ${first === p.root.querySelector('input')}`); p.stop()
}

console.log('== Ann and Bob have the same key')
for (const change of ['swap them', 'put Cy first']) {
  const ann = { id: 1, name: 'Ann' }, bob = { id: 1, name: 'Bob' }, cy = { id: 2, name: 'Cy' }
  const list = ref([ann, bob, cy])
  const p = await page('<ul><Row v-for="p in list" :key="p.id" :name="p.name" /></ul>', { list })
  list.value = change === 'swap them' ? [bob, ann, cy] : [cy, bob, ann]; await nextTick()
  console.log(`${change}:`.padEnd(14), p.rows()); console.log('  warning:', [...p.warnings].map((w) => w.replace(/Make sure.*/, '')).join('; ') || 'none'); p.stop()
}

console.log('== one form, switch from Ann to Bob')
for (const key of ['', ' :key="person.id"']) {
  const person = ref({ id: 1, name: 'Ann' })
  const p = await page(`<ul><Row :name="person.name"${key} /></ul>`, { person })
  person.value = { id: 2, name: 'Bob' }; await nextTick()
  console.log((key.trim() || 'no key').padEnd(17), p.rows()); p.stop()
}
await window.happyDOM.close()
