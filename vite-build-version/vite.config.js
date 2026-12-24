import { defineConfig } from 'vite'

const version = process.env.APP_VERSION || 'dev'

// Writes the version into index.html and into version.json, never into a .js file.
const buildVersion = () => ({
  name: 'build-version',
  transformIndexHtml: () => [
    { tag: 'meta', attrs: { name: 'app-version', content: version }, injectTo: 'head' }
  ],
  generateBundle() {
    this.emitFile({ type: 'asset', fileName: 'version.json', source: JSON.stringify({ version }) })
  }
})

export default defineConfig(
  process.env.VERSION_IN === 'code'
    ? { define: { __APP_VERSION__: JSON.stringify(version) } }
    : { plugins: [buildVersion()] }
)
