// Renders the order page to HTML, the way a build would, and prints it with Vue's warnings.
import { createServer } from 'vite'
import vue from '@vitejs/plugin-vue'
import { createSSRApp } from 'vue'
import { renderToString } from '@vue/server-renderer'

const server = await createServer({
  configFile: false, logLevel: 'error', appType: 'custom', plugins: [vue()],
  server: { middlewareMode: true, ws: false },
  resolve: { alias: { '@': new URL('./src', import.meta.url).pathname } }
})
const page = await server.ssrLoadModule('/src/features/orders/OrderPage.vue')
console.log((await renderToString(createSSRApp(page.default))).replace(/<!--.*?-->/g, ''))
await server.close()
