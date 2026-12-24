import { title } from './shared.js'
import { watchForUpdates } from './update-check.js'
import { version } from './version.js'

const pages = import.meta.glob('./pages/*.js')
const footer = document.createElement('footer')
footer.textContent = `web ${version}`
document.body.append(footer)

export async function open(name) {
  const page = await pages[`./pages/${name}.js`]()
  document.querySelector('#app').textContent = title(page.render())
}
open(location.hash.slice(1) || 'orders')
watchForUpdates((latest) => { footer.textContent = `web ${version}, ${latest} is out: please refresh` })
