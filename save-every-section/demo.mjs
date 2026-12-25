import { isDeepStrictEqual as same } from 'node:util'

const TODAY = '2026-01-15'
const report = () => ({
  water: { value: 10, note: 'ok', tester: 'Ann', date: '2026-01-02' },
  density: { value: 20, note: 'ok', tester: 'Bob', date: '2026-01-03' },
  colour: { value: null, note: '', tester: null, date: null } // nobody has done this test yet
})

class Server {
  data = report()
  down = false
  save(sections) {
    if (this.down) throw new Error('offline')
    Object.assign(this.data, structuredClone(sections))
  }
}

// One section is visible at a time. Opening it fills in defaults for the empty fields.
class Form {
  constructor(server) {
    this.server = server
    this.loaded = structuredClone(server.data)
    this.edit = {}
    this.baseline = {}
  }
  open(name) {
    this.visible = name
    if (this.edit[name]) return
    const from = this.loaded[name]
    this.edit[name] = { ...from, tester: from.tester ?? 'Ann', date: from.date ?? TODAY }
    this.baseline[name] = structuredClone(this.edit[name]) // after the defaults, not before
  }
  edited() {
    return Object.keys(this.edit).filter((name) => !same(this.edit[name], this.baseline[name]))
  }
  pick(names) {
    return Object.fromEntries(names.map((name) => [name, this.edit[name]]))
  }
  saveEdited() {
    const names = this.edited()
    this.server.save(this.pick(names))
    for (const name of names) this.baseline[name] = structuredClone(this.edit[name])
  }
}

const line = (label, text) => console.log(label.padEnd(34) + text)
const show = ({ value, tester, date }) => `value ${value}, tester ${tester}, date ${date}`

console.log('== edit water, look at colour, edit density, then save once')
const ways = {
  'the visible section': (form) => form.server.save(form.pick([form.visible])),
  'every section that was opened': (form) => form.server.save(form.pick(Object.keys(form.edit))),
  'every section that was edited': (form) => form.saveEdited()
}
for (const [label, save] of Object.entries(ways)) {
  const form = new Form(new Server())
  form.open('water')
  form.edit.water.value = 11
  form.open('colour')
  form.open('density')
  form.edit.density.value = 21
  save(form)
  const { water, density, colour } = form.server.data
  line(label, `water ${water.value}, density ${density.value}, colour: ${show(colour)}`)
}

console.log('== the save fails, water is changed back to 10, then density is saved')
{
  // Writes the edits into the loaded report first and sends the whole report.
  const form = new Form(new Server())
  const save = () => {
    for (const name of form.edited()) form.loaded[name] = structuredClone(form.edit[name])
    form.server.save(form.loaded)
  }
  form.open('water')
  form.edit.water.value = 11
  form.server.down = true
  try { save() } catch { form.server.down = false }
  form.edit.water.value = 10
  form.open('density')
  form.edit.density.value = 21
  save()
  line('report changed before the request', `water ${form.server.data.water.value}`)
}
{
  const form = new Form(new Server())
  form.open('water')
  form.edit.water.value = 11
  form.server.down = true
  try { form.saveEdited() } catch { form.server.down = false }
  form.edit.water.value = 10
  form.open('density')
  form.edit.density.value = 21
  form.saveEdited()
  line('report changed after the answer', `water ${form.server.data.water.value}`)
}

console.log('== two people open the report, one saves water = 11, the other density = 21')
for (const whole of [true, false]) {
  const server = new Server()
  const [first, second] = [new Form(server), new Form(server)]
  first.open('water')
  first.edit.water.value = 11
  first.saveEdited()
  second.open('density')
  second.edit.density.value = 21
  if (whole) server.save({ ...second.loaded, ...second.pick(second.edited()) })
  else second.saveEdited()
  line(whole ? 'send the whole report' : 'send only the edited sections',
    `water ${server.data.water.value}, density ${server.data.density.value}`)
}
